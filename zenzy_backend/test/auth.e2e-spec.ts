import { ObjectId } from 'mongodb';
import { auth, registerUser, startApp, stopApp, TestContext } from './helpers';

describe('Authentication and account (UC-01, UC-02, NFR-07, NFR-08)', () => {
  let ctx: TestContext;
  beforeAll(async () => (ctx = await startApp()));
  afterAll(async () => stopApp(ctx));

  it('registers, rejects a taken username, and never returns the password hash', async () => {
    const res = await ctx.http().post('/v1/auth/register').send({ username: 'Minh_20', password: 'password123', date_of_birth: '2005-03-02' }).expect(201);
    expect(res.body.user.username).toBe('minh_20');
    expect(res.body.tokens.access_token).toBeTruthy();
    expect(JSON.stringify(res.body)).not.toMatch(/password_hash|\$2[aby]\$/);

    const dup = await ctx.http().post('/v1/auth/register').send({ username: 'minh_20', password: 'password123', date_of_birth: '2005-03-02' }).expect(409);
    expect(dup.body).toMatchObject({ code: 'USERNAME_TAKEN' });
    expect(dup.body.timestamp).toBeTruthy();

    const short = await ctx.http().post('/v1/auth/register').send({ username: 'abc', password: 'short', date_of_birth: '2005-03-02' }).expect(400);
    expect(short.body.code).toBe('INVALID_INPUT');
  });

  it('logs in, and rate-limits failed logins to 5 per 15 minutes per account', async () => {
    const u = await registerUser(ctx, 'ratelimit_user');
    await ctx.http().post('/v1/auth/login').send({ username: u.username, password: 'password123' }).expect(200);
    for (let i = 0; i < 5; i++) {
      const r = await ctx.http().post('/v1/auth/login').send({ username: u.username, password: 'wrong-password' }).expect(401);
      expect(r.body.code).toBe('INVALID_CREDENTIALS');
    }
    const blocked = await ctx.http().post('/v1/auth/login').send({ username: u.username, password: 'password123' }).expect(429);
    expect(blocked.body.code).toBe('TOO_MANY_ATTEMPTS');
    // the same IP is now limited for every account too (per account and per IP)
    const other = await registerUser(ctx);
    await ctx.http().post('/v1/auth/login').send({ username: other.username, password: 'password123' }).expect(429);
    await ctx.db.loginAttempts.deleteMany({}); // let the following tests log in from 127.0.0.1 again
  });

  it('rotates refresh tokens: each refresh token works exactly once', async () => {
    const u = await registerUser(ctx);
    const r1 = await ctx.http().post('/v1/auth/refresh').send({ refresh_token: u.refresh }).expect(200);
    expect(r1.body.refresh_token).not.toBe(u.refresh);
    await ctx.http().post('/v1/auth/refresh').send({ refresh_token: u.refresh }).expect(401);
    await ctx.http().post('/v1/auth/logout').set({ Authorization: `Bearer ${r1.body.access_token}` }).send({ refresh_token: r1.body.refresh_token }).expect(204);
    await ctx.http().post('/v1/auth/refresh').send({ refresh_token: r1.body.refresh_token }).expect(401);
  });

  it('requires a valid token on every non-public route', async () => {
    await ctx.http().get('/v1/me').expect(401);
    const bad = await ctx.http().get('/v1/me').set({ Authorization: 'Bearer nope' }).expect(401);
    expect(bad.body.code).toBe('UNAUTHENTICATED');
    await ctx.http().get('/health').expect(200);
  });

  it('Google sign-in asks for a profile first, then logs in without a password', async () => {
    ctx.googleTokens.set('google-token-1', { sub: 'google-sub-1', name: 'Vy Tran' });
    const first = await ctx.http().post('/v1/auth/google').send({ id_token: 'google-token-1' }).expect(400);
    expect(first.body.code).toBe('PROFILE_REQUIRED');

    const created = await ctx.http().post('/v1/auth/google').send({ id_token: 'google-token-1', username: 'vy_tran', date_of_birth: '1999-01-01' }).expect(200);
    expect(created.body.user).toMatchObject({ username: 'vy_tran', display_name: 'Vy Tran', has_password: false });

    const again = await ctx.http().post('/v1/auth/google').send({ id_token: 'google-token-1' }).expect(200);
    expect(again.body.user.id).toBe(created.body.user.id);

    const headers = { Authorization: `Bearer ${again.body.tokens.access_token}` };
    const pw = await ctx.http().put('/v1/me/password').set(headers).send({ current_password: 'x', new_password: 'password123' }).expect(409);
    expect(pw.body.code).toBe('NO_PASSWORD');
    await ctx.http().post('/v1/auth/google').send({ id_token: 'forged' }).expect(401);
  });

  it('Google sign-in with only a date of birth takes the username from the e-mail', async () => {
    ctx.googleTokens.set('google-token-2', { sub: 'google-sub-2', name: 'Nguyễn Đức', email: 'Duc.Nguyen+test@gmail.com' });
    // The app sends null for fields it does not have; that must not be a validation error.
    const first = await ctx.http().post('/v1/auth/google').send({ id_token: 'google-token-2', username: null, date_of_birth: null }).expect(400);
    expect(first.body.code).toBe('PROFILE_REQUIRED');
    const created = await ctx.http().post('/v1/auth/google').send({ id_token: 'google-token-2', date_of_birth: '2000-05-05' }).expect(200);
    expect(created.body.user).toMatchObject({ username: 'duc.nguyentest', display_name: 'Nguyễn Đức' });

    // Same e-mail name on another Google account: a number is appended.
    ctx.googleTokens.set('google-token-3', { sub: 'google-sub-3', name: 'Other', email: 'duc.nguyentest@example.com' });
    const second = await ctx.http().post('/v1/auth/google').send({ id_token: 'google-token-3', date_of_birth: '2000-05-05' }).expect(200);
    expect(second.body.user.username).toMatch(/^duc\.nguyentest\d+$/);
  });

  it('changes password only with the current one, and edits the profile', async () => {
    const u = await registerUser(ctx);
    const wrong = await ctx.http().put('/v1/me/password').set(auth(u)).send({ current_password: 'nope-nope', new_password: 'newpassword1' }).expect(400);
    expect(wrong.body.code).toBe('WRONG_PASSWORD');
    // a second session (another phone) that must be signed out by the change
    const other = await ctx.http().post('/v1/auth/login').send({ username: u.username, password: 'password123' }).expect(200);
    await ctx.http().put('/v1/me/password').set(auth(u)).send({ current_password: 'password123', new_password: 'newpassword1', refresh_token: u.refresh }).expect(204);
    await ctx.http().post('/v1/auth/login').send({ username: u.username, password: 'newpassword1' }).expect(200);
    await ctx.http().post('/v1/auth/refresh').send({ refresh_token: other.body.tokens.refresh_token }).expect(401);
    const kept = await ctx.http().post('/v1/auth/refresh').send({ refresh_token: u.refresh }).expect(200);
    u.refresh = kept.body.refresh_token;

    const p = await ctx.http().patch('/v1/me').set(auth(u)).send({ display_name: 'Lan', bio: 'Event organiser' }).expect(200);
    expect(p.body).toMatchObject({ display_name: 'Lan', bio: 'Event organiser' });
    const me = await ctx.http().get('/v1/me').set(auth(u)).expect(200);
    expect(me.body.privacy).toMatchObject({ ghost_mode: false, sharing_enabled: false, audience: 'FRIENDS' });
    expect(Object.keys(me.body.notification_settings)).toContain('EVENT_JOIN_REQUEST');
  });

  it('suspended accounts cannot log in or use their token, and see the reason', async () => {
    const u = await registerUser(ctx);
    await ctx.db.users.updateOne({ _id: new ObjectId(u.id) }, { $set: { status: 'SUSPENDED', suspend_reason: 'spam' } });
    const login = await ctx.http().post('/v1/auth/login').send({ username: u.username, password: 'password123' }).expect(403);
    expect(login.body).toMatchObject({ code: 'ACCOUNT_SUSPENDED' });
    expect(login.body.message).toContain('spam');
    await ctx.http().get('/v1/me').set(auth(u)).expect(403);
  });

  it('deletes the account and its data after re-authentication (NFR-10)', async () => {
    const u = await registerUser(ctx);
    await ctx.http().post('/v1/posts').set(auth(u)).send({ text: 'bye' }).expect(201);
    await ctx.http().delete('/v1/me').set(auth(u)).send({ password: 'wrong-password' }).expect(403);
    await ctx.http().delete('/v1/me').set(auth(u)).send({ password: 'password123' }).expect(202);
    const id = new ObjectId(u.id);
    expect(await ctx.db.users.countDocuments({ _id: id })).toBe(0);
    expect(await ctx.db.credentials.countDocuments({ user_id: id })).toBe(0);
    expect(await ctx.db.posts.countDocuments({ author_id: id })).toBe(0);
    await ctx.http().get('/v1/me').set(auth(u)).expect(401);
  });

  it('forgot password: e-mails a 6-digit code, then sets a new password without the old one', async () => {
    // register with an e-mail; without SMTP the test server returns the code as dev_code
    await ctx.http().post('/v1/auth/register').send({ username: 'forgetful', password: 'password123', date_of_birth: '2001-01-01', email: 'Forgetful@Example.com' }).expect(201);
    // the answer does not reveal whether an account exists or has an e-mail
    const noEmail = await registerUser(ctx);
    const r0 = await ctx.http().post('/v1/auth/password/forgot').send({ login: noEmail.username }).expect(200);
    const rNobody = await ctx.http().post('/v1/auth/password/forgot').send({ login: 'nobody_here' }).expect(200);
    expect(r0.body).toEqual({ sent: true, expires_in: 600 });
    expect(rNobody.body).toEqual(r0.body);

    const r1 = await ctx.http().post('/v1/auth/password/forgot').send({ login: 'forgetful@example.com' }).expect(200);
    expect(r1.body).toMatchObject({ sent: true, expires_in: 600 });
    expect(r1.body.dev_code).toMatch(/^\d{6}$/);
    expect(await ctx.db.passwordResets.countDocuments({})).toBe(1);

    const wrong = String((Number(r1.body.dev_code) + 1) % 1_000_000).padStart(6, '0');
    const bad = await ctx.http().post('/v1/auth/password/reset').send({ login: 'forgetful', code: wrong, new_password: 'newpassword1' }).expect(400);
    expect(bad.body.code).toBe('INVALID_RESET_CODE');
    await ctx.http().post('/v1/auth/password/reset').send({ login: 'forgetful', code: r1.body.dev_code, new_password: 'newpassword1' }).expect(204);

    await ctx.http().post('/v1/auth/login').send({ username: 'forgetful', password: 'password123' }).expect(401);
    const ok = await ctx.http().post('/v1/auth/login').send({ username: 'forgetful', password: 'newpassword1' }).expect(200);
    expect(ok.body.user.email).toBe('forgetful@example.com');
    // the code works once
    await ctx.http().post('/v1/auth/password/reset').send({ login: 'forgetful', code: r1.body.dev_code, new_password: 'another123' }).expect(400);
    await ctx.db.loginAttempts.deleteMany({});
  });

  it('e-mail can be added later in the profile and must be unique', async () => {
    const a = await registerUser(ctx);
    const b = await registerUser(ctx);
    // changing the e-mail needs the password: a stolen access token alone cannot redirect reset codes
    const noPw = await ctx.http().patch('/v1/me').set(auth(a)).send({ email: 'Shared@Example.com' }).expect(403);
    expect(noPw.body.code).toBe('REAUTH_REQUIRED');
    await ctx.http().patch('/v1/me').set(auth(a)).send({ email: 'shared@example.com', current_password: 'wrong-one' }).expect(403);
    const r = await ctx.http().patch('/v1/me').set(auth(a)).send({ email: 'Shared@Example.com', current_password: 'password123' }).expect(200);
    expect(r.body.email).toBe('shared@example.com');
    // sending the same e-mail again (the edit-profile screen always does) needs no password
    await ctx.http().patch('/v1/me').set(auth(a)).send({ email: 'shared@example.com', bio: 'hi' }).expect(200);
    const dup = await ctx.http().patch('/v1/me').set(auth(b)).send({ email: 'shared@example.com', current_password: 'password123' }).expect(409);
    expect(dup.body.code).toBe('EMAIL_TAKEN');
    await ctx.http().post('/v1/auth/register').send({ username: 'dup_mail', password: 'password123', date_of_birth: '2001-01-01', email: 'shared@example.com' }).expect(409);
  });

  it('caps wrong password-reset codes per account per day', async () => {
    await ctx.http().post('/v1/auth/register').send({ username: 'guessed', password: 'password123', date_of_birth: '2001-01-01', email: 'guessed@example.com' }).expect(201);
    const sent = await ctx.http().post('/v1/auth/password/forgot').send({ login: 'guessed' }).expect(200);
    const right = sent.body.dev_code as string;
    const wrongCode = (i: number) => String((Number(right) + 1 + i) % 1_000_000).padStart(6, '0');
    // 10 wrong codes in a day lock reset for the account, even with fresh codes and from new IPs
    for (let i = 0; i < 10; i++) {
      if (i % 5 === 0 && i > 0) {
        await ctx.db.loginAttempts.deleteMany({});
        await ctx.http().post('/v1/auth/password/forgot').send({ login: 'guessed' }).expect(200);
      }
      await ctx.http().post('/v1/auth/password/reset').send({ login: 'guessed', code: wrongCode(i), new_password: 'newpassword1' }).expect(400);
    }
    await ctx.db.loginAttempts.deleteMany({});
    const fresh = await ctx.http().post('/v1/auth/password/forgot').send({ login: 'guessed' }).expect(200);
    expect(fresh.body.dev_code).toBeUndefined(); // no new code is issued while locked
    const locked = await ctx.http().post('/v1/auth/password/reset').send({ login: 'guessed', code: right, new_password: 'newpassword1' }).expect(429);
    expect(locked.body.code).toBe('TOO_MANY_ATTEMPTS');
    await ctx.http().post('/v1/auth/login').send({ username: 'guessed', password: 'password123' }).expect(200);
    await ctx.db.loginAttempts.deleteMany({});
  });

  it('rejects image links that are not this server uploads when media storage is configured', async () => {
    const { MediaService } = await import('../src/core/media.service');
    const { AppConfig } = await import('../src/core/config');
    const media = new MediaService(Object.assign(new AppConfig(), { mediaPublicBaseUrl: 'https://cdn.example.com', publicBaseUrl: '' }));
    expect(() => media.assertOwnMediaUrls(['https://cdn.example.com/media/u/avatar-1.jpg', null])).not.toThrow();
    expect(() => media.assertOwnMediaUrls(['https://lh3.googleusercontent.com/a/photo'])).not.toThrow();
    expect(() => media.assertOwnMediaUrls(['https://tracker.example.net/pixel.gif'])).toThrow('Images must be uploaded');
    expect(() => media.assertOwnMediaUrls(['https://cdn.example.com.evil.net/media/x.jpg'])).toThrow();
  });
});
