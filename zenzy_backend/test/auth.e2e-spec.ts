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

  it('changes password only with the current one, and edits the profile', async () => {
    const u = await registerUser(ctx);
    const wrong = await ctx.http().put('/v1/me/password').set(auth(u)).send({ current_password: 'nope-nope', new_password: 'newpassword1' }).expect(400);
    expect(wrong.body.code).toBe('WRONG_PASSWORD');
    await ctx.http().put('/v1/me/password').set(auth(u)).send({ current_password: 'password123', new_password: 'newpassword1' }).expect(204);
    await ctx.http().post('/v1/auth/login').send({ username: u.username, password: 'newpassword1' }).expect(200);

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
});
