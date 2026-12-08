# Nhật ký

Ghi lại các đợt thay đổi lớn và lý do. Mục mới nhất ở trên cùng.

## 2026-12-08 (đợt 23): chủ quán tự chọn chủ đề (1.14.0)

- Soát 20 quán demo trên máy: 8 quán không có chủ đề. Bốn quán (hoa, giặt ủi, cắt tóc, sửa xe) không thuộc sở thích nào
  trong danh sách; bốn quán (phở, kem, chè, hiệu sách) là đoán sót. Nên con số "19 quán còn 1" ở đợt 22 phần lớn là đúng,
  vì quanh đó ít quán cà phê.
- Chủ đề do chủ quán chọn **thay** phần đoán (không cộng thêm), để sửa được khi đoán sai. Tối đa 3, để không quán nào lọt
  mọi bộ lọc. Không phải duyệt lại.
- Từ khoá thêm vào là cụm khó nhầm khi bỏ dấu; không thêm "sua chua" (sửa chữa), "kem tuoi" (kém tuổi), "lau de" (lâu để).
- Đã kiểm tra: 112 test server, 399 test app, `flutter analyze` sạch; trên bản web chạy local: chọn, chặn chủ đề thứ 4,
  lưu, lời nhắc hiện rồi mất. **Chưa** thử trên điện thoại thật.

## 2026-12-08 (đợt 22): gợi ý lọc theo sở thích khi bản đồ đông (1.13.0)

- Bộ lọc "Theo sở thích của tôi" có từ 1.9.0 nhưng nằm trong sheet và tắt sẵn, nên ít người biết. Giờ bản đồ tự gợi ý khi
  đông, người dùng vẫn là người bật.
- App tính trước kết quả bằng cùng quy tắc với server (`matchesInterests`): lọc xong không còn gì, hoặc không ẩn được gì,
  thì không gợi ý. Thẻ xin quyền vị trí vẫn hiện trước.
- Đã kiểm tra: `flutter analyze` sạch, 398 test app; trên bản web chạy local, 37 chỗ còn 15 sau khi bật lọc, "Để sau" ẩn
  thẻ. **Chưa** thử trên điện thoại thật.
- **Điểm yếu còn lại**: chủ đề của quán đoán từ chữ trong tên và mô tả. Trong lần thử trên, 19 quán chỉ còn 1.

## 2026-12-08 (đợt 21): làm nốt đánh giá giao diện (1.12.0)

- **Icon theo chủ đề**: `topic_icons.dart` chọn icon từ `tags` server đã gắn sẵn, nên server không đổi. Dùng bộ Material có
  trong Flutter (bản build chỉ giữ icon được dùng, khoảng 15 KB); cầu lông, bóng bàn, trà sữa tự vẽ.
- **Lỗi sheet**: `closeSheet` dùng `maybePop`, đóng trễ một nhịp; mở màn mới ngay sau đó thì sheet không đóng nữa. Đổi sang
  `pop` ngay, có widget test. Lỗi này có ở mọi sheet mở sang màn khác, không chỉ sheet Tạo.
- **Mặc định tiếng Việt**: ai đã tự chọn ngôn ngữ trong Cài đặt thì giữ nguyên. Test chạy ở tiếng Anh
  (`test/flutter_test_config.dart`).
- **Logo**: ảnh nguồn vẽ bằng `tool/gen_icon.py`, rồi `dart run flutter_launcher_icons`.
- `deploy-site.ps1` tắt pager của AWS CLI để không dừng ở `-- More --`.
- Đã kiểm tra: `flutter analyze` sạch, 393 test app; xem trên bản web chạy local (bản đồ, tìm kiếm, sự kiện, form, bài viết,
  cửa hàng, hồ sơ, màn chào). **Chưa** thử trên điện thoại thật (icon mới, bản đồ thu nhỏ trong trang cuộn).

## 2026-12-07 (đợt 20): ảnh trên ghim, ảnh sự kiện, bản đồ màu riêng, sửa theo đánh giá giao diện (1.11.0)

- Server: sự kiện có `cover_url` và `thumb_url`, cửa hàng có thêm `thumb_url`; link ảnh phải là ảnh tải lên server mình.
  Đổi ảnh mà không gửi ảnh nhỏ thì ảnh nhỏ cũ bị bỏ, để ghim không hiện ảnh cũ. Trang admin có link ảnh của sự kiện bị báo cáo.
- App: `PlaceThumb` / `PlaceHero` (`place_visuals.dart`) dùng chung cho ghim, danh sách, tìm kiếm và trang chi tiết.
  Cửa hàng tạo trước 1.11 chưa có ảnh nhỏ nên ghim dùng ảnh bìa; chủ quán đổi ảnh bìa là có ảnh nhỏ.
- Mạng: chỉ tự thử lại (0,4 s rồi 1,2 s) khi đọc hoặc khi ghi có idempotency key; quá thời gian chờ thì báo lỗi ngay.
- Đã kiểm tra: test server 112/112, `flutter analyze` sạch, test app; xem trên bản web chạy local: ghim có ảnh, form sự
  kiện (ảnh 285 KB, ảnh nhỏ 9,5 KB), Đi cùng, Rủ bạn, tìm kiếm. **Chưa** thử trên điện thoại thật.

## 2026-12-07 (đợt 19): bật thông báo đẩy khi app đã tắt (1.10.1)

- Dự án Firebase đã tạo; `google-services.json` nằm trên máy (không commit), khoá service account nằm trong SSM.
  `deploy-site.ps1` đọc file đó khi build APK, và gọi `update.sh` trên máy chủ nên API nạp luôn khoá.
- APK từng bản được giữ ở `releases/apk/` (không commit).
- Còn lại: thử trên điện thoại thật (tắt app, gửi tin nhắn từ tài khoản khác).

## 2026-12-05 (đợt 18): gom nhóm ghim trên bản đồ (1.10.0)

- **Cách làm**: ghim là widget Flutter vẽ đè lên MapLibre (để nghiêng 3D vẫn đúng), nên gom nhóm làm trên máy, theo
  pixel màn hình ở mức zoom hiện tại (`lib/ui/map_cluster.dart`), không dùng cluster của MapLibre. Thuật toán tham lam như
  Supercluster, dùng lưới ô vuông nên vài nghìn ghim vẫn nhanh; gộp lặp lại tới khi không còn hai nhóm nào gần hơn bán
  kính (lượt đầu để lại các vòng chồng lên nhau khi thu nhỏ). Kết quả chỉ tính lại khi danh sách ghim đổi hoặc zoom qua
  một nấc 0,25, không tính mỗi khung hình khi kéo.
- **Chạm vào nhóm**: `zoomToFit` chọn mức zoom để cả nhóm vừa 70 % × 50 % khung (chừa ô tìm kiếm và thẻ dưới), ít nhất
  +1 và tối đa 17. Từ 17 không gom nữa; các ghim gần như trùng chỗ được xếp quanh vòng tròn bán kính 31 px.
- **Không gom**: bạn bè (theo kế hoạch mục 4: "Bạn bè luôn hiện"), sự kiện đang diễn ra, ghim đang được chọn.
- Đã kiểm tra: 7 test mới cho gom nhóm và zoom, app 374 test, `flutter analyze` sạch; thử trên web với dữ liệu Quận 1
  (vòng 26 → chạm → 4, 3, 6, 5, 8, 3, 3 và các ghim riêng; cửa hàng và sự kiện cùng toà nhà tách ra ở zoom 17).

## 2026-12-05 (đợt 17): đánh giá cửa hàng, sở thích, bộ lọc bản đồ, tab quản lý của admin (1.9.0)

- **Đánh giá cửa hàng** (yêu cầu mới, không có trong spec): bảng `shop_reviews` (một đánh giá cho mỗi người và mỗi quán,
  khoá duy nhất), điểm trung bình lưu sẵn trên cửa hàng (`rating_avg`, `rating_count`) và tính lại sau mỗi thay đổi.
  Nhận xét đi qua cùng bộ lọc với bài đăng: bị chặn thì 422, đáng ngờ thì `PENDING` chờ admin, chỉ tác giả thấy. Chủ quán
  không tự đánh giá được; đánh giá bị admin gỡ thì không viết lại được. Xoá tài khoản xoá luôn đánh giá và tính lại điểm.
- **Sở thích**: danh sách cố định 28 mục (4 nhóm) ở `src/core/interests.ts`, mỗi mục có từ khoá không dấu; server gắn
  `tags` cho sự kiện, cửa hàng theo chữ của chúng. Bỏ các từ ngắn dễ nhầm khi bỏ dấu ("pho" là "phố", "lau" là "lầu"...).
  `GET /map/nearby?personalized=true` chỉ giữ thứ hợp sở thích; bạn bè, sự kiện của bạn bè, của mình và quán của mình luôn
  còn, và trả `hidden_count` để app ghi "đã ẩn N".
- **Bộ lọc bản đồ**: nút 3 gạch mở sheet bộ lọc thay cho màn Quyền riêng tư; công tắc Ghost Mode nằm đầu sheet để vẫn
  là 2 chạm (G-03), có lối sang màn Quyền riêng tư đầy đủ. Bán kính và sở thích tải lại từ server; loại sự kiện và quán
  có ưu đãi lọc ngay trên máy. Bộ lọc lưu trong SharedPreferences.
- **Admin "Manage content"**: `/admin/content/shops|events|reviews` và trang web cùng tên. Ẩn / hiện lại / gỡ dùng lại
  luồng xử lý báo cáo khi có báo cáo đang mở, ghi audit log và báo cho chủ nội dung.
- **AI chặn nhầm tên món**: trước khi đưa cho ViSoBERT, các tên món như "phá lấu", "lòng heo", "dồi trường" được thay bằng
  "món ăn" (`src/core/food-terms.ts`); "Lòng heo, dồi trường" từ 0,63 xuống 0,02, còn "Đồ ngu, lòng heo" vẫn 0,99.
- Đã kiểm tra: server 111 test, app 367 test, `flutter analyze` sạch; thử trên máy: viết đánh giá, sheet bộ lọc,
  Ghost Mode, "theo sở thích" (ẩn 4/22), trang admin (tìm không dấu, duyệt đánh giá, xem người tham gia).

## 2026-12-05 (đợt 16): CI xanh lại, đánh giá giao diện, sửa hai lỗi tìm kiếm (1.8.2)

- **CI đỏ từ 1.7.0** mà không ai thấy: `npm ci` trên GitHub Actions (Linux x64) tự tải bản CUDA của `onnxruntime-node`
  và link đó trả 404; Dockerfile đã tắt việc này (`ONNXRUNTIME_NODE_INSTALL_CUDA=skip`) nhưng workflow thì chưa. Ngoài
  ra `flutter analyze` báo 3 info trong test chiếu bản đồ nghiêng. Sửa cả hai, CI xanh.
- **Đánh giá giao diện** (`DANH_GIA_GIAO_DIEN.md`): xem 12 màn với vai designer. Hai lỗi nặng được sửa ngay ở bản này;
  phần còn lại (ảnh cho sự kiện, ghim/bản đồ có nhận diện riêng, tương phản coral, icon tim gạch chéo...) xếp ưu tiên
  trong file đó.
- **Tìm không dấu**: `vietnameseRegex()` (`src/common/http.ts`) bỏ dấu từ khoá rồi đổi mỗi nguyên âm thành lớp ký tự
  gồm mọi biến thể có dấu (cả chữ hoa, cả dạng dấu tách rời NFD), `d` khớp `đ`, khoảng trắng khớp nhiều khoảng trắng,
  và "cafe"/"coffee" ↔ "ca phe". Không cần thêm trường hay index: tìm kiếm vốn là regex không neo nên không dùng index.
- **Bản đồ không bay tới kết quả tìm kiếm**: `showOnMap` đặt `mapFocus` rồi `Nav.tab` thay cả ngăn xếp bằng màn bản
  đồ mới. Màn bản đồ cũ (nằm dưới Tìm kiếm) nghe thấy trước, gọi camera của chính nó rồi xoá `mapFocus`, nên màn mới
  không còn gì để căn. Giờ `takeMapFocus` chỉ lấy điểm khi màn đó đang hiện trên cùng (`ModalRoute.isCurrentOf`).
  Lỗi này ảnh hưởng cả "Xem trên bản đồ" ở chi tiết cửa hàng, sự kiện và danh sách gần đây.

## 2026-12-04 (đợt 15): thử tải 20 và 50 người trên production, thêm dữ liệu demo, bộ lọc tìm kiếm (1.8.0)

### Thử tải bản đồ trực tiếp trên production (t3.micro, 1 GB)
- `scripts/live-demo.ts` đăng nhập các tài khoản demo, bật chia sẻ vị trí, mở một socket cho mỗi người và cho họ đi lại
  quanh TP.HCM (đi bộ 1,4 m/s, xe máy 8 m/s), mỗi người gửi vị trí khoảng 8 giây một lần.
- Để mọi người thấy họ, `deploy/aws/live-demo-friends.ps1` cho mỗi tài khoản demo kết bạn với 14 tài khoản thật (ghi
  thẳng vào MongoDB qua SSM, đánh dấu `demo_live: true`, không có thông báo). Tài khoản demo 21-50 được tạo bằng cách
  chép tài khoản `nguyen.minhanh` (cùng mật khẩu), cũng đánh dấu `demo_live`. Chuỗi kết nối database không rời server.
- Kết quả (đo từ máy ở Việt Nam tới Singapore, nên khoảng 230 ms là thời gian mạng):

| | 20 người, 5 phút | 50 người, 20 phút |
|---|---|---|
| PUT /me/location | 659 lần, p50 255 ms, p95 ~400 ms | 7.236 lần, p50 246 ms, p95 452 ms, 0 lỗi |
| Socket tới bạn bè | p50 ~245 ms | p50 ~250 ms; một socket độc lập đo được độ lệch tối đa 0,7 s |
| CPU container API | 1-6 % | 3-6 %, đỉnh 17-30 % lúc tạo 40 sự kiện (AI chấm từng bài) |
| RAM container API | ~320 MB | ~300-320 MB, máy còn trống 210-240 MB, load average ≤ 0,4 |

- Script báo "delivery p95 ~8 s" ở lượt 50 người là lỗi đo của chính tiến trình giả lập (50 socket trong một tiến trình
  trên máy Windows): socket độc lập không thấy, và sau khi script nối lại socket ở phút 12 thì p95 về ~450 ms.
- Người dùng mở app thật trong lúc chạy 20 người: bản đồ mượt.

### Dữ liệu demo thêm (production)
- `scripts/demo-content.ts`: 20 cửa hàng mới (chủ là tài khoản demo 21-40, duyệt bằng `live-demo-friends.ps1
  -ApproveShops`), flash deal 30 ngày cho cả 40 cửa hàng demo, 40 sự kiện trong 30 ngày tới (12 thể thao, 12 học tập,
  10 sự kiện, 6 khác; 4 cái đang diễn ra).
- AI chặn nhầm: cửa hàng "Phá Lấu Cô Thảo" (mô tả "Phá lấu bò nước cốt dừa...") bị từ chối `toxicity`, đã đổi thành
  "Bánh Canh Cua Cô Thảo"; sự kiện "Workshop Figma cơ bản" bị giữ chờ duyệt. Cần xem lại ngưỡng hoặc thêm danh sách từ an
  toàn cho tên món ăn.
- Dọn: `npm run live-demo -- stop` rồi `live-demo-friends.ps1 -Remove` (xoá kết bạn demo, tài khoản 21-50 cùng cửa hàng,
  deal, sự kiện của họ; 20 tài khoản seed đầu giữ lại).

### Bộ lọc tìm kiếm (1.8.0)
- `GET /search`: `q` được bỏ trống khi có vị trí, thêm `event_types`, `deals_only`, `radius` (test trong
  `test/map.e2e-spec.ts`). Màn Tìm kiếm có chip loại sự kiện, chip "Có ưu đãi" và thanh trượt 1-20 km (nấc cuối = mọi
  khoảng cách). Đã thử trên bản web với dữ liệu seed local.
- Chưa deploy server 1.8.0 và chưa build lại web/APK.

## 2026-12-04 (đợt 14): lọc nội dung bằng AI (thử trên máy, chưa deploy)

- Server có thêm `ContentClassifier` (`src/core/classifier.ts`) và `ContentScreening` (`src/core/screening.service.ts`).
  Bật bằng `MODERATION_AI=onnx|llm|both`; mặc định `off` giữ đúng spec (chỉ từ cấm).
- Các tầng: từ cấm → 422 `BANNED_KEYWORD`; AI chắc chắn có hại → 422 `CONTENT_REJECTED`; AI nghi ngờ, tác giả đang bị
  báo cáo, hoặc AI lỗi với tài khoản dưới 7 ngày → bài / sự kiện lưu `HIDDEN` kèm một báo cáo của hệ thống trong hàng
  chờ admin (Dismiss = cho hiện, Remove = gỡ). Cửa hàng mới chỉ thêm `screening_note` ở trang duyệt cửa hàng. Bình
  luận và deal chỉ bị từ chối, không bị giữ.
- App hiện "Đã đăng. Bài sẽ hiện với mọi người sau khi admin duyệt." khi bài / sự kiện bị giữ, và lỗi tiếng Việt cho
  `CONTENT_REJECTED`. API trả thêm `status` của bài viết.
- Thử trên máy với 33 câu tiếng Việt: bản nhẹ chặn 12/12 câu chửi bới, không chặn nhầm câu nào (1 câu tiếng lóng bị
  giữ chờ duyệt), nhưng không nhận ra rao bán ma tuý / lừa đảo; Qwen3Guard bắt thêm 4/6 câu loại đó, tốn khoảng 520 MB
  RAM và 1 giây mỗi câu. Chi tiết và bảng so sánh: KE_HOACH_THANG12.md mục 5.
- Test: backend 93 (thêm 18 trong `test/screening.e2e-spec.ts`, mô hình được thay bằng bản giả), Flutter 338, lint sạch.
  Các test cũ chạy với `MODERATION_HOLD_REPORTED=false` để giữ đúng hành vi spec.
- Thêm **từ cần duyệt** (`banned_keywords.action = REVIEW`, 30 từ khởi đầu trong `src/core/watch-words.ts`, `db:init`
  thêm vào): bù phần mô hình nhẹ không hiểu (cá độ, lừa đảo việc làm, ma tuý, mại dâm, giấy tờ giả, tự tử).
- Image API đổi sang `node:24-bookworm-slim`, có sẵn mô hình (khoá revision + SHA-256); thử container giới hạn 700 MB:
  32/33 câu đúng, 0 từ chối nhầm, khoảng 340 MB RAM. Script bật trên AWS: `deploy/aws/enable-ai.ps1` (chưa chạy).

## 2026-12-04 (đợt 13): thông báo pop-up trong app, thông báo trên điện thoại, kế hoạch tháng 12

Kế hoạch cho các yêu cầu mới (người dùng ảo, sở thích, lọc AI, duyệt sự kiện, bộ lọc bán kính) và kết quả đối chiếu
spec: [KE_HOACH_THANG12.md](KE_HOACH_THANG12.md).

### Đã làm

- **Banner gọn trong app**: thông báo mới (socket `notification:new`) và tin nhắn (`chat:message`) trượt xuống ở đầu
  màn hình: biểu tượng, tiêu đề theo loại hoặc tên người nhắn, một dòng nội dung rút gọn (tối đa 120 ký tự). Bấm để
  mở đúng màn hình và đánh dấu đã đọc, vuốt lên để ẩn, tự ẩn sau 4 giây, banner mới thay banner cũ.
- **Thông báo của điện thoại** khi app chạy nền (flutter_local_notifications, kênh Android `zenzy_alerts`); bản web
  dùng Notification của trình duyệt khi tab bị ẩn.
- **Xin quyền thông báo** đúng spec 3.2: bảng giải thích rồi hộp thoại Android 13+, hiện một lần sau lời mời kết bạn
  hoặc yêu cầu tham gia sự kiện đầu tiên. Thẻ "Thông báo trên điện thoại" ở danh sách thông báo (khi chưa bật) và trong
  Cài đặt thông báo, có nút Bật / Mở cài đặt.
- **FCM khi app đã tắt hẳn**: code xong (`PushService`, đăng ký `PUT /me/device-tokens`, gỡ khi đăng xuất, mở đúng màn
  khi bấm). Chỉ bật khi build có `FCM_*` và server có `FCM_SERVICE_ACCOUNT_BASE64`, **chưa có dự án Firebase**.
- **Server**: `notify()` chỉ gửi FCM khi người dùng không còn socket (như chat đã làm), nên không hiện trùng; tiêu đề
  FCM theo loại; `chat:message` có thêm `sender_name`. Không hiện: tin của mình, chat đang mở / tắt tiếng, loại đã tắt.
- Banner nằm trong `NotificationBannerHost` (bọc quanh Navigator ở `MaterialApp.builder`), không chèn vào overlay của
  Navigator: thử trên web thấy bấm banner để mở màn khác thì banner bị dựng lại và còn hiện thêm 4 giây.
- Android: `compileSdk` nâng lên 37 (flutter_local_notifications 23 và androidx.core 1.19 yêu cầu), bật desugaring,
  thêm quyền `POST_NOTIFICATIONS`, icon `ic_stat_zenzy`, kênh mặc định cho FCM. targetSdk / minSdk không đổi.
- Test: Flutter 338 (thêm 15: `notification_alerts_test.dart`, `notification_banner_test.dart`), backend 75 e2e, lint
  sạch cả hai bên. Đã thử tay trên bản web với server và MongoDB local (2 tài khoản thử): banner lời mời kết bạn, bấm
  mở đúng tab Lời mời, banner tin nhắn có tên người gửi và nội dung rút gọn. APK debug build được.

### Chưa làm / cần bạn làm

- Tạo dự án Firebase và lưu khoá (các bước ở mục 2 của `KE_HOACH_THANG12.md`), rồi build APK với `FCM_*`.
- Chưa thử trên điện thoại thật (Android 13+ hỏi quyền, thông báo nền, bấm thông báo khi app đã tắt).

## 2026-11-21 (đợt 12): tổng kết ngày, việc đang dở và việc làm tiếp ngày 22/11

### Hôm nay đã làm (21/11/2026)

- Đối chiếu code với spec và tiêu chí chấm A02 (báo cáo miệng, không sửa code): xem danh sách thiếu và lệch trong mục
  "Việc còn lại" bên dưới.
- Seed 20 người dùng, 20 shop, 20 sự kiện quanh TP.HCM và đo thời gian phản hồi với 20 người cùng lúc (đợt 11).
  Seed cả lên production (database `Zenzy` trên Atlas), bản `v1.5.1` và `v1.5.2`.
- Đã push nhánh `duc` lên GitHub; GitHub Actions chạy xong, job `server` và `app` đều qua.
- Kiểm tra bản web thật không đăng nhập (API 401, `/download/` cần mật khẩu, bundle web không chứa khoá hay mật khẩu) và
  kiểm tra rò rỉ giữa hai người dùng trên server local (không lộ email, ngày sinh, vị trí người lạ, API admin chặn 403).

### Cập nhật 22/11: PDF review code đã xong

- Đã viết nốt `s04_frontend.html`, `s05_flows.html`, `s06_tests_deploy.html`, `s07_qa.html` và `build_pdf.py`.
- Xuất `docs/code-review/Zenzy_Code_Review.pdf`: 62 trang, gồm tổng quan, khái niệm nền, giải thích backend và Flutter,
  7 luồng đầu-cuối, test, CI, deploy, 30 câu hỏi bảo vệ, bảng thuật ngữ và phụ lục 206 file / 1521 hàm (sinh tự động).
- Dựng lại bằng: `python docs/code-review/extract.py` rồi `python docs/code-review/build_pdf.py` (cần Edge).
- Chưa làm: bạn tự đọc lại một lượt để chắc hiểu 3 luồng trọng tâm (mục 5.2, 5.3-5.4, 5.5); các ví dụ ghi "minh hoạ" là
  code mẫu rút gọn; phụ lục chỉ liệt kê tên hàm và comment gốc, không giải thích từng dòng.
- Các mục bên dưới (danh sách file đã viết, việc làm tiếp) là trạng thái cuối ngày 21/11, giữ lại để tham khảo.

### Đang làm dở: PDF review code để giải thích code cho thầy (thư mục `docs/code-review/`)

Đã có:
- `extract.py`: trích class và hàm kèm comment của 206 file (backend, Flutter, test, script) ra `symbols.json`
  (file sinh ra, chạy lại `python docs/code-review/extract.py`; không commit). Kết quả: 1754 mục.
- `s01_overview.html`: tổng quan, sơ đồ kiến trúc, công nghệ, cấu trúc thư mục, một request đi qua những đâu.
- `s02_concepts.html`: 12 khái niệm nền, mỗi ý có ví dụ đời thường.
- `s03_backend.html`: giải thích từng file và hàm backend (common, core, auth, users, friends, location, events, shops,
  posts, chat, moderation, admin).
- Công cụ xuất PDF: Edge có sẵn (`C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe`), dùng
  `--headless --print-to-pdf`. Không có weasyprint hay reportlab.

Chưa làm (làm tiếp theo thứ tự này):
1. `s04_frontend.html`: `data/` (Api, session `Zenzy`, realtime, token_store, models), `core/state/load_state.dart`, từng
   feature MVVM (auth, map, events, feed, chat, shops, friends, privacy, profile, notifications, report), `ui/`
   (components, design, nav, i18n, shell, geo_map), `platform/`, `services/`. Đã đọc code các phần này, chỉ còn viết.
2. `s05_flows.html`: luồng đầu-cuối: đăng ký 2 bước, đăng nhập và refresh token, mở bản đồ, Ghost Mode, tạo và tham gia
   sự kiện (có giao dịch), chat (socket + hàng đợi offline), báo cáo và kiểm duyệt.
3. `s06_tests_deploy.html`: test backend (13 file e2e), test Flutter (323 test), CI, deploy AWS, scripts, docs.
4. `s07_qa.html`: khoảng 30 câu thầy có thể hỏi khi bảo vệ, kèm trả lời.
5. `build_pdf.py`: ghép các phần, tạo bìa và mục lục, tạo phụ lục "toàn bộ file và hàm" từ `symbols.json`, rồi xuất PDF.
6. Mở PDF, kiểm tra tiếng Việt, ngắt trang, sơ đồ; sửa nếu lỗi.
- Ghi chú khi viết: ví dụ code mẫu rút gọn phải ghi nhãn "minh hoạ"; số collection là 30, không phải 28.

### Việc còn lại cho dự án (tổng hợp từ nhật ký và `NEED_FIXING.md`, chưa làm)

Tính năng thiếu so với spec:
- Push FCM (UC-22, Must); lớp Service chưa tách (`LocationService`, `PermissionService`, `PushService`, `UploadService`);
  cache offline bằng file JSON thay Hive/Isar và chưa cache ảnh; skeleton cho bản đồ và feed; thử lại tự động với backoff;
  vị trí chạy nền; quyền thông báo và camera đúng thời điểm; chưa có thư mục iOS.
- Bảng "thay đổi so với spec" chính thức cho báo cáo (Rule 1); test thủ công ánh xạ US-xx kèm báo cáo kết quả (2.5).

Lỗi và rủi ro:
- Đăng nhập và đăng ký bước 1 chậm khi 20 người cùng lúc (p95 khoảng 1,9 giây); nghi `bcryptjs`, thử đổi sang `bcrypt` hoặc
  `argon2`.
- Cảnh báo index `post_comments` trùng khoá khi khởi động server.
- `PUT /me/guardian-consent` do chính người dùng tự xác nhận; khoá đăng nhập có thể bị lợi dụng; `GET /users/{id}` vẫn
  đoán được id; BR-03 vẫn tự ẩn bài và sự kiện khi 3 báo cáo.

Việc bạn cần tự làm:
- MongoDB Atlas: xoá `0.0.0.0/0` nếu có, user chỉ `readWrite` trên đúng database.
- Đổi mật khẩu Atlas và mật khẩu SMTP (đã xuất hiện trong cuộc trò chuyện), cập nhật SSM `/zenzy/prod/MONGODB_URI`, chạy lại
  `deploy.ps1`. Đặt mật khẩu admin mạnh (`setup-admin.ps1`). Cân nhắc đổi Gmail SMTP sang SES hoặc Brevo khi người dùng tăng.
- Dọn 20 tài khoản seed trên production khi không cần nữa: xoá user có email đuôi `@zenzy-loadtest.vn` cùng shop, sự kiện,
  bài viết của họ (chưa có script dọn).

Chưa kiểm chứng:
- Bấm thử tay các màn sau refactor MVVM; upload ảnh đầu-cuối khi đã đăng nhập; xoá tài khoản Google thật; cài APK release
  lên điện thoại; đo qua 4G, Atlas và EC2 thật; đo với giới hạn tốc độ thật.
- Chưa xác nhận `deploy-site.ps1` (bản web và APK mới) đã chạy xong trong Terminal; cần kiểm tra bản web và `/download/`.
- Chạy lại bộ kiểm tra rò rỉ dữ liệu trên production sau khi có một tài khoản thử đăng nhập được.

Ghi chú: mục "Chưa deploy lên AWS" ở đợt 10 đã lỗi thời (backend đã deploy); CI đã chạy trên GitHub và qua.

## 2026-11-21 (đợt 11): seed dữ liệu thật quanh TP.HCM và đo thời gian phản hồi với 20 người dùng

### Môi trường (không đụng production)

- Chạy server local (`PORT=3100`) với MongoDB replica set trong Docker (`docker-compose.dev.yml`), database riêng
  `zenzy_loadtest`. Không gọi tới `zenzy.dpdns.org` hay Atlas; script từ chối chạy nếu địa chỉ là server đã deploy.
- Server chạy với `SMTP_HOST` rỗng (mã đăng ký trả về `dev_code`, không gửi email thật) và `RATE_LIMIT_SCALE=1000`,
  `GEO_JUMPS_PER_HOUR=100000`, `SIGNUP_IP_LIMIT=100000`, vì 20 người dùng ảo cùng một địa chỉ IP sẽ chạm giới hạn
  chống scrape. `BCRYPT_ROUNDS` giữ mặc định 10 như production.
- Đo qua HTTP và Socket.IO thật (Node `fetch` và `socket.io-client`), không gọi thẳng vào service.

### Dữ liệu seed (`zenzy_backend/scripts/loadtest.ts`, lệnh `npm run loadtest -- seed`)

- **20 người dùng** tên Việt thật (ví dụ `nguyen.minhanh`, `tran.baongoc`, `le.hoangnam`), có tên hiển thị, bio và ngày
  sinh khác nhau, mật khẩu chung nằm trong script. Mỗi người kết bạn với 3 người khác (60 quan hệ), vài người là bạn
  thân, tất cả bật chia sẻ vị trí và rải quanh trung tâm Quận 1.
- **20 shop** tạo qua API rồi duyệt trong database (không có API tạo admin): tên quán tự đặt (không dùng thương hiệu
  thật), địa chỉ là đường và quận có thật ở TP.HCM (Nguyễn Huệ, Pasteur, Vĩnh Khánh, Thảo Điền, Phú Mỹ Hưng...),
  giờ mở cửa, menu 3 món có giá thật, 6 shop có flash deal đang chạy.
- **20 sự kiện** ở công viên, thư viện, trường, sân thể thao có thật (Tao Đàn, Bến Bạch Đằng, Thủ Thiêm, Nhà thi đấu Phú
  Thọ, ĐH Bách Khoa...), đủ 4 loại EVENT/SPORTS/STUDY/OTHER, giờ bắt đầu và giới hạn người khác nhau; 40 yêu cầu tham gia,
  20 đã được duyệt. Thêm 20 bài viết trên feed.
- Seed chạy lại được (đăng nhập thay vì tạo lại nếu username đã có). Mất khoảng 16 giây.

### Kết quả đo (20 người dùng cùng lúc, 5 vòng, 1 database local)

Bảng dưới là lần chạy cuối của `npm run loadtest -- bench`; đơn vị mili giây.

| Kịch bản | p50 | p95 | Ngưỡng spec |
|---|---|---|---|
| Mở app `GET /me` | 86 | 174 | NFR-02 < 500 |
| Bản đồ `GET /map/nearby` 5 km (bạn bè + sự kiện + shop) | 273 | 340 | NFR-01, NFR-02 |
| Bản đồ 15 km | 287 | 317 | NFR-02 |
| Gửi vị trí `PUT /me/location` | 120 | 144 | NFR-02 |
| Feed 20 bài đầu | 160 | 243 | NFR-21 < 2 s |
| Danh sách sự kiện / chi tiết | 174 / 97 | 261 / 130 | NFR-02 |
| Xin tham gia sự kiện / huỷ yêu cầu | 137 / 98 | 178 / 109 | NFR-02 |
| Tạo shop (20 cùng lúc) / tạo sự kiện | 99 / 145 | 102 / 165 | NFR-02 |
| Tìm shop / sự kiện / người dùng | 138 / 172 / 136 | 169 / 200 / 160 | NFR-02 |
| Chat gửi tin (HTTP) | 97 | 120 | NFR-02 |
| Chat tin tới người nhận qua socket | 96 | 119 | NFR-03 < 2 s |
| Vị trí bạn bè tới qua socket | 113 | 126 | NFR-04 < 5 s |
| Tạo tài khoản mới, bước 2 (xác minh) | 149 | 164 | NFR-02 |
| **Đăng nhập, 20 người cùng lúc** | **1897** | **1899** | NFR-02 (vượt) |
| **Tạo tài khoản mới, bước 1, 20 người cùng lúc** | **1866** | **1888** | NFR-02 (vượt) |

- Không có lỗi 5xx nào. Lần chạy đầu có 7 phản hồi 400 `OWN_EVENT`, đó là luật đúng (không xin vào sự kiện của chính
  mình); đã đưa vào danh sách kết quả chấp nhận được của script.
- **Chạy tự nhiên (`npm run loadtest -- soak`)**: 20 người dùng, 90 giây, thao tác ngẫu nhiên có nghỉ 0,5 đến 2,5 giây
  (bản đồ, gửi vị trí, feed, tìm kiếm, sự kiện, bạn bè, thông báo, hội thoại): 1166 request, 0 lỗi, p95 lớn nhất là
  bản đồ 108 ms, các thao tác khác dưới 105 ms.

### Phát hiện

1. **Đăng nhập và đăng ký chậm khi nhiều người cùng lúc.** Một lần đăng nhập đơn lẻ mất khoảng 107 ms, nhưng 20 lần
   cùng lúc cho p95 gần 1,9 giây. Nguyên nhân khả dĩ: dùng `bcryptjs` (JavaScript thuần) với cost 10, mỗi lần băm chiếm
   luồng chính của Node nên các request khác cũng bị chờ. Chưa sửa vì bạn chỉ yêu cầu đo; cách sửa nhỏ là đổi sang gói
   `bcrypt` (chạy trên thread pool) hoặc `argon2`. Trong thực tế hiếm khi 20 người đăng nhập cùng một giây, nhưng đây là
   điểm duy nhất vượt NFR-02.
2. **Bản đồ** là endpoint chậm nhất khi nhiều người cùng bấm (p95 340 ms ở 20 người, 37 ms khi một người). Với 20 shop
   và 20 sự kiện chưa thấy lag; vẫn trong ngưỡng 500 ms, nhưng chỉ còn dư khoảng 160 ms.
3. Khi khởi động server có cảnh báo `post_comments: 2 index(es) already exist with other options` ở database mới,
   nghĩa là `schema.ts` khai báo hai index trùng khoá nhưng khác tuỳ chọn. Không gây lỗi, nên chưa sửa.

### Hoạt ảnh và trạng thái loading trong app (đọc code, chưa đo trên máy thật)

- Có đủ ba trạng thái Loading, Ready, Failed trong `core/state/load_state.dart`, có banner offline và nút thử lại
  (`OfflineAware`). Đã dùng ở các màn hình danh sách.
- Spec 3.3 yêu cầu **skeleton** cho bản đồ và feed. Hiện có `SkeletonList` ở chi tiết bài viết, các chỗ khác dùng vòng
  quay `Spinner`; bản đồ chỉ hiện thẻ "Loading nearby…". Chưa đạt đúng chữ của spec.
- Hoạt ảnh ít: chuyển trang 120 đến 160 ms, camera bản đồ 600 ms, vài hiệu ứng 200 ms. Không có thành phần nào dài
  quá 600 ms nên không gây cảm giác chậm.
- Chưa có tự động thử lại với backoff luỹ thừa (spec 3.2); app chỉ có timeout kết nối 10 giây, nhận 20 giây và nút thử
  lại thủ công.

### Seed lên production (theo yêu cầu, 21/11/2026)

- Production dùng database `Zenzy` trên Atlas (xác nhận bằng cách so tên người dùng với `GET /auth/username-available` của
  `zenzy.dpdns.org`). Production gửi email thật nên không lấy được mã đăng ký; vì vậy chạy một server tạm trên máy
  (`SMTP_HOST` rỗng, `JOBS_ENABLED=false`) trỏ vào database này, rồi chạy `npm run loadtest -- seed` qua API thật. Server
  tạm đã tắt sau khi seed.
- Kết quả trong `Zenzy`: người dùng 13 lên 33, shop 3 lên 23, sự kiện 2 lên 22, flash deal 6, bài viết 24. Đăng nhập thử
  trên production bằng một tài khoản seed trả 200.
- Script đã sửa để chỉ duyệt đúng 20 shop của seed (trước đó duyệt mọi shop PENDING, sẽ động tới shop thật).
- Tài khoản seed có email `<username>@zenzy-loadtest.vn` và mật khẩu chung nằm trong `scripts/loadtest.ts`. Muốn dọn
  thì xoá các user có email đuôi `@zenzy-loadtest.vn` cùng shop, sự kiện, bài viết của họ (chưa có script dọn).

### Chưa làm hoặc chưa kiểm chứng

- Chưa đo trên điện thoại thật qua 4G (NFR-01 đòi bản đồ tương tác trong 3 giây ở p95); số trên chỉ là thời gian phía
  server trong mạng local.
- Chưa đo với MongoDB Atlas và EC2 thật, nơi độ trễ mạng cao hơn; cần chạy cùng kịch bản có kiểm soát nếu muốn số
  cho báo cáo.
- 20 người dùng cùng một IP nên giới hạn tốc độ đã bị nới; giới hạn thật chưa được đo trong lần này.

## 2026-11-15 (đợt 8): deploy AWS và sửa upload ảnh trên bản web

### Đã làm

- **Deploy backend** bằng `zenzy_backend/deploy/aws/deploy.ps1` (build image, đẩy ECR, khởi động lại qua SSM):
  `/health` ok. Trước đó typecheck, lint và 73 test backend qua. Backend chỉ đổi hai chỗ nhỏ so với lần deploy
  trước (nhận thêm `GOOGLE_IOS_CLIENT_ID`, sửa lỗi null khi upload không có body); không cần cấu hình AWS mới.
- **Deploy bản web + APK** bằng `deploy-site.ps1` (mật khẩu trang `/download/` nhập tay trong Terminal).
- **Kiểm tra production không đăng nhập**: các endpoint cần token trả 401 đúng, đăng nhập sai 401, đăng ký sai
  dữ liệu 400, HTTP chuyển sang HTTPS, header bảo mật đủ, chứng chỉ Let's Encrypt còn hạn tới 9/2/2027.
- **Swagger / Postman**: không có thay đổi API. Collection sinh lại từ `openapi.yaml` giống hệt bản đang có
  (85 request); hai test `openapi` và `postman` qua.

### Lỗi upload ảnh trên bản web (đã sửa)

- Triệu chứng: không upload được ảnh (avatar, bài đăng, ảnh cửa hàng) trên bản web.
- Nguyên nhân: Content-Security-Policy của trang (`deploy/site/Caddyfile`) có `connect-src` thiếu `blob:`. Trình
  duyệt đọc ảnh vừa chọn qua địa chỉ `blob:` rồi mới nén và gửi lên S3, nên bước đọc bị chặn ("Refused to connect
  because it violates the document's Content Security Policy"). CORS của S3 và đường tới S3 đều bình thường.
- Sửa: thêm `blob:` vào `connect-src`, deploy lại bằng `deploy-site.ps1 -SkipBuild` (bản `v1.4.7`). Đã kiểm
  tra trên production: `fetch` và `XMLHttpRequest` tới địa chỉ `blob:` trả 200.

### Emulator

- App trên emulator `Pixel_8` hoá ra là app mẫu "Flutter Demo Home Page" của project
  `C:\Users\Duc\Documents\GitHub\Zenzy\zenzy_frontend`, dùng **cùng package id** `com.zenzy.zenzy_frontend`
  với repo này. Chạy `flutter run` ở project nào thì đè project kia trên cùng emulator.
- Đã cài bản debug của repo này (trỏ `https://zenzy.dpdns.org/v1`) lên emulator, thay bản debug của project kia
  (không động tới code project đó): khởi động bình thường, gọi được server, log không lỗi, về màn đăng nhập vì
  phiên cũ hết hạn.
- Muốn app trên emulator gọi backend máy mình (localhost:3100) thì build lại không truyền `API_BASE_URL`
  (mặc định `10.0.2.2:3100`).

### Chưa kiểm tra

- Chạy Postman có đăng nhập trên production: bỏ qua theo quyết định của người dùng (cần email nhận mã xác minh).
  Không có tài khoản thử nào được tạo.
- Chuỗi upload ảnh đầu-cuối có đăng nhập (web và emulator): chưa chạy vì không có tài khoản thử. Cần tự đăng nhập
  rồi thử đổi avatar ở Sửa hồ sơ.
- Bản APK release mới chưa được cài thử trên điện thoại thật.

## 2026-11-15 (đợt 10): sửa xoá tài khoản, khoá email, kiểm tra tên đăng nhập

### Đã làm
- **Xoá tài khoản không thành công** (cả tài khoản Google lẫn thường): app gửi `{"password": null, "id_token": ...}` hoặc
  `{"password": "...", "id_token": null}`, còn server dùng `z.string().optional()` nên từ chối `null` (400). Sửa cả hai
  phía: app chỉ gửi trường có giá trị, server nhận `null` (`nullish()`). Test mới trong `auth.e2e-spec.ts` và
  `auth_repository_test.dart`.
- **Email ở Sửa hồ sơ bị khoá**: ô email chỉ xem (mờ, không gõ được). `PATCH /me` trả 403 `EMAIL_LOCKED` nếu gửi
  email khác email hiện tại; gửi đúng email hiện tại vẫn được (app cũ gửi cả form). Bỏ hộp xác nhận mật khẩu/Google
  và các trường `current_password`, `id_token` của `PATCH /me`.
- **Tên đăng nhập đã có người dùng**: server vốn đã chặn trùng (chỉ mục unique + 409 `USERNAME_TAKEN`), tài khoản cũ
  không bị đụng tới. Thêm `GET /auth/username-available?username=` (công khai, 60 lần/phút/IP) trả
  `{available, suggestions[3]}`; màn Đăng ký kiểm tra khi người dùng ngừng gõ 0,45 giây, báo "đã có người dùng, chọn
  tên khác", hiện chip gợi ý, và khoá nút Đăng ký khi tên đã bị lấy.
- `openapi.yaml`, `API.md`, Postman (sinh lại, 86 request) đã cập nhật.
- `zenzy_backend/.env` (đã gitignore, không commit) trỏ tới MongoDB Atlas; dòng MongoDB local giữ ở dạng chú thích.

### Chưa làm / chưa kiểm tra
- Chưa deploy lên AWS: production vẫn chạy bản cũ cho tới khi chạy `deploy.ps1` và `deploy-site.ps1`.
- Chưa thử xoá tài khoản Google thật (cần đăng nhập Google trên thiết bị).

## 2026-11-15 (đợt 9): sửa "Máy chủ này chưa hỗ trợ tải ảnh" trên production

- Nguyên nhân: `/opt/zenzy/app.env` trên EC2 có `S3_BUCKET` và `MEDIA_PUBLIC_BASE_URL` trống (file chỉ được ghi
  lúc máy khởi động lần đầu, các lần cập nhật stack sau không ghi lại), nên `/uploads/sign` trả 503
  `UPLOADS_NOT_CONFIGURED`. Bucket, quyền của role và `EnableMedia=true` đều đã đúng.
- Sửa: điền hai biến vào `app.env` (bản sao lưu `app.env.bak`), tạo lại container api. `/health` 200.
- Chưa kiểm tra: ký và tải ảnh thật khi đã đăng nhập (cần tài khoản của bạn).

## 2026-11-15 (đợt 7): phần cuối sang MVVM, app đã theo đúng spec 4.5

File cuối cùng còn lại, `lib/ui/screens/profile_screens.dart`, chứa Thông báo, Hồ sơ, Sửa hồ sơ, Bạn bè, Chặn,
Cài đặt và Đổi mật khẩu. Đợt này chuyển hết; thư mục `lib/ui/screens` không còn.

### Đã làm

- **Notifications** (`features/notifications/`, COMP-09): `NotificationRepository`, `NotificationsViewModel` (tự
  làm mới khi có thông báo, đánh dấu đã đọc, quyết định mở màn nào), `NotificationSettingsViewModel` (bật/tắt từng
  loại, đổi ngay rồi mới gọi server, lỗi thì tải lại cài đặt thật).
- **Friends** (`features/friends/`, COMP-02): `FriendRepository`, `FriendsViewModel` (bạn bè, lời mời, tìm người
  chờ 300 ms và cần ≥ 3 ký tự, báo lỗi giới hạn tần suất một lần).
- **Privacy**: thêm `BlocklistViewModel` và màn Người đã chặn vào `features/privacy/`.
- **Profile** (`features/profile/`, COMP-02): `UserRepository`, `AccountSession` (giao diện phần phiên mà các màn
  hồ sơ cần), `ProfileViewModel` (hồ sơ của mình + lưới bài), `UserProfileViewModel` (hồ sơ người khác + kết
  bạn / bạn thân / chặn / nhắn tin), `EditProfileViewModel`, `SettingsViewModel` (đăng xuất, xoá tài khoản),
  `ChangePasswordViewModel`.
- **`lib/data/repositories.dart` đã xoá**: mọi Repository giờ nằm trong `features/<tên>/data`.
- **Test**: từ 264 lên 319. Độ phủ dòng ViewModel + Repository: 99,3% (1415/1425). Test Repository của User,
  Friend, Notification chuyển về thư mục feature; `test/data` không còn.

### Đã kiểm tra

- `flutter analyze`: không còn lỗi hay cảnh báo. `flutter test --coverage`: 319/319 test qua.
- CI của đợt 6 đã chạy xanh trên GitHub.
- **Chưa** chạy app trên máy ảo hay điện thoại. Sau 7 đợt refactor, các màn đều chưa được bấm thử trên thiết bị,
  nên cần một lượt thử tay toàn bộ luồng chính (đăng ký / đăng nhập, bản đồ, sự kiện, chat, bài đăng, cửa hàng,
  hồ sơ) trước khi demo.

### Còn nằm ở View hoặc singleton

- Chọn và tải ảnh (`pickAndUpload` trong `lib/ui/shell.dart`) và đăng nhập Google khi xác nhận lại danh tính
  (đổi email, xoá tài khoản) do màn hình gọi; ViewModel nhận kết quả.
- Nút "Nhắn tin" trên thẻ bạn bè ở bản đồ (`home_map_screen.dart`) vẫn gọi thẳng `app.chat.openDirect`.
- Việc đọc GPS và gửi vị trí vẫn nằm trong `Zenzy` (`lib/data/session.dart`); mới có giao diện `LocationService`,
  chưa tách thành lớp Service riêng. Tương tự chưa có `UploadService`, `PushService`, `PermissionService`.

### Còn lại so với spec

- Bảng "thay đổi so với spec" cho báo cáo (xem mục đợt 1).
- Spec 5.2 nêu cache bằng Hive/Isar và cache ảnh; app dùng file JSON và chưa cache ảnh. Push FCM chưa làm.
- Admin dashboard (COMP-11) là trang web JS thuần, không có `AdminViewModel`.

## 2026-11-15 (đợt 6): Shops và Report sang MVVM

File `lib/ui/screens/shop_screens.dart` chứa cả các màn cửa hàng lẫn form báo cáo (`showReport`), nên đợt này
chuyển luôn Shops (COMP-06) và Report (COMP-10).

### Đã làm

- **Shops** (`features/shops/`):
  - `data/`: `ShopRepository` (tách khỏi `lib/data/repositories.dart`).
  - `viewmodel/`: `ShopDetailViewModel`, `CreateShopViewModel` (form cửa hàng + menu, kiểm tra hợp lệ, nạp dữ
    liệu khi sửa), `MyShopViewModel` (cửa hàng của tôi, deal của cửa hàng đã duyệt, kết thúc deal sớm),
    `FlashDealViewModel`.
  - `view/`: `shop_detail_screen.dart`, `create_shop_screen.dart`, `my_shop_screen.dart`,
    `create_flash_deal_screen.dart`, `widgets/deal_banner.dart`.
- **Report** (`features/report/`): `ReportRepository`, `ReportViewModel`, `view/report_sheet.dart`
  (`showReport` giữ nguyên chữ ký nên các màn khác chỉ đổi dòng import).
- File cũ `lib/ui/screens/shop_screens.dart` đã xoá.
- **Test**: từ 238 lên 264. Độ phủ dòng ViewModel + Repository: 99,2% (1164/1173).

### Đã kiểm tra

- `flutter analyze`: không còn lỗi hay cảnh báo. `flutter test --coverage`: 264/264 test qua.
- CI của đợt 5 đã chạy xanh trên GitHub.
- **Chưa** chạy app trên máy ảo hay điện thoại để bấm thử các màn Shops và form báo cáo.

### Còn nằm ở View

- Chọn và tải ảnh bìa / ảnh món (`pickAndUpload`) và bản đồ chọn vị trí (`pickPlace`) do màn hình mở; ViewModel
  nhận kết quả.
- Bộ đếm ngược của `DealBanner` là `Timer` trong widget (chỉ để vẽ số giây còn lại).

### Còn lại

- Chuyển sang MVVM phần cuối cùng, `lib/ui/screens/profile_screens.dart`: Friends, Profile, Notifications và
  các màn cài đặt tài khoản.
- Tách phần đọc GPS khỏi `Zenzy` thành `LocationService` thật; tách `UploadService`.
- Bảng "thay đổi so với spec" cho báo cáo (xem mục đợt 1).

## 2026-11-15 (đợt 5): Feed sang MVVM

### Đã làm

- **Feed** (`features/feed/`, COMP-07):
  - `data/`: `PostRepository` (tách khỏi `lib/data/repositories.dart`).
  - `viewmodel/`: `FeedViewModel` (ba tab, phân trang theo con trỏ, bỏ kết quả của tab cũ đến muộn, kéo để làm
    mới), `CreatePostViewModel` (bản nháp, tối đa 4 ảnh, giữ idempotency key khi thử lại, sửa bài),
    `PostDetailViewModel` (bài + bình luận), và `PostActions` dùng chung cho like / lưu / xoá: đổi giao diện
    ngay, server từ chối thì hoàn tác.
  - `view/`: `feed_screen.dart`, `create_post_screen.dart`, `post_detail_screen.dart`, `widgets/post_card.dart`.
    File cũ `lib/ui/screens/feed_screens.dart` đã xoá.
- **Test**: từ 207 lên 238. Độ phủ dòng ViewModel + Repository: 99,1% (1013/1022).

### Đã kiểm tra

- `flutter analyze`: không còn lỗi hay cảnh báo. `flutter test --coverage`: 238/238 test qua.
- CI của đợt 4 đã chạy xanh trên GitHub.
- **Chưa** chạy app trên máy ảo hay điện thoại để bấm thử các màn Feed.

### Còn nằm ở View

- Mở thư viện ảnh, nén và tải ảnh (`pickAndUpload` trong `lib/ui/shell.dart`) do màn hình gọi; ViewModel chỉ
  nhận kết quả qua `startUpload()` / `finishUpload()`. Sẽ gọn hơn khi có `UploadService`.
- Theo dõi việc cuộn để tải trang kế tiếp ở `feed_screen.dart`.

### Còn lại

- Chuyển sang MVVM: Shops, Friends/Profile, Notifications, Report.
- Tách phần đọc GPS khỏi `Zenzy` thành `LocationService` thật; tách `UploadService`.
- Bảng "thay đổi so với spec" cho báo cáo (xem mục đợt 1).

## 2026-11-15 (đợt 4): Chat sang MVVM

### Đã làm

- **Chat** (`features/chat/`, COMP-08):
  - `data/`: `ChatRepository` cùng hàng đợi gửi offline (tách khỏi `lib/data/repositories.dart`) và `ChatSession`,
    giao diện cho "hội thoại đang mở" mà `Zenzy` hiện thực.
  - `viewmodel/`: `ConversationsViewModel` (lọc Tất cả / Nhóm / Sự kiện, tự làm mới khi có tin, tắt tiếng, ẩn),
    `ChatRoomViewModel` (tải tin, nhận tin realtime, tải tin cũ theo con trỏ, gửi tin, tin chờ gửi khi offline,
    tra tên người gửi trong chat nhóm), `NewChatViewModel` (chat 1-1 hoặc tạo nhóm).
  - `view/`: `messages_screen.dart`, `conversation_screen.dart`, `new_chat_screen.dart`. File cũ
    `lib/ui/screens/chat_screens.dart` đã xoá.
- **Test**: từ 176 lên 207. Thêm 31 test cho ba ViewModel; test `ChatRepository` chuyển về thư mục feature.
  Độ phủ dòng ViewModel + Repository: 98,6% (859/871).

### Đã kiểm tra

- `flutter analyze`: không còn lỗi hay cảnh báo. `flutter test --coverage`: 207/207 test qua.
- CI của đợt 3 đã chạy xanh trên GitHub.
- **Chưa** chạy app trên máy ảo hay điện thoại để bấm thử các màn Chat.

### Còn nằm ở View

- Theo dõi việc cuộn để tải tin cũ (`ScrollController`) ở `conversation_screen.dart`; ViewModel chỉ nhận lệnh
  `loadOlder()`.
- Dòng "Bạn: …" trong danh sách hội thoại đọc `app.me` trực tiếp để biết tin cuối có phải của mình không.

### Còn lại

- Chuyển sang MVVM: Feed, Shops, Friends/Profile, Notifications, Report.
- Tách phần đọc GPS khỏi `Zenzy` thành `LocationService` thật.
- Bảng "thay đổi so với spec" cho báo cáo (xem mục đợt 1).

## 2026-11-15 (đợt 3): Map và Privacy sang MVVM

File `lib/ui/screens/map_screens.dart` chứa cả bốn màn Bản đồ, Gần đây, Tìm kiếm và Quyền riêng tư vị trí, nên
đợt này chuyển luôn cả Map (COMP-04) và Privacy (COMP-03).

### Đã làm

- **Map** (`features/map/`):
  - `data/`: `MapRepository` (tách khỏi `lib/data/repositories.dart`) và `LocationRepository` (gửi vị trí của
    mình, trước đây là `PrivacyRepository.sendLocation`).
  - `viewmodel/`: `MapViewModel` (tải quanh tâm bản đồ có chờ 250 ms, cập nhật realtime, REST dự phòng 30 giây
    khi mất socket, bật/tắt từng loại marker, marker đang chọn, quyền vị trí, và chọn thẻ gợi ý ở đáy bản đồ),
    `NearbyViewModel`, `SearchViewModel` (chờ 300 ms sau khi gõ, bỏ kết quả đến muộn).
  - `view/`: `home_map_screen.dart`, `nearby_screen.dart`, `search_screen.dart`, `widgets/map_widgets.dart`,
    `map_helpers.dart` (`showOnMap`, `eventIcon`, `eventAt`).
- **Privacy** (`features/privacy/`): `PrivacyRepository`, `PrivacyStore` (giao diện cho cài đặt đang có hiệu
  lực), `PrivacyViewModel` (Ghost Mode, người xem, thời hạn, danh sách ẩn, chặn bật chia sẻ khi cần phụ huynh
  đồng ý), `privacy_screen.dart`.
- **Lớp Service bắt đầu có hình**: `lib/services/location_service.dart` là giao diện vị trí thiết bị và quyền vị
  trí; `LatLon` chuyển sang `lib/models/lat_lon.dart`. `Zenzy` hiện thực `LocationService` và `PrivacyStore`,
  nên ViewModel không còn phụ thuộc trực tiếp vào singleton và test được bằng bản giả.
- File cũ `lib/ui/screens/map_screens.dart` đã xoá.
- **Test**: từ 122 lên 176. Thêm 25 test `MapViewModel`, 14 test `NearbyViewModel` + `SearchViewModel`, 14 test
  `PrivacyViewModel`, 1 test `LocationRepository`; test Repository của Map/Privacy chuyển về thư mục feature. Độ phủ dòng ViewModel +
  Repository: 98,8% (713/722).

### Đã kiểm tra

- `flutter analyze`: không còn lỗi hay cảnh báo. `flutter test --coverage`: 176/176 test qua.
- CI của đợt 2 đã chạy xanh trên GitHub.
- **Chưa** chạy app trên máy ảo hay điện thoại. Màn bản đồ là màn có nhiều tương tác nhất (camera, marker,
  realtime), nên cần bấm thử trước khi demo.

### Còn nằm ở View

- Điều khiển camera bản đồ (`MapCamera`: căn vào vị trí thiết bị lần đầu, căn theo `mapFocus`) vẫn ở
  `home_map_screen.dart`, vì đó là bộ điều khiển của widget bản đồ.
- Nút "Nhắn tin" trên thẻ bạn bè gọi thẳng `app.chat.openDirect`; sẽ chuyển khi làm feature Chat.
- Việc đọc GPS và gửi vị trí vẫn nằm trong `Zenzy`; mới có giao diện `LocationService`, chưa tách thành lớp riêng.

### Còn lại

- Chuyển sang MVVM: Feed, Chat, Shops, Friends/Profile, Notifications, Report.
- Tách phần đọc GPS khỏi `Zenzy` thành `LocationService` thật.
- Bảng "thay đổi so với spec" cho báo cáo (xem mục đợt 1).

## 2026-11-15 (đợt 2): Auth sang MVVM, đủ test cho mọi Repository, xoá hết file TODO

### Đã làm

- **Feature Auth chuyển sang MVVM**, giao diện và hành vi giữ nguyên:
  - `features/auth/data/`: `AuthRepository` (tách khỏi `lib/data/repositories.dart`) và `AuthSession`, giao diện
    nhỏ mô tả phần của phiên đăng nhập mà ViewModel cần. `Zenzy` trong `lib/data/session.dart` hiện thực nó.
  - `features/auth/viewmodel/`: `LoginViewModel`, `RegisterViewModel`, `VerifyEmailViewModel` (gồm đếm ngược 60
    giây gửi lại mã), `ForgotPasswordViewModel`, `GoogleSignInViewModel`, `GoogleProfileViewModel`,
    `GuardianConsentViewModel`; phần chung (cờ đang chạy, lỗi) ở `AuthFormViewModel`.
  - `features/auth/view/`: màn đăng nhập, đăng ký + xác minh email + hoàn tất hồ sơ Google, quên mật khẩu, phụ
    huynh đồng ý, và `widgets/auth_widgets.dart`. File cũ `lib/ui/screens/auth_screens.dart` đã xoá.
  - Quy tắc username / email / mật khẩu chuyển sang `lib/core/utils/validators.dart`.
- **Test đầy đủ cho mọi ViewModel và Repository đang có**: 122 test (trước đó 44).
  - Auth: 38 test ViewModel + 15 test Repository và validator.
  - Các Repository chưa chuyển feature (User, Privacy, Map, Friend, Shop, Post, Chat, Notification, Report):
    25 test ở `test/data/repositories_test.dart`, gồm hàng đợi chat offline (NFR-06).
  - Độ phủ dòng của toàn bộ ViewModel + Repository + `core`: 98,5% (472/479), vượt mức 70% của NFR-18.
- **Xoá hết file `// TODO`**: 80 file khung trong `lib/features`, `lib/services`, `lib/models`, `lib/core`, và
  script `create_zenzy_structure.sh` (script này tạo lại các file TODO). Không còn chữ TODO nào trong
  `lib/` và `test/`.
- Thêm `fake_async` vào `dev_dependencies` để test bộ đếm ngược.

### Đã kiểm tra

- `flutter analyze`: không còn lỗi hay cảnh báo.
- `flutter test --coverage`: 122/122 test qua.
- CI của đợt 1 đã chạy xanh trên GitHub (server và app).
- **Chưa** chạy app trên máy ảo hay điện thoại để bấm thử các màn Auth và Events sau khi refactor.

### Chưa có test

- Màn hình (widget) không có test; chỉ ViewModel và Repository được test, đúng phạm vi NFR-18.
- `Api` (Dio), `Realtime` (Socket.IO), `TokenStore`, `GoogleAuth`, `Zenzy` (phiên, GPS): phụ thuộc mạng và
  nền tảng, chưa có test.

### Còn lại

- Chuyển các feature còn lại sang MVVM: Map, Feed, Chat, Shops, Friends/Profile, Privacy, Notifications,
  Report. Repository của chúng đã có test; ViewModel sẽ được viết kèm test khi chuyển.
- Tách `LocationService` / `PermissionService` khỏi `Zenzy`.
- Bảng "thay đổi so với spec" cho báo cáo (xem mục đợt 1).

## 2026-11-15 (đợt 1): đối chiếu code với spec và bắt đầu chuyển app sang MVVM

### Kết quả đối chiếu với `Zenzy_Specification (4).pdf`

- **Backend đúng spec** (mục 4.1, 4.4): NestJS + TypeScript, chỉ MongoDB, Socket.IO chung tiến trình, JWT kèm
  refresh token xoay vòng, phân quyền tập trung ở `core/access.service.ts`, có test e2e. MVVM không áp dụng
  cho server.
- **App Flutter lệch spec** (mục 4.5, NFR-18). Spec yêu cầu MVVM + Repository + Service, thư mục feature-first
  (mỗi feature có `view`, `viewmodel`, `data`), ViewModel không import widget, unit test ViewModel và
  Repository đạt ít nhất 70%. Thực tế sau lần port từ app Kotlin:
  - có Repository và Service thật (`lib/data`), nhưng không có ViewModel theo feature;
  - màn hình (`lib/ui/screens`) tự validate, tự gọi repository, tự nghe socket;
  - `lib/features/**` và `test/features/**` chỉ là file `// TODO`;
  - chỉ có 1 test thật; CI chưa bật.

### Đã làm

- **Bật CI** (`.github/workflows/ci.yml`): mỗi lần push chạy typecheck + lint + test của server và
  `flutter analyze` + `flutter test --coverage` của app. File cũ `zenzy_backend/ci/github-actions.yml` đã
  chuyển vào đây. `npm run check` ở thư mục gốc chạy thêm `flutter test`.
- **Tách lõi trạng thái khỏi UI**: `Ui` / `Loading` / `Ready` / `Failed` / `LoadVM` chuyển sang
  `lib/core/state/load_state.dart`, chỉ phụ thuộc `flutter/foundation`. `lib/ui/state.dart` export lại nên các
  màn hình khác không đổi.
- **Feature Events chuyển sang MVVM** (làm mẫu cho các feature còn lại), giao diện và hành vi giữ nguyên:
  - `features/events/data/event_repository.dart`: `EventRepository` tách khỏi `lib/data/repositories.dart`.
  - `features/events/viewmodel/`: `EventDetailViewModel`, `ManageRequestsViewModel`, `CreateEventViewModel`,
    `EventListViewModel`. Giữ trạng thái màn hình, validate form, idempotency key, nghe socket; không import
    widget, không gọi mạng trực tiếp.
  - `features/events/view/`: 4 màn hình + `place_picker.dart` + `widgets/event_widgets.dart`, chỉ vẽ UI và
    chuyển thao tác cho ViewModel. File cũ `lib/ui/screens/event_screens.dart` đã xoá.
- **Unit test Events**: 43 test cho 4 ViewModel và Repository (`test/features/events`), dùng repository và
  API giả viết tay. Độ phủ dòng của `features/events/{data,viewmodel}` + `core/state` là 97,6% (203/208).
- Xoá 28 file test `// TODO` rỗng của các feature khác, vì chúng làm `flutter test` báo lỗi.

### Đã kiểm tra

- `flutter analyze`: không còn lỗi hay cảnh báo.
- `flutter test --coverage`: 44/44 test qua.
- **Chưa** chạy app trên máy ảo hay điện thoại để bấm thử các màn Events sau khi refactor.
- **Chưa** thấy CI chạy trên GitHub (chỉ chạy sau khi push).

### Còn lại

- Chuyển các feature còn lại sang MVVM theo cùng mẫu: Auth, Map, Feed, Chat, Shops, Friends/Profile, Privacy,
  Notifications, Report. Khi xong, độ phủ 70% phải tính trên toàn bộ ViewModel và Repository, không chỉ Events.
- Tách `LocationService` / `PermissionService` khỏi singleton `Zenzy` (`lib/data/session.dart`). Model
  (`Event`, `Participant`…) vẫn nằm chung ở `lib/data/models.dart` vì màn bản đồ cũng dùng.
- Màn chi tiết sự kiện vẫn đọc `app.center` trực tiếp để hiện khoảng cách; sẽ xử lý khi tách `LocationService`.
- Xoá các file `// TODO` còn lại trong `lib/features`, `lib/services`, `lib/models`, `lib/core` khi feature
  tương ứng được chuyển.
- Thêm bảng "thay đổi so với spec" vào báo cáo: quên mật khẩu qua email (spec ghi ngoài phạm vi), đăng ký hai
  bước, BR-03 chỉ còn áp dụng cho bài viết và sự kiện, MapLibre thay Google Maps, cache bằng file thay
  Hive/Isar, push FCM chưa làm.
