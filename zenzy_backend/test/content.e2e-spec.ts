import { ObjectId } from 'mongodb';
import { interestTagsOf, matchesInterests } from '../src/core/interests';
import { maskFoodTerms } from '../src/core/food-terms';
import { auth, inHours, makeAdmin, makeFriends, PLACES, registerUser, startApp, stopApp, TestContext, TestUser } from './helpers';

/** Shop reviews, user interests and the personalized map, and the admin "Manage" tab (1.9.0). */
describe('Shop reviews, interests and the admin Manage tab', () => {
  let ctx: TestContext;
  let owner: TestUser;
  let a: TestUser;
  let b: TestUser;
  let admin: TestUser;
  let shopId: string;

  const approvedShop = async (u: TestUser, name: string, description = '', at = PLACES.turtleLake) => {
    const r = await ctx.http().post('/v1/shops').set(auth(u)).send({ name, description, address: '1 Le Loi', ...at }).expect(201);
    await ctx.db.shops.updateOne({ _id: new ObjectId(r.body.id) }, { $set: { status: 'APPROVED' } });
    return r.body.id as string;
  };
  const reviews = (u: TestUser, id = shopId) => ctx.http().get(`/v1/shops/${id}/reviews`).set(auth(u));
  const review = (u: TestUser, body: object, id = shopId) => ctx.http().put(`/v1/shops/${id}/reviews/me`).set(auth(u)).send(body);

  beforeAll(async () => {
    ctx = await startApp();
    [owner, a, b, admin] = await Promise.all([registerUser(ctx), registerUser(ctx), registerUser(ctx), registerUser(ctx)]);
    await makeAdmin(ctx, admin);
    await ctx.db.bannedKeywords.insertMany([{ keyword: 'tuc tiu' }, { keyword: 'cá độ', action: 'REVIEW', reason: 'ILLEGAL' }]);
    shopId = await approvedShop(owner, 'Cà Phê Thử Review', 'Cà phê muối, bạc xỉu');
  });
  afterAll(async () => stopApp(ctx));

  describe('helpers', () => {
    it('reads interests from text without accents, on whole words only', () => {
      expect(interestTagsOf('Cà Phê Muối Chú Long')).toEqual(['coffee']);
      expect(interestTagsOf('Học nhóm IELTS Speaking', 'Ôn tiếng Anh')).toEqual(['english']);
      expect(interestTagsOf('Đá banh 5 người, sân cỏ nhân tạo')).toEqual(['football']);
      expect(['Phở Bò Gia Truyền Bà Tư', 'Hiệu Sách Gió Mùa', 'Chè Thập Cẩm'].map((t) => interestTagsOf(t))).toEqual([['street_food'], ['reading'], ['bakery']]);
      expect(interestTagsOf('Tiệm Sửa Xe Hùng Máy', 'Sửa chữa xe máy, thợ kém tuổi vẫn giỏi')).toEqual([]);
      // "phố" (street) is not "phở", "nhắc" is not music, "chạy" alone is not running.
      expect(interestTagsOf('Phố đi bộ, nhắc nhau chạy deadline')).toEqual([]);
      expect(matchesInterests(['badminton'], [], 'SPORTS')).toBe(true); // any sport matches a sports event
      expect(matchesInterests(['badminton'], [], 'STUDY')).toBe(false);
      expect(matchesInterests(['coffee'], ['coffee', 'bakery'])).toBe(true);
    });

    it('masks dish names before the toxicity model sees them, but not other words', () => {
      expect(maskFoodTerms('Lòng heo, DỒI TRƯỜNG và bún đậu mắm tôm')).toBe('món ăn, món ăn và món ăn');
      expect(maskFoodTerms('đồ ngu')).toBe('đồ ngu');
    });
  });

  describe('reviews', () => {
    it('a user rates a shop, changes the review, and the shop shows the average', async () => {
      let r = await review(a, { rating: 4, text: 'Cà phê ngon, chỗ ngồi thoáng' }).expect(200);
      expect(r.body).toMatchObject({ rating: 4, is_mine: true, status: 'VISIBLE', user: { id: a.id } });
      await review(b, { rating: 2 }).expect(200);
      r = await reviews(a).expect(200);
      expect(r.body.summary).toEqual({ average: 3, count: 2, by_star: { 1: 0, 2: 1, 3: 0, 4: 1, 5: 0 } });
      expect(r.body.mine).toMatchObject({ rating: 4 });
      expect(r.body.can_review).toBe(true);
      // The list leaves out the caller's own review (shown on its own as "mine").
      expect(r.body.items.map((i: any) => i.user.id)).toEqual([b.id]);
      expect(r.body.items[0].status).toBeUndefined();

      await review(a, { rating: 5, text: 'Đổi ý: tuyệt vời' }).expect(200);
      expect(await ctx.db.shopReviews.countDocuments({ shop_id: new ObjectId(shopId) })).toBe(2);
      const shop = await ctx.http().get(`/v1/shops/${shopId}`).set(auth(b)).expect(200);
      expect(shop.body.rating).toEqual({ average: 3.5, count: 2 });
    });

    it('notifies the owner once about a new review, not about edits', async () => {
      const notes = await ctx.db.notifications.find({ user_id: new ObjectId(owner.id), type: 'SHOP_REVIEW' }).toArray();
      expect(notes).toHaveLength(2);
      expect(notes.map((n) => n.payload.rating).sort()).toEqual([2, 4]);
      expect(notes[0].payload.shop_id).toBe(shopId);
    });

    it('checks the input and who may review', async () => {
      await review(a, { rating: 6 }).expect(400);
      await review(a, { rating: 3.5 }).expect(400);
      const own = await review(owner, { rating: 5 }).expect(403);
      expect(own.body.code).toBe('OWN_SHOP');
      expect((await reviews(owner).expect(200)).body.can_review).toBe(false);
      // A shop that is not approved does not exist for others.
      const pending = await ctx.http().post('/v1/shops').set(auth(owner)).send({ name: 'Chưa duyệt', address: '2 Le Loi', ...PLACES.benThanh }).expect(201);
      await review(a, { rating: 5 }, pending.body.id).expect(404);
    });

    it('banned words are refused and watch words hold the review for an admin', async () => {
      const c = await registerUser(ctx);
      const refused = await review(c, { rating: 1, text: 'quán tuc tiu' }).expect(422);
      expect(refused.body.code).toBe('BANNED_KEYWORD');
      const held = await review(c, { rating: 1, text: 'chủ quán rủ cá độ bóng đá' }).expect(200);
      expect(held.body.status).toBe('PENDING');
      // Not counted and not listed for others while it waits.
      expect((await reviews(a).expect(200)).body.summary.count).toBe(2);
      expect((await reviews(c).expect(200)).body.mine.status).toBe('PENDING');
    });

    it('hides reviews of blocked users and deletes the caller\'s own review', async () => {
      await ctx.http().post('/v1/blocks').set(auth(a)).send({ user_id: b.id }).expect((res) => expect([200, 201, 204]).toContain(res.status));
      expect((await reviews(a).expect(200)).body.items).toHaveLength(0);
      await ctx.http().delete(`/v1/blocks/${b.id}`).set(auth(a)).expect((res) => expect([200, 204]).toContain(res.status));

      const d = await registerUser(ctx);
      await review(d, { rating: 1 }).expect(200);
      expect((await reviews(a).expect(200)).body.summary.count).toBe(3);
      await ctx.http().delete(`/v1/shops/${shopId}/reviews/me`).set(auth(d)).expect(204);
      await ctx.http().delete(`/v1/shops/${shopId}/reviews/me`).set(auth(d)).expect(404);
      expect((await reviews(a).expect(200)).body.summary).toMatchObject({ average: 3.5, count: 2 });
    });
  });

  describe('interests and the personalized map', () => {
    it('saves interests from the fixed list and returns them in the profile', async () => {
      await ctx.http().patch('/v1/me').set(auth(a)).send({ interests: ['coffee', 'badminton', 'coffee'] }).expect(200);
      const me = await ctx.http().get('/v1/me').set(auth(a)).expect(200);
      expect(me.body.profile.interests).toEqual(['coffee', 'badminton']);
      await ctx.http().patch('/v1/me').set(auth(a)).send({ interests: ['skydiving'] }).expect(400);
    });

    it('personalized=true keeps matching events and shops, friends\' events and the caller\'s own', async () => {
      const host = await registerUser(ctx);
      const friend = await registerUser(ctx);
      await makeFriends(ctx, a, friend);
      const ev = (u: TestUser, title: string, type: string) =>
        ctx.http().post('/v1/events').set(auth(u)).send({ title, type, ...PLACES.benThanh, end_time: inHours(3) }).expect(201);
      await ev(host, 'Đánh cầu lông tối nay', 'SPORTS');
      await ev(host, 'Bóng rổ 3x3', 'SPORTS'); // a sport: matches anyone who likes a sport
      await ev(host, 'Ôn thi giải tích', 'STUDY');
      await ev(host, 'Xem phim cuối tuần', 'EVENT');
      await ev(friend, 'Sinh nhật bạn Tú', 'OTHER');
      await approvedShop(host, 'Tiệm Bánh Ngọt Nhỏ', 'Bánh kem, croissant', PLACES.benThanh);

      const url = `/v1/map/nearby?latitude=${PLACES.benThanh.latitude}&longitude=${PLACES.benThanh.longitude}&radius=3000`;
      const all = await ctx.http().get(url).set(auth(a)).expect(200);
      expect(all.body.personalized).toBe(false);
      expect(all.body.events.find((e: any) => e.title === 'Đánh cầu lông tối nay').tags).toEqual(['badminton']);

      const mine = await ctx.http().get(`${url}&personalized=true`).set(auth(a)).expect(200);
      expect(mine.body.personalized).toBe(true);
      expect(mine.body.events.map((e: any) => e.title).sort()).toEqual(['Bóng rổ 3x3', 'Sinh nhật bạn Tú', 'Đánh cầu lông tối nay']);
      expect(mine.body.shops.map((s: any) => s.name)).toEqual(['Cà Phê Thử Review']);
      expect(mine.body.hidden_count).toBe(all.body.events.length + all.body.shops.length - 4);

      // The owner always sees their own shop, even when it matches none of their interests.
      await ctx.http().patch('/v1/me').set(auth(host)).send({ interests: ['football'] }).expect(200);
      const owner = await ctx.http().get(`${url}&personalized=true`).set(auth(host)).expect(200);
      expect(owner.body.shops.map((s: any) => s.name)).toContain('Tiệm Bánh Ngọt Nhỏ');

      // The owner's topics replace the guess from the text; an empty list goes back to the guess.
      const bakery = all.body.shops.find((s: any) => s.name === 'Tiệm Bánh Ngọt Nhỏ');
      expect(bakery.tags).toEqual(['bakery']);
      const topics = (t: unknown) => ctx.http().patch(`/v1/shops/${bakery.id}`).set(auth(host)).send({ topics: t });
      expect((await topics(['coffee', 'coffee', 'reading']).expect(200)).body).toMatchObject({ topics: ['coffee', 'reading'], tags: ['coffee', 'reading'] });
      expect((await ctx.http().patch(`/v1/shops/${bakery.id}`).set(auth(host)).send({ hours: '07:00 – 22:00' }).expect(200)).body.topics).toEqual(['coffee', 'reading']);
      const coffee = await ctx.http().get(`${url}&personalized=true`).set(auth(a)).expect(200);
      expect(coffee.body.shops.map((s: any) => s.name)).toContain('Tiệm Bánh Ngọt Nhỏ');
      await topics(['coffee', 'music', 'reading', 'bakery']).expect(400); // at most 3
      await topics(['karate']).expect(400);
      expect((await topics([]).expect(200)).body).toMatchObject({ topics: [], tags: ['bakery'] });

      // No interests: the flag changes nothing.
      const plain = await ctx.http().get(`${url}&personalized=true`).set(auth(b)).expect(200);
      expect(plain.body.personalized).toBe(false);
      expect(plain.body.events).toHaveLength(all.body.events.length);
    });
  });

  describe('admin Manage tab', () => {
    let eventId: string;

    it('is for admins only', async () => {
      await ctx.http().get('/v1/admin/content/shops').set(auth(a)).expect(403);
      await ctx.http().get('/v1/admin/content/events').set(auth(a)).expect(403);
      await ctx.http().get('/v1/admin/content/reviews').set(auth(a)).expect(403);
    });

    it('lists every shop with owner, rating and review counts, with search and filters', async () => {
      let r = await ctx.http().get('/v1/admin/content/shops?q=ca%20phe%20thu').set(auth(admin)).expect(200);
      expect(r.body.items).toHaveLength(1);
      expect(r.body.items[0]).toMatchObject({
        name: 'Cà Phê Thử Review',
        status: 'APPROVED',
        owner: { id: owner.id },
        rating: { average: 3.5, count: 2 },
        reviews: { visible: 2, pending: 1, removed: 0 },
        tags: ['coffee'],
      });
      r = await ctx.http().get('/v1/admin/content/shops?status=PENDING').set(auth(admin)).expect(200);
      expect(r.body.items.map((s: any) => s.name)).toContain('Chưa duyệt');
      expect(r.body.items.every((s: any) => s.status === 'PENDING')).toBe(true);
    });

    it('hides and restores a shop, writing the audit log and telling the owner', async () => {
      await ctx.http().patch(`/v1/admin/content/shops/${shopId}`).set(auth(admin)).send({ action: 'HIDE' }).expect(400); // reason needed
      await ctx.http().patch(`/v1/admin/content/shops/${shopId}`).set(auth(admin)).send({ action: 'HIDE', reason: 'Kiểm tra giấy phép' }).expect(200);
      await ctx.http().get(`/v1/shops/${shopId}`).set(auth(a)).expect(404);
      const again = await ctx.http().patch(`/v1/admin/content/shops/${shopId}`).set(auth(admin)).send({ action: 'HIDE', reason: 'x' }).expect(409);
      expect(again.body.code).toBe('ALREADY_HIDDEN');
      await ctx.http().patch(`/v1/admin/content/shops/${shopId}`).set(auth(admin)).send({ action: 'RESTORE', reason: 'Đã xong' }).expect(200);
      await ctx.http().get(`/v1/shops/${shopId}`).set(auth(a)).expect(200);
      const log = await ctx.db.auditLog.find({ target_id: new ObjectId(shopId) }).toArray();
      expect(log.map((l) => l.action)).toEqual(['ADMIN_SHOP_HIDE', 'ADMIN_SHOP_RESTORE']);
      const notes = await ctx.db.notifications.find({ user_id: new ObjectId(owner.id), type: 'MODERATION' }).toArray();
      expect(notes.map((n) => n.payload.message)).toEqual(
        expect.arrayContaining([expect.stringContaining('hidden by a moderator: Kiểm tra giấy phép'), expect.stringContaining('is visible again')]),
      );
    });

    it('lists events with host and requests, shows participants, and hides, restores and removes', async () => {
      const ev = await ctx.http().post('/v1/events').set(auth(owner)).send({ title: 'Chạy bộ sáng Thảo Cầm Viên', type: 'SPORTS', ...PLACES.benThanh, end_time: inHours(5), max_participants: 5 }).expect(201);
      eventId = ev.body.id;
      await ctx.http().post(`/v1/events/${eventId}/requests`).set(auth(a)).expect(201);
      await ctx.http().post(`/v1/events/${eventId}/requests`).set(auth(b)).expect(201);

      let r = await ctx.http().get('/v1/admin/content/events?q=chay%20bo%20sang').set(auth(admin)).expect(200);
      expect(r.body.items).toHaveLength(1);
      expect(r.body.items[0]).toMatchObject({ title: 'Chạy bộ sáng Thảo Cầm Viên', host: { id: owner.id }, pending_requests: 2, tags: ['running'] });
      r = await ctx.http().get(`/v1/admin/content/events/${eventId}/participants`).set(auth(admin)).expect(200);
      expect(r.body.items.map((p: any) => [p.user.id, p.status])).toEqual([
        [a.id, 'PENDING'],
        [b.id, 'PENDING'],
      ]);

      await ctx.http().patch(`/v1/admin/content/events/${eventId}`).set(auth(admin)).send({ action: 'HIDE', reason: 'Xem lại' }).expect(200);
      r = await ctx.http().get('/v1/admin/content/events?status=HIDDEN').set(auth(admin)).expect(200);
      expect(r.body.items.map((e: any) => e.id)).toContain(eventId);
      await ctx.http().get(`/v1/events/${eventId}`).set(auth(a)).expect(404);
      await ctx.http().patch(`/v1/admin/content/events/${eventId}`).set(auth(admin)).send({ action: 'RESTORE', reason: 'Ổn' }).expect(200);
      expect((await ctx.http().get(`/v1/events/${eventId}`).set(auth(a)).expect(200)).body.status).toBe('OPEN');
      await ctx.http().patch(`/v1/admin/content/events/${eventId}`).set(auth(admin)).send({ action: 'RESTORE', reason: 'Ổn' }).expect(409);
      await ctx.http().patch(`/v1/admin/content/events/${eventId}`).set(auth(admin)).send({ action: 'REMOVE', reason: 'Spam' }).expect(200);
      expect((await ctx.db.events.findOne({ _id: new ObjectId(eventId) }))?.status).toBe('REMOVED');
    });

    it('a held event is restored through its open system report, which gets resolved', async () => {
      const held = await ctx.http().post('/v1/events').set(auth(b)).send({ title: 'Kèo cá độ bóng đá', type: 'OTHER', ...PLACES.benThanh, end_time: inHours(2) }).expect(201);
      let r = await ctx.http().get('/v1/admin/content/events?status=HIDDEN').set(auth(admin)).expect(200);
      expect(r.body.items.find((e: any) => e.id === held.body.id)).toMatchObject({ open_reports: 1, hold_note: expect.stringContaining('cá độ') });
      await ctx.http().patch(`/v1/admin/content/events/${held.body.id}`).set(auth(admin)).send({ action: 'RESTORE', reason: 'Chỉ là xem bóng' }).expect(200);
      expect(await ctx.db.reports.countDocuments({ target_id: new ObjectId(held.body.id), status: 'OPEN' })).toBe(0);
      r = await ctx.http().get(`/v1/events/${held.body.id}`).set(auth(a)).expect(200);
      expect(r.body.status).toBe('OPEN');
    });

    it('reviews: approve a held one, remove one (author told why, rating recounted), restore it', async () => {
      const r = await ctx.http().get('/v1/admin/content/reviews?status=PENDING').set(auth(admin)).expect(200);
      expect(r.body.items).toHaveLength(1);
      const held = r.body.items[0];
      expect(held).toMatchObject({ status: 'PENDING', shop: { id: shopId, name: 'Cà Phê Thử Review' }, screening_note: expect.stringContaining('cá độ') });

      await ctx.http().patch(`/v1/admin/content/reviews/${held.id}`).set(auth(admin)).send({ action: 'APPROVE', reason: 'Không vi phạm' }).expect(200);
      expect((await reviews(a).expect(200)).body.summary).toMatchObject({ count: 3, average: 2.7 });
      await ctx.http().patch(`/v1/admin/content/reviews/${held.id}`).set(auth(admin)).send({ action: 'APPROVE', reason: 'x' }).expect(409);

      await ctx.http().patch(`/v1/admin/content/reviews/${held.id}`).set(auth(admin)).send({ action: 'REMOVE', reason: 'Nội dung không liên quan' }).expect(200);
      expect((await reviews(a).expect(200)).body.summary).toMatchObject({ count: 2, average: 3.5 });
      const author = (await ctx.db.shopReviews.findOne({ _id: new ObjectId(held.id) }))!.author_id;
      const note = await ctx.db.notifications.findOne({ user_id: author, type: 'MODERATION' });
      expect(note?.payload.message).toContain('Nội dung không liên quan');

      await ctx.http().patch(`/v1/admin/content/reviews/${held.id}`).set(auth(admin)).send({ action: 'RESTORE', reason: 'Nhầm' }).expect(200);
      expect((await reviews(a).expect(200)).body.summary.count).toBe(3);
      const log = await ctx.db.auditLog.find({ target_type: 'REVIEW' }).toArray();
      expect(log.map((l) => l.action)).toEqual(['REVIEW_APPROVE', 'REVIEW_REMOVE', 'REVIEW_RESTORE']);
    });

    it('the author of a removed review cannot post it again', async () => {
      const r = await review(a, { rating: 5 }).expect(200);
      await ctx.http().patch(`/v1/admin/content/reviews/${r.body.id}`).set(auth(admin)).send({ action: 'REMOVE', reason: 'Spam' }).expect(200);
      const again = await review(a, { rating: 5 }).expect(403);
      expect(again.body.code).toBe('REVIEW_REMOVED');
      expect((await reviews(a).expect(200)).body).toMatchObject({ can_review: false, mine: { status: 'REMOVED', removed_reason: 'Spam' } });
    });
  });
});
