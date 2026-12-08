# Các phiên bản của Zenzy

Đánh số theo [Semantic Versioning](https://semver.org/lang/vi/) `MAJOR.MINOR.PATCH`:

- **MAJOR** (`1.0.0` → `2.0.0`): thay đổi lớn, làm lại cả ứng dụng hoặc đổi API theo cách app cũ không dùng được nữa.
- **MINOR** (`1.5.0` → `1.6.0`): thêm tính năng mới, hoặc một thay đổi lớn mà app cũ vẫn chạy được.
- **PATCH** (`1.5.0` → `1.5.1`): sửa lỗi, chỉnh nhỏ, cập nhật tài liệu hoặc nhật ký.

Mỗi bản có một tag `vX.Y.Z` trên GitHub, và tiêu đề commit bắt đầu bằng số bản đó. Số bản của app nằm ở
`zenzy_frontend/pubspec.yaml` (`1.14.0+11400`: số sau dấu `+` là mã bản Android, tính bằng
`MAJOR*10000 + MINOR*100 + PATCH`, luôn tăng), của server ở `zenzy_backend/package.json` và `docs/openapi.yaml`.

## 1.14.0 (2026-12-08)
**Chủ quán tự chọn chủ đề** (tối đa 3) khi tạo hoặc sửa cửa hàng; lựa chọn này thay cho phần server đoán từ tên, mô tả và
thực đơn, dùng cho bộ lọc sở thích và biểu tượng của quán. Chưa chọn thì server vẫn đoán. "Cửa hàng của tôi" nhắc khi quán
chưa có chủ đề nào, và tải lại sau khi sửa. Phần đoán nhận thêm phở bò, phở gà, cơm gà, bánh xèo, gỏi cuốn, tiệm kem, chè
thập cẩm, hiệu sách...
API: `topics` ở `POST /shops`, `PATCH /shops/{id}` và chi tiết cửa hàng. Cần deploy server 1.14.0 trước khi phát hành app
này; app cũ vẫn chạy.

## 1.13.0 (2026-12-08)
**Gợi ý lọc khi bản đồ đông**: có từ 20 cửa hàng và sự kiện trở lên quanh đó thì bản đồ hiện thẻ "Quanh đây có N quán và
kèo" với nút "Bật lọc" (chỉ xem chỗ hợp sở thích) và "Để sau". Ai chưa chọn sở thích thì được mời chọn. App không tự bật
lọc; chọn nút nào thì thẻ cũng nghỉ 7 ngày. Chỉ thay đổi app, server giữ 1.11.0.

## 1.12.0 (2026-12-08)
Làm nốt các điểm trong `DANH_GIA_GIAO_DIEN.md`. **Biểu tượng theo chủ đề**: sự kiện theo môn (chạy bộ, cầu lông, tiếng
Anh...), cửa hàng theo món, món trong thực đơn theo tên (không đoán được thì chữ cái đầu). **Logo mới**: ghim bản đồ có
chữ Z, ở màn chào, đăng nhập, icon app, web và thanh thông báo. **Mặc định tiếng Việt** kể cả khi máy để tiếng Anh (đổi ở
màn chào hoặc Cài đặt), giọng văn gần gũi hơn, tên đường theo tiếng Việt, chữ nhỏ nhất 12 px (nhãn ghim và thanh dưới
11 px). **Bản đồ**: sự kiện đang diễn ra có vòng sáng và số người, quán có ưu đãi viền đỏ với nhãn "-25%", chip ghi số
lượng. **Tìm kiếm**: một hàng chip lọc, khoảng cách mở sheet, gợi ý tìm nhanh; chạm hàng mở chi tiết, nút ghim mở bản đồ.
Bản đồ thu nhỏ ở trang sự kiện, form sự kiện và trang bài viết. Hồ sơ hiện ai đang thấy vị trí và sự kiện sắp tới. "Huỷ sự
kiện" chuyển vào menu ⋯. Sửa lỗi bảng chọn vẫn mở khi quay lại từ màn vừa mở. Chỉ thay đổi app, server giữ 1.11.0.

## 1.11.0 (2026-12-07)
**Ảnh trên ghim bản đồ**: ghim cửa hàng (ô vuông bo góc) và ghim sự kiện (hình tròn) hiện ảnh của chính nó; chưa có ảnh
thì hiện biểu tượng, sự kiện có màu theo loại. **Ảnh sự kiện**: thêm, đổi, bỏ ảnh ở form tạo/sửa. App tải kèm một bản
nhỏ khoảng 10 KB để ghim không phải tải ảnh lớn. **Bản đồ màu riêng** thay nền xám. **Check-in** có thẻ địa điểm và nút
"Đi cùng"; trang cửa hàng có "Chỉ đường" và "Rủ bạn" (mở chat với lời nhắn soạn sẵn). Tìm kiếm gợi ý những nơi gần bạn
khi chưa gõ gì. Sửa icon Thích, độ tương phản màu chữ/nút/viền ô nhập, toạ độ thô ở form sự kiện. Khung chờ khi bản đồ
đang tải, tự thử lại khi mạng chập chờn, ảnh được lưu trên máy (Android).
API: `cover_url`, `thumb_url` cho sự kiện, `thumb_url` cho cửa hàng, mục đích tải lên `EVENT_IMAGE`. Cần deploy server
1.11.0 trước khi phát hành app này; app cũ vẫn chạy.

## 1.10.1 (2026-12-07)
**Thông báo đẩy khi app đã tắt** (FCM): APK được build kèm cấu hình Firebase, server có khoá để gửi. Cần cài APK mới và
cho phép thông báo. Chỉ Android; code app và server không đổi.

## 1.10.0 (2026-12-05)
**Gom nhóm ghim trên bản đồ**: cửa hàng và sự kiện nằm sát nhau trên màn hình (dưới 52 px) được gom thành một vòng tròn
có số, viền theo loại nhiều nhất và chấm màu khi có cả hai loại. Chạm vào vòng thì bản đồ phóng tới vừa đủ để tách nhóm.
Từ mức zoom 17 không gom nữa; các ghim trùng một chỗ (cùng toà nhà) được xếp quanh một vòng tròn nhỏ để không che nhau.
Bạn bè, sự kiện đang diễn ra và ghim đang chọn luôn hiện riêng. Chỉ thay đổi app, server giữ 1.9.0.

## 1.9.0 (2026-12-05)
**Đánh giá cửa hàng**: 1–5 sao kèm nhận xét, mỗi người một đánh giá cho mỗi quán (sửa, xoá được). Trang cửa hàng có
điểm trung bình, biểu đồ theo số sao và danh sách đánh giá; thẻ cửa hàng trên bản đồ ghi số sao. Nhận xét được lọc như
bài đăng (từ cấm, AI): câu chửi bị từ chối, câu đáng ngờ chờ admin duyệt. Chủ quán được báo khi có đánh giá mới.
**Sở thích**: chọn sau khi đăng ký (bỏ qua được), sửa ở Hồ sơ hoặc Cài đặt; 28 sở thích trong 4 nhóm. **Bộ lọc bản đồ**
thay nút 3 gạch (trước là Quyền riêng tư): Ghost Mode ở trên cùng (vẫn 2 chạm), bạn bè / sự kiện / cửa hàng, loại sự
kiện, chỉ quán có ưu đãi, "Theo sở thích của tôi", khoảng cách 1–10 km; bộ lọc được nhớ giữa các lần mở app.
**Trang admin** có tab "Manage content": mọi cửa hàng (điểm, số đánh giá, báo cáo), mọi sự kiện kèm danh sách người
tham gia, và hàng chờ duyệt đánh giá; ẩn, hiện lại, gỡ kèm lý do gửi chủ nội dung. AI bớt chặn nhầm tên món như
"phá lấu", "lòng heo", "dồi trường". API mới: `GET/PUT/DELETE /shops/{id}/reviews…`, `/admin/content/…`,
`interests` ở `PATCH /me`, `personalized` ở `GET /map/nearby`.

## 1.8.2 (2026-12-05)
Tìm kiếm không cần gõ dấu: "ca phe", "cafe" hay "cà phê" đều ra "Cà Phê..." (cả tên, địa chỉ cửa hàng, tên sự kiện
và ô lọc danh sách bạn bè). Chạm kết quả tìm kiếm hoặc "Xem trên bản đồ" ở chi tiết cửa hàng/sự kiện thì bản đồ bay
đúng tới điểm đó (trước đây màn bản đồ cũ nằm dưới lấy mất điểm). CI chạy lại xanh (bỏ tải CUDA của onnxruntime).
Đánh giá giao diện trong `DANH_GIA_GIAO_DIEN.md`.

## 1.8.1 (2026-12-04)
Ghim cửa hàng, sự kiện nằm đúng trên mặt đất khi nghiêng bản đồ 3D (chiếu phối cảnh như MapLibre). Trang tải ghi bản
đang tải và mục "Có gì mới"; `deploy-site.ps1` dừng nếu trang chưa có ghi chú cho bản trong pubspec.

## 1.8.0 (2026-12-04)
Bộ lọc ở màn Tìm kiếm: loại sự kiện (thể thao, học tập, sự kiện, khác), cửa hàng đang có ưu đãi, thanh trượt khoảng cách
1-20 km; có bộ lọc thì không cần gõ chữ. `GET /search` nhận `event_types`, `deals_only`, `radius` và cho bỏ trống `q`.
Script `live-demo` (giả lập 20-50 người dùng chia sẻ vị trí), `demo-content` (thêm cửa hàng, flash deal 30 ngày, sự kiện)
và `live-demo-friends.ps1` (kết bạn demo với mọi tài khoản thật, duyệt cửa hàng demo, dọn dẹp).

## 1.7.0 (2026-12-04)
Lọc nội dung bằng AI (bật bằng `MODERATION_AI=onnx`): mô hình ViSoBERT tiếng Việt chặn câu chửi bới, kỳ thị; nội dung
đáng ngờ, có từ cần duyệt (cá độ, lừa đảo, ma tuý...) hoặc của người đang bị báo cáo thì bị giữ chờ admin duyệt.
Image API chuyển sang Debian slim và có sẵn mô hình; script `enable-ai.ps1` để bật trên AWS.

## 1.6.0 (2026-12-04)
Thông báo trong app dạng banner gọn, thông báo đẩy trên điện thoại (có xin quyền), kế hoạch tháng 12.

## 1.5.x (2026-11-21 → 2026-12-04)
- 1.5.5: tài liệu: ảnh phục vụ thẳng từ S3, không qua CloudFront.
- 1.5.4: hoàn thành PDF code review (62 trang) và script dựng PDF.
- 1.5.3: nhật ký, bản nháp PDF code review.
- 1.5.2: seed production với dữ liệu demo 20 người dùng, chỉ duyệt các shop seed.
- 1.5.1: script seed 20 người dùng và đo thời gian phản hồi.
- **1.5.0**: sửa xoá tài khoản, khoá e-mail, kiểm tra tên người dùng ngay khi gõ.

## 1.4.x (2026-11-15)
- 1.4.7 → 1.4.9: cho phép `blob:` trong CSP web để tải ảnh lên; nhật ký deploy AWS.
- 1.4.1 → 1.4.6: chuyển dần Auth, Map, Privacy, Chat, Feed, Shops, Report và các màn còn lại sang MVVM.
- **1.4.0**: chuyển Events sang MVVM, bật CI, bắt đầu nhật ký.

## 1.3.0 (2026-11-14)
Bộ Postman cho mọi API, sửa tài liệu tìm kiếm.

## 1.2.x (2026-11-14)
- 1.2.2: server nhận Google client ID của iOS.
- 1.2.1: cấu hình workspace Postman.
- **1.2.0**: siết bảo mật đăng nhập và chống cào dữ liệu; thêm Swagger, test API đầy đủ, cài đặt một bước.

## 1.1.x (2026-11-13)
- 1.1.1: icon ứng dụng.
- **1.1.0**: quên mật khẩu, đăng nhập Google, bản web.

## 1.0.0 (2026-11-12)
Chuyển app từ Kotlin sang Flutter, dùng backend theo spec.

## 0.x (2026-11-10 → 2026-11-11)
- 0.3.2, 0.3.3: README_DUC.md; bỏ theo dõi `node_modules`.
- 0.3.0, 0.3.1: thêm giao diện, hình ảnh, cấu hình backend; sửa `.gitignore`.
- 0.2.0, 0.2.1: mockup giao diện; bản demo chỉ có giao diện.
- 0.1.0: commit đầu tiên của monorepo.
