# NEED_FIXING

Những việc cần lưu ý hoặc làm sau, ghi lại từ đợt rà soát bảo mật tháng 11/2026.

## 1. MongoDB Atlas: chỉ cho phép IP của server kết nối

Từ máy này tôi không kiểm tra được cấu hình Atlas. Cần tự vào kiểm tra:

1. Atlas → **Security → Network Access**.
2. Danh sách IP Access List chỉ nên có **Elastic IP của EC2** (xem `ElasticIp` trong output của stack
   CloudFormation `zenzy`, hoặc `aws cloudformation describe-stacks --stack-name zenzy`).
3. Nếu có dòng `0.0.0.0/0` ("Allow access from anywhere") thì **xoá đi**. Với dòng đó, ai có
   chuỗi kết nối là vào được database từ bất kỳ đâu.
4. Nếu cần chạy script từ máy tính (ví dụ `npm run db:init`), thêm IP máy tính **tạm thời** (Atlas cho
   đặt thời hạn tự xoá, ví dụ 6 giờ) rồi để nó tự hết hạn.

Thêm vài việc nên làm trong Atlas:

- **Database Access**: user `zenzy_api` chỉ cần quyền `readWrite` trên database `zenzy`, không cần
  "read and write to any database".
- Đổi mật khẩu user database nếu chuỗi kết nối từng bị dán vào chat, email hay file nào khác. Sau khi đổi,
  cập nhật SSM `/zenzy/prod/MONGODB_URI` rồi chạy lại `deploy.ps1`.

## 2. `PUT /me/guardian-consent`: người dùng tự xác nhận

API này **có trong spec**: trang 37, mục NFR-20, "Record parental consent for users under 16". Hiện tại
chính người dùng dưới 16 tuổi bấm "Tôi là phụ huynh và đồng ý" là xong, nên thực chất không có phụ huynh
nào xác nhận. Ngày sinh cũng do người dùng tự khai.

Spec ghi rõ đây là việc còn bỏ ngỏ: "verify the exact legal requirement (Decree 13/2023/ND-CP)". Khi làm
thật, có thể:

- gửi email xác nhận tới địa chỉ của phụ huynh (giống mã 6 số khi đăng ký), hoặc
- để admin duyệt thủ công.

Không gấp với bản demo.

## 3. Thu thập dữ liệu hàng loạt (scraping): đã làm A+B+C+E

Đã sửa:

- Tìm người dùng: phải gõ ít nhất 3 ký tự, trả tối đa 10 người, không trả bio. Cài đặt "Cho phép người khác
  tìm thấy tôi" (màn Quyền riêng tư vị trí): tắt thì chỉ tìm thấy khi gõ đúng toàn bộ username.
- Giới hạn tần suất theo tài khoản và IP (đếm trong MongoDB, collection `rate_counters`), trả 429 `RATE_LIMITED`.
- Toạ độ bài viết làm tròn khoảng 100 m với người không phải bạn bè của tác giả.
- Tâm tìm kiếm bản đồ / NEARBY / sự kiện nhảy xa hơn 50 km trong 10 phút quá 5 lần/giờ thì trả 429 `LOCATION_JUMP`.
- Xem hồ sơ của hơn 60 người lạ trong 1 giờ: tạm dừng xem hồ sơ, tìm kiếm, bản tin, bản đồ 60 phút và gửi email
  cho admin (`ADMIN_ALERT_EMAIL`).

Còn lại, chưa làm:

- `GET /users/{id}` vẫn đoán được id (ObjectId có phần tăng dần); giới hạn trên làm việc dò id chậm và bị phát hiện,
  nhưng chưa chặn hẳn. Hồ sơ người lạ vẫn hiện bio và số liệu (phương án D chưa làm).
- Giới hạn theo IP có thể làm phiền nhiều người dùng chung một mạng (ký túc xá, quán cà phê). Các con số đặt trong
  `src/*/*.controller.ts` (`@RateLimit`) và `RATE_LIMIT_SCALE`; nới ra nếu người dùng thật bị chặn.
- Ai có nhiều tài khoản vẫn chia nhỏ việc thu thập ra được; đăng ký cần xác minh email nên việc này tốn công hơn.

## 4. Chính sách khoá đăng nhập có thể bị lợi dụng

Sai 20 lần thì tài khoản phải đặt lại mật khẩu mới đăng nhập được (theo yêu cầu). Người khác biết username
của bạn cũng có thể cố tình nhập sai 20 lần để buộc bạn phải đặt lại mật khẩu. Tài khoản không có email
(tài khoản cũ) sẽ không tự mở khoá được và cần admin xoá trường `login_failures` của user đó trong database.
Nếu thấy bị lạm dụng, có thể chỉ tính các lần sai từ cùng một IP, hoặc bắt nhập mã email thay vì khoá hẳn.

## 5. Bài viết và sự kiện vẫn tự ẩn khi có 3 người báo cáo (BR-03)

Cửa hàng và người dùng đã **không** còn tự ẩn, chỉ admin mới ẩn, chặn hay khoá được. Bài viết và sự kiện
vẫn theo BR-03 của spec: 3 người báo cáo là tự ẩn chờ admin xem. Đăng ký giờ phải xác minh email nên tạo
tài khoản ảo khó hơn trước, nhưng vẫn làm được với 3 email. Nếu muốn, bỏ luôn tự ẩn cho bài viết và sự
kiện (sửa `moderation.service.ts`, hàm `report`).

## 6. App cũ không đăng ký được nữa

Từ bản này, đăng ký có 2 bước (gửi mã → nhập mã). APK hoặc bản web cũ sẽ báo lỗi khi đăng ký, còn đăng
nhập vẫn chạy bình thường. Sau khi deploy server phải deploy luôn web và APK mới (`deploy-site.ps1`) và nhắn
người đang dùng thử tải lại APK.

## 7. Giới hạn của Gmail SMTP

Email (mã đăng ký, mã quên mật khẩu, cảnh báo admin) gửi bằng code (nodemailer) qua Gmail SMTP với App
Password, **miễn phí**, giới hạn khoảng **500 email/ngày**. Quá mức đó Gmail tạm chặn gửi khoảng 24 giờ.
Khi người dùng nhiều lên, chuyển sang Amazon SES (khoảng 0,10 USD/1.000 email) hoặc Brevo (miễn phí
300 email/ngày): chỉ cần đổi `SMTP_HOST`, `SMTP_USER`, `SMTP_PASS` trong SSM, không phải sửa code.

## 8. Mật khẩu admin

Mật khẩu admin không được lưu trong git hay SSM, chỉ mã băm bcrypt nằm trong database. Nên dùng mật khẩu
không suy ra được từ username hoặc ngày sinh, vì trang `/admin/` mở công khai trên Internet. Đổi bằng cách
chạy lại `deploy/aws/setup-admin.ps1`.
