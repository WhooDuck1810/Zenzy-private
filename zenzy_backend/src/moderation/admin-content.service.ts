import { Injectable } from '@nestjs/common';
import { Filter, ObjectId } from 'mongodb';
import { decodeCursor, encodeCursor, Err, iso, publicUser, vietnameseRegex } from '../common/http';
import { Db } from '../core/db';
import { SYSTEM_REPORTER } from '../core/screening.service';
import { NotificationsService } from '../core/support.services';
import { EventDoc, EventType, ShopDoc, ShopReviewDoc, UserDoc } from '../core/types';
import { eventSummary } from '../events/events.service';
import { refreshShopRating, reviewView, shopTags } from '../shops/shops.service';

const PAGE = 50;

export type ShopFilter = 'ALL' | 'APPROVED' | 'PENDING' | 'REJECTED' | 'HIDDEN';
export type EventFilter = 'ALL' | 'ACTIVE' | 'ENDED' | 'CANCELLED' | 'HIDDEN' | 'REMOVED';
export type ReviewFilter = 'ALL' | 'VISIBLE' | 'PENDING' | 'REMOVED';

function page(cursor?: string): number {
  const o = decodeCursor<{ o: number }>(cursor)?.o ?? 0;
  if (!Number.isInteger(o) || o < 0 || o > 100000) throw Err.badRequest('INVALID_CURSOR', 'cursor is not valid');
  return o;
}

/**
 * The admin "Manage" tab: every shop, event (with its participants) and shop review, whatever its status,
 * with search and filters. Taking things down goes through ModerationService.act (events, shops) or
 * reviewAction below; every change writes the audit log (BR-07).
 */
@Injectable()
export class AdminContentService {
  constructor(
    private readonly db: Db,
    private readonly notifications: NotificationsService,
  ) {}

  private async usersById(ids: ObjectId[]) {
    const users = await this.db.users.find({ _id: { $in: ids } }).toArray();
    return new Map(users.map((u) => [u._id.toHexString(), u]));
  }

  /** Open reports per target, and the screening note when the system holds it for review. */
  private async reportsOf(type: 'EVENT' | 'SHOP', ids: ObjectId[]) {
    const rows = await this.db.reports.find({ target_type: type, target_id: { $in: ids }, status: 'OPEN' }).toArray();
    const out = new Map<string, { open: number; hold_note: string | null }>();
    for (const r of rows) {
      const k = r.target_id.toHexString();
      const v = out.get(k) ?? { open: 0, hold_note: null };
      v.open++;
      if (r.reporter_id.equals(SYSTEM_REPORTER)) v.hold_note = r.note;
      out.set(k, v);
    }
    return out;
  }

  async shops(filter: ShopFilter, q: string, cursor?: string) {
    const offset = page(cursor);
    const where: Filter<ShopDoc> = {
      ...(filter === 'APPROVED' ? { status: 'APPROVED', hidden: false } : {}),
      ...(filter === 'PENDING' ? { status: 'PENDING' } : {}),
      ...(filter === 'REJECTED' ? { status: 'REJECTED' } : {}),
      ...(filter === 'HIDDEN' ? { hidden: true } : {}),
      ...(q ? { $or: [{ name: { $regex: vietnameseRegex(q), $options: 'i' } }, { address: { $regex: vietnameseRegex(q), $options: 'i' } }] } : {}),
    };
    const rows = await this.db.shops.find(where).sort({ created_at: -1, _id: -1 }).skip(offset).limit(PAGE + 1).toArray();
    const shops = rows.slice(0, PAGE);
    const ids = shops.map((s) => s._id);
    const [owners, reports, reviewCounts, deals] = await Promise.all([
      this.usersById(shops.map((s) => s.owner_id)),
      this.reportsOf('SHOP', ids),
      this.db.shopReviews
        .aggregate<{ _id: { shop: ObjectId; status: string }; n: number }>([
          { $match: { shop_id: { $in: ids } } },
          { $group: { _id: { shop: '$shop_id', status: '$status' }, n: { $sum: 1 } } },
        ])
        .toArray(),
      this.db.deals.find({ shop_id: { $in: ids }, status: 'ACTIVE', ends_at: { $gt: new Date() } }).toArray(),
    ]);
    const count = (id: ObjectId, status: string) => reviewCounts.find((r) => r._id.shop.equals(id) && r._id.status === status)?.n ?? 0;
    return {
      items: shops.map((s) => ({
        id: s._id.toHexString(),
        name: s.name,
        address: s.address,
        latitude: s.loc.coordinates[1],
        longitude: s.loc.coordinates[0],
        status: s.status,
        hidden: s.hidden,
        owner: publicUser(owners.get(s.owner_id.toHexString())),
        rating: { average: s.rating_count ? (s.rating_avg ?? null) : null, count: s.rating_count ?? 0 },
        reviews: { visible: count(s._id, 'VISIBLE'), pending: count(s._id, 'PENDING'), removed: count(s._id, 'REMOVED') },
        active_deal: deals.find((d) => d.shop_id.equals(s._id))?.title ?? null,
        open_reports: reports.get(s._id.toHexString())?.open ?? 0,
        hold_note: reports.get(s._id.toHexString())?.hold_note ?? s.screening_note ?? null,
        reject_reason: s.reject_reason,
        tags: shopTags(s),
        created_at: iso(s.created_at),
      })),
      next_cursor: rows.length > PAGE ? encodeCursor({ o: offset + PAGE }) : null,
    };
  }

  async events(filter: EventFilter, type: EventType | undefined, q: string, cursor?: string) {
    const offset = page(cursor);
    const now = new Date();
    const live = { status: { $in: ['OPEN', 'FULL'] as EventDoc['status'][] } };
    const byFilter: Record<EventFilter, Filter<EventDoc>> = {
      ALL: {},
      ACTIVE: { ...live, ends_at: { $gt: now } },
      ENDED: { $or: [{ status: 'ENDED' }, { ...live, ends_at: { $lte: now } }] },
      CANCELLED: { status: 'CANCELLED' },
      HIDDEN: { status: 'HIDDEN' },
      REMOVED: { status: 'REMOVED' },
    };
    const where: Filter<EventDoc> = {
      $and: [
        byFilter[filter],
        ...(type ? [{ type }] : []),
        ...(q ? [{ $or: [{ title: { $regex: vietnameseRegex(q), $options: 'i' } }, { place_name: { $regex: vietnameseRegex(q), $options: 'i' } }] }] : []),
      ],
    };
    // Upcoming first for active events; newest first otherwise.
    const sort = filter === 'ACTIVE' ? { starts_at: 1 as const, _id: 1 as const } : { starts_at: -1 as const, _id: -1 as const };
    const rows = await this.db.events.find(where).sort(sort).skip(offset).limit(PAGE + 1).toArray();
    const events = rows.slice(0, PAGE);
    const ids = events.map((e) => e._id);
    const [hosts, reports, pending] = await Promise.all([
      this.usersById(events.map((e) => e.host_id)),
      this.reportsOf('EVENT', ids),
      this.db.participants
        .aggregate<{ _id: ObjectId; n: number }>([{ $match: { event_id: { $in: ids }, status: 'PENDING' } }, { $group: { _id: '$event_id', n: { $sum: 1 } } }])
        .toArray(),
    ]);
    return {
      items: events.map((e) => ({
        ...eventSummary(e, now),
        host: publicUser(hosts.get(e.host_id.toHexString())),
        pending_requests: pending.find((p) => p._id.equals(e._id))?.n ?? 0,
        open_reports: reports.get(e._id.toHexString())?.open ?? 0,
        hold_note: reports.get(e._id.toHexString())?.hold_note ?? null,
        created_at: iso(e.created_at),
      })),
      next_cursor: rows.length > PAGE ? encodeCursor({ o: offset + PAGE }) : null,
    };
  }

  /** Everyone who asked to join the event, whatever happened to the request. */
  async participants(eventId: ObjectId) {
    const event = await this.db.events.findOne({ _id: eventId });
    if (!event) throw Err.notFound('Event not found');
    const rows = await this.db.participants.find({ event_id: eventId }).sort({ created_at: 1 }).toArray();
    const users = await this.usersById(rows.map((r) => r.user_id));
    return {
      event: { id: event._id.toHexString(), title: event.title, host_id: event.host_id.toHexString(), max_participants: event.max_participants },
      items: rows.map((r) => ({
        user: publicUser(users.get(r.user_id.toHexString())),
        status: r.status,
        requested_at: iso(r.created_at),
        updated_at: iso(r.updated_at),
      })),
    };
  }

  async reviews(filter: ReviewFilter, shopId: ObjectId | undefined, cursor?: string) {
    const offset = page(cursor);
    const where: Filter<ShopReviewDoc> = { ...(filter !== 'ALL' ? { status: filter } : {}), ...(shopId ? { shop_id: shopId } : {}) };
    // Waiting reviews oldest first (a queue); the others newest first.
    const sort = filter === 'PENDING' ? { created_at: 1 as const, _id: 1 as const } : { created_at: -1 as const, _id: -1 as const };
    const rows = await this.db.shopReviews.find(where).sort(sort).skip(offset).limit(PAGE + 1).toArray();
    const reviews = rows.slice(0, PAGE);
    const [authors, shops] = await Promise.all([
      this.usersById(reviews.map((r) => r.author_id)),
      this.db.shops.find({ _id: { $in: reviews.map((r) => r.shop_id) } }, { projection: { name: 1 } }).toArray(),
    ]);
    return {
      items: reviews.map((r) => ({
        ...reviewView(r, authors.get(r.author_id.toHexString())),
        status: r.status,
        screening_note: r.screening_note,
        removed_reason: r.removed_reason ?? null,
        shop: { id: r.shop_id.toHexString(), name: shops.find((s) => s._id.equals(r.shop_id))?.name ?? null },
      })),
      next_cursor: rows.length > PAGE ? encodeCursor({ o: offset + PAGE }) : null,
    };
  }

  /** APPROVE a held review, REMOVE one (the author is told why), or RESTORE a removed one. */
  async reviewAction(admin: UserDoc, reviewId: ObjectId, action: 'APPROVE' | 'REMOVE' | 'RESTORE', reason: string) {
    const from: Record<typeof action, ShopReviewDoc['status'][]> = { APPROVE: ['PENDING'], REMOVE: ['VISIBLE', 'PENDING'], RESTORE: ['REMOVED'] };
    const to: ShopReviewDoc['status'] = action === 'REMOVE' ? 'REMOVED' : 'VISIBLE';
    const now = new Date();
    const review = await this.db.tx(async (session) => {
      const updated = await this.db.shopReviews.findOneAndUpdate(
        { _id: reviewId, status: { $in: from[action] } },
        { $set: { status: to, removed_reason: action === 'REMOVE' ? reason : null, updated_at: now } },
        { session, returnDocument: 'before' },
      );
      if (!updated) {
        const exists = await this.db.shopReviews.countDocuments({ _id: reviewId }, { session, limit: 1 });
        if (!exists) throw Err.notFound('Review not found');
        throw Err.conflict('REVIEW_STATUS', `This review cannot be ${action === 'REMOVE' ? 'removed' : action === 'APPROVE' ? 'approved' : 'restored'} now`);
      }
      await this.db.auditLog.insertOne(
        { admin_id: admin._id, action: `REVIEW_${action}`, target_type: 'REVIEW', target_id: reviewId, reason, created_at: now },
        { session },
      );
      await refreshShopRating(this.db, updated.shop_id, session);
      return updated;
    });
    const shop = await this.db.shops.findOne({ _id: review.shop_id });
    const shopName = shop?.name ?? 'a shop';
    if (action === 'REMOVE') {
      await this.notifications.notify(review.author_id, 'MODERATION', `Your review of "${shopName}" was removed by a moderator: ${reason}`, {
        target_type: 'REVIEW',
        shop_id: review.shop_id.toHexString(),
        action,
        reason,
      });
    } else if (review.status === 'PENDING' && shop) {
      // A held review that is approved now reaches the shop owner like a new one.
      const author = await this.db.users.findOne({ _id: review.author_id });
      await this.notifications.notify(shop.owner_id, 'SHOP_REVIEW', `${author?.display_name ?? 'Someone'} rated "${shop.name}" ${review.rating}★`, {
        shop_id: shop._id.toHexString(),
        review_id: review._id.toHexString(),
        rating: review.rating,
      });
    }
    return { id: reviewId.toHexString(), status: to };
  }
}
