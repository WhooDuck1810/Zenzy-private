import { Injectable } from '@nestjs/common';

function list(v: string | undefined): string[] {
  return (v ?? '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
}

/** All runtime configuration, read once from environment variables (see .env.example). */
@Injectable()
export class AppConfig {
  readonly nodeEnv = process.env.NODE_ENV ?? 'development';
  readonly port = Number(process.env.PORT ?? 3000);

  readonly mongoUri = process.env.MONGODB_URI ?? 'mongodb://127.0.0.1:27017/?replicaSet=rs0&directConnection=true';
  readonly mongoDbName = process.env.MONGODB_DB ?? 'zenzy';

  readonly jwtSecret = process.env.JWT_SECRET ?? '';
  /** NFR-08: access tokens live 15 minutes, refresh tokens 30 days. */
  readonly accessTtlSeconds = Number(process.env.ACCESS_TOKEN_TTL_SECONDS ?? 900);
  readonly refreshTtlDays = Number(process.env.REFRESH_TOKEN_TTL_DAYS ?? 30);
  readonly bcryptRounds = Number(process.env.BCRYPT_ROUNDS ?? 10);

  /** OAuth client IDs accepted as the audience of a Google ID token. */
  readonly googleClientIds = list(process.env.GOOGLE_CLIENT_IDS);

  /** Browser origins allowed by CORS (the admin dashboard). Mobile apps do not need CORS. */
  readonly corsOrigins = list(process.env.CORS_ORIGINS);
  /** Number of reverse proxies in front of the API (1 behind Caddy), so the client IP is read correctly. */
  readonly trustProxy = Number(process.env.TRUST_PROXY ?? 0);

  readonly s3Bucket = process.env.S3_BUCKET ?? '';
  readonly s3Region = process.env.AWS_REGION ?? process.env.S3_REGION ?? 'ap-southeast-1';
  /** Public base URL that serves uploaded objects (CloudFront domain), without a trailing slash. */
  readonly mediaPublicBaseUrl = (process.env.MEDIA_PUBLIC_BASE_URL ?? '').replace(/\/+$/, '');

  /**
   * Development fallback when S3 is not configured: uploads are stored in this folder and served at
   * /media/. Disabled in production unless set explicitly.
   */
  readonly mediaLocalDir =
    process.env.MEDIA_LOCAL_DIR ?? ((process.env.NODE_ENV ?? 'development') === 'production' ? '' : 'media-local');
  /** Optional public origin of the API (e.g. https://api.example.com); otherwise taken from the request. */
  readonly publicBaseUrl = (process.env.PUBLIC_BASE_URL ?? '').replace(/\/+$/, '');

  /** SMTP for outgoing e-mail (password-reset codes). Empty host = e-mail disabled. */
  readonly smtpHost = process.env.SMTP_HOST ?? '';
  readonly smtpPort = Number(process.env.SMTP_PORT ?? 587);
  readonly smtpUser = process.env.SMTP_USER ?? '';
  readonly smtpPass = process.env.SMTP_PASS ?? '';
  readonly mailFrom = process.env.MAIL_FROM ?? (process.env.SMTP_USER ? `Zenzy <${process.env.SMTP_USER}>` : 'Zenzy <no-reply@zenzy.app>');
  /** Minutes a password-reset code stays valid. */
  readonly passwordResetTtlMinutes = Number(process.env.PASSWORD_RESET_TTL_MINUTES ?? 10);

  /** Base64 of the Firebase service-account JSON; push is disabled when empty. */
  readonly fcmServiceAccountB64 = process.env.FCM_SERVICE_ACCOUNT_BASE64 ?? '';

  /** Background jobs (end deals/events, expire time-limited sharing). Off in tests. */
  readonly jobsEnabled = (process.env.JOBS_ENABLED ?? 'true') === 'true';
  readonly bannedKeywordCacheMs = Number(process.env.BANNED_KEYWORD_CACHE_MS ?? 30000);

  constructor() {
    if (this.jwtSecret.length < 32) {
      if (this.nodeEnv === 'production') {
        throw new Error('JWT_SECRET must be set to at least 32 characters in production');
      }
      (this as { jwtSecret: string }).jwtSecret = this.jwtSecret || 'dev-only-secret-change-me-dev-only-secret';
    }
  }
}
