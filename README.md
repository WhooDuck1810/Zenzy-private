# Zenzy

Ứng dụng tìm quán, sự kiện và bạn bè gần bạn trên bản đồ.

Gồm hai phần:

- `zenzy_frontend/`: app Flutter (Android, iOS, web admin).
- `zenzy_backend/`: API NestJS, MongoDB và Redis.

Thiết kế giao diện nằm trong thư mục `UI Mockup/`.

## Chạy nhanh

Yêu cầu: Node.js 20+, Flutter SDK, Docker (để chạy MongoDB và Redis).

1. Cài đặt phụ thuộc, chạy một lần sau khi clone:

   ```powershell
   npm install
   ```

2. Chạy API:

   ```powershell
   npm run server
   ```

3. Chạy app Flutter:

   ```powershell
   cd zenzy_frontend
   flutter pub get
   flutter run
   ```

Kiểm tra toàn bộ (typecheck, lint, test):

```powershell
npm run check
```

## Cấu hình

Biến môi trường của API nằm trong `zenzy_backend/.env.example`. Copy thành `.env` và điền giá trị trước khi chạy.
File `.env`, khoá ký và `google-services.json` không được commit.
