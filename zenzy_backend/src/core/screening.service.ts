import { Injectable } from '@nestjs/common';
import { ObjectId } from 'mongodb';
import { Err } from '../common/http';
import { AiVerdict, ContentClassifier } from './classifier';
import { AppConfig } from './config';
import { Db } from './db';
import { TextModeration } from './support.services';
import { ReportTargetType, UserDoc } from './types';

/** Reporter id of the reports the server files itself; no account has it. */
export const SYSTEM_REPORTER = new ObjectId('000000000000000000000000');

/** Why new content waits for an admin: goes into the admin report queue as a report from the system. */
export interface Hold {
  reason: 'HARASSMENT' | 'ILLEGAL' | 'SCAM' | 'SENSITIVE' | 'OTHER';
  note: string;
}

const REASON_BY_CATEGORY: Record<string, Hold['reason']> = {
  toxicity: 'HARASSMENT',
  violence: 'HARASSMENT',
  illegal: 'ILLEGAL',
  sexual: 'SENSITIVE',
  self_harm: 'SENSITIVE',
  political: 'SENSITIVE',
};

/**
 * Screens user text before it is saved, in tiers (KE_HOACH_THANG12.md section 5):
 * 1. banned keywords (BR-01): 422, nothing saved
 * 2. AI: clearly harmful text is refused (422 CONTENT_REJECTED); doubtful text is held for an admin
 * 3. watch words (banned_keywords with action REVIEW, e.g. "cá độ"): held for an admin, never refused
 * 4. authors with open or upheld reports: their new posts and events are held for an admin
 * 5. AI unavailable: posts of accounts younger than a week are held, older accounts publish as usual
 * "Held" means saved but hidden, with a system report in the admin queue; DISMISS there publishes it.
 */
@Injectable()
export class ContentScreening {
  constructor(
    private readonly db: Db,
    private readonly config: AppConfig,
    private readonly keywords: TextModeration,
    private readonly ai: ContentClassifier,
  ) {}

  /** For text that is never held (comments, deals, chat): keywords and AI refusal only. */
  async assertAllowed(...texts: Array<string | null | undefined>): Promise<void> {
    await this.keywords.assertClean(...texts);
    this.refuseIfRejected(await this.ai.classify(texts));
  }

  /** For posts, events and shops: throws 422 or returns why the content must wait for an admin (null: publish). */
  async screen(author: UserDoc, ...texts: Array<string | null | undefined>): Promise<Hold | null> {
    await this.keywords.assertClean(...texts);
    const verdict = await this.ai.classify(texts);
    this.refuseIfRejected(verdict);
    if (verdict?.level === 'review') return { reason: REASON_BY_CATEGORY[verdict.category] ?? 'OTHER', note: verdict.note };
    const watch = await this.keywords.watchWord(...texts);
    if (watch) return { reason: watch.reason, note: `Watch word "${watch.word}"` };
    if (this.config.moderationHoldReported && (await this.isReported(author))) {
      return { reason: 'OTHER', note: 'Author has open or upheld reports' };
    }
    if (verdict === null && this.isNew(author)) return { reason: 'OTHER', note: 'AI unavailable, account younger than a week' };
    return null;
  }

  /** Puts held content in the admin queue (or back into it when it was reviewed before). */
  async flag(targetType: ReportTargetType, targetId: ObjectId, hold: Hold): Promise<void> {
    await this.db.reports.updateOne(
      { reporter_id: SYSTEM_REPORTER, target_type: targetType, target_id: targetId },
      {
        $set: { reason: hold.reason, note: hold.note, status: 'OPEN', created_at: new Date() },
        $unset: { resolution: '' },
        $setOnInsert: { _id: new ObjectId() },
      },
      { upsert: true },
    );
  }

  private refuseIfRejected(verdict: AiVerdict | null): void {
    if (verdict?.level === 'reject') throw Err.contentRejected(verdict.category);
  }

  private isNew(user: UserDoc): boolean {
    return Date.now() - user.created_at.getTime() < this.config.moderationNewUserDays * 86_400_000;
  }

  /** Warned by an admin, or open / upheld reports from people about the profile or anything the user made. */
  private async isReported(user: UserDoc): Promise<boolean> {
    if (user.warnings > 0) return true;
    const [postIds, eventIds, shopIds] = await Promise.all([
      this.db.posts.distinct('_id', { author_id: user._id }),
      this.db.events.distinct('_id', { host_id: user._id }),
      this.db.shops.distinct('_id', { owner_id: user._id }),
    ]);
    const n = await this.db.reports.countDocuments(
      {
        reporter_id: { $ne: SYSTEM_REPORTER },
        $and: [
          { $or: [{ target_type: 'USER', target_id: user._id }, { target_id: { $in: [...postIds, ...eventIds, ...shopIds] } }] },
          { $or: [{ status: 'OPEN' }, { 'resolution.action': { $in: ['REMOVE', 'REMOVE_WARN', 'REMOVE_SUSPEND'] } }] },
        ],
      },
      { limit: 1 },
    );
    return n > 0;
  }
}
