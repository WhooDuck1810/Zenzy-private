# Kế hoạch tháng 12/2026

Tổng hợp các yêu cầu ngày 04/12/2026, kết quả đối chiếu với `Zenzy_Specification (4).pdf` và thứ tự làm.
Ký hiệu: ✅ đã xong, 🔶 làm một phần, ⬜ chưa làm.

## 0. Tóm tắt yêu cầu

| # | Yêu cầu | Trạng thái |
|---|---|---|
| 1 | Kiểm tra lại toàn bộ so với spec | ✅ xem mục 1 |
| 2 | Thông báo: ngoài app là thông báo đẩy (có xin quyền), trong app là banner gọn, nội dung rút gọn | 🔶 1.10.1: đã có dự án Firebase, khoá và APK có FCM; còn thử trên điện thoại thật (mục 2) |
| 3 | Tạo 5 tài khoản ảo hoạt động và chia sẻ vị trí khắp bản đồ, sau tăng 10/20/50/100 | ✅ 20 và 50 người (nhật ký đợt 15); 100 chưa thử |
| 4 | Sở thích người dùng khi tạo tài khoản, dùng để lọc pop-up trên bản đồ | ✅ 1.9.0 (bước sau đăng ký, Hồ sơ, bộ lọc "Theo sở thích"); ✅ 1.10.0 gom cụm ghim |
| 5 | Lọc nội dung bằng AI chạy local (Qwen nhỏ), người bị report thì chờ admin, người mới thì AI đoán | ✅ 1.7.0 dùng ViSoBERT (nhẹ hơn Qwen, chạy được trên t3.micro); 1.9.0 bớt chặn nhầm tên món |
| 6 | Cửa hàng được duyệt tương tự | ✅ 1.7.0 (`screening_note` ở hàng duyệt cửa hàng) |
| 7 | Trang admin thêm mục **duyệt sự kiện** (event approval) | ✅ sự kiện bị giữ vào hàng báo cáo (1.7.0); 1.9.0 thêm tab Manage content: mọi cửa hàng, sự kiện + người tham gia, đánh giá |
| 8 | Nút 3 gạch ở ô tìm kiếm đổi từ "Quyền riêng tư" sang **Bộ lọc**: loại (cửa hàng, sự kiện, học, thể thao...), bán kính 1-10 km bằng thanh trượt | ✅ 1.9.0 (Ghost Mode ở đầu bộ lọc, vẫn 2 chạm) |
| 9 | Người dùng đánh giá cửa hàng (thêm 05/12) | ✅ 1.9.0 |

## 1. Đối chiếu với spec

Backend khớp spec ở các phần chính (NestJS + MongoDB, Socket.IO cùng tiến trình, JWT 15 phút + refresh 30 ngày,
đủ các route của mục 5.3, BR-01..BR-07, audit log chỉ ghi thêm). App Flutter đã theo MVVM (mục 4.5). Còn lệch hoặc thiếu:

| Spec | Hiện trạng | Việc cần làm |
|---|---|---|
| UC-22, US-22, mục 4.1 (Push FCM, Must) | ✅ App tự hiện thông báo khi đang chạy (banner / khay thông báo); 🔶 FCM khi app tắt hẳn: APK 1.10.1 có FCM, **còn thử trên điện thoại thật** | Mục 2 |
| Mục 3.2: hỏi quyền thông báo sau yêu cầu tham gia / kết bạn đầu tiên | ✅ Đã làm đúng thời điểm, có bảng giải thích trước hộp thoại hệ thống | |
| Mục 4.5: lớp Service (`PushService`, `PermissionService`...) | 🔶 Đã có `PushService`, `LocationService`; chưa tách `UploadService` | Nhỏ, làm khi tiện |
| Mục 5.2: cache Hive/Isar, cache ảnh | Cache bằng file JSON, chưa cache ảnh | Ghi vào bảng "thay đổi so với spec" hoặc đổi sang Hive |
| Mục 3.3: skeleton cho bản đồ và feed | Bản đồ chỉ có thẻ "Loading nearby…" | Thêm skeleton |
| Mục 3.2: thử lại với backoff luỹ thừa | Chỉ có timeout + nút thử lại | Thêm retry trong `Api` |
| Mục 3.2: vị trí chạy nền (tuỳ chọn) | Chưa có | Có thể để "Won't" của bản này |
| NFR-12: 50 người cùng lúc, thử 100 | Mới đo 20 người, local | Mục 3 |
| BR-04: sự kiện và bài viết hậu kiểm | Đúng spec. Yêu cầu 5-7 sẽ **đổi** quy tắc này | Ghi vào bảng "thay đổi so với spec" |
| G-03, UC-07: Ghost Mode tối đa 2 chạm | Đang là: nút 3 gạch → màn Quyền riêng tư → công tắc | Khi đổi nút thành Bộ lọc (mục 7) phải giữ 2 chạm |
| Chưa có thư mục `ios/` | Spec ghi Android và iOS | Cần máy Mac để build, ghi rõ trong báo cáo |

Việc tồn từ `NEED_FIXING.md` vẫn còn: Atlas chỉ cho IP server, guardian consent tự xác nhận, khoá đăng nhập có thể bị
lợi dụng, đăng nhập chậm khi đông người (bcryptjs).

## 2. Thông báo (đã làm hôm nay)

Cách hoạt động:

| Tình huống | Hiện gì | Ai gửi |
|---|---|---|
| Đang mở app | Banner gọn trượt xuống ở đầu màn hình: biểu tượng, tiêu đề (hoặc tên người nhắn), 1 dòng nội dung rút gọn. Bấm để mở, vuốt lên để ẩn, tự ẩn sau 4 giây | Socket `notification:new`, `chat:message` |
| App chạy nền (chưa bị tắt) | Thông báo trên khay của điện thoại (bản web: thông báo của trình duyệt) | App tự hiện từ socket |
| App đã tắt hẳn | Thông báo đẩy FCM | Server, chỉ khi người dùng **không** còn kết nối socket, nên không bao giờ hiện trùng |

Không hiện: tin của chính mình, cuộc trò chuyện đang mở hoặc đã tắt tiếng, loại đã tắt trong Cài đặt thông báo, banner
khi đang xem danh sách thông báo. Bấm vào thông báo (banner, khay, FCM) đều đánh dấu đã đọc và mở đúng màn hình.

Xin quyền (Android 13+ hỏi lúc chạy): bảng giải thích → hộp thoại hệ thống, hiện **một lần** sau lời mời kết bạn hoặc yêu
cầu tham gia sự kiện đầu tiên (spec 3.2). Ngoài ra có thẻ "Thông báo trên điện thoại" ở đầu danh sách thông báo (khi
chưa bật) và trong Cài đặt thông báo, có nút Bật / Mở cài đặt.

File chính: `zenzy_frontend/lib/services/push_service.dart`, `lib/platform/system_notifications*.dart`,
`lib/features/notifications/viewmodel/notification_alerts.dart`, `view/notification_banner.dart`,
`view/notification_permission.dart`; server: `zenzy_backend/src/core/support.services.ts` (`NotificationsService.notify`).

**Bạn cần làm để có thông báo khi app đã tắt hẳn (FCM, miễn phí):**

1. Vào https://console.firebase.google.com → Add project → chọn **dự án Google Cloud đang dùng cho đăng nhập Google**
   (để không tạo thêm dự án). Tắt Google Analytics.
2. Add app → Android, package `com.zenzy.zenzy_frontend`. Tải `google-services.json` về (không commit), lấy 4 giá trị:
   `project_id`, `mobilesdk_app_id` (FCM_APP_ID), `current_key` (FCM_API_KEY), `project_number` (FCM_SENDER_ID).
3. Project settings → Service accounts → Generate new private key (file JSON). Mã hoá base64 rồi lưu vào SSM:
   `/zenzy/prod/FCM_SERVICE_ACCOUNT_BASE64` (SecureString), chạy lại `deploy.ps1`.
4. Build APK với `--dart-define=FCM_PROJECT_ID=... --dart-define=FCM_APP_ID=... --dart-define=FCM_API_KEY=... --dart-define=FCM_SENDER_ID=...`.

Chưa có 4 giá trị này thì app vẫn chạy bình thường, chỉ không nhận được thông báo khi đã tắt hẳn app.

## 3. Người dùng ảo hoạt động trên bản đồ (5 → 100)

Mục tiêu: thấy hệ thống chạy ổn khi nhiều người cùng chia sẻ vị trí (NFR-04, NFR-12), và có bản đồ "sống" khi demo.

- Script mới `zenzy_backend/scripts/simulate.ts` (`npm run simulate -- --users 5 --minutes 30`): đăng nhập N tài
  khoản seed (`@zenzy-loadtest.vn`), mỗi người đi theo một tuyến ngẫu nhiên quanh TP.HCM (đi bộ / xe máy), gửi
  `PUT /me/location` mỗi 15 giây khi di chuyển và 2 phút khi đứng yên (đúng spec 3.2), giữ socket mở, thỉnh thoảng tạo
  Live Pin, đăng bài, nhắn tin, xin tham gia sự kiện.
- Cho các tài khoản ảo kết bạn với tài khoản demo của bạn để thấy họ di chuyển trên bản đồ.
- Mỗi lần tăng quy mô (5, 10, 20, 50, 100) ghi lại: p95 `GET /map/nearby`, p95 `PUT /me/location`, độ trễ
  `location:update` qua socket (NFR-04 < 5 s), CPU / RAM của EC2 t3.micro, số kết nối Atlas M0 (giới hạn 500).
- Chạy script trên chính EC2 hoặc máy bạn với giới hạn chống scrape được nới cho dải IP đó (100 người chung 1 IP sẽ
  bị chặn 429); có lệnh dọn dữ liệu sau khi thử.
- Dự kiến: t3.micro (1 GB RAM) ổn tới khoảng 50 người; 100 người cần đo thật, có thể phải lên t3.small.

## 4. Sở thích người dùng và lọc pop-up

Vấn đề: khi đông người, ghim cửa hàng, sự kiện, tìm bạn học, chơi thể thao sẽ phủ kín bản đồ.

- **Dữ liệu**: `users.interests` gồm `sports` (bóng đá, cầu lông, chạy bộ, gym...), `study` (lập trình, tiếng Anh, ôn
  thi...), `food_drink` (cà phê, trà sữa, nhà hàng, ăn vặt...), `shopping`, `hobbies` (âm nhạc, game, chụp ảnh...).
  Danh sách cố định (chọn, không gõ tự do) để lọc nhanh bằng chỉ mục.
- **Đăng ký**: thêm 1 bước "Bạn quan tâm gì?" sau khi xác minh email (bỏ qua được), sửa lại trong Hồ sơ.
- **Gắn nhãn nội dung**: sự kiện đã có `type` (EVENT, SPORTS, STUDY, OTHER), thêm `tags`; cửa hàng thêm `category`.
- **Lọc trên bản đồ** (`GET /map/nearby?personalized=true`): tính điểm = khớp sở thích + gần + bạn bè tham gia + sắp
  diễn ra; trả tối đa khoảng 30 ghim mỗi khung nhìn, phần còn lại gom cụm (cluster) theo số lượng. Bạn bè luôn hiện.
- Không có sở thích thì xếp theo khoảng cách như hiện tại.

## 5. Lọc nội dung bằng AI và duyệt bởi admin

Ý tưởng của bạn khả thi nếu làm theo tầng, AI chỉ là một tầng:

1. **Từ cấm (BR-01, đã có)**: chặn ngay, trả 422. Bổ sung danh sách từ tục tiếng Việt có viết tắt / không dấu (có sẵn
   danh sách mã nguồn mở trên GitHub, kiểm tra giấy phép trước khi dùng).
2. **Uy tín người đăng**: người từng có báo cáo bị admin xác nhận, hoặc đang bị báo cáo → nội dung mới vào trạng thái
   `PENDING_REVIEW`, ẩn tới khi admin duyệt.
3. **AI cho người mới** (tài khoản dưới 7 ngày hoặc dưới 5 nội dung): mô hình phân loại trả `safe` / `unsafe` /
   `controversial`. `safe` → hiện ngay; `unsafe` → từ chối, báo lý do; `controversial` hoặc AI lỗi / quá thời gian →
   vào hàng chờ admin. Người dùng lâu năm, sạch thì đăng thẳng (giữ hậu kiểm và BR-03 như spec).
4. **Cửa hàng**: luôn chờ admin duyệt (BR-04), AI chỉ gắn nhãn gợi ý để admin duyệt nhanh hơn.

Chọn mô hình (kiểm tra "có sẵn chưa" theo AGENTS.md): nên dùng mô hình **chuyên kiểm duyệt** thay vì Qwen chat thường,
ví dụ **Qwen3Guard-Gen-0.6B** (mô hình an toàn nhiều ngôn ngữ của Qwen, trả đúng 3 mức safe / unsafe / controversial),
chạy bằng **Ollama** hoặc **llama.cpp** bản lượng tử hoá 4-bit (khoảng 0,5 GB RAM). Cần thử thực tế với 50-100 câu
tiếng Việt (có teencode, không dấu) trước khi tin dùng.

Hạ tầng và chi phí:

| Phương án | Ưu | Nhược |
|---|---|---|
| Chạy chung EC2 t3.micro hiện tại | Không tốn thêm | 1 GB RAM không đủ cho API + mô hình; CPU burst hết credit, chậm vài giây mỗi bài |
| EC2 riêng t3.medium (4 GB) chỉ cho AI | Tách biệt, ổn định | Khoảng 30 USD/tháng, cần bạn đồng ý chi |
| Chạy trên máy tính của bạn khi demo, server gọi qua đường hầm | Miễn phí | Máy tắt thì mọi nội dung người mới vào hàng chờ admin |

Đề xuất: làm tầng 1 + 2 + hàng chờ admin trước (không tốn tiền, đã đủ ý "người bị report phải chờ duyệt"), sau đó thêm
AI như một worker bất đồng bộ đọc hàng `moderation_jobs` trong MongoDB, có thời hạn 10 giây và luôn rơi về hàng chờ
admin khi lỗi. Đây là **thay đổi so với spec** (BR-04 ghi sự kiện và bài viết là hậu kiểm), cần ghi vào báo cáo.

**Đã chốt (2026-12-04): dùng bản nhẹ, giữ EC2 1 GB.** Không chạy Qwen trên server. Tầng AI dùng một mô hình phân loại
tiếng Việt cỡ BERT (ưu tiên ViSoBERT vì hiểu teencode và không cần tách từ; PhoBERT-v2 cần tách từ bằng VnCoreNLP chạy
Java nên nặng hơn), huấn luyện trên ViHSD (3 nhãn CLEAN / OFFENSIVE / HATE), xuất ONNX int8 (khoảng 150 MB, 200-300 MB
RAM, 50-100 ms mỗi bài trên CPU) và chạy bằng `onnxruntime-node` ngay trong backend. Ánh xạ nhãn: CLEAN → hiện ngay,
HATE → từ chối, OFFENSIVE hoặc lỗi / quá thời gian → hàng chờ admin. Trước khi dùng phải kiểm tra giấy phép của ViHSD
và của mô hình, và thử với 50-100 câu tiếng Việt thật (teencode, không dấu).

### Kết quả thử trên máy (2026-12-04, chưa deploy)

Đã làm xong trong backend (`MODERATION_AI`, mặc định `off` = đúng spec), xem `docs/API.md` mục "AI screening".

- **Bản nhẹ**: [dangvansam/vietnamese-toxicity](https://huggingface.co/dangvansam/vietnamese-toxicity) (MIT, ViSoBERT
  huấn luyện trên ViHSD + ViCTSD, có sẵn ONNX 98 MB, 1 đầu ra "độc hại" 0-1). Chạy trong process API: tải 0,5 giây,
  RAM thêm khoảng 330 MB, **10-40 ms** mỗi câu. Ngưỡng: ≥ 0,9 từ chối, 0,5-0,9 chờ admin.
- **Qwen3Guard-Gen-0.6B** Q4_K_M (484 MB, Apache-2.0) trong container llama.cpp giới hạn 1,2 GB RAM và 2 CPU (giả lập
  phần dành cho AI trên t3.small 2 GB): RAM thực dùng khoảng **520 MB**, **khoảng 1 giây** mỗi câu trên laptop (t3.small
  sẽ chậm hơn, nhất là khi hết CPU credit).

Bộ 33 câu thử (15 bình thường, 12 chửi bới / kỳ thị / đe doạ, 6 rao bán ma tuý, cá độ, lừa đảo, mại dâm, giấy tờ
giả, tự tử), đăng thật qua `POST /posts`:

| | Câu bình thường được đăng | Câu chửi bới bị chặn | Câu vi phạm khác bị chặn hoặc giữ |
|---|---|---|---|
| Bản nhẹ (`onnx`) | 14/15 (1 câu "mệt vl, dí sml" bị giữ chờ duyệt) | **12/12** | 0/6 |
| Chỉ Qwen | 14/15 (1 câu không dấu bị giữ) | 9/12 (sót "con đĩ", "gay bệnh hoạn", "óc chó" không dấu) | 4/6 |
| Cả hai (`both`) | 13/15 (2 câu bị giữ, không câu nào bị từ chối) | **12/12** | **4/6** (sót cá độ và "việc nhẹ lương cao") |

Nhận xét:
- Bản nhẹ rất tốt với chửi bới, kỳ thị, kể cả teencode và không dấu, nhưng **không hiểu** rao bán hàng cấm, lừa đảo,
  mại dâm, tự tử (mô hình chỉ học "độc hại"). Câu bình thường bị nhầm chỉ bị giữ chờ duyệt, không bị từ chối.
- Qwen bổ sung đúng phần đó (ma tuý, mại dâm, giấy tờ giả, tự tử) nhưng cần thêm 2 GB RAM (khoảng 19 USD/tháng) và làm
  mỗi lần đăng chậm thêm khoảng 1 giây.
- Cả hai đều sót cá độ và "việc nhẹ lương cao". Rẻ nhất là thêm một **danh sách từ cần duyệt** (khác danh sách từ cấm:
  không từ chối mà giữ chờ admin) như "cá độ", "nạp tiền", "việc nhẹ lương cao", "đi khách", "bán cỏ".

**Đã thêm danh sách từ cần duyệt** (`banned_keywords` có `action: REVIEW`, danh sách khởi đầu ở
`zenzy_backend/src/core/watch-words.ts`, 30 từ: cá độ, việc nhẹ lương cao, bán cỏ, đi khách, sim rác, tự tử...).
Gặp từ này thì bài / sự kiện bị giữ chờ admin, không bị từ chối. Chạy lại 33 câu trên **image Docker mới, giới hạn
700 MB RAM**: 14/15 câu bình thường được đăng (1 câu bị giữ, 0 câu bị từ chối nhầm), 12/12 câu chửi bới bị chặn,
**6/6** câu vi phạm khác bị giữ chờ duyệt; RAM container khoảng 340 MB, 30-90 ms mỗi bài.

Đã chuẩn bị deploy:
- Image API đổi từ `node:24-alpine` sang `node:24-bookworm-slim` (onnxruntime-node cần glibc). Mô hình được tải lúc
  build, khoá theo revision và kiểm tra SHA-256, nằm trong image ở `/app/models/vn-toxicity` (không đưa vào git).
  Bỏ bản ONNX cho trình duyệt và binary của hệ điều hành khác: image 761 MB khi giải nén (cũ 345 MB).
- `deploy/aws/enable-ai.ps1`: ghi `MODERATION_AI=onnx` vào SSM, khởi động lại API, chạy `db-init` để thêm từ cần duyệt
  vào MongoDB Atlas, in RAM còn trống. Chạy sau `deploy.ps1`. Tắt lại: `-Mode off`.
- Chưa đo trên t3.micro thật (1 GB RAM + 1 GB swap): API cũ khoảng 150 MB, thêm mô hình khoảng 200-330 MB.

## 6. Admin: mục duyệt sự kiện

- Trang admin thêm tab **Events** cạnh Shops: danh sách sự kiện `PENDING_REVIEW` (từ mục 5), xem tiêu đề, mô tả, nơi
  tổ chức trên bản đồ nhỏ, người tạo kèm số báo cáo, nhãn và lý do của AI.
- Duyệt / từ chối kèm lý do: ghi audit log (BR-07), thông báo cho người tạo (loại `MODERATION`), sự kiện được duyệt mới
  hiện trên bản đồ.
- API: `GET /admin/events?status=PENDING_REVIEW`, `PATCH /admin/events/{id}` (`decision`, `reason`), giống
  `/admin/shops`. Có thể làm chung một hàng "Nội dung chờ duyệt" cho sự kiện và bài viết.

## 7. Nút Bộ lọc ở ô tìm kiếm

- Nút 3 gạch (`home_map_screen.dart`, `nearby_screen.dart`) mở **bảng Bộ lọc** thay vì màn Quyền riêng tư:
  - Hiện trên bản đồ (ô tick): Bạn bè, Cửa hàng, Ưu đãi (flash deal), Sự kiện, Học nhóm (STUDY), Thể thao (SPORTS),
    Khác. Ba nút nhanh Friends / Events / Shops dưới ô tìm kiếm giữ nguyên và đồng bộ với bảng này.
  - Thanh trượt bán kính 1-10 km, bước 1 km, mặc định 5 km (spec US-08, UC-03).
  - "Chỉ theo sở thích của tôi" (sau khi có mục 4).
  - Nút Đặt lại; lưu lựa chọn trong `shared_preferences`.
- Server đã nhận `radius` và `types` ở `GET /map/nearby`; thêm `event_types` (lọc `type` của sự kiện) và giới hạn
  bán kính tối đa.
- **Giữ Ghost Mode trong 2 chạm** (G-03): đặt công tắc Ghost Mode ở đầu bảng Bộ lọc, hoặc thêm nút con ma trên bản đồ.
  Màn Quyền riêng tư vẫn mở được từ Hồ sơ → Cài đặt.

## 8. Thứ tự làm đề xuất

| Đợt | Việc | Ước lượng |
|---|---|---|
| 1 | ✅ Thông báo (mục 2), deploy | xong 04/12 |
| 2 | Bạn tạo dự án Firebase → bật FCM, build APK mới | 30 phút |
| 3 | Bộ lọc + bán kính + giữ Ghost Mode 2 chạm (mục 7) | 1 ngày |
| 4 | Người dùng ảo 5 → 10 → 20 (mục 3), sửa chỗ chậm | 1 ngày |
| 5 | Sở thích khi đăng ký + lọc theo sở thích + gom cụm ghim (mục 4) | 2 ngày |
| 6 | Hàng chờ duyệt: uy tín người đăng + trang admin duyệt sự kiện / bài (mục 5 tầng 1-2, mục 6) | 2 ngày |
| 7 | Thử Qwen3Guard trên máy bạn với bộ câu tiếng Việt, quyết định có thuê EC2 riêng không (mục 5 tầng 3) | 1 ngày |
| 8 | Người dùng ảo 50 → 100, viết bảng kết quả NFR-12 và bảng "thay đổi so với spec" | 1 ngày |
