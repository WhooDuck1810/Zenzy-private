# Nhật ký

Ghi lại các đợt thay đổi lớn và lý do. Mục mới nhất ở trên cùng.

## 2026-11-15: đối chiếu code với spec và bắt đầu chuyển app sang MVVM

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
