# Zenzy

Ứng dụng mạng xã hội chia sẻ vị trí: bản đồ bạn bè theo thời gian thực, live pin, sự kiện, cửa hàng và flash deal, bảng tin, nhắn tin.

Repo gồm hai phần:

| Thư mục | Nội dung | Công nghệ |
|---|---|---|
| `zenzy_frontend/` | App di động Flutter, port 1-1 từ app Kotlin (`AndroidStudioProjects/zenzy/app`): cùng màn hình, cùng chức năng, cùng API | Flutter 3.47 / Dart 3.13, MapLibre, Dio, Socket.IO |
| `zenzy_backend/` | API server theo `Zenzy_Specification`, **chính là bản đang chạy trên AWS** | Node 22+, NestJS 11, MongoDB Atlas, Socket.IO, JWT |

| Môi trường | Địa chỉ API |
|---|---|
| AWS (production) | `https://zenzy.dpdns.org/v1` (health check: `https://zenzy.dpdns.org/health`) |
| Chạy trên máy | `http://localhost:3100/v1` |

App Kotlin và app Flutter dùng chung một server.

---

## Mục lục

1. [Cài đặt cần có](#1-cài-đặt-cần-có)
2. [Chạy server](#2-chạy-server)
3. [Chạy app](#3-chạy-app)
4. [Cấu trúc thư mục](#4-cấu-trúc-thư-mục)
5. [App hoạt động như thế nào](#5-app-hoạt-động-như-thế-nào)
6. [Server hoạt động như thế nào](#6-server-hoạt-động-như-thế-nào)
7. [Kiểm tra và build](#7-kiểm-tra-và-build)
8. [Deploy lên AWS](#8-deploy-lên-aws)
9. [Khác với app Kotlin / chưa làm](#9-khác-với-app-kotlin--chưa-làm)

---

## 1. Cài đặt cần có

- **Flutter SDK** 3.47 trở lên (`flutter doctor` không báo lỗi phần Android).
- **Android Studio** hoặc Android SDK + một emulator (ví dụ Pixel 8), hoặc điện thoại Android thật.
- **VS Code** với extension *Dart* và *Flutter* (không bắt buộc, có thể dùng Android Studio).
- **Node.js 22.9+** (khuyên dùng 24 LTS) và npm.
- **Docker Desktop**: chạy MongoDB trên máy khi phát triển, và build image để deploy.
- Để deploy: **AWS CLI v2** đã `aws configure`, quyền vào stack CloudFormation `zenzy` ở `ap-southeast-1`.

### Cài mọi thứ bằng một lệnh

Sau khi clone, đứng ở thư mục gốc của repo và chạy:

```bash
npm install
```

Lệnh này (script `scripts/setup.js`) cài package của server (`zenzy_backend`), chạy `flutter pub get` cho app
(`zenzy_frontend`) và tạo `zenzy_backend/.env` từ `.env.example` nếu chưa có. Không cần vào từng thư mục để cài.
Chạy lại bất cứ lúc nào bằng `npm run setup`. Các lệnh tắt khác ở thư mục gốc: `npm run server`, `npm test`,
`npm run check` (typecheck + lint + test + `flutter analyze` + `flutter test`), `npm run docs`.

### Tài liệu API cho người làm UI / frontend (Swagger)

File [`zenzy_backend/docs/openapi.yaml`](zenzy_backend/docs/openapi.yaml) mô tả toàn bộ API (OpenAPI 3.0). Cách xem:

- `npm run docs` rồi mở <http://localhost:8088> (Swagger UI, bấm **Authorize** để dán access token và gọi thử), hoặc
- dán nội dung file vào <https://editor.swagger.io>, hoặc import file vào Postman.

Bản Postman dựng sẵn (85 API, có body mẫu, tự truyền token và id): [`zenzy_backend/docs/postman/`](zenzy_backend/docs/postman/README.md).
Gửi cho người làm UI hai file: `docs/openapi.yaml` và `docs/postman/zenzy.postman_collection.json`. Sinh lại bằng `npm run docs:postman` (trong `zenzy_backend`).

Test `test/openapi.e2e-spec.ts` so file này với các route thật của server, nên thêm hay đổi API mà quên sửa file
thì `npm test` sẽ báo lỗi.

---

## 2. Chạy server

### 2.1. Chạy trên máy (dùng MongoDB trên máy, không đụng dữ liệu thật)

```bash
npm install                                              # ở thư mục gốc, một lần (xem mục 1)
cd zenzy_backend                                         # rồi đặt JWT_SECRET (≥ 32 ký tự) trong .env
docker compose -f docker-compose.dev.yml up -d --wait    # MongoDB 7 dạng replica set
npm run start:dev                                        # http://localhost:3100/v1
```

Kiểm tra: mở <http://localhost:3100/health>, thấy `{"status":"ok"}` là được.

Dữ liệu demo (người dùng, bạn bè, sự kiện, cửa hàng, bài đăng, tin nhắn quanh Thảo Điền):

```bash
npm run seed:demo              # tài khoản: minh, lan, vy.pham, hung, chloe, alex — mật khẩu password123; admin: thao
npm run seed:demo -- --live    # như trên, và giữ cho bạn bè demo liên tục gửi vị trí (vị trí chỉ sống 15 phút)
```

Khác:

```bash
npm run db:init      # áp schema, tạo admin đầu tiên, nạp từ cấm
```

Trang quản trị: <http://localhost:3100/admin/>.

Tạo `JWT_SECRET`:

```bash
node -e "console.log(require('crypto').randomBytes(48).toString('base64url'))"
```

> **Đừng** đặt `MONGODB_URI` trong `.env` trên máy trỏ vào database production (`Zenzy` trên Atlas), trừ khi thật sự cần: mọi thao tác thử sẽ ghi thẳng vào dữ liệu thật.

### 2.2. Biến môi trường chính

| Biến | Ý nghĩa |
|---|---|
| `MONGODB_URI` | Chuỗi kết nối MongoDB (phải là replica set; Atlas ở production) |
| `MONGODB_DB` | Tên database (production: `Zenzy`) |
| `JWT_SECRET` | ≥ 32 ký tự ngẫu nhiên; production bắt buộc |
| `PORT` | Cổng (`.env.example`: 3100) |
| `ACCESS_TOKEN_TTL_SECONDS`, `REFRESH_TOKEN_TTL_DAYS` | Thời hạn token (900 giây, 30 ngày) |
| `GOOGLE_CLIENT_IDS` | Client ID được chấp nhận khi đăng nhập Google (Web client ID, cách nhau bằng dấu phẩy) |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`, `MAIL_FROM` | Gửi email mã quên mật khẩu qua SMTP (Gmail App Password, SES SMTP, Brevo...). Trống: server dev ghi mã ra log và trả `dev_code`; production trả 503 `MAIL_NOT_CONFIGURED` |
| `PASSWORD_RESET_TTL_MINUTES` | Mã quên mật khẩu có hiệu lực bao lâu (10 phút) |
| `CORS_ORIGINS` | Origin trình duyệt được gọi (trang admin); app di động không cần |
| `AWS_REGION`, `S3_BUCKET`, `MEDIA_PUBLIC_BASE_URL` | Upload ảnh lên S3 (để trống: lưu ảnh ra đĩa ở `media-local/`) |
| `FCM_SERVICE_ACCOUNT_BASE64` | Push notification qua Firebase |
| `JOBS_ENABLED` | Tác vụ nền: kết thúc sự kiện/deal hết hạn, tắt chia sẻ vị trí hết giờ |

Danh sách đầy đủ: [`zenzy_backend/README.md`](zenzy_backend/README.md). `.env` đã nằm trong `.gitignore`. Trên AWS, bí mật nằm trong **SSM Parameter Store** (`/zenzy/prod/...`), không nằm trong file.

---

## 3. Chạy app

### 3.1. Lần đầu

```bash
npm install          # ở thư mục gốc, nếu chưa chạy (đã gồm flutter pub get)
```

### 3.2. Từ VS Code (giống nút Run của Android Studio)

1. **File → Open Folder** → mở thư mục **`zenzy_frontend`** (không mở thư mục gốc).
2. Góc phải dưới thanh trạng thái: chọn thiết bị (emulator hoặc điện thoại).
3. Tab **Run and Debug** (Ctrl+Shift+D) → chọn cấu hình → **F5**.

| Cấu hình | Dùng khi | App gọi server ở |
|---|---|---|
| **Zenzy (emulator)** | Emulator Android, server chạy trên máy | `http://10.0.2.2:3100/v1` (10.0.2.2 = máy tính, nhìn từ emulator) |
| **Zenzy (điện thoại thật)** | Điện thoại cắm cáp hoặc gỡ lỗi qua Wi‑Fi, server chạy trên máy | `http://127.0.0.1:3100/v1`, kèm task `adb reverse` tự chuyển cổng 3100 của điện thoại về máy tính |
| **Zenzy (server AWS)** | Emulator hoặc điện thoại | `https://zenzy.dpdns.org/v1` |

Khi app đang chạy: lưu file là cập nhật ngay (hot reload), **Ctrl+Shift+F5** để khởi động lại.

### 3.3. Từ dòng lệnh

```bash
flutter run                                                         # emulator, server trên máy
flutter run --dart-define=API_BASE_URL=https://zenzy.dpdns.org/v1   # gọi server AWS
```

### 3.4. Chuẩn bị điện thoại thật

1. **Cài đặt → Thông tin điện thoại** → bấm 7 lần vào **Số hiệu bản tạo** để bật *Tùy chọn nhà phát triển*.
2. Bật **Gỡ lỗi USB**. Xiaomi/Oppo bật thêm **Cài đặt qua USB**.
3. Cắm cáp, chọn **Luôn cho phép** khi điện thoại hỏi.

Không có thiết bị trong danh sách: chạy `flutter devices`; trên Windows có thể cần USB driver của hãng hoặc *Google USB Driver* (Android Studio → SDK Manager).

### 3.5. Chạy không dây (Wi‑Fi)

Tính năng *Pair Devices Using Wi‑Fi* trong Device Manager của Android Studio là gỡ lỗi qua **Wi‑Fi** (không phải Bluetooth). VS Code và Android Studio dùng chung `adb`, nên ghép đôi bằng Android Studio xong là VS Code thấy điện thoại. Hoặc ghép bằng lệnh:

1. Điện thoại và máy tính cùng mạng Wi‑Fi.
2. Điện thoại: **Tùy chọn nhà phát triển → Gỡ lỗi không dây** → **Ghép nối thiết bị bằng mã ghép nối**.
3. Ghép đôi (một lần) rồi kết nối (mỗi khi mất kết nối):

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
& $adb pair    192.168.1.23:37123 123456   # IP:cổng và mã trên màn ghép nối
& $adb connect 192.168.1.23:41567          # IP:cổng ở màn chính của Gỡ lỗi không dây
```

4. Chạy cấu hình **Zenzy (điện thoại thật)** hoặc **Zenzy (server AWS)**.

### 3.6. Mở thẳng một màn hình (để debug / chụp màn hình)

```bash
adb shell am start -S -n com.zenzy.zenzy_frontend/.MainActivity --es route /feed
flutter run --dart-define=START_ROUTE=/feed
```

Chưa đăng nhập thì chỉ mở được `/`, `/login`, `/register`. Đã đăng nhập:

| Đường dẫn | Màn hình |
|---|---|
| `/` | Home Map |
| `/nearby`, `/search`, `/privacy`, `/consent` | Bạn bè quanh đây, Tìm kiếm, Quyền riêng tư vị trí, Đồng ý của phụ huynh |
| `/event/<id>`, `/new-event`, `/new-event/scheduled`, `/my-events` | Chi tiết sự kiện, Tạo Live Pin, Tạo sự kiện có lịch, Sự kiện của tôi |
| `/shop/<id>`, `/new-shop`, `/my-shops` | Chi tiết cửa hàng, Tạo cửa hàng, Cửa hàng của tôi |
| `/feed`, `/post/<id>`, `/new-post` | Bảng tin, Chi tiết bài, Tạo bài |
| `/messages`, `/new-chat` | Tin nhắn, Tạo chat |
| `/notifications`, `/notification-settings` | Thông báo, Cài đặt thông báo |
| `/profile`, `/profile/<userId>`, `/edit-profile` | Hồ sơ của tôi / người khác, Sửa hồ sơ |
| `/friends`, `/friends/1`, `/friends/2`, `/blocks` | Bạn bè, Lời mời, Tìm bạn, Người đã chặn |
| `/settings`, `/password` | Cài đặt, Đổi mật khẩu |

### 3.7. Gửi bản demo

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://zenzy.dpdns.org/v1 --dart-define=GOOGLE_WEB_CLIENT_ID=<web-client-id>
```

File: `zenzy_frontend/build/app/outputs/flutter-apk/app-release.apk` (thêm `--target-platform android-arm,android-arm64` để bỏ bản x86 cho emulator, nhẹ hơn). Bản này gọi server AWS. Bỏ `GOOGLE_WEB_CLIENT_ID` nếu chưa có.

**Khoá ký release:** `android/key.properties` + `android/app/zenzy-release.jks` (không commit). Không có hai file này thì Gradle ký bằng debug key. **Sao lưu cả hai file** (Drive riêng, password manager): mất khoá thì máy đã cài APK không cập nhật được nữa, phải gỡ ra cài lại. Đăng nhập Google trên APK cần thêm SHA-1 của khoá này vào Android OAuth client (xem 5.3); lấy SHA-1 bằng `keytool -list -v -keystore android/app/zenzy-release.jks -alias zenzy`.

### 3.8. Bản web và trang tải APK (https://zenzy.dpdns.org)

Cùng tên miền với API, Caddy trên EC2 chia đường dẫn (`zenzy_backend/deploy/site/Caddyfile`):

| Đường dẫn | Nội dung |
|---|---|
| `/` | Bản web Flutter: chỉ giao diện điện thoại; mở trên PC thì app nằm trong khung điện thoại ở giữa (`lib/ui/design/phone_frame.dart`). Dành cho người dùng iPhone. |
| `/download/` | Trang tải APK (`deploy/site/download/index.html`), file `/download/zenzy.apk` với `Content-Type: application/vnd.android.package-archive` |
| `/v1`, `/socket.io`, `/health`, `/admin`, `/media` | API như trước |

Đưa bản mới lên (build web + APK, tải lên, cập nhật Caddy):

```powershell
powershell -ExecutionPolicy Bypass -File zenzy_backend\deploy\aws\deploy-site.ps1
```

Bản web gọi API ở cùng tên miền (`/v1`) nên không cần CORS cho API. Cần làm một lần:

- Google Cloud Console → Web client → **Authorized JavaScript origins** thêm `https://zenzy.dpdns.org` (nút Google trên web).
- Upload ảnh từ trình duyệt cần **CORS trên bucket S3** (đã có trong `zenzy-stack.yaml`, áp dụng bằng lệnh `aws cloudformation deploy` ở mục 8).

Khác app Android: dữ liệu offline lưu trong localStorage của trình duyệt; xoá tài khoản Google trên web chưa hỗ trợ xác nhận lại bằng Google (dùng app Android).

---

## 4. Cấu trúc thư mục

```text
Zenzycopy/
├── README_DUC.md                 ← file này
├── FLUTTER_PORT_PROMPT.md        yêu cầu gốc khi dựng giao diện từ Figma
├── UI Mockup/                    ảnh xuất từ Figma
├── Zenzy_Specification (4).pdf   đặc tả hệ thống
│
├── zenzy_frontend/               APP FLUTTER (port của app Kotlin)
│   ├── .vscode/                  launch.json (3 cấu hình chạy) + tasks.json (adb reverse)
│   ├── android/                  project Android (quyền Internet, vị trí)
│   ├── assets/
│   │   ├── svg/<màn hình>/       icon, minh hoạ xuất từ Figma (s01…s14, reg, conv, flow, …)
│   │   ├── images/               ảnh PNG của thiết kế (quầng sáng màn Splash…)
│   │   └── fonts/                Inter, Rubik, Gabarito (variable font)
│   ├── tool/fix_masked_svgs.py   sửa SVG Figma bị mask che nét
│   ├── test/widget_test.dart     kiểm tra đọc JSON của API
│   ├── test/features/            unit test ViewModel + Repository của Auth, Chat, Events, Feed, Map, Privacy, Report, Shops
│   ├── test/data/                unit test các Repository còn lại (User, Friend, Notification)
│   └── lib/
│       ├── main.dart             khởi động: edge-to-edge, ngôn ngữ, phiên đăng nhập
│       ├── app.dart              MaterialApp, điều hướng, scale 402px, tiếng Việt/Anh
│       ├── core/config/env.dart  địa chỉ API, tâm bản đồ, style bản đồ
│       ├── core/state/load_state.dart   Loading / Ready / Failed + LoadVM (không phụ thuộc widget)
│       ├── core/utils/validators.dart   quy tắc username, email, mật khẩu
│       ├── features/             các feature đã theo MVVM (spec 4.5), mỗi feature có data/, viewmodel/, view/
│       │   ├── auth/                 đăng nhập, đăng ký, xác minh email, Google, quên mật khẩu, phụ huynh đồng ý
│       │   ├── chat/                 danh sách hội thoại, phòng chat (hàng đợi offline), tạo chat / nhóm
│       │   ├── events/               chi tiết, tạo/sửa, quản lý yêu cầu, sự kiện của tôi, chọn vị trí
│       │   ├── feed/                 bảng tin, tạo/sửa bài, chi tiết bài + bình luận
│       │   ├── map/                  bản đồ chính, bạn bè gần đây, tìm kiếm
│       │   ├── privacy/              quyền riêng tư vị trí (Ghost Mode, người xem, thời hạn)
│       │   ├── report/               form báo cáo nội dung / người dùng
│       │   └── shops/                chi tiết cửa hàng, tạo/sửa, cửa hàng của tôi, flash deal
│       ├── models/lat_lon.dart   một điểm trên bản đồ + khoảng cách
│       ├── services/location_service.dart   giao diện vị trí thiết bị và quyền vị trí
│       ├── data/                 ≈ data/ của app Kotlin
│       │   ├── api.dart              HTTP: Bearer token, tự làm mới token, idempotency key, cache offline, upload ảnh
│       │   ├── models.dart           dạng JSON của API (Me, Event, Shop, Post, Conversation…)
│       │   ├── repositories.dart     mỗi miền một repository + hàng đợi chat offline
│       │   ├── realtime.dart         Socket.IO: vị trí bạn bè, sự kiện, tin nhắn, thông báo
│       │   ├── session.dart          phiên dùng chung (`app`): người dùng, quyền riêng tư, chia sẻ vị trí
│       │   └── token_store.dart      lưu token mã hoá (flutter_secure_storage)
│       └── ui/                   ≈ ui/ của app Kotlin
│           ├── design/               token Figma (design.dart), thanh điều hướng, Splash, 3 trạng thái Nearby
│           ├── components.dart       TopBar, nút, ô nhập, avatar, thẻ, trạng thái rỗng/lỗi/offline, sheet, hộp xác nhận
│           ├── shell.dart            khung tab + bảng "Tạo", nén & tải ảnh
│           ├── nav.dart              danh sách màn hình + điều hướng
│           ├── state.dart            Loading / Ready / Failed cho từng màn
│           ├── geo_map.dart          bản đồ MapLibre + pin + điều khiển camera
│           ├── i18n.dart, strings_vi.dart   tiếng Việt (453 chuỗi, chuyển từ app Kotlin)
│           ├── time.dart             định dạng ngày giờ theo múi giờ máy
│           └── screens/              profile (bạn bè, hồ sơ, thông báo, cài đặt: chưa chuyển sang MVVM)
│
└── zenzy_backend/                SERVER (giống hệt bản đang chạy trên AWS)
    ├── src/
    │   ├── main.ts, bootstrap.ts         khởi động, prefix /v1 (trừ /health), helmet, CORS
    │   ├── app.module.ts                 ghép các module
    │   ├── core/                         config, kết nối Mongo + schema/index, phân quyền tập trung
    │   │                                 (access.service.ts), Socket.IO, thông báo/push, từ cấm,
    │   │                                 idempotency, media S3, tác vụ nền
    │   ├── common/http.ts                định dạng lỗi, guard xác thực, validate, phân trang
    │   └── auth/ users/ location/ friends/ events/ shops/ posts/ chat/ notifications/ moderation/
    ├── scripts/                      db-init (schema, admin, từ cấm), seed-demo (dữ liệu demo)
    ├── test/                         45 test e2e (HTTP + Socket.IO thật, MongoDB trong bộ nhớ)
    ├── admin/                        trang quản trị web (/admin/)
    ├── deploy/aws/                   zenzy-stack.yaml (CloudFormation) + deploy.ps1
    ├── docs/API.md                   tài liệu API đầy đủ (request/response)
    ├── docs/DEPLOY-AWS.md            hướng dẫn dựng AWS từ đầu
    ├── Dockerfile, docker-compose.dev.yml
    └── .env.example
```

> CI nằm ở `.github/workflows/ci.yml` (thư mục gốc): mỗi lần push chạy typecheck + lint + test của server và `flutter analyze` + `flutter test` của app (NFR-18).
>
> `zenzy_frontend/lib/features` hiện có `auth/`, `chat/`, `events/`, `feed/`, `map/`, `privacy/`, `report/` và `shops/`. Phần còn lại (bạn bè, hồ sơ, thông báo, cài đặt) vẫn nằm ở `lib/ui/screens` + `lib/data/repositories.dart` và sẽ được chuyển dần sang MVVM. Các file khung `// TODO` cũ đã xoá hết. Tiến độ ghi ở `NHAT_KY.md`.

---

## 5. App hoạt động như thế nào

### 5.1. Giao diện theo Figma

- **Scale 402px:** mọi frame Figma rộng 402px. `DesignScale` (trong `ui/design/design.dart`) scale toàn bộ UI sao cho chiều rộng màn hình = 402 đơn vị, nên code dùng thẳng số px của Figma trên mọi điện thoại. Cỡ chữ hệ thống không ảnh hưởng.
- **Widget dựng sẵn:** `T` (chữ theo Figma, tự dịch), `Svg`, `Bx` (hộp có nền, bo góc, viền, bóng, bấm), `Col`/`Rw` (cột/hàng có khoảng cách), `zShadow` (bóng đổ đúng thông số Figma).
- **Màu:** lớp `Z` (navy `#1A1B2F`, coral `#FF5C5C`, purple, lavender…). **Font:** Inter.
- **Status bar / navigation bar:** dùng của Android thật.
- Splash, Login/Register, Home Map, Nearby (đang tải · ghost mode · lỗi), Location Privacy, thanh điều hướng dùng đúng thiết kế Figma; các màn chức năng mới (giống app Kotlin) dựng bằng cùng bộ token.

### 5.2. Luồng dữ liệu

```text
Màn hình ──► LoadVM / Load (Loading · Ready · Failed) ──► Repository ──► Api (Dio) ──► Server /v1
Các feature trong lib/features:  View ──► ViewModel (ChangeNotifier) ──► Repository ──► Api (Dio) ──► Server /v1
   ▲                                                                       │
   └──────────── Realtime (Socket.IO): vị trí, sự kiện, tin nhắn, thông báo ◄──┘
```

- **Api** (`data/api.dart`): gắn `Authorization: Bearer`; gặp 401 thì gọi `/auth/refresh` đúng một lần (refresh token xoay vòng) rồi thử lại; refresh hỏng thì kết thúc phiên và về màn đăng nhập.
- **Offline (NFR-05):** các danh sách chính được lưu ra file; mất mạng thì hiện bản đã lưu kèm banner "Bạn đang ngoại tuyến".
- **Không tạo trùng (NFR-06):** tạo sự kiện, xin tham gia, đăng bài, gửi tin, báo cáo đều kèm `Idempotency-Key`.
- **Chat offline:** tin gửi lúc mất mạng vào hàng đợi trên máy, tự gửi lại mỗi 10 giây và khi socket kết nối lại.
- **Lỗi:** mã lỗi của server (`EVENT_LIMIT`, `BANNED_KEYWORD`…) được dịch thành câu dễ hiểu (tiếng Anh/Việt).

### 5.3. Đăng nhập và phiên

- Đăng ký bằng **username** (3–30 ký tự `a-z 0-9 _ .`), mật khẩu ≥ 8 ký tự, ngày sinh và **email** (bản Flutter bắt buộc; API vẫn cho phép bỏ trống để app Kotlin chạy được); đăng nhập bằng username + mật khẩu. Email sửa được ở *Edit Profile*.
- **Quên mật khẩu:** ở màn đăng nhập bấm *Quên mật khẩu?* → nhập username hoặc email → server gửi **mã 6 số** về email (`POST /auth/password/forgot`, hiệu lực 10 phút, tối đa 3 lần/15 phút mỗi tài khoản; server trả lời giống nhau dù tài khoản có tồn tại hay không) → nhập mã + mật khẩu mới (`POST /auth/password/reset`), không cần mật khẩu cũ; mọi phiên cũ bị đăng xuất. Chống dò mã: 5 lần sai mỗi mã, 10 lần sai mỗi tài khoản trong 24 giờ, 20 lần thử mỗi IP trong 15 phút.
- **Đổi email** ở *Edit Profile* phải nhập lại mật khẩu (tài khoản chỉ dùng Google: đăng nhập Google lại), vì email là nơi nhận mã quên mật khẩu. **Đổi mật khẩu** đăng xuất mọi máy khác, giữ phiên hiện tại. Khi server không có SMTP (local), mã được điền sẵn vào ô nhập để thử.
- Token lưu mã hoá trên máy; mở lại app là vào thẳng bản đồ.
- Sau khi đăng nhập: nối socket, đếm thông báo chưa đọc mỗi phút, bắt đầu đọc vị trí (nếu đã cho phép).
- **Đăng nhập Google** (`google_sign_in` 7, Credential Manager): cần `--dart-define=GOOGLE_WEB_CLIENT_ID=<Web client ID>` khi build và `GOOGLE_CLIENT_IDS` cùng giá trị ở server. Lần đầu server trả `PROFILE_REQUIRED` → màn chọn username + ngày sinh. Chưa có client ID thì nút báo chưa cấu hình. Tạo client ID ở Google Cloud Console → *APIs & Services → Credentials*: một **Android** client (package `com.zenzy.zenzy_frontend`, SHA-1 của keystore ký app) và một **Web** client (giá trị dùng cho app và server).

### 5.4. Bản đồ và vị trí

- `ui/geo_map.dart`: **MapLibre** + tile **OpenFreeMap** (miễn phí, không cần key). Pin là widget Flutter gắn theo toạ độ, đi theo bản đồ khi kéo/zoom.
- **Home Map** tải bạn bè, sự kiện, cửa hàng trong 5 km quanh tâm bản đồ mỗi khi bản đồ dừng (`GET /map/nearby`); vị trí bạn bè cập nhật qua socket, socket mất thì 30 giây tải lại một lần.
- Chip Friends / Events / Shops bật tắt từng loại; chạm marker hiện thẻ tóm tắt (nhắn tin, xem sự kiện, xem cửa hàng). Nút định vị xin quyền và đưa camera về chỗ người dùng.
- **Chia sẻ vị trí** (`data/session.dart`): đọc GPS mỗi 15 giây, chỉ gửi lên server khi đang bật chia sẻ và không ở Ghost Mode, khi đi xa hơn 20 m hoặc mỗi 2 phút.
- **Quyền riêng tư:** Ghost Mode, ai xem được (bạn bè / bạn thân), thời hạn (1 h, 8 h, 24 h, đến khi tắt), ẩn với từng người, vị trí chính xác hay ~1 km.

### 5.5. Các chức năng

| Nhóm | Chức năng |
|---|---|
| Sự kiện / Live Pin | Tạo live pin (1–8 giờ) hoặc sự kiện có lịch, chọn vị trí trên bản đồ, giới hạn người, chỉ bạn thân; xin tham gia, huỷ yêu cầu, rời; người tổ chức duyệt / từ chối / mời ra, sửa, huỷ; chat sự kiện |
| Cửa hàng | Tạo / sửa cửa hàng (ảnh bìa, menu có ảnh, vị trí), chờ admin duyệt; flash deal đếm ngược, kết thúc sớm |
| Bảng tin | 3 tab (Cho bạn, Bạn bè, Gần đây), cuộn vô tận, like, lưu, bình luận, đăng tối đa 4 ảnh (nén ≤ 500 KB), sửa / xoá / báo cáo |
| Tin nhắn | Chat 1-1, nhóm, chat sự kiện; realtime; giữ lâu để tắt tiếng / ẩn hội thoại |
| Bạn bè | Tìm theo username, gửi / nhận / huỷ lời mời, bạn thân, chặn / bỏ chặn, báo cáo |
| Thông báo | Danh sách realtime, đánh dấu đã đọc, chạm để mở đúng màn, bật/tắt từng loại |
| Tài khoản | Sửa hồ sơ + ảnh đại diện, đổi mật khẩu, đổi ngôn ngữ, đăng xuất, xoá tài khoản, đồng ý của phụ huynh (< 16 tuổi) |

Nút "+" ở thanh điều hướng mở bảng Tạo: Live Pin, Sự kiện có lịch, Bài đăng, Cửa hàng.

### 5.6. Asset

- SVG và PNG copy từ project Kotlin, tên file theo màn hình (`svg/s03/coffee.svg`, `images/s01_glow_navy_px.png`…).
- Figma xuất nét viền dạng *mask*, khiến `flutter_svg` ẩn mất phần nét nằm ngoài hình (ví dụ cán kính lúp). `tool/fix_masked_svgs.py` tách các nét đó ra khỏi mask, hình dạng không đổi. Chạy lại sau khi copy SVG mới:

```bash
python tool/fix_masked_svgs.py
```

---

## 6. Server hoạt động như thế nào

Server viết theo `Zenzy_Specification` (mục 2.3, 2.5, 3, 4, 5). Tài liệu API đầy đủ: [`zenzy_backend/docs/API.md`](zenzy_backend/docs/API.md).

- **NestJS 11**, REST dưới `/v1` (riêng `/health` không có prefix), **Socket.IO** chạy cùng tiến trình cho realtime (vị trí bạn bè, tin nhắn, thông báo).
- **MongoDB** (Atlas ở production): index 2dsphere cho toạ độ, TTL index (vị trí hết hạn sau 15 phút, refresh token), unique index, JSON Schema validator, transaction nhiều tài liệu.
- **Xác thực:** đăng ký/đăng nhập bằng **username + mật khẩu** (bcrypt, lưu riêng ở collection `credentials`) hoặc **Google ID token**. Access token JWT 15 phút + refresh token 30 ngày (lưu dạng hash, xoay vòng mỗi lần dùng). Giới hạn 5 lần đăng nhập sai / 15 phút.
- **Mọi route trừ auth và health đều cần token.** Lỗi có dạng `{ code, message, timestamp }` với `code` là chữ (`NOT_FOUND`, `UNAUTHENTICATED`, `INVALID_INPUT`…).
- **Phân quyền tập trung** ở `src/core/access.service.ts`: ai được thấy vị trí, sự kiện, cửa hàng, bài đăng (Ghost Mode, chỉ bạn bè, bạn thân, chặn) — dùng chung cho REST và Socket.IO.
- **Quy tắc nghiệp vụ:** tối đa 5 sự kiện đang hoạt động/người (BR-02), cửa hàng phải được admin duyệt (BR-04), bài bị 3 người khác nhau báo cáo tự ẩn (BR-03), từ cấm trả 422 (BR-01), nhật ký admin chỉ ghi thêm (BR-07).
- **Live pin** = sự kiện tạo không có `start_time` (bắt đầu ngay, cần `end_time`).
- **Media:** upload có chữ ký lên S3, đọc qua `MEDIA_PUBLIC_BASE_URL`.

### Nhóm API chính

| Nhóm | Ví dụ |
|---|---|
| Auth & tài khoản | `POST /auth/register` `{username, password, date_of_birth, email?}`, `POST /auth/login`, `/auth/google`, `POST /auth/password/forgot` `{login}`, `POST /auth/password/reset` `{login, code, new_password}`, `/auth/refresh`, `/auth/logout`, `GET/PATCH /me` |
| Vị trí & bản đồ | `GET/PUT /me/privacy`, `PUT /me/location`, `GET /map/nearby`, `GET /search` |
| Bạn bè & chặn | `/friends`, `/friends/requests`, `/blocks` |
| Sự kiện & live pin | `/events`, `/events/:id`, `/events/:id/requests`, `/events/:id/participants`, `/me/events` |
| Cửa hàng & flash deal | `POST /shops`, `GET /me/shops`, `/shops/:id`, `/shops/:id/deals` |
| Bảng tin & upload | `/posts`, `/posts/:id/like`, `/posts/:id/comments`, `/me/saved-posts`, `POST /uploads/sign` |
| Chat | `/conversations`, `/conversations/:id/messages`, `/conversations/:id/read` |
| Thông báo | `/notifications`, `/notifications/read-all`, `/me/notification-settings`, `/me/device-tokens` |
| Báo cáo & admin | `POST /reports`, `/admin/reports`, `/admin/shops`, `/admin/users` |

---

## 7. Kiểm tra và build

```bash
# App
cd zenzy_frontend
flutter analyze
flutter test test/widget_test.dart
flutter build apk --debug

# Server
cd zenzy_backend
npm run typecheck
npm run lint
npm test          # 73 test e2e cho toàn bộ API, ~1 phút; lần đầu tải MongoDB (~100 MB)
npm run build
docker build -t zenzy-api .
```

---

## 8. Deploy lên AWS

Hạ tầng đang chạy (dựng bằng CloudFormation, stack `zenzy`, vùng `ap-southeast-1`):

```text
Điện thoại ──HTTPS──► zenzy.dpdns.org (Elastic IP 52.76.95.171)
                        └─ EC2 t3.micro, Docker Compose ở /opt/zenzy
                             ├─ caddy : HTTPS tự động (Let's Encrypt)
                             └─ api   : image từ ECR (zenzy-api)
                                  ├─ bí mật: SSM Parameter Store /zenzy/prod/*
                                  ├─ ảnh: S3
                                  └─ dữ liệu: MongoDB Atlas, database "Zenzy"
```

### Đưa bản mới lên (mỗi lần sửa code server)

Cần Docker Desktop đang chạy và AWS CLI đã đăng nhập:

```powershell
powershell -ExecutionPolicy Bypass -File zenzy_backend\deploy\aws\deploy.ps1 -Region ap-southeast-1 -StackName zenzy
```

Script build image, đẩy lên ECR rồi khởi động lại container `api` trên EC2 qua SSM. Kiểm tra: `https://zenzy.dpdns.org/health`.

> **Một nguồn code duy nhất:** server này đang phục vụ cả app Kotlin lẫn app Flutter. Bản code trong `AndroidStudioProjects/zenzy/server` và `zenzy_backend` hiện giống nhau; hãy chọn **một** nơi để sửa và deploy, nếu không hai bản sẽ lệch và lần deploy sau có thể làm hỏng app kia.

Dựng hạ tầng từ đầu (tài khoản AWS mới): [`zenzy_backend/docs/DEPLOY-AWS.md`](zenzy_backend/docs/DEPLOY-AWS.md).

---

## 9. Khác với app Kotlin / chưa làm

- **Thông báo hệ thống khi app chạy nền:** app Kotlin tự hiện notification Android khi có tin qua socket lúc app ở nền; bản Flutter chưa có (cần thêm `flutter_local_notifications`). Push FCM khi app đã đóng: cả hai bản đều chưa có (cần dự án Firebase).
- **Xin quyền thông báo (Android 13+):** app Kotlin xin khi gửi lời mời kết bạn / xin tham gia; bản Flutter chưa xin vì chưa hiện notification.
- **Đăng nhập Google:** bản Flutter đã nối `google_sign_in`, chỉ còn thiếu client ID (xem 5.3). **Quên mật khẩu** qua email là tính năng thêm so với app Kotlin.
- Chưa thử trên điện thoại thật; chưa thử upload ảnh với S3 thật (server local lưu ảnh ra đĩa).
