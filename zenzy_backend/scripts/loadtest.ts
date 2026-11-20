/**
 * Seed + response-time test with 20 concurrent users, through the real HTTP API and Socket.IO.
 * Run it against a LOCAL server with its own database, never against production:
 *
 *   docker compose -f docker-compose.dev.yml up -d
 *   MONGODB_DB=zenzy_loadtest SMTP_HOST= RATE_LIMIT_SCALE=1000 GEO_JUMPS_PER_HOUR=100000 SIGNUP_IP_LIMIT=100000 PORT=3100 npm run start:dev
 *   npm run loadtest -- seed          # 20 users, 20 shops, 20 events around Ho Chi Minh City
 *   npm run loadtest -- bench         # response-time scenarios, prints a table and writes loadtest-result.json
 *
 * SMTP_HOST must be empty so that sign-up codes come back as dev_code instead of being e-mailed.
 * RATE_LIMIT_SCALE is raised because all 20 virtual users share one IP address.
 * The targets come from spec section 3.1 (NFR-01..04, NFR-21).
 */
import { writeFileSync } from 'fs';
import { MongoClient } from 'mongodb';
import { io, Socket } from 'socket.io-client';

const BASE = (process.env.LOAD_BASE_URL ?? 'http://localhost:3100').replace(/\/+$/, '');
const MONGO_URI = process.env.MONGODB_URI ?? 'mongodb://127.0.0.1:27017/?replicaSet=rs0&directConnection=true';
const MONGO_DB = process.env.MONGODB_DB ?? 'zenzy_loadtest';
const PASSWORD = 'Zenzy@2026';
const ROUNDS = Number(process.env.LOAD_ROUNDS ?? 5);

if (/zenzy\.dpdns\.org|amazonaws/.test(BASE)) throw new Error('Refusing to run the load test against a deployed server');

// ---- data ---------------------------------------------------------------------------------------------------

const USERS = [
  ['nguyen.minhanh', 'Nguyễn Minh Anh', 'Sinh viên năm 3 ĐH Bách Khoa, hay chạy bộ buổi sáng'],
  ['tran.baongoc', 'Trần Bảo Ngọc', 'Thiết kế đồ họa freelance, mê cà phê muối'],
  ['le.hoangnam', 'Lê Hoàng Nam', 'Dev backend, đá bóng cuối tuần'],
  ['pham.thuthao', 'Phạm Thu Thảo', 'Nhân viên văn phòng quận 1, săn deal ăn trưa'],
  ['vo.quocbao', 'Võ Quốc Bảo', 'Sinh viên UEH, tổ chức nhóm học IELTS'],
  ['dang.khanhlinh', 'Đặng Khánh Linh', 'Thích chụp ảnh phố và đi chợ đêm'],
  ['bui.ducanh', 'Bùi Đức Anh', 'Chơi cầu lông ở quận Tân Bình'],
  ['hoang.myduyen', 'Hoàng Mỹ Duyên', 'Chủ tiệm bánh nhỏ ở quận 3'],
  ['do.tuanKiet', 'Đỗ Tuấn Kiệt', 'Đạp xe dọc sông Sài Gòn mỗi sáng chủ nhật'],
  ['ngo.thanhtam', 'Ngô Thanh Tâm', 'Giáo viên tiếng Anh, thích board game'],
  ['duong.gialong', 'Dương Gia Long', 'Chủ quán cà phê sân vườn ở Thảo Điền'],
  ['ly.ngocquynh', 'Lý Ngọc Quỳnh', 'Sinh viên Y Dược, thường học nhóm ở thư viện'],
  ['mai.xuanbach', 'Mai Xuân Bách', 'Nhiếp ảnh gia sự kiện'],
  ['trinh.phuongvy', 'Trịnh Phương Vy', 'Yoga buổi tối, ăn chay'],
  ['luong.hoaiphong', 'Lương Hoài Phong', 'Kỹ sư xây dựng, chơi guitar'],
  ['ta.kimchi', 'Tạ Kim Chi', 'Review quán ăn quận Bình Thạnh'],
  ['cao.minhkhoi', 'Cao Minh Khôi', 'Chạy bộ Phú Mỹ Hưng, tham gia giải 10K'],
  ['lam.thaonguyen', 'Lâm Thảo Nguyên', 'Thích thủ công, bán đồ handmade online'],
  ['huynh.anphuc', 'Huỳnh An Phúc', 'Sinh viên IT, tổ chức hackathon nhỏ'],
  ['vu.camtu', 'Vũ Cẩm Tú', 'Mới chuyển vào Sài Gòn, đang tìm bạn đi chơi'],
].map(([username, name, bio]) => ({ username: username.toLowerCase(), name, bio }));

const CEN = { lat: 10.7769, lng: 106.7009 }; // Quận 1

// 20 shops: made-up names, real streets and districts of Ho Chi Minh City.
const SHOPS: { name: string; desc: string; address: string; lat: number; lng: number; hours: string; menu: [string, number][]; deal?: [string, string] }[] = [
  { name: 'Cà Phê Muối Chú Long', desc: 'Cà phê muối và cà phê sữa đá pha phin theo kiểu Huế.', address: '58 Nguyễn Huệ, Bến Nghé, Quận 1', lat: 10.7745, lng: 106.7033, hours: '07:00-22:00', menu: [['Cà phê muối', 35000], ['Cà phê sữa đá', 29000], ['Bạc xỉu', 32000]], deal: ['Mua 1 tặng 1 buổi sáng', 'Mua 1 tặng 1'] },
  { name: 'Bánh Mì Hồng Hoa', desc: 'Bánh mì thịt nướng và chả lụa, nướng lò than.', address: '26 Lê Thị Riêng, Bến Thành, Quận 1', lat: 10.7704, lng: 106.6905, hours: '05:30-21:00', menu: [['Bánh mì thịt nướng', 28000], ['Bánh mì chả lụa', 22000], ['Bánh mì ốp la', 25000]] },
  { name: 'Phở Bò Gia Truyền Bà Tư', desc: 'Phở bò tái nạm nước dùng hầm xương 12 tiếng.', address: '112 Pasteur, Bến Nghé, Quận 1', lat: 10.7762, lng: 106.6993, hours: '06:00-23:00', menu: [['Phở tái', 65000], ['Phở tái nạm gầu', 75000], ['Quẩy', 5000]], deal: ['Giảm 20% bữa sáng', 'Giảm 20%'] },
  { name: 'Tiệm Bánh Lá Dứa', desc: 'Bánh ngọt thủ công, bánh lá dứa và bánh bông lan trứng muối.', address: '45 Võ Văn Tần, Phường 6, Quận 3', lat: 10.7789, lng: 106.6911, hours: '08:00-20:30', menu: [['Bông lan trứng muối', 45000], ['Bánh lá dứa', 38000], ['Cookie bơ', 25000]] },
  { name: 'Quán Cơm Tấm Cô Ba', desc: 'Cơm tấm sườn bì chả, ăn trưa văn phòng.', address: '9 Trần Quang Khải, Tân Định, Quận 1', lat: 10.7924, lng: 106.6934, hours: '06:00-20:00', menu: [['Cơm sườn bì chả', 55000], ['Cơm sườn trứng', 50000], ['Canh khổ qua', 15000]], deal: ['Combo trưa văn phòng', 'Giảm 15.000đ'] },
  { name: 'Trà Sữa Mây Hồng', desc: 'Trà sữa trân châu đường đen, nấu trong ngày.', address: '233 Nguyễn Văn Cừ, Phường 4, Quận 5', lat: 10.7586, lng: 106.6836, hours: '09:00-22:30', menu: [['Trà sữa trân châu', 38000], ['Hồng trà macchiato', 42000], ['Sữa tươi đường đen', 45000]] },
  { name: 'Sân Vườn Cà Phê Xanh', desc: 'Cà phê sân vườn yên tĩnh, có chỗ làm việc và wifi.', address: '88 Xuân Thủy, Thảo Điền, TP. Thủ Đức', lat: 10.8035, lng: 106.7352, hours: '07:00-22:00', menu: [['Cà phê cold brew', 55000], ['Trà đào cam sả', 49000], ['Bánh croissant', 39000]], deal: ['Happy hour 14h-16h', 'Giảm 25%'] },
  { name: 'Bún Bò Huế O Nhàn', desc: 'Bún bò Huế giò heo, chả cua, mắm ruốc đậm vị.', address: '15 Nguyễn Thượng Hiền, Phường 5, Quận 3', lat: 10.7733, lng: 106.6869, hours: '06:00-14:00', menu: [['Bún bò giò heo', 60000], ['Bún bò tái', 55000], ['Chả cua', 20000]] },
  { name: 'Hiệu Sách Gió Mùa', desc: 'Sách văn học, sách thiếu nhi và văn phòng phẩm.', address: '210 Nguyễn Thị Minh Khai, Phường 6, Quận 3', lat: 10.7821, lng: 106.6914, hours: '08:30-21:30', menu: [['Sổ tay bìa da', 85000], ['Bút máy học sinh', 60000], ['Bookmark gỗ', 20000]] },
  { name: 'Tiệm Hoa Nắng Mai', desc: 'Hoa tươi theo ngày, nhận đặt bó hoa sinh nhật.', address: '72 Nguyễn Trãi, Phường 2, Quận 5', lat: 10.7549, lng: 106.6772, hours: '07:00-20:00', menu: [['Bó hướng dương', 180000], ['Bó hồng pastel', 250000], ['Chậu sen đá', 70000]] },
  { name: 'Gym & Yoga Năng Động', desc: 'Phòng tập gym và yoga, có huấn luyện viên hướng dẫn.', address: '120 Phan Xích Long, Phường 7, Phú Nhuận', lat: 10.7987, lng: 106.6836, hours: '05:30-22:00', menu: [['Vé tập 1 buổi', 80000], ['Gói yoga 1 tháng', 650000], ['Gói gym 1 tháng', 500000]], deal: ['Tuần lễ tập thử', 'Tập thử miễn phí'] },
  { name: 'Lẩu Nướng Hai Lúa', desc: 'Lẩu thái và nướng bàn, phù hợp nhóm bạn 4-8 người.', address: '305 Điện Biên Phủ, Phường 4, Quận 3', lat: 10.7828, lng: 106.6812, hours: '16:00-23:30', menu: [['Lẩu thái hải sản', 289000], ['Bò nướng tảng', 169000], ['Nước ép dưa hấu', 35000]] },
  { name: 'Tiệm Giặt Ủi Sạch Sẽ', desc: 'Giặt sấy lấy ngay trong ngày, giao nhận tận nơi.', address: '41 Lý Chính Thắng, Phường 8, Quận 3', lat: 10.7871, lng: 106.6905, hours: '07:00-21:00', menu: [['Giặt sấy theo kg', 25000], ['Ủi áo sơ mi', 12000], ['Giặt chăn', 90000]] },
  { name: 'Kem Tươi Mát Lạnh', desc: 'Kem tươi trái cây, kem dừa và sinh tố.', address: '18 Hoàng Diệu, Phường 12, Quận 4', lat: 10.7618, lng: 106.7048, hours: '10:00-22:00', menu: [['Kem dừa', 30000], ['Kem xoài', 28000], ['Sinh tố bơ', 35000]] },
  { name: 'Tiệm Cắt Tóc Ba Anh Em', desc: 'Cắt tóc nam, cạo râu, gội đầu thư giãn.', address: '96 Hai Bà Trưng, Đa Kao, Quận 1', lat: 10.7916, lng: 106.6985, hours: '08:00-20:00', menu: [['Cắt tóc nam', 70000], ['Cắt gội', 100000], ['Cạo râu', 40000]] },
  { name: 'Ốc Đêm Cô Loan', desc: 'Các món ốc xào bơ tỏi, nướng muối ớt, mở bán buổi tối.', address: '37 Vĩnh Khánh, Phường 8, Quận 4', lat: 10.7608, lng: 106.7035, hours: '17:00-01:00', menu: [['Ốc hương rang muối', 120000], ['Sò điệp nướng', 90000], ['Nghêu hấp sả', 70000]], deal: ['Giờ vàng 17h-19h', 'Giảm 10%'] },
  { name: 'Mì Quảng Bà Hạnh', desc: 'Mì Quảng gà, tôm thịt đậm đà kiểu Đà Nẵng.', address: '203 Bạch Đằng, Phường 15, Bình Thạnh', lat: 10.8016, lng: 106.7089, hours: '06:00-21:00', menu: [['Mì Quảng gà', 50000], ['Mì Quảng tôm thịt', 55000], ['Bánh tráng nướng', 10000]] },
  { name: 'Tiệm Sửa Xe Hùng Máy', desc: 'Sửa xe máy, thay nhớt, vá lốp nhanh trong 15 phút.', address: '14 Hoàng Văn Thụ, Phường 9, Phú Nhuận', lat: 10.7993, lng: 106.6779, hours: '07:00-19:00', menu: [['Thay nhớt', 70000], ['Vá lốp', 30000], ['Vệ sinh bugi', 40000]] },
  { name: 'Studio Ảnh Góc Phố', desc: 'Chụp ảnh thẻ, ảnh kỷ yếu và ảnh chân dung ngoại cảnh.', address: '62 Nguyễn Đình Chiểu, Phường 4, Quận 3', lat: 10.7845, lng: 106.6905, hours: '09:00-19:00', menu: [['Ảnh thẻ 4x6', 40000], ['Chân dung 30 phút', 350000], ['Ảnh kỷ yếu nhóm', 1200000]] },
  { name: 'Chè Dưỡng Nhan Cô Sáu', desc: 'Chè thập cẩm, chè khúc bạch, chè bưởi mát lạnh.', address: '5 Cô Giang, Phường Cầu Ông Lãnh, Quận 1', lat: 10.7602, lng: 106.6945, hours: '10:00-22:00', menu: [['Chè khúc bạch', 30000], ['Chè thập cẩm', 25000], ['Chè bưởi', 28000]] },
];

const inH = (h: number) => new Date(Date.now() + h * 3600_000).toISOString();
// 20 events: real parks, streets and campuses.
const EVENTS: { title: string; type: string; desc: string; place: string; lat: number; lng: number; startH: number; max: number | null }[] = [
  { title: 'Chạy bộ sáng bờ sông Sài Gòn', type: 'SPORTS', desc: 'Chạy 5km nhẹ nhàng, tốc độ 6 phút/km, tập trung ở công viên bờ sông.', place: 'Công viên Bến Bạch Đằng', lat: 10.7733, lng: 106.7066, startH: 20, max: 30 },
  { title: 'Học nhóm IELTS Speaking', type: 'STUDY', desc: 'Luyện nói theo chủ đề, mỗi buổi 2 tiếng, trình độ 5.5 trở lên.', place: 'Thư viện Khoa học Tổng hợp', lat: 10.7786, lng: 106.6935, startH: 6, max: 12 },
  { title: 'Đá bóng giao hữu sân 7', type: 'SPORTS', desc: 'Cần thêm 6 người, chia đội tại sân, phí sân chia đều.', place: 'Sân bóng Hoa Lư', lat: 10.7881, lng: 106.6968, startH: 28, max: 14 },
  { title: 'Đêm board game quận 3', type: 'EVENT', desc: 'Mang game của bạn đến, có sẵn Catan và Uno.', place: 'Cà phê Bàn Cờ, quận 3', lat: 10.7812, lng: 106.6881, startH: 10, max: 16 },
  { title: 'Đạp xe Thủ Thiêm cuối tuần', type: 'SPORTS', desc: 'Đạp xe vòng cầu Ba Son, dừng uống nước ở công viên ven sông.', place: 'Công viên Thủ Thiêm', lat: 10.7864, lng: 106.7167, startH: 40, max: 25 },
  { title: 'Workshop vẽ màu nước', type: 'EVENT', desc: 'Buổi vẽ cho người mới, dụng cụ có sẵn, đăng ký trước.', place: 'Tiệm Bánh Lá Dứa, quận 3', lat: 10.7789, lng: 106.6911, startH: 30, max: 15 },
  { title: 'Cầu lông giao lưu Tân Bình', type: 'SPORTS', desc: 'Giao lưu trình trung bình, đánh đôi luân phiên.', place: 'Nhà thi đấu Phú Thọ', lat: 10.7771, lng: 106.6636, startH: 14, max: 20 },
  { title: 'Ôn thi cuối kỳ Giải tích', type: 'STUDY', desc: 'Giải đề các năm trước, ai khá hỗ trợ bạn yếu hơn.', place: 'ĐH Bách Khoa, cơ sở Lý Thường Kiệt', lat: 10.7731, lng: 106.6607, startH: 8, max: 10 },
  { title: 'Chụp ảnh phố đi bộ Nguyễn Huệ', type: 'EVENT', desc: 'Đi dạo chụp ảnh buổi tối, chia sẻ cách chỉnh màu.', place: 'Phố đi bộ Nguyễn Huệ', lat: 10.7745, lng: 106.7032, startH: 18, max: 20 },
  { title: 'Yoga buổi sáng ở công viên Tao Đàn', type: 'SPORTS', desc: 'Tập 60 phút, mang thảm riêng, miễn phí.', place: 'Công viên Tao Đàn', lat: 10.7747, lng: 106.6929, startH: 17, max: 30 },
  { title: 'Chợ đồ handmade cuối tuần', type: 'EVENT', desc: 'Bày bán đồ thủ công, đồ cũ, có góc trao đổi sách.', place: 'Công viên 23/9', lat: 10.7704, lng: 106.6951, startH: 52, max: null },
  { title: 'Hackathon mini 6 tiếng', type: 'STUDY', desc: 'Chia nhóm 3-4 người, chủ đề ứng dụng cho sinh viên.', place: 'ĐH Khoa học Tự nhiên, Nguyễn Văn Cừ', lat: 10.7627, lng: 106.6823, startH: 56, max: 40 },
  { title: 'Ăn ốc Vĩnh Khánh nhóm bạn', type: 'EVENT', desc: 'Đi ăn đêm, chia tiền đều, ưu tiên bạn chưa từng đi.', place: 'Phố ẩm thực Vĩnh Khánh', lat: 10.7612, lng: 106.7038, startH: 26, max: 8 },
  { title: 'Chạy 10K Phú Mỹ Hưng', type: 'SPORTS', desc: 'Chạy tập cho giải 10K, nhịp 5:45/km.', place: 'Công viên Crescent, Phú Mỹ Hưng', lat: 10.7292, lng: 106.7197, startH: 36, max: 25 },
  { title: 'Câu lạc bộ sách: đọc chung', type: 'EVENT', desc: 'Mỗi người mang một cuốn, đọc và chia sẻ cảm nhận.', place: 'Đường sách Nguyễn Văn Bình', lat: 10.7799, lng: 106.6993, startH: 12, max: 20 },
  { title: 'Học nhóm lập trình Python', type: 'STUDY', desc: 'Làm bài tập chung, từ cơ bản đến thuật toán.', place: 'Cà phê Sân Vườn Xanh, Thảo Điền', lat: 10.8035, lng: 106.7352, startH: 9, max: 12 },
  { title: 'Bóng rổ 3x3 Phú Nhuận', type: 'SPORTS', desc: 'Giải nhỏ 3x3, đăng ký theo đội hoặc cá nhân.', place: 'Sân bóng rổ Hoàng Văn Thụ', lat: 10.7996, lng: 106.6785, startH: 32, max: 24 },
  { title: 'Cà phê cuối tuần cho người mới đến Sài Gòn', type: 'OTHER', desc: 'Làm quen bạn mới, chia sẻ chỗ ở, việc làm, chỗ ăn ngon.', place: 'Cà Phê Muối Chú Long', lat: 10.7745, lng: 106.7033, startH: 44, max: 15 },
  { title: 'Dọn rác bờ kênh Nhiêu Lộc', type: 'OTHER', desc: 'Hoạt động tình nguyện, găng tay và bao rác có sẵn.', place: 'Kênh Nhiêu Lộc - Thị Nghè', lat: 10.7957, lng: 106.6881, startH: 48, max: 50 },
  { title: 'Karaoke nhóm bạn tối thứ bảy', type: 'EVENT', desc: 'Đặt phòng 10 người, mỗi người góp 80k.', place: 'Karaoke Nguyễn Thái Bình, quận 1', lat: 10.7694, lng: 106.6992, startH: 45, max: 10 },
];

// ---- HTTP helpers ------------------------------------------------------------------------------------------

interface Res<T = any> { status: number; ms: number; json: T }
const samples = new Map<string, number[]>();
const errors = new Map<string, number>();
const record = (label: string, ms: number, ok: boolean) => {
  if (!samples.has(label)) samples.set(label, []);
  samples.get(label)!.push(ms);
  if (!ok) errors.set(label, (errors.get(label) ?? 0) + 1);
};

async function http<T = any>(label: string | null, token: string | null, method: string, path: string, body?: unknown, ok: number[] = [200, 201, 202, 204]): Promise<Res<T>> {
  const t0 = performance.now();
  const res = await fetch(`${BASE}${path}`, {
    method,
    headers: { 'content-type': 'application/json', ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  const ms = performance.now() - t0;
  const json = text ? JSON.parse(text) : null;
  if (label) record(label, ms, ok.includes(res.status));
  return { status: res.status, ms, json };
}

/** Runs `n` virtual users at the same time. */
const parallel = <T>(n: number, fn: (i: number) => Promise<T>) => Promise.all(Array.from({ length: n }, (_, i) => fn(i)));

interface Sess { id: string; username: string; token: string }

async function signUp(label: string | null, username: string, dob: string): Promise<Sess> {
  const email = `${username.replace(/[^a-z0-9]/g, '')}@zenzy-loadtest.vn`;
  const a = await http(label ? `${label} (bước 1)` : null, null, 'POST', '/v1/auth/register', { username, password: PASSWORD, date_of_birth: dob, email }, [202]);
  if (a.status === 409) return login(null, username);
  if (!a.json?.dev_code) throw new Error(`no dev_code: server must run with SMTP_HOST empty (${a.status} ${JSON.stringify(a.json)})`);
  const b = await http(label ? `${label} (bước 2, xác minh)` : null, null, 'POST', '/v1/auth/register/verify', { email, code: a.json.dev_code }, [201]);
  return { id: b.json.user.id, username, token: b.json.tokens.access_token };
}

async function login(label: string | null, username: string): Promise<Sess> {
  const r = await http(label, null, 'POST', '/v1/auth/login', { username, password: PASSWORD });
  if (r.status !== 200) throw new Error(`login ${username}: ${r.status} ${JSON.stringify(r.json)}`);
  return { id: r.json.user.id, username, token: r.json.tokens.access_token };
}

// ---- seed --------------------------------------------------------------------------------------------------

async function seed(): Promise<void> {
  console.log(`Seeding ${BASE} (database ${MONGO_DB})`);
  const sess: Sess[] = [];
  for (const [i, u] of USERS.entries()) {
    const s = await signUp(null, u.username, `${1996 + (i % 9)}-0${1 + (i % 9)}-1${i % 9}`);
    await http(null, s.token, 'PATCH', '/v1/me', { display_name: u.name, bio: u.bio });
    sess.push(s);
  }
  console.log(`${sess.length} users`);

  // Friendships: each user is friends with the next 3 (ring), the first of them a close friend.
  for (let i = 0; i < sess.length; i++) {
    for (const d of [1, 2, 5]) {
      const a = sess[i], b = sess[(i + d) % sess.length];
      const r = await http(null, a.token, 'POST', '/v1/friends/requests', { receiver_id: b.id }, [201, 409]);
      if (r.status === 201) await http(null, b.token, 'PATCH', `/v1/friends/requests/${r.json.request_id ?? r.json.id}`, { action: 'ACCEPT' });
    }
    if (i % 2 === 0) await http(null, sess[i].token, 'PUT', `/v1/friends/${sess[(i + 1) % sess.length].id}/close`, { close: true }, [200]);
  }
  console.log('friendships');

  // Sharing on, positions spread over the city centre.
  for (const [i, s] of sess.entries()) {
    await http(null, s.token, 'PUT', '/v1/me/privacy', { sharing_enabled: true, ghost_mode: false, audience: 'FRIENDS', share_until: null });
    await http(null, s.token, 'PUT', '/v1/me/location', { latitude: CEN.lat + Math.sin(i) * 0.03, longitude: CEN.lng + Math.cos(i) * 0.03, accuracy: 12 }, [200, 204]);
  }

  // 20 shops through the API (they start PENDING), 20 owners; then approve in the database (there is no API to create admins).
  for (const [i, sh] of SHOPS.entries()) {
    const owner = sess[i];
    const r = await http(null, owner.token, 'POST', '/v1/shops', {
      name: sh.name, description: sh.desc, address: sh.address, latitude: sh.lat, longitude: sh.lng, hours: sh.hours,
      menu: sh.menu.map(([name, price]) => ({ name, price })),
    }, [201, 409]);
    if (r.status !== 201) console.log('shop', sh.name, r.status, JSON.stringify(r.json));
  }
  const mongo = new MongoClient(MONGO_URI);
  await mongo.connect();
  const db = mongo.db(MONGO_DB);
  await db.collection('shops').updateMany({ status: 'PENDING', name: { $in: SHOPS.map((x) => x.name) } }, { $set: { status: 'APPROVED' } });
  console.log('20 shops approved');
  const shopRows = await db.collection('shops').find({}).toArray();
  for (const sh of SHOPS.filter((s) => s.deal)) {
    const row = shopRows.find((r) => r.name === sh.name);
    const owner = sess[SHOPS.indexOf(sh)];
    if (!row) continue;
    await http(null, owner.token, 'POST', `/v1/shops/${row._id.toHexString()}/deals`, { title: sh.deal![0], discount: sh.deal![1], end_time: inH(48) }, [201, 400, 403]);
  }
  await mongo.close();

  // 20 events, host i hosts event i; neighbours request to join and some are approved.
  const eventIds: string[] = [];
  for (const [i, ev] of EVENTS.entries()) {
    const host = sess[(i + 7) % sess.length];
    const r = await http(null, host.token, 'POST', '/v1/events', {
      title: ev.title, type: ev.type, description: ev.desc, latitude: ev.lat, longitude: ev.lng, place_name: ev.place,
      start_time: inH(ev.startH), end_time: inH(ev.startH + 3), max_participants: ev.max, audience: 'EVERYONE',
    }, [201]);
    if (r.status !== 201) console.log('event', ev.title, r.status, JSON.stringify(r.json));
    eventIds.push(r.json?.id ?? r.json?.event?.id);
  }
  console.log('20 events');
  for (const [i, id] of eventIds.entries()) {
    if (!id) continue;
    const host = sess[(i + 7) % sess.length];
    for (const d of [1, 2]) {
      const joiner = sess[(i + 7 + d) % sess.length];
      const r = await http(null, joiner.token, 'POST', `/v1/events/${id}/requests`, undefined, [201, 409]);
      if (r.status === 201 && d === 1) await http(null, host.token, 'PATCH', `/v1/events/${id}/requests/${r.json.request_id ?? r.json.id}`, { status: 'APPROVED' });
    }
  }
  for (const [i, s] of sess.entries()) {
    await http(null, s.token, 'POST', '/v1/posts', { text: `${USERS[i].name.split(' ').pop()} vừa check-in ở ${EVENTS[i].place}. Ai muốn đi cùng thì nhắn mình nhé!`, photo_urls: [], place_name: EVENTS[i].place }, [201]);
  }
  console.log('Done. All seeded users use the password given in scripts/loadtest.ts.');
}

// ---- benchmark ---------------------------------------------------------------------------------------------

const pct = (a: number[], p: number) => { const s = [...a].sort((x, y) => x - y); return s[Math.min(s.length - 1, Math.ceil((p / 100) * s.length) - 1)]; };

function socketFor(token: string): Promise<Socket> {
  return new Promise((resolve, reject) => {
    const s = io(BASE, { auth: { token }, transports: ['websocket'] });
    s.once('connect', () => resolve(s));
    s.once('connect_error', reject);
  });
}

async function bench(): Promise<void> {
  console.log(`Benchmark ${BASE}: 20 concurrent virtual users x ${ROUNDS} rounds\n`);
  const sess = await parallel(USERS.length, (i) => login('Đăng nhập', USERS[i].username));
  const me = (i: number) => sess[i % sess.length];

  // 1. Sign-up of 20 brand-new users at the same time (bcrypt cost as in production).
  const stamp = Date.now().toString(36);
  await parallel(20, (i) => signUp('Tạo tài khoản mới', `khach.${stamp}${i}`, '2001-03-15'));

  // 2. Opening the app: profile + map (friends, events, shops in one call) + feed.
  for (let r = 0; r < ROUNDS; r++) {
    await parallel(20, async (i) => {
      const u = me(i);
      const lat = CEN.lat + (Math.random() - 0.5) * 0.04, lng = CEN.lng + (Math.random() - 0.5) * 0.04;
      await http('Mở app: GET /me', u.token, 'GET', '/v1/me');
      await http('Bản đồ: GET /map/nearby (5 km, đủ 3 loại)', u.token, 'GET', `/v1/map/nearby?latitude=${lat}&longitude=${lng}&radius=5000`);
      await http('Bản đồ: GET /map/nearby (15 km)', u.token, 'GET', `/v1/map/nearby?latitude=${lat}&longitude=${lng}&radius=15000`);
      await http('Gửi vị trí: PUT /me/location', u.token, 'PUT', '/v1/me/location', { latitude: lat, longitude: lng, accuracy: 10 }, [200, 204]);
      await http('Feed: GET /posts (20 bài đầu)', u.token, 'GET', '/v1/posts?feed=FOR_YOU');
      await http('Danh sách sự kiện: GET /events', u.token, 'GET', `/v1/events?latitude=${lat}&longitude=${lng}&radius=5000`);
    });
  }

  // 3. Events: detail, join request, host approval.
  const list = await http(null, me(0).token, 'GET', `/v1/events?latitude=${CEN.lat}&longitude=${CEN.lng}&radius=15000`);
  const events: any[] = (list.json.items ?? list.json.events ?? list.json) as any[];
  for (let r = 0; r < ROUNDS; r++) {
    await parallel(20, async (i) => {
      const u = me(i);
      const ev = events[(i + r) % events.length];
      await http('Sự kiện: xem chi tiết', u.token, 'GET', `/v1/events/${ev.id}`, undefined, [200, 404]);
      const join = await http('Sự kiện: xin tham gia', u.token, 'POST', `/v1/events/${ev.id}/requests`, undefined, [201, 400, 403, 409]);
      if (join.status === 201) await http('Sự kiện: huỷ yêu cầu', u.token, 'DELETE', `/v1/events/${ev.id}/requests/me`, undefined, [204]);
    });
  }

  // 4. Create shops (20 at once) and events.
  await parallel(20, async (i) => {
    const sh = SHOPS[i];
    await http('Tạo shop: POST /shops', me(i).token, 'POST', '/v1/shops', {
      name: `${sh.name} (chi nhánh ${stamp})`, description: sh.desc, address: sh.address, latitude: sh.lat + 0.001, longitude: sh.lng + 0.001,
      hours: sh.hours, menu: sh.menu.map(([name, price]) => ({ name, price })),
    }, [201]);
  });
  for (let r = 0; r < 2; r++) {
    await parallel(20, async (i) => {
      const ev = EVENTS[(i + r * 3) % EVENTS.length];
      await http('Tạo sự kiện: POST /events', me(i).token, 'POST', '/v1/events', {
        title: `${ev.title} ${r + 1}`.slice(0, 80), type: ev.type, description: ev.desc, latitude: ev.lat, longitude: ev.lng, place_name: ev.place,
        start_time: inH(60 + r), end_time: inH(63 + r), max_participants: ev.max, audience: 'EVERYONE',
      }, [201, 409]);
    });
  }

  // 5. Search shops, events, users.
  const terms = ['cà phê', 'phở', 'bánh', 'chạy bộ', 'học nhóm', 'ốc', 'yoga', 'sách'];
  for (let r = 0; r < ROUNDS; r++) {
    await parallel(20, async (i) => {
      const u = me(i);
      const q = encodeURIComponent(terms[(i + r) % terms.length]);
      await http('Tìm shop: GET /search?type=SHOP', u.token, 'GET', `/v1/search?q=${q}&type=SHOP&latitude=${CEN.lat}&longitude=${CEN.lng}`);
      await http('Tìm sự kiện: GET /search?type=EVENT', u.token, 'GET', `/v1/search?q=${q}&type=EVENT&latitude=${CEN.lat}&longitude=${CEN.lng}`);
      await http('Tìm người dùng: GET /users', u.token, 'GET', `/v1/users?username=${encodeURIComponent(USERS[(i + r + 1) % USERS.length].username.slice(0, 5))}`);
    });
  }

  // 6. Chat over HTTP: direct chat with a friend, then 5 messages; and delivery over the socket (NFR-03).
  const pairs = Array.from({ length: 10 }, (_, k) => [me(2 * k), me(2 * k + 1)] as const);
  const sockets = await parallel(20, (i) => socketFor(me(i).token));
  const convs = await parallel(10, async (k) => {
    const [a, b] = pairs[k];
    const c = await http('Chat: tạo cuộc trò chuyện', a.token, 'POST', '/v1/conversations', { type: 'DIRECT', member_ids: [b.id] }, [200, 201]);
    return c.json.id ?? c.json.conversation_id ?? c.json.conversation?.id;
  });
  await parallel(10, async (k) => {
    const [a, b] = pairs[k];
    const recv = sockets[2 * k + 1];
    for (let m = 0; m < ROUNDS * 2; m++) {
      const t0 = performance.now();
      const got = new Promise<number>((resolve) => {
        const h = () => { recv.off('chat:message', h); resolve(performance.now() - t0); };
        recv.on('chat:message', h);
        setTimeout(() => { recv.off('chat:message', h); resolve(-1); }, 5000);
      });
      await http('Chat: gửi tin nhắn (HTTP)', a.token, 'POST', `/v1/conversations/${convs[k]}/messages`, { content: `Tối nay đi ăn gì nhỉ ${m + 1}?` });
      const ms = await got;
      if (ms >= 0) record('Chat: tin đến người nhận qua socket (NFR-03 < 2 s)', ms, true);
      else record('Chat: tin đến người nhận qua socket (NFR-03 < 2 s)', 5000, false);
    }
    await http('Chat: lịch sử tin nhắn', b.token, 'GET', `/v1/conversations/${convs[k]}/messages?limit=30`);
  });

  // 7. Real-time location (NFR-04): A sends a position, friend B should see it through the socket.
  // User i is friends with i+1 (see seed). Sharing is on for everyone.
  await parallel(20, async (i) => {
    const viewer = sockets[(i + 1) % 20];
    for (let r = 0; r < ROUNDS; r++) {
      const t0 = performance.now();
      const got = new Promise<number>((resolve) => {
        const h = (p: any) => { if (p?.user_id === me(i).id) { viewer.off('location:update', h); resolve(performance.now() - t0); } };
        viewer.on('location:update', h);
        setTimeout(() => { viewer.off('location:update', h); resolve(-1); }, 5000);
      });
      await http(null, me(i).token, 'PUT', '/v1/me/location', { latitude: CEN.lat + Math.random() * 0.02, longitude: CEN.lng + Math.random() * 0.02, accuracy: 8 }, [200, 204]);
      const ms = await got;
      record('Vị trí bạn bè đến qua socket (NFR-04 < 5 s)', ms < 0 ? 5000 : ms, ms >= 0);
    }
  });
  sockets.forEach((s) => s.close());

  // ---- report
  const rows = [...samples.entries()].map(([label, a]) => ({
    label, n: a.length, errors: errors.get(label) ?? 0, p50: pct(a, 50), p95: pct(a, 95), max: Math.max(...a),
    avg: a.reduce((x, y) => x + y, 0) / a.length,
  }));
  const f = (n: number) => n.toFixed(0).padStart(6);
  console.log('Kịch bản'.padEnd(62), '   n', ' lỗi', '   p50', '   p95', '   max');
  for (const r of rows) console.log(r.label.padEnd(62), String(r.n).padStart(4), String(r.errors).padStart(4), f(r.p50), f(r.p95), f(r.max));
  const slow = rows.filter((r) => (/socket/.test(r.label) ? r.p95 > (/NFR-03/.test(r.label) ? 2000 : 5000) : /^Tạo tài khoản/.test(r.label) ? false : r.p95 > 500));
  console.log(`\nNgưỡng: API p95 < 500 ms (NFR-02), tin nhắn < 2 s, vị trí < 5 s. Vượt ngưỡng: ${slow.length ? slow.map((r) => r.label).join('; ') : 'không có'}`);
  console.log(`Tổng lỗi: ${rows.reduce((s, r) => s + r.errors, 0)}`);
  writeFileSync('loadtest-result.json', JSON.stringify({ at: new Date().toISOString(), base: BASE, rounds: ROUNDS, rows }, null, 1));
}

/** 20 users at a natural pace (0.5-2.5 s of "thinking" between actions) for LOAD_SECONDS. */
async function soak(): Promise<void> {
  const seconds = Number(process.env.LOAD_SECONDS ?? 60);
  console.log(`Soak ${BASE}: 20 users, ${seconds} s, random actions with think time
`);
  const sess = await parallel(USERS.length, (i) => login(null, USERS[i].username));
  const end = Date.now() + seconds * 1000;
  const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
  const terms = ['cà phê', 'phở', 'bánh', 'chạy bộ', 'học nhóm', 'ốc', 'yoga', 'sách'];
  await parallel(20, async (i) => {
    const u = sess[i];
    let lat = CEN.lat + (Math.random() - 0.5) * 0.04, lng = CEN.lng + (Math.random() - 0.5) * 0.04;
    while (Date.now() < end) {
      const roll = Math.random();
      lat += (Math.random() - 0.5) * 0.002; lng += (Math.random() - 0.5) * 0.002;
      if (roll < 0.30) await http('Bản đồ: GET /map/nearby (5 km)', u.token, 'GET', `/v1/map/nearby?latitude=${lat}&longitude=${lng}&radius=5000`);
      else if (roll < 0.50) await http('Gửi vị trí: PUT /me/location', u.token, 'PUT', '/v1/me/location', { latitude: lat, longitude: lng, accuracy: 10 }, [200, 204]);
      else if (roll < 0.62) await http('Feed: GET /posts', u.token, 'GET', '/v1/posts?feed=FOR_YOU');
      else if (roll < 0.74) await http('Tìm shop/sự kiện: GET /search', u.token, 'GET', `/v1/search?q=${encodeURIComponent(terms[Math.floor(Math.random() * terms.length)])}&latitude=${lat}&longitude=${lng}`);
      else if (roll < 0.82) await http('Danh sách sự kiện: GET /events', u.token, 'GET', `/v1/events?latitude=${lat}&longitude=${lng}&radius=5000`);
      else if (roll < 0.90) await http('Danh sách bạn bè: GET /friends', u.token, 'GET', '/v1/friends');
      else if (roll < 0.95) await http('Thông báo: GET /notifications', u.token, 'GET', '/v1/notifications');
      else await http('Cuộc trò chuyện: GET /conversations', u.token, 'GET', '/v1/conversations');
      await sleep(500 + Math.random() * 2000);
    }
  });
  report(`soak ${seconds}s`);
}

function report(kind: string): void {
  const rows = [...samples.entries()].map(([label, a]) => ({
    label, n: a.length, errors: errors.get(label) ?? 0, p50: pct(a, 50), p95: pct(a, 95), max: Math.max(...a),
  }));
  console.log('Kịch bản'.padEnd(62), '   n', ' lỗi', '   p50', '   p95', '   max');
  for (const r of rows) console.log(r.label.padEnd(62), String(r.n).padStart(4), String(r.errors).padStart(4), r.p50.toFixed(0).padStart(6), r.p95.toFixed(0).padStart(6), r.max.toFixed(0).padStart(6));
  console.log(`Tổng lỗi: ${rows.reduce((s, r) => s + r.errors, 0)} / ${rows.reduce((s, r) => s + r.n, 0)} request`);
  writeFileSync(`loadtest-${kind.split(' ')[0]}.json`, JSON.stringify({ at: new Date().toISOString(), base: BASE, kind, rows }, null, 1));
}

const cmd = process.argv[2];
(cmd === 'seed' ? seed() : cmd === 'bench' ? bench() : cmd === 'soak' ? soak() : Promise.reject(new Error('usage: loadtest seed|bench'))).then(
  () => process.exit(0),
  (e) => { console.error(e); process.exit(1); },
);
