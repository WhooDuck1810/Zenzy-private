/**
 * More demo content on the deployed server, through the real API, posted by the demo accounts of live-demo.ts:
 *
 *   npm run demo-content -- shops     # 20 more shops (owners: demo users 21-40), created PENDING
 *   (approve them: deploy/aws/live-demo-friends.ps1 -ApproveShops)
 *   npm run demo-content -- deals     # a 30-day flash deal for every approved demo shop that has none running
 *   npm run demo-content -- events    # 40 events over the next 30 days (sports, study, events, other), 6 of them live now
 *
 * Safe to run again: shops and events with the same name are skipped, and so is a shop whose deal still runs.
 */
const BASE = (process.env.LIVE_BASE_URL ?? 'https://zenzy.dpdns.org').replace(/\/+$/, '');
const PASSWORD = process.env.LIVE_PASSWORD ?? 'Zenzy@2026';
import { DEMO_USERNAMES } from './live-demo';

async function http(token: string | null, method: string, path: string, body?: unknown, headers: Record<string, string> = {}) {
  const res = await fetch(`${BASE}${path}`, {
    method,
    headers: { 'content-type': 'application/json', ...(token ? { authorization: `Bearer ${token}` } : {}), ...headers },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  return { status: res.status, json: text ? JSON.parse(text) : null };
}

const tokens = new Map<string, string>();
async function tokenOf(username: string): Promise<string> {
  if (!tokens.has(username)) {
    const r = await http(null, 'POST', '/v1/auth/login', { username, password: PASSWORD });
    if (r.status !== 200) throw new Error(`login ${username}: ${r.status} ${JSON.stringify(r.json)}`);
    tokens.set(username, r.json.tokens.access_token);
  }
  return tokens.get(username)!;
}

// ---- shops: made-up names, real streets of Ho Chi Minh City -----------------------------------------------------

const SHOPS: { name: string; desc: string; address: string; lat: number; lng: number; hours: string; menu: [string, number][] }[] = [
  { name: 'Cà Phê Sách Mộc Miên', desc: 'Cà phê yên tĩnh, có kệ sách để đọc tại chỗ.', address: '12 Tú Xương, Phường 7, Quận 3', lat: 10.7818, lng: 106.6893, hours: '07:00-22:00', menu: [['Cà phê sữa', 30000], ['Trà gừng mật ong', 35000]] },
  { name: 'Hủ Tiếu Nam Vang Thành Đạt', desc: 'Hủ tiếu Nam Vang khô và nước, tôm tươi.', address: '34 Hồ Hảo Hớn, Cô Giang, Quận 1', lat: 10.7598, lng: 106.6929, hours: '06:00-13:00', menu: [['Hủ tiếu khô', 60000], ['Hủ tiếu nước', 55000]] },
  { name: 'Bơi Lội Kỳ Hòa', desc: 'Hồ bơi ngoài trời, có lớp học bơi cho người lớn.', address: '238 Ba Tháng Hai, Phường 12, Quận 10', lat: 10.7720, lng: 106.6655, hours: '05:30-20:00', menu: [['Vé bơi 1 lượt', 40000], ['Khóa học 10 buổi', 900000]] },
  { name: 'Bánh Xèo Mười Xiềm', desc: 'Bánh xèo miền Tây giòn rụm, rau rừng.', address: '204 Nam Kỳ Khởi Nghĩa, Phường 6, Quận 3', lat: 10.7847, lng: 106.6911, hours: '10:00-22:00', menu: [['Bánh xèo tôm thịt', 110000], ['Bánh khọt', 75000]] },
  { name: 'Sân Pickleball Rạch Miễu', desc: 'Sân pickleball trong nhà, cho thuê vợt.', address: '1 Hoa Phượng, Phường 2, Phú Nhuận', lat: 10.7992, lng: 106.6862, hours: '05:00-23:00', menu: [['Thuê sân 1 giờ', 160000], ['Thuê vợt', 30000]] },
  { name: 'Tiệm Trà Chiều Hoa Sữa', desc: 'Trà chiều kiểu Anh, bánh scone nướng mỗi ngày.', address: '9 Đồng Khởi, Bến Nghé, Quận 1', lat: 10.7768, lng: 106.7040, hours: '09:00-21:00', menu: [['Set trà chiều 2 người', 320000], ['Bánh scone', 45000]] },
  { name: 'Cơm Gà Xối Mỡ Tư Nhỏ', desc: 'Cơm gà xối mỡ da giòn, canh rau.', address: '96 Lê Văn Sỹ, Phường 11, Phú Nhuận', lat: 10.7915, lng: 106.6702, hours: '10:00-21:00', menu: [['Cơm gà đùi', 55000], ['Cơm gà cánh', 50000]] },
  { name: 'Leo Núi Trong Nhà Vertical', desc: 'Tường leo núi trong nhà cho người mới, có hướng dẫn.', address: '57 Trần Não, An Khánh, TP. Thủ Đức', lat: 10.7963, lng: 106.7315, hours: '09:00-22:00', menu: [['Vé leo 1 lượt', 150000], ['Thuê giày', 30000]] },
  { name: 'Tiệm Sữa Chua Dẻo Bé Ba', desc: 'Sữa chua dẻo, sữa chua nếp cẩm, trái cây dầm.', address: '15 Trần Hưng Đạo, Phường 6, Quận 5', lat: 10.7552, lng: 106.6750, hours: '10:00-22:00', menu: [['Sữa chua nếp cẩm', 25000], ['Trái cây dầm', 30000]] },
  { name: 'Co-working Góc Nhỏ', desc: 'Chỗ ngồi làm việc theo giờ, phòng họp nhỏ, máy in.', address: '45 Nguyễn Văn Thủ, Đa Kao, Quận 1', lat: 10.7880, lng: 106.6990, hours: '07:30-22:00', menu: [['Gói 3 giờ', 60000], ['Gói ngày', 150000]] },
  { name: 'Bún Đậu Mắm Tôm Hàng Khay', desc: 'Bún đậu mẹt đầy đủ, chả cốm Hà Nội.', address: '88 Bùi Thị Xuân, Phạm Ngũ Lão, Quận 1', lat: 10.7690, lng: 106.6878, hours: '10:00-21:30', menu: [['Mẹt đầy đủ', 75000], ['Chả cốm', 30000]] },
  { name: 'Tiệm Xe Đạp Đường Phố', desc: 'Cho thuê xe đạp theo giờ, sửa xe đạp.', address: '3 Tôn Đức Thắng, Bến Nghé, Quận 1', lat: 10.7795, lng: 106.7068, hours: '06:00-20:00', menu: [['Thuê xe 1 giờ', 30000], ['Thuê xe cả ngày', 120000]] },
  { name: 'Lẩu Dê Bình Thạnh 404', desc: 'Lẩu dê, dê nướng tảng cho nhóm đông.', address: '404 Nơ Trang Long, Phường 13, Bình Thạnh', lat: 10.8140, lng: 106.7012, hours: '15:00-23:00', menu: [['Lẩu dê nhỏ', 250000], ['Dê nướng', 180000]] },
  { name: 'Studio Nhảy Nhịp Phố', desc: 'Lớp nhảy hiện đại và K-pop buổi tối.', address: '72 Cách Mạng Tháng Tám, Phường 6, Quận 3', lat: 10.7789, lng: 106.6868, hours: '16:00-22:00', menu: [['Buổi học thử', 50000], ['Gói 8 buổi', 600000]] },
  { name: 'Chè Hà Nội Bà Thìn', desc: 'Chè bưởi, chè thập cẩm kiểu Bắc, sữa chua mít.', address: '24 Kỳ Đồng, Phường 9, Quận 3', lat: 10.7836, lng: 106.6815, hours: '10:00-22:00', menu: [['Chè bưởi', 30000], ['Sữa chua mít', 35000]] },
  { name: 'Tiệm Ảnh Film Sài Gòn Xưa', desc: 'Rửa phim, scan phim, bán máy film cũ.', address: '19 Lý Tự Trọng, Bến Nghé, Quận 1', lat: 10.7783, lng: 106.7013, hours: '09:00-20:00', menu: [['Rửa và scan 1 cuộn', 90000], ['Phim màu 36 kiểu', 180000]] },
  { name: 'Bò Bía Ngọt Cô Út', desc: 'Bò bía ngọt, bò bía mặn, gỏi cuốn.', address: '50 Trần Khắc Chân, Tân Định, Quận 1', lat: 10.7905, lng: 106.6905, hours: '13:00-21:00', menu: [['Bò bía ngọt', 10000], ['Gỏi cuốn', 12000]] },
  { name: 'Sân Bóng Đá Mini Chảo Lửa', desc: 'Sân cỏ nhân tạo 5 và 7 người, có đèn.', address: '30 Phan Thúc Duyện, Phường 4, Tân Bình', lat: 10.8040, lng: 106.6630, hours: '06:00-23:00', menu: [['Sân 5 người 1 giờ', 300000], ['Sân 7 người 1 giờ', 450000]] },
  { name: 'Tiệm Nến Thơm Mây', desc: 'Nến thơm thủ công, có workshop làm nến cuối tuần.', address: '61 Nguyễn Văn Hưởng, Thảo Điền, TP. Thủ Đức', lat: 10.8088, lng: 106.7320, hours: '09:00-20:00', menu: [['Nến thơm nhỏ', 120000], ['Workshop làm nến', 350000]] },
  { name: 'Bánh Canh Cua Cô Thảo', desc: 'Bánh canh cua, chả cua và tôm, nước dùng sệt.', address: '7 Vĩnh Khánh, Phường 8, Quận 4', lat: 10.7618, lng: 106.7025, hours: '14:00-22:00', menu: [['Bánh canh cua', 55000], ['Chả cua thêm', 20000]] },
];

const DEALS: [string, string][] = [
  ['Ưu đãi tháng 12', 'Giảm 20%'], ['Mua 2 tặng 1 cả tháng', 'Mua 2 tặng 1'], ['Giảm giá cho sinh viên', 'Giảm 15%'],
  ['Happy hour mỗi chiều', 'Giảm 30%'], ['Combo nhóm bạn', 'Giảm 50.000đ'], ['Khách mới tháng này', 'Giảm 25%'],
  ['Cuối tuần vui vẻ', 'Tặng nước'], ['Tri ân khách quen', 'Giảm 10%'],
];

// ---- events: real parks, streets and campuses ---------------------------------------------------------------------

type Ev = { title: string; type: 'SPORTS' | 'STUDY' | 'EVENT' | 'OTHER'; desc: string; place: string; lat: number; lng: number; day: number; hour: number; hours: number; max: number | null };
const LIVE = 'live'; // day < 0 marks an event that starts now (live pin)
const EVENTS: Ev[] = [
  // SPORTS
  { title: 'Chạy bộ tối Hồ Con Rùa', type: 'SPORTS', desc: 'Chạy 3 vòng quanh khu trung tâm, tốc độ nhẹ.', place: 'Hồ Con Rùa', lat: 10.7826, lng: 106.6958, day: -1, hour: 0, hours: 2, max: 25 },
  { title: 'Pickleball giao lưu tối thứ ba', type: 'SPORTS', desc: 'Đánh đôi luân phiên, người mới được hướng dẫn.', place: 'Sân Pickleball Rạch Miễu', lat: 10.7992, lng: 106.6862, day: 1, hour: 19, hours: 2, max: 16 },
  { title: 'Bơi sáng Kỳ Hòa', type: 'SPORTS', desc: 'Bơi 1 km, chia làn theo tốc độ.', place: 'Hồ bơi Kỳ Hòa', lat: 10.7720, lng: 106.6655, day: 2, hour: 6, hours: 1, max: 20 },
  { title: 'Leo núi trong nhà cho người mới', type: 'SPORTS', desc: 'Hướng dẫn cách bám và thắt dây an toàn.', place: 'Leo Núi Trong Nhà Vertical', lat: 10.7963, lng: 106.7315, day: 3, hour: 18, hours: 2, max: 12 },
  { title: 'Đá bóng 5 người tối thứ năm', type: 'SPORTS', desc: 'Thiếu 3 người, trình độ phong trào.', place: 'Sân bóng mini Chảo Lửa', lat: 10.8040, lng: 106.6630, day: 4, hour: 19, hours: 1.5, max: 10 },
  { title: 'Đạp xe vòng quanh Quận 1', type: 'SPORTS', desc: 'Đạp xe chậm 15 km, có xe cho thuê.', place: 'Tiệm Xe Đạp Đường Phố', lat: 10.7795, lng: 106.7068, day: 6, hour: 6, hours: 2, max: 20 },
  { title: 'Yoga hoàng hôn bờ sông', type: 'SPORTS', desc: 'Yoga nhẹ 60 phút, mang thảm riêng.', place: 'Công viên bờ sông Thủ Thiêm', lat: 10.7740, lng: 106.7108, day: 7, hour: 17, hours: 1, max: 30 },
  { title: 'Bóng chuyền hơi công viên Gia Định', type: 'SPORTS', desc: 'Chia đội tại chỗ, ai cũng chơi được.', place: 'Công viên Gia Định', lat: 10.8126, lng: 106.6788, day: 9, hour: 16, hours: 2, max: 18 },
  { title: 'Chạy 21K tập luyện cuối tuần', type: 'SPORTS', desc: 'Chạy dài chuẩn bị giải bán marathon, có nước dọc đường.', place: 'Khu đô thị Sala', lat: 10.7713, lng: 106.7216, day: 12, hour: 5, hours: 3, max: 40 },
  { title: 'Nhảy K-pop cover cho người mới', type: 'SPORTS', desc: 'Học một bài nhảy trong 90 phút.', place: 'Studio Nhảy Nhịp Phố', lat: 10.7789, lng: 106.6868, day: 14, hour: 19, hours: 1.5, max: 15 },
  { title: 'Cầu lông đôi nam nữ Quận 10', type: 'SPORTS', desc: 'Giao lưu trình trung bình yếu, chia tiền sân.', place: 'Nhà thi đấu Lãnh Binh Thăng', lat: 10.7682, lng: 106.6550, day: 18, hour: 18, hours: 2, max: 16 },
  { title: 'Bóng rổ 3x3 tối thứ bảy', type: 'SPORTS', desc: 'Lập đội tại sân, thắng ở lại.', place: 'Nhà văn hóa Thanh niên', lat: 10.7807, lng: 106.6982, day: 23, hour: 18, hours: 2, max: 24 },
  // STUDY
  { title: 'Học nhóm TOEIC 750+', type: 'STUDY', desc: 'Luyện đề Part 5-7, chữa bài cùng nhau.', place: 'Co-working Góc Nhỏ', lat: 10.7880, lng: 106.6990, day: -1, hour: 0, hours: 3, max: 10 },
  { title: 'Ôn thi Cấu trúc dữ liệu', type: 'STUDY', desc: 'Cây, đồ thị, quy hoạch động; mang laptop.', place: 'Thư viện ĐH Bách Khoa', lat: 10.7724, lng: 106.6593, day: 1, hour: 14, hours: 3, max: 12 },
  { title: 'Câu lạc bộ đọc sách triết học', type: 'STUDY', desc: 'Thảo luận một chương mỗi buổi.', place: 'Cà Phê Sách Mộc Miên', lat: 10.7818, lng: 106.6893, day: 2, hour: 19, hours: 2, max: 15 },
  { title: 'Luyện phỏng vấn tiếng Anh', type: 'STUDY', desc: 'Đóng vai nhà tuyển dụng, góp ý cho nhau.', place: 'Tiệm Trà Chiều Hoa Sữa', lat: 10.7768, lng: 106.7040, day: 3, hour: 9, hours: 2, max: 8 },
  { title: 'Học nhóm Kinh tế vi mô', type: 'STUDY', desc: 'Giải bài tập chương cung cầu và độ co giãn.', place: 'ĐH Kinh tế TP.HCM, cơ sở A', lat: 10.7830, lng: 106.6953, day: 5, hour: 8, hours: 3, max: 10 },
  { title: 'Workshop Figma cơ bản', type: 'STUDY', desc: 'Thiết kế một màn hình app từ đầu.', place: 'Co-working Góc Nhỏ', lat: 10.7880, lng: 106.6990, day: 8, hour: 14, hours: 3, max: 20 },
  { title: 'Học tiếng Nhật N4 cuối tuần', type: 'STUDY', desc: 'Ngữ pháp và đọc hiểu, có tài liệu in sẵn.', place: 'Nhà văn hóa Sinh viên', lat: 10.7787, lng: 106.6987, day: 10, hour: 9, hours: 2, max: 14 },
  { title: 'Luyện thuật toán LeetCode', type: 'STUDY', desc: 'Mỗi người giải 2 bài rồi trình bày.', place: 'ĐH Khoa học Tự nhiên', lat: 10.7627, lng: 106.6823, day: 13, hour: 18, hours: 2, max: 12 },
  { title: 'Học nhóm Giải phẫu Y1', type: 'STUDY', desc: 'Ôn hệ cơ xương, có mô hình.', place: 'Thư viện ĐH Y Dược', lat: 10.7553, lng: 106.6630, day: 16, hour: 8, hours: 3, max: 10 },
  { title: 'Viết CV và LinkedIn cùng nhau', type: 'STUDY', desc: 'Chỉnh CV theo mẫu, chụp ảnh đại diện.', place: 'Tiệm Ảnh Film Sài Gòn Xưa', lat: 10.7783, lng: 106.7013, day: 20, hour: 15, hours: 2, max: 12 },
  { title: 'Ôn thi cuối kỳ Xác suất thống kê', type: 'STUDY', desc: 'Giải đề 3 năm gần nhất.', place: 'ĐH Sư phạm TP.HCM', lat: 10.7615, lng: 106.6820, day: 25, hour: 13, hours: 3, max: 12 },
  { title: 'Tọa đàm học bổng du học', type: 'STUDY', desc: 'Chia sẻ kinh nghiệm xin học bổng Úc và Nhật.', place: 'Đường sách Nguyễn Văn Bình', lat: 10.7799, lng: 106.6993, day: 28, hour: 9, hours: 2, max: 40 },
  // EVENT
  { title: 'Nghe nhạc acoustic tối nay', type: 'EVENT', desc: 'Ban nhạc nhỏ chơi các bài Trịnh và indie.', place: 'Tiệm Trà Chiều Hoa Sữa', lat: 10.7768, lng: 106.7040, day: -1, hour: 0, hours: 3, max: null },
  { title: 'Workshop làm nến thơm', type: 'EVENT', desc: 'Tự làm một hũ nến, mang về.', place: 'Tiệm Nến Thơm Mây', lat: 10.8088, lng: 106.7320, day: 2, hour: 15, hours: 2, max: 12 },
  { title: 'Đêm chiếu phim ngoài trời', type: 'EVENT', desc: 'Chiếu phim Việt kinh điển, mang ghế xếp.', place: 'Công viên Lê Văn Tám', lat: 10.7885, lng: 106.6952, day: 4, hour: 19, hours: 2.5, max: null },
  { title: 'Food tour Quận 4', type: 'EVENT', desc: 'Ăn ốc, bánh canh cua, bánh flan; chia tiền đều.', place: 'Bánh Canh Cua Cô Thảo', lat: 10.7618, lng: 106.7025, day: 6, hour: 18, hours: 3, max: 10 },
  { title: 'Chụp ảnh film phố cổ', type: 'EVENT', desc: 'Đi bộ chụp film quanh chợ Bình Tây.', place: 'Chợ Bình Tây', lat: 10.7497, lng: 106.6510, day: 9, hour: 7, hours: 3, max: 12 },
  { title: 'Hội chợ Giáng sinh mini', type: 'EVENT', desc: 'Gian hàng handmade, đồ ăn, ông già Noel.', place: 'Nhà thờ Đức Bà', lat: 10.7798, lng: 106.6990, day: 20, hour: 17, hours: 5, max: null },
  { title: 'Đếm ngược năm mới phố đi bộ', type: 'EVENT', desc: 'Hẹn nhau xem pháo hoa, tập trung ở đầu phố.', place: 'Phố đi bộ Nguyễn Huệ', lat: 10.7745, lng: 106.7032, day: 27, hour: 21, hours: 4, max: null },
  { title: 'Trò chơi board game Ma Sói', type: 'EVENT', desc: 'Ma Sói 12-15 người, có quản trò.', place: 'Cà Phê Sách Mộc Miên', lat: 10.7818, lng: 106.6893, day: 11, hour: 19, hours: 3, max: 15 },
  { title: 'Karaoke chill cuối tuần', type: 'EVENT', desc: 'Phòng 12 người, góp tiền tại chỗ.', place: 'Karaoke Nice, Quận 3', lat: 10.7845, lng: 106.6880, day: 13, hour: 20, hours: 3, max: 12 },
  { title: 'Triển lãm tranh sinh viên', type: 'EVENT', desc: 'Tranh sơn dầu và màu nước của sinh viên mỹ thuật.', place: 'Bảo tàng Mỹ thuật TP.HCM', lat: 10.7697, lng: 106.6990, day: 17, hour: 9, hours: 8, max: null },
  // OTHER
  { title: 'Dọn rác bãi cỏ công viên Tao Đàn', type: 'OTHER', desc: 'Tình nguyện 2 giờ, có găng tay và nước.', place: 'Công viên Tao Đàn', lat: 10.7747, lng: 106.6929, day: -1, hour: 0, hours: 2, max: 30 },
  { title: 'Trao đổi quần áo cũ', type: 'OTHER', desc: 'Mang đồ còn tốt, đổi lấy đồ khác.', place: 'Công viên 23/9', lat: 10.7704, lng: 106.6951, day: 5, hour: 16, hours: 3, max: null },
  { title: 'Hiến máu tình nguyện', type: 'OTHER', desc: 'Đi cùng nhóm, đăng ký trước để đỡ chờ.', place: 'Bệnh viện Truyền máu Huyết học', lat: 10.7608, lng: 106.6713, day: 8, hour: 7, hours: 3, max: 20 },
  { title: 'Nhận nuôi chó mèo cuối tuần', type: 'OTHER', desc: 'Gặp các bé đang tìm chủ, tư vấn chăm sóc.', place: 'Công viên Lê Thị Riêng', lat: 10.7865, lng: 106.6650, day: 15, hour: 9, hours: 4, max: null },
  { title: 'Gói quà Tết cho trẻ em', type: 'OTHER', desc: 'Gói 200 phần quà gửi mái ấm.', place: 'Nhà văn hóa Thanh niên', lat: 10.7807, lng: 106.6982, day: 22, hour: 14, hours: 3, max: 40 },
  { title: 'Phát cơm từ thiện tối thứ sáu', type: 'OTHER', desc: 'Phát 100 suất cơm quanh bệnh viện.', place: 'Bệnh viện Chợ Rẫy', lat: 10.7579, lng: 106.6596, day: 26, hour: 18, hours: 2, max: 15 },
];

/** Hour `hour` (Vietnam time) of the day `day` days from today. */
function at(day: number, hour: number): Date {
  const vn = new Date(Date.now() + 7 * 3600_000);
  const base = Date.UTC(vn.getUTCFullYear(), vn.getUTCMonth(), vn.getUTCDate() + day) - 7 * 3600_000;
  return new Date(base + hour * 3600_000);
}

async function shops() {
  for (const [i, s] of SHOPS.entries()) {
    const owner = DEMO_USERNAMES[20 + i];
    const t = await tokenOf(owner);
    const mine = await http(t, 'GET', '/v1/me/shops');
    const list = Array.isArray(mine.json) ? mine.json : (mine.json?.items ?? []);
    if (list.some((x: { name: string }) => x.name === s.name)) { console.log(`skip  ${s.name}`); continue; }
    const r = await http(t, 'POST', '/v1/shops', {
      name: s.name, description: s.desc, address: s.address, latitude: s.lat, longitude: s.lng, hours: s.hours,
      menu: s.menu.map(([name, price]) => ({ name, price })),
    });
    console.log(`${r.status === 201 ? 'shop ' : 'FAIL '} ${s.name} (${owner}) ${r.status === 201 ? r.json.status : JSON.stringify(r.json)}`);
  }
}

async function deals() {
  const end = new Date(Date.now() + 30 * 86400_000).toISOString();
  let n = 0;
  for (const owner of DEMO_USERNAMES) {
    const t = await tokenOf(owner);
    const mine = await http(t, 'GET', '/v1/me/shops');
    const list: { id: string; name: string; status: string }[] = Array.isArray(mine.json) ? mine.json : (mine.json?.items ?? []);
    for (const s of list.filter((x) => x.status === 'APPROVED')) {
      const running = await http(t, 'GET', `/v1/shops/${s.id}/deals?status=ACTIVE`);
      const items: { end_time: string }[] = Array.isArray(running.json) ? running.json : (running.json?.items ?? []);
      if (items.some((d) => Date.parse(d.end_time) > Date.now() + 20 * 86400_000)) { console.log(`skip  ${s.name}`); continue; }
      const [title, discount] = DEALS[n++ % DEALS.length];
      const r = await http(t, 'POST', `/v1/shops/${s.id}/deals`, { title, discount, end_time: end });
      console.log(`${r.status === 201 ? 'deal ' : 'FAIL '} ${s.name}: ${title} (${discount}) ${r.status === 201 ? '' : JSON.stringify(r.json)}`);
    }
  }
}

async function events() {
  for (const [i, e] of EVENTS.entries()) {
    const host = DEMO_USERNAMES[(i * 7) % DEMO_USERNAMES.length];
    const t = await tokenOf(host);
    const mine = await http(t, 'GET', '/v1/me/events');
    const hosted: { title: string }[] = mine.json?.hosted ?? mine.json?.items ?? [];
    if (hosted.some((x) => x.title === e.title)) { console.log(`skip  ${e.title}`); continue; }
    const live = e.day < 0;
    const start = live ? new Date() : at(e.day, e.hour);
    const body = {
      title: e.title, type: e.type, description: e.desc, latitude: e.lat, longitude: e.lng, place_name: e.place,
      ...(live ? {} : { start_time: start.toISOString() }),
      end_time: new Date(start.getTime() + e.hours * 3600_000).toISOString(),
      max_participants: e.max,
    };
    const r = await http(t, 'POST', '/v1/events', body, { 'idempotency-key': `demo-content-${i}-${e.title.length}` });
    console.log(`${r.status === 201 ? 'event' : 'FAIL '} ${e.type.padEnd(6)} ${live ? LIVE.padEnd(5) : `+${e.day}d`.padEnd(5)} ${e.title} ${r.status === 201 ? (r.json.status ?? '') : JSON.stringify(r.json)}`);
  }
}

async function main() {
  const steps = process.argv.slice(2);
  if (!steps.length) throw new Error('usage: npm run demo-content -- shops | deals | events');
  console.log(`demo content on ${BASE}: ${steps.join(', ')}`);
  for (const s of steps) {
    if (s === 'shops') await shops();
    else if (s === 'deals') await deals();
    else if (s === 'events') await events();
    else throw new Error(`unknown step ${s}`);
  }
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
