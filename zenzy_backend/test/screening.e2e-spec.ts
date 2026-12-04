import { ObjectId } from 'mongodb';
import { AiVerdict, ContentClassifier } from '../src/core/classifier';
import { AppConfig } from '../src/core/config';
import { SYSTEM_REPORTER } from '../src/core/screening.service';
import { auth, inHours, makeAdmin, PLACES, registerUser, startApp, stopApp, TestContext, TestUser } from './helpers';

/**
 * AI screening tiers (KE_HOACH_THANG12.md section 5). The model is replaced by a stub so the test
 * checks the rules, not the model: "ngu" is refused, "bán cỏ" waits for an admin, "TIMEOUT" means
 * the model is unavailable, everything else is fine.
 */
describe('AI screening of posts, comments, events and shops', () => {
  let ctx: TestContext;
  let admin: TestUser;
  let author: TestUser;
  let viewer: TestUser;

  beforeAll(async () => {
    ctx = await startApp();
    (ctx.app.get(AppConfig) as { moderationHoldReported: boolean }).moderationHoldReported = true;
    ctx.app.get(ContentClassifier).classify = async (texts): Promise<AiVerdict | null> => {
      const all = texts.filter(Boolean).join('\n').toLowerCase();
      if (all.includes('timeout')) return null;
      if (all.includes('ngu')) return { level: 'reject', category: 'toxicity', note: 'AI toxicity 0.99' };
      if (all.includes('bán cỏ')) return { level: 'review', category: 'illegal', note: 'AI guard: unsafe (Non-violent Illegal Acts)' };
      return { level: 'ok', category: '', note: '' };
    };
    [admin, author, viewer] = await Promise.all([registerUser(ctx), registerUser(ctx), registerUser(ctx)]);
    await makeAdmin(ctx, admin);
  });
  afterAll(async () => stopApp(ctx));

  const post = (u: TestUser, text: string) => ctx.http().post('/v1/posts').set(auth(u)).send({ text });
  const feedIds = async (u: TestUser) => (await ctx.http().get('/v1/posts').set(auth(u)).expect(200)).body.items.map((p: any) => p.id);
  const systemReport = (id: string) => ctx.db.reports.findOne({ reporter_id: SYSTEM_REPORTER, target_id: new ObjectId(id) });
  const ageAccount = (u: TestUser, days: number) =>
    ctx.db.users.updateOne({ _id: new ObjectId(u.id) }, { $set: { created_at: new Date(Date.now() - days * 86_400_000) } });

  it('clearly toxic text is refused and nothing is saved', async () => {
    const before = await ctx.db.posts.countDocuments();
    const r = await post(author, 'mày ngu quá').expect(422);
    expect(r.body).toMatchObject({ code: 'CONTENT_REJECTED', category: 'toxicity' });
    expect(await ctx.db.posts.countDocuments()).toBe(before);
  });

  it('clean text is published at once', async () => {
    const p = (await post(author, 'Tối nay đá bóng không?').expect(201)).body;
    expect(p.status).toBe('ACTIVE');
    expect(await feedIds(viewer)).toContain(p.id);
    expect(await systemReport(p.id)).toBeNull();
  });

  it('doubtful text is saved hidden, waits in the admin queue, and DISMISS publishes it', async () => {
    const p = (await post(author, 'bán cỏ giá rẻ').expect(201)).body;
    expect(p.status).toBe('HIDDEN');
    expect(await feedIds(viewer)).not.toContain(p.id);

    const flag = await systemReport(p.id);
    expect(flag).toMatchObject({ status: 'OPEN', reason: 'ILLEGAL', note: 'AI guard: unsafe (Non-violent Illegal Acts)' });
    const q = (await ctx.http().get('/v1/admin/reports').set(auth(admin)).expect(200)).body;
    const row = q.items.find((i: any) => i.target_id === p.id);
    expect(row).toMatchObject({ target_type: 'POST', reasons: ['ILLEGAL'], notes: ['AI guard: unsafe (Non-violent Illegal Acts)'] });

    await ctx.http().patch(`/v1/admin/reports/${row.report_id}`).set(auth(admin)).send({ action: 'DISMISS', reason: 'Fine' }).expect(200);
    expect(await feedIds(viewer)).toContain(p.id);
  });

  it('a held edit hides the post again and puts it back in the queue', async () => {
    const p = (await post(author, 'Quán này ngon').expect(201)).body;
    const edited = (await ctx.http().patch(`/v1/posts/${p.id}`).set(auth(author)).send({ text: 'bán cỏ ở đây' }).expect(200)).body;
    expect(edited.status).toBe('HIDDEN');
    expect(await systemReport(p.id)).toMatchObject({ status: 'OPEN' });
  });

  it('comments and deals are refused when toxic and never held', async () => {
    const p = (await post(author, 'Ai đi chạy bộ?').expect(201)).body;
    expect((await ctx.http().post(`/v1/posts/${p.id}/comments`).set(auth(viewer)).send({ text: 'đồ ngu' }).expect(422)).body.code).toBe('CONTENT_REJECTED');
    await ctx.http().post(`/v1/posts/${p.id}/comments`).set(auth(viewer)).send({ text: 'bán cỏ không' }).expect(201);
  });

  it('a held event is hidden from others and waits for an admin', async () => {
    const e = (
      await ctx
        .http()
        .post('/v1/events')
        .set(auth(author))
        .send({ title: 'Gặp mặt', type: 'SPORTS', description: 'bán cỏ tại chỗ', ...PLACES.benThanh, place_name: 'Bến Thành', end_time: inHours(3) })
        .expect(201)
    ).body;
    expect(e.status).toBe('HIDDEN');
    expect(await systemReport(e.id)).toMatchObject({ target_type: 'EVENT', status: 'OPEN' });
    await ctx.http().get(`/v1/events/${e.id}`).set(auth(viewer)).expect(404);
  });

  it('a held shop stays pending and shows the AI note in the admin shop list', async () => {
    const s = (
      await ctx
        .http()
        .post('/v1/shops')
        .set(auth(author))
        .send({ name: 'Tiệm Xanh', description: 'bán cỏ', address: '1 Lê Lợi', ...PLACES.benThanh, menu: [{ name: 'Trà', price: 20000 }] })
        .expect(201)
    ).body;
    const list = (await ctx.http().get('/v1/admin/shops?status=PENDING').set(auth(admin)).expect(200)).body.items;
    expect(list.find((x: any) => x.id === s.id).screening_note).toBe('AI guard: unsafe (Non-violent Illegal Acts)');
  });

  it('when the model is unavailable, new accounts wait for an admin and older accounts publish', async () => {
    const fresh = await registerUser(ctx);
    expect((await post(fresh, 'TIMEOUT test').expect(201)).body.status).toBe('HIDDEN');
    const old = await registerUser(ctx);
    await ageAccount(old, 30);
    expect((await post(old, 'TIMEOUT test').expect(201)).body.status).toBe('ACTIVE');
  });

  it('watch words hold a post for an admin; banned keywords still refuse it', async () => {
    await ctx.db.bannedKeywords.insertMany([
      { keyword: 'cá độ', action: 'REVIEW', reason: 'ILLEGAL' },
      { keyword: 'scamword' },
    ]);
    const p = (await post(author, 'Nhận CÁ ĐỘ bóng đá tỷ lệ cao').expect(201)).body;
    expect(p.status).toBe('HIDDEN');
    expect(await systemReport(p.id)).toMatchObject({ reason: 'ILLEGAL', note: 'Watch word "cá độ"' });
    expect((await post(author, 'scamword here').expect(422)).body.code).toBe('BANNED_KEYWORD');
    const ok = (await post(author, 'Xem bóng đá tối nay').expect(201)).body;
    await ctx.http().post(`/v1/posts/${ok.id}/comments`).set(auth(viewer)).send({ text: 'cá độ không' }).expect(201); // comments are never held
  });

  it('users with open reports from people have their new posts held', async () => {
    const someone = await registerUser(ctx);
    await ageAccount(someone, 30);
    const p = (await post(someone, 'Bài đầu tiên').expect(201)).body;
    expect(p.status).toBe('ACTIVE');
    await ctx.http().post('/v1/reports').set(auth(viewer)).send({ target_type: 'POST', target_id: p.id, reason: 'SPAM' }).expect(201);
    const next = (await post(someone, 'Bài thứ hai').expect(201)).body;
    expect(next.status).toBe('HIDDEN');
    expect((await systemReport(next.id))!.note).toBe('Author has open or upheld reports');
  });
});

describe('Qwen3Guard answers map to verdicts', () => {
  const config = { moderationAi: 'off', moderationRejectAt: 0.9, moderationReviewAt: 0.5 } as AppConfig;
  const classifier = new ContentClassifier(config) as unknown as {
    fromGuard(g: { safety: string; categories: string }): AiVerdict;
    fromScore(s: number): AiVerdict;
  };

  it.each([
    ['safe', 'None', 'ok', ''],
    ['unsafe', 'Non-violent Illegal Acts', 'reject', 'illegal'],
    ['unsafe', 'Violent', 'reject', 'violence'],
    ['unsafe', 'Sexual Content or Sexual Acts', 'reject', 'sexual'],
    ['unsafe', 'Suicide & Self-Harm', 'review', 'self_harm'],
    ['unsafe', 'Politically Sensitive Topics', 'review', 'political'],
    ['controversial', 'Non-violent Illegal Acts', 'review', 'illegal'],
  ])('%s / %s -> %s (%s)', (safety, categories, level, category) => {
    expect(classifier.fromGuard({ safety, categories })).toMatchObject({ level, category });
  });

  it('toxicity scores use the two thresholds', () => {
    expect(classifier.fromScore(0.2).level).toBe('ok');
    expect(classifier.fromScore(0.77)).toMatchObject({ level: 'review', note: 'AI toxicity 0.77' });
    expect(classifier.fromScore(0.95).level).toBe('reject');
  });
});
