import { Injectable } from '@nestjs/common';
import { ClientSession, ObjectId } from 'mongodb';
import { decodeCursor, encodeCursor, Err, iso, point, publicUser } from '../common/http';
import { AccessService } from '../core/access.service';
import { Db, isDuplicateKey } from '../core/db';
import { interestTagsOf } from '../core/interests';
import { ContentScreening } from '../core/screening.service';
import { NotificationsService } from '../core/support.services';
import { DealDoc, MenuItem, PAGE_SIZE, ShopDoc, ShopReviewDoc, UserDoc } from '../core/types';

export interface ShopInput {
  name: string;
  description: string;
  address: string;
  latitude: number;
  longitude: number;
  menu: Array<{ name: string; price: number; photo_url?: string | null }>;
  hours?: string;
  cover_url?: string | null;
  thumb_url?: string | null;
  topics?: string[];
}

export function dealView(d: DealDoc, now = new Date()) {
  const running = d.status === 'ACTIVE' && d.ends_at > now;
  return {
    id: d._id.toHexString(),
    shop_id: d.shop_id.toHexString(),
    title: d.title,
    discount: d.discount,
    start_time: iso(d.starts_at),
    end_time: iso(d.ends_at),
    // The scheduler flips ACTIVE to ENDED; until it runs, the API already reports the deal as ended.
    status: d.status === 'ACTIVE' && !running ? 'ENDED' : d.status,
    remaining_seconds: running ? Math.max(0, Math.floor((d.ends_at.getTime() - Math.max(now.getTime(), d.starts_at.getTime())) / 1000)) : 0,
  };
}

/** The interests a shop is about: the owner's choice, or else a guess from its name, description and menu (src/core/interests.ts). */
export const shopTags = (s: Pick<ShopDoc, 'name' | 'description' | 'menu' | 'topics'>) =>
  s.topics?.length ? s.topics : interestTagsOf(s.name, s.description, ...s.menu.map((m) => m.name));

export function shopSummary(s: ShopDoc, activeDeal: DealDoc | null) {
  return {
    id: s._id.toHexString(),
    name: s.name,
    address: s.address,
    latitude: s.loc.coordinates[1],
    longitude: s.loc.coordinates[0],
    hours: s.hours ?? '',
    cover_url: s.cover_url ?? null,
    thumb_url: s.thumb_url ?? null,
    has_active_deal: !!activeDeal, // the map's deal badge (UC-13)
    active_deal: activeDeal ? dealView(activeDeal) : null,
    // Stars of the visible reviews: average null when there is none yet.
    rating: { average: s.rating_count ? (s.rating_avg ?? null) : null, count: s.rating_count ?? 0 },
    tags: shopTags(s),
  };
}

/** Recounts the average stars and number of a shop's VISIBLE reviews onto the shop document. */
export async function refreshShopRating(db: Db, shopId: ObjectId, session?: ClientSession): Promise<void> {
  const [agg] = await db.shopReviews
    .aggregate<{ avg: number; n: number }>(
      [{ $match: { shop_id: shopId, status: 'VISIBLE' } }, { $group: { _id: null, avg: { $avg: '$rating' }, n: { $sum: 1 } } }],
      { session },
    )
    .toArray();
  await db.shops.updateOne(
    { _id: shopId },
    { $set: { rating_avg: agg ? Math.round(agg.avg * 10) / 10 : null, rating_count: agg?.n ?? 0 } },
    { session },
  );
}

export function reviewView(r: ShopReviewDoc, author: UserDoc | null | undefined, viewerId?: ObjectId) {
  const mine = !!viewerId && r.author_id.equals(viewerId);
  return {
    id: r._id.toHexString(),
    shop_id: r.shop_id.toHexString(),
    user: publicUser(author),
    rating: r.rating,
    text: r.text,
    is_mine: mine,
    // Only the author sees that a review waits for an admin or was removed (and why).
    ...(mine ? { status: r.status, removed_reason: r.removed_reason ?? null } : {}),
    created_at: iso(r.created_at),
    updated_at: iso(r.updated_at),
  };
}

const menuOf = (items: ShopInput['menu']): MenuItem[] => items.map((m) => ({ name: m.name, price: m.price, photo_url: m.photo_url ?? null }));

@Injectable()
export class ShopsService {
  constructor(
    private readonly db: Db,
    private readonly access: AccessService,
    private readonly screening: ContentScreening,
    private readonly notifications: NotificationsService,
  ) {}

  /** The deal that is running now (started, not ended, not cancelled) for each shop. */
  async activeDeals(shopIds: ObjectId[], now = new Date()): Promise<Map<string, DealDoc>> {
    if (!shopIds.length) return new Map();
    const deals = await this.db.deals
      .find({ shop_id: { $in: shopIds }, status: 'ACTIVE', starts_at: { $lte: now }, ends_at: { $gt: now } })
      .sort({ ends_at: 1 })
      .toArray();
    const map = new Map<string, DealDoc>();
    for (const d of deals) if (!map.has(d.shop_id.toHexString())) map.set(d.shop_id.toHexString(), d);
    return map;
  }

  private async detailOf(shop: ShopDoc, viewer: UserDoc) {
    const deal = (await this.activeDeals([shop._id])).get(shop._id.toHexString()) ?? null;
    const isOwner = shop.owner_id.equals(viewer._id);
    return {
      ...shopSummary(shop, deal),
      owner_id: shop.owner_id.toHexString(),
      description: shop.description,
      menu: shop.menu,
      topics: shop.topics ?? [],
      status: shop.status,
      is_owner: isOwner,
      ...(isOwner || viewer.role === 'ADMIN' ? { reject_reason: shop.reject_reason, hidden: shop.hidden } : {}),
      created_at: iso(shop.created_at),
    };
  }

  private async loadVisible(viewer: UserDoc, shopId: ObjectId): Promise<ShopDoc> {
    const shop = await this.db.shops.findOne({ _id: shopId });
    // BR-04: a shop that is not APPROVED does not exist for anyone but its owner.
    if (!shop || !this.access.canSeeShop(viewer, shop)) throw Err.notFound('Shop not found');
    return shop;
  }

  private async loadOwned(user: UserDoc, shopId: ObjectId): Promise<ShopDoc> {
    const shop = await this.loadVisible(user, shopId);
    if (!shop.owner_id.equals(user._id)) throw Err.forbidden('NOT_OWNER', 'Only the shop owner can do this');
    return shop;
  }

  async create(user: UserDoc, input: ShopInput) {
    // BR-01 / AI -> 422. Every new shop waits for an admin anyway (BR-04); a hold only adds a note for the admin.
    const hold = await this.screening.screen(user, input.name, input.description, input.address, ...input.menu.map((m) => m.name));
    const now = new Date();
    const shop: ShopDoc = {
      _id: new ObjectId(),
      owner_id: user._id,
      name: input.name,
      description: input.description,
      address: input.address,
      loc: point(input.latitude, input.longitude),
      status: 'PENDING', // BR-04: invisible to others until an admin approves it
      hidden: false,
      reviewed_by: null,
      reject_reason: null,
      screening_note: hold?.note ?? null,
      menu: menuOf(input.menu),
      hours: input.hours ?? '',
      cover_url: input.cover_url ?? null,
      thumb_url: input.cover_url ? (input.thumb_url ?? null) : null,
      topics: input.topics ?? [],
      created_at: now,
      updated_at: now,
    };
    await this.db.shops.insertOne(shop);
    return this.detailOf(shop, user);
  }

  async update(user: UserDoc, shopId: ObjectId, patch: Partial<ShopInput>) {
    const shop = await this.loadOwned(user, shopId);
    const hold = await this.screening.screen(user, patch.name, patch.description, patch.address, ...(patch.menu ?? []).map((m) => m.name));
    const set: Partial<ShopDoc> = { updated_at: new Date() };
    // A held edit of an approved shop hides it until an admin dismisses the system report.
    if (hold && shop.status === 'APPROVED') set.hidden = true;
    if (hold && shop.status === 'PENDING') set.screening_note = hold.note;
    if (patch.name !== undefined) set.name = patch.name;
    if (patch.description !== undefined) set.description = patch.description;
    if (patch.address !== undefined) set.address = patch.address;
    if (patch.menu !== undefined) set.menu = menuOf(patch.menu);
    if (patch.hours !== undefined) set.hours = patch.hours;
    if (patch.topics !== undefined) set.topics = patch.topics;
    // The thumbnail always belongs to the current cover: a new cover without one clears the old thumbnail.
    if (patch.cover_url !== undefined) {
      set.cover_url = patch.cover_url;
      set.thumb_url = patch.cover_url ? (patch.thumb_url ?? null) : null;
    }
    if (patch.latitude !== undefined || patch.longitude !== undefined) {
      set.loc = point(patch.latitude ?? shop.loc.coordinates[1], patch.longitude ?? shop.loc.coordinates[0]);
    }
    // UC-14: an edited REJECTED shop goes back to the admin queue.
    if (shop.status === 'REJECTED') {
      set.status = 'PENDING';
      set.reject_reason = null;
      set.reviewed_by = null;
      set.screening_note = hold?.note ?? null;
    }
    const updated = await this.db.shops.findOneAndUpdate({ _id: shop._id }, { $set: set }, { returnDocument: 'after' });
    if (hold && shop.status === 'APPROVED') await this.screening.flag('SHOP', shop._id, hold);
    return this.detailOf(updated!, user);
  }

  async detail(viewer: UserDoc, shopId: ObjectId) {
    return this.detailOf(await this.loadVisible(viewer, shopId), viewer);
  }

  async mine(user: UserDoc) {
    const shops = await this.db.shops.find({ owner_id: user._id }).sort({ created_at: -1 }).toArray();
    return { items: await Promise.all(shops.map((s) => this.detailOf(s, user))) };
  }

  /** Shops part of GET /map/nearby: approved shops in the radius, each with its deal badge. */
  async nearby(viewer: UserDoc, latitude: number, longitude: number, radius: number) {
    const blocked = await this.access.blockRelatedIds(viewer._id);
    const shops = await this.db.shops
      .find({
        status: 'APPROVED',
        hidden: false,
        owner_id: { $nin: blocked },
        loc: { $geoWithin: { $centerSphere: [[longitude, latitude], radius / 6378100] } },
      })
      .limit(200)
      .toArray();
    const deals = await this.activeDeals(shops.map((s) => s._id));
    return shops.map((s) => shopSummary(s, deals.get(s._id.toHexString()) ?? null));
  }

  // ----- flash deals (UC-13, UC-15) -----

  async listDeals(viewer: UserDoc, shopId: ObjectId, status: 'ACTIVE' | 'ENDED' | 'CANCELLED') {
    const shop = await this.loadVisible(viewer, shopId);
    const now = new Date();
    const filter =
      status === 'ACTIVE'
        ? { status: 'ACTIVE' as const, ends_at: { $gt: now } }
        : status === 'ENDED'
          ? { $or: [{ status: 'ENDED' as const }, { status: 'ACTIVE' as const, ends_at: { $lte: now } }] }
          : { status: 'CANCELLED' as const };
    const deals = await this.db.deals.find({ shop_id: shop._id, ...filter }).sort({ ends_at: 1 }).toArray();
    return { items: deals.map((d) => dealView(d, now)) };
  }

  async createDeal(user: UserDoc, shopId: ObjectId, input: { title: string; discount: string; start_time?: Date; end_time: Date }) {
    const shop = await this.loadOwned(user, shopId);
    if (shop.status !== 'APPROVED') throw Err.forbidden('SHOP_NOT_APPROVED', 'The shop must be approved before creating a deal');
    const now = new Date();
    const starts = input.start_time ?? now;
    if (input.end_time <= starts) throw Err.badRequest('INVALID_INPUT', 'end_time must be later than start_time');
    if (input.end_time <= now) throw Err.badRequest('INVALID_INPUT', 'end_time must be in the future');
    await this.screening.assertAllowed(input.title, input.discount);
    const deal: DealDoc = {
      _id: new ObjectId(),
      shop_id: shop._id,
      title: input.title,
      discount: input.discount,
      starts_at: starts,
      ends_at: input.end_time,
      status: 'ACTIVE',
      created_at: now,
      updated_at: now,
    };
    await this.db.deals.insertOne(deal);
    return dealView(deal, now);
  }

  async updateDeal(
    user: UserDoc,
    shopId: ObjectId,
    dealId: ObjectId,
    patch: { title?: string; discount?: string; start_time?: Date; end_time?: Date; status?: 'CANCELLED' },
  ) {
    const shop = await this.loadOwned(user, shopId);
    const deal = await this.db.deals.findOne({ _id: dealId, shop_id: shop._id });
    if (!deal) throw Err.notFound('Deal not found');
    const now = new Date();
    if (deal.status !== 'ACTIVE' || deal.ends_at <= now) throw Err.conflict('DEAL_NOT_ACTIVE', 'Only an active deal can be changed');

    const set: Partial<DealDoc> = { updated_at: now };
    if (patch.status === 'CANCELLED') {
      set.status = 'CANCELLED'; // UC-15: the owner ends the deal early
    } else {
      const starts = patch.start_time ?? deal.starts_at;
      const ends = patch.end_time ?? deal.ends_at;
      if (ends <= starts) throw Err.badRequest('INVALID_INPUT', 'end_time must be later than start_time');
      await this.screening.assertAllowed(patch.title, patch.discount);
      set.starts_at = starts;
      set.ends_at = ends;
      if (patch.title !== undefined) set.title = patch.title;
      if (patch.discount !== undefined) set.discount = patch.discount;
    }
    const updated = await this.db.deals.findOneAndUpdate({ _id: deal._id, status: 'ACTIVE' }, { $set: set }, { returnDocument: 'after' });
    if (!updated) throw Err.conflict('DEAL_NOT_ACTIVE', 'Only an active deal can be changed');
    return dealView(updated, now);
  }

  // ----- reviews -----

  /** Stars summary, the caller's own review (any status) and the visible reviews, newest first. */
  async reviews(viewer: UserDoc, shopId: ObjectId, cursor?: string) {
    const shop = await this.loadVisible(viewer, shopId);
    const offset = decodeCursor<{ o: number }>(cursor)?.o ?? 0;
    if (!Number.isInteger(offset) || offset < 0 || offset > 10000) throw Err.badRequest('INVALID_CURSOR', 'cursor is not valid');
    const blocked = await this.access.blockRelatedIds(viewer._id);
    const rows = await this.db.shopReviews
      .find({ shop_id: shop._id, status: 'VISIBLE', author_id: { $nin: [...blocked, viewer._id] } })
      .sort({ updated_at: -1, _id: -1 })
      .skip(offset)
      .limit(PAGE_SIZE + 1)
      .toArray();
    const mine = await this.db.shopReviews.findOne({ shop_id: shop._id, author_id: viewer._id });
    const authors = await this.db.users.find({ _id: { $in: rows.map((r) => r.author_id) } }).toArray();
    const byId = new Map(authors.map((u) => [u._id.toHexString(), u]));
    const stars = await this.db.shopReviews
      .aggregate<{ _id: number; n: number }>([{ $match: { shop_id: shop._id, status: 'VISIBLE' } }, { $group: { _id: '$rating', n: { $sum: 1 } } }])
      .toArray();
    return {
      summary: {
        average: shop.rating_count ? (shop.rating_avg ?? null) : null,
        count: shop.rating_count ?? 0,
        by_star: Object.fromEntries([1, 2, 3, 4, 5].map((k) => [String(k), stars.find((x) => x._id === k)?.n ?? 0])),
      },
      // The owner cannot review their own shop.
      can_review: !shop.owner_id.equals(viewer._id) && mine?.status !== 'REMOVED',
      mine: mine ? reviewView(mine, viewer, viewer._id) : null,
      items: rows.slice(0, PAGE_SIZE).map((r) => reviewView(r, byId.get(r.author_id.toHexString()), viewer._id)),
      next_cursor: rows.length > PAGE_SIZE ? encodeCursor({ o: offset + PAGE_SIZE }) : null,
    };
  }

  /**
   * PUT /shops/{id}/reviews/me: writes or changes the caller's review. The text goes through the same
   * screening as posts: refused (422) or held for an admin (PENDING, only the author sees it).
   */
  async saveReview(user: UserDoc, shopId: ObjectId, input: { rating: number; text: string }) {
    const shop = await this.loadVisible(user, shopId);
    if (shop.owner_id.equals(user._id)) throw Err.forbidden('OWN_SHOP', 'You cannot review your own shop');
    if (shop.status !== 'APPROVED' || shop.hidden) throw Err.notFound('Shop not found');
    const existing = await this.db.shopReviews.findOne({ shop_id: shop._id, author_id: user._id });
    if (existing?.status === 'REMOVED') throw Err.forbidden('REVIEW_REMOVED', 'Your review of this shop was removed by a moderator');
    const hold = input.text ? await this.screening.screen(user, input.text) : null;
    const now = new Date();
    const status: ShopReviewDoc['status'] = hold ? 'PENDING' : 'VISIBLE';
    let review: ShopReviewDoc;
    if (existing) {
      review = (await this.db.shopReviews.findOneAndUpdate(
        { _id: existing._id },
        { $set: { rating: input.rating, text: input.text, status, screening_note: hold?.note ?? null, updated_at: now } },
        { returnDocument: 'after' },
      ))!;
    } else {
      review = { _id: new ObjectId(), shop_id: shop._id, author_id: user._id, rating: input.rating, text: input.text, status, screening_note: hold?.note ?? null, created_at: now, updated_at: now };
      try {
        await this.db.shopReviews.insertOne(review);
      } catch (e) {
        if (!isDuplicateKey(e)) throw e;
        throw Err.conflict('REVIEW_EXISTS', 'You already reviewed this shop; send it again to change it');
      }
    }
    await refreshShopRating(this.db, shop._id);
    // The owner hears about a new review once it is visible (not about later edits).
    if (!existing && status === 'VISIBLE') {
      await this.notifications.notify(shop.owner_id, 'SHOP_REVIEW', `${user.display_name} rated "${shop.name}" ${input.rating}★`, {
        shop_id: shop._id.toHexString(),
        review_id: review._id.toHexString(),
        rating: input.rating,
      });
    }
    return reviewView(review, user, user._id);
  }

  async deleteReview(user: UserDoc, shopId: ObjectId): Promise<void> {
    const shop = await this.loadVisible(user, shopId);
    const res = await this.db.shopReviews.deleteOne({ shop_id: shop._id, author_id: user._id, status: { $ne: 'REMOVED' } });
    if (!res.deletedCount) throw Err.notFound('Review not found');
    await refreshShopRating(this.db, shop._id);
  }

  /** Called by the scheduler: deals whose end time has passed become ENDED. */
  async endPastDeals(now = new Date()): Promise<number> {
    const res = await this.db.deals.updateMany({ status: 'ACTIVE', ends_at: { $lte: now } }, { $set: { status: 'ENDED', updated_at: now } });
    return res.modifiedCount;
  }
}
