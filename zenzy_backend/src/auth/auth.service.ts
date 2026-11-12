import { Injectable } from '@nestjs/common';
import * as bcrypt from 'bcryptjs';
import { createHash, randomBytes } from 'crypto';
import { OAuth2Client } from 'google-auth-library';
import * as jwt from 'jsonwebtoken';
import { ObjectId } from 'mongodb';
import { Err, iso } from '../common/http';
import { AppConfig } from '../core/config';
import { Db, isDuplicateKey } from '../core/db';
import { NOTIFICATION_TYPES, UserDoc } from '../core/types';

export interface GoogleIdentity {
  sub: string;
  name?: string;
  picture?: string;
}

/** Verifies a Google ID token (UC-01). Replaced by a fake in the automated tests. */
@Injectable()
export class GoogleVerifier {
  private readonly client = new OAuth2Client();

  constructor(private readonly config: AppConfig) {}

  async verify(idToken: string): Promise<GoogleIdentity | null> {
    if (!this.config.googleClientIds.length) return null;
    try {
      const ticket = await this.client.verifyIdToken({ idToken, audience: this.config.googleClientIds });
      const p = ticket.getPayload();
      return p?.sub ? { sub: p.sub, name: p.name, picture: p.picture } : null;
    } catch {
      return null;
    }
  }
}

const MAX_FAILED_LOGINS = 5; // NFR-08: per account and per IP, per 15 minutes

export function ageOn(dob: Date, now = new Date()): number {
  let age = now.getUTCFullYear() - dob.getUTCFullYear();
  const m = now.getUTCMonth() - dob.getUTCMonth();
  if (m < 0 || (m === 0 && now.getUTCDate() < dob.getUTCDate())) age--;
  return age;
}

/** NFR-20: under 16 needs recorded guardian consent before location sharing can be enabled. */
export function needsGuardianConsent(u: UserDoc): boolean {
  return ageOn(u.date_of_birth) < 16 && !u.guardian_consent;
}

export function privacyOf(u: UserDoc) {
  const s = u.location_sharing;
  return {
    ghost_mode: u.ghost_mode,
    sharing_enabled: s.enabled && (s.until === null || s.until > new Date()),
    audience: s.audience,
    share_until: iso(s.until),
    precise: s.precise,
    hidden_from: s.hidden_from.map((id) => id.toHexString()),
    guardian_consent_required: needsGuardianConsent(u),
  };
}

export function notificationSettingsOf(u: UserDoc): Record<string, boolean> {
  const out: Record<string, boolean> = {};
  for (const t of NOTIFICATION_TYPES) out[t] = u.notification_settings?.[t] !== false;
  return out;
}

/** The caller's own account. Never includes the password hash (NFR-07). */
export function selfUser(u: UserDoc, hasPassword: boolean) {
  return {
    id: u._id.toHexString(),
    username: u.username,
    display_name: u.display_name,
    avatar_url: u.avatar_url,
    bio: u.bio,
    role: u.role,
    status: u.status,
    date_of_birth: u.date_of_birth.toISOString().slice(0, 10),
    guardian_consent: u.guardian_consent,
    has_password: hasPassword,
    created_at: iso(u.created_at),
  };
}

@Injectable()
export class AuthService {
  constructor(
    private readonly db: Db,
    private readonly config: AppConfig,
    private readonly google: GoogleVerifier,
  ) {}

  private hashToken(token: string): string {
    return createHash('sha256').update(token).digest('hex');
  }

  /** Issues a 15-minute access token and a 30-day refresh token; only the refresh token's hash is stored. */
  async issueTokens(user: UserDoc) {
    const access_token = jwt.sign({ role: user.role, typ: 'access' }, this.config.jwtSecret, {
      algorithm: 'HS256',
      subject: user._id.toHexString(),
      expiresIn: this.config.accessTtlSeconds,
    });
    const refresh_token = randomBytes(48).toString('base64url');
    await this.db.refreshTokens.insertOne({
      user_id: user._id,
      token_hash: this.hashToken(refresh_token),
      expires_at: new Date(Date.now() + this.config.refreshTtlDays * 86400_000),
      created_at: new Date(),
    });
    return { access_token, refresh_token, token_type: 'Bearer', expires_in: this.config.accessTtlSeconds };
  }

  private newUser(username: string, dateOfBirth: Date, extra: Partial<UserDoc> = {}): UserDoc {
    const now = new Date();
    return {
      _id: new ObjectId(),
      username,
      display_name: username,
      avatar_url: null,
      bio: '',
      role: 'USER',
      status: 'ACTIVE',
      suspend_reason: null,
      warnings: 0,
      ghost_mode: false,
      // UC-23: location sharing is off until the user agrees.
      location_sharing: { enabled: false, audience: 'FRIENDS', until: null, precise: true, hidden_from: [] },
      notification_settings: {},
      date_of_birth: dateOfBirth,
      guardian_consent: false,
      event_writes: 0,
      created_at: now,
      updated_at: now,
      ...extra,
    };
  }

  private async insertUser(user: UserDoc, passwordHash: string | null): Promise<void> {
    try {
      await this.db.tx(async (session) => {
        await this.db.users.insertOne(user, { session });
        if (passwordHash) await this.db.credentials.insertOne({ user_id: user._id, password_hash: passwordHash }, { session });
      });
    } catch (e) {
      if (isDuplicateKey(e)) throw Err.conflict('USERNAME_TAKEN', 'This username is already in use');
      throw e;
    }
  }

  async register(username: string, password: string, dateOfBirth: Date) {
    if (await this.db.users.countDocuments({ username }, { limit: 1 })) {
      throw Err.conflict('USERNAME_TAKEN', 'This username is already in use');
    }
    const user = this.newUser(username, dateOfBirth);
    await this.insertUser(user, await bcrypt.hash(password, this.config.bcryptRounds));
    return { user: selfUser(user, true), tokens: await this.issueTokens(user) };
  }

  async login(username: string, password: string, ip: string) {
    const keys = [`acct:${username}`, `ip:${ip}`];
    const since = new Date(Date.now() - 15 * 60_000);
    for (const key of keys) {
      const n = await this.db.loginAttempts.countDocuments({ key, created_at: { $gt: since } });
      if (n >= MAX_FAILED_LOGINS) throw Err.tooMany('Too many failed logins; try again in 15 minutes');
    }
    const user = await this.db.users.findOne({ username });
    const cred = user ? await this.db.credentials.findOne({ user_id: user._id }) : null;
    // Compare even when the account is unknown so response time does not reveal which usernames exist.
    const ok = await bcrypt.compare(password, cred?.password_hash ?? '$2a$10$CwTycUXWue0Thq9StjUM0uJ8Z8W5f2T1p9o9m1S8u5l0W5p0Yq7dK');
    if (!user || !cred || !ok) {
      const now = new Date();
      await this.db.loginAttempts.insertMany(keys.map((key) => ({ key, created_at: now })));
      throw Err.unauthorized('INVALID_CREDENTIALS', 'Wrong username or password');
    }
    this.assertActive(user);
    await this.db.loginAttempts.deleteMany({ key: keys[0] });
    return { user: selfUser(user, true), tokens: await this.issueTokens(user) };
  }

  private assertActive(user: UserDoc): void {
    if (user.status !== 'ACTIVE') {
      throw Err.forbidden('ACCOUNT_SUSPENDED', `Account suspended: ${user.suspend_reason ?? 'no reason given'}`);
    }
  }

  async googleSignIn(idToken: string, username?: string, dateOfBirth?: Date) {
    const identity = await this.google.verify(idToken);
    if (!identity) throw Err.unauthorized('INVALID_GOOGLE_TOKEN', 'The Google ID token is not valid');

    let user = await this.db.users.findOne({ google_id: identity.sub });
    if (!user) {
      if (!username || !dateOfBirth) {
        throw Err.badRequest('PROFILE_REQUIRED', 'First Google sign-in: send username and date_of_birth');
      }
      user = this.newUser(username, dateOfBirth, {
        google_id: identity.sub,
        display_name: identity.name?.slice(0, 50) || username,
        avatar_url: identity.picture ?? null,
      });
      await this.insertUser(user, null);
    }
    this.assertActive(user);
    const hasPassword = (await this.db.credentials.countDocuments({ user_id: user._id }, { limit: 1 })) > 0;
    return { user: selfUser(user, hasPassword), tokens: await this.issueTokens(user) };
  }

  /** Rotation: the presented refresh token is deleted and a new pair is issued, so it works exactly once. */
  async refresh(refreshToken: string) {
    const row = await this.db.refreshTokens.findOneAndDelete({
      token_hash: this.hashToken(refreshToken),
      expires_at: { $gt: new Date() },
    });
    if (!row) throw Err.unauthorized('INVALID_REFRESH_TOKEN', 'Refresh token is invalid or expired');
    const user = await this.db.users.findOne({ _id: row.user_id });
    if (!user) throw Err.unauthorized('INVALID_REFRESH_TOKEN', 'Refresh token is invalid or expired');
    this.assertActive(user);
    return this.issueTokens(user);
  }

  async logout(userId: ObjectId, refreshToken: string): Promise<void> {
    await this.db.refreshTokens.deleteOne({ user_id: userId, token_hash: this.hashToken(refreshToken) });
  }

  async hasPassword(userId: ObjectId): Promise<boolean> {
    return (await this.db.credentials.countDocuments({ user_id: userId }, { limit: 1 })) > 0;
  }

  async changePassword(userId: ObjectId, current: string, next: string): Promise<void> {
    const cred = await this.db.credentials.findOne({ user_id: userId });
    if (!cred) throw Err.conflict('NO_PASSWORD', 'This account signs in with Google and has no password');
    if (!(await bcrypt.compare(current, cred.password_hash))) {
      throw Err.badRequest('WRONG_PASSWORD', 'The current password is wrong');
    }
    await this.db.credentials.updateOne(
      { user_id: userId },
      { $set: { password_hash: await bcrypt.hash(next, this.config.bcryptRounds) } },
    );
  }

  /** Re-authentication before account deletion: the password, or a fresh Google ID token for Google accounts. */
  async verifyOwner(user: UserDoc, password?: string, idToken?: string): Promise<boolean> {
    if (password) {
      const cred = await this.db.credentials.findOne({ user_id: user._id });
      return !!cred && (await bcrypt.compare(password, cred.password_hash));
    }
    if (idToken && user.google_id) {
      const identity = await this.google.verify(idToken);
      return identity?.sub === user.google_id;
    }
    return false;
  }
}
