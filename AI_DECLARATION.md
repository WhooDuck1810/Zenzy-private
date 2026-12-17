# Khai báo sử dụng AI

**Môn:** Mobile Application Development (CO3043), GVHD: Phan Trần Minh Khuê, lớp CLC_HK261 [CC01]
**Sinh viên:** Nguyễn Trần Hữu Đức, MSSV 2252167
**Ngày nộp:** 16/12/2026

## 1. Đề bài và mức AI được phép

Đề bài (rubric A02) không nêu mức sử dụng AI. Theo rubric, việc dùng AI phải được khai báo, nên em khai đầy đủ như dưới đây.

## 2. Công cụ đã dùng

- **Claude Code** (Anthropic), chạy trong ứng dụng desktop, dùng mô hình Claude.
- Không dùng công cụ AI nào khác trong quá trình phát triển phần của em.

## 3. AI đã làm gì

- **Sinh code**: phần lớn code Flutter và NestJS ban đầu được AI viết theo mô tả của em, ví dụ prompt dựng lại giao diện từ thiết kế (`FLUTTER_PORT_PROMPT.md`).
- **Viết tài liệu nháp**: README, CHANGELOG, tài liệu API (`zenzy_backend/docs/API.md`), và file `docs/code-review/` (tài liệu review do AI viết, em đã đọc và dùng để đối chiếu).
- **Hướng dẫn cấu hình**: các bước deploy AWS, tạo tài khoản và cấu hình Google Cloud Console, nút đăng nhập (Sign-in) và Firebase được làm theo hướng dẫn của AI.
- **Giải thích lỗi và đề xuất sửa**: AI đọc log và gợi ý hướng sửa. Em kiểm tra lại từng gợi ý trước khi giữ.
- **Trình bày báo cáo và sửa mockup**: AI giúp dàn trang báo cáo A02 trên Overleaf (LaTeX, bảng, hình), đối chiếu nội dung báo cáo với app đang chạy, thêm bìa, danh sách thành viên và mục lục cho bản A01 (nội dung A01 giữ nguyên bản gốc của nhóm), và sửa lỗi chữ nhỏ trong file mockup Figma (chính tả, tên màn hình, địa điểm cho khớp TP.HCM).
- **Lập kế hoạch**: AI soạn bản nháp kế hoạch, em đọc và chỉnh lại (ví dụ `KE_HOACH_THANG12.md`).

## 4. Phần em trực tiếp làm

- **Quyết định yêu cầu**: em chọn tính năng, quy tắc nghiệp vụ và thứ tự ưu tiên, được ghi trong `KE_HOACH_THANG12.md` và `NHAT_KY.md`. Ví dụ: bạn bè luôn hiện trên bản đồ; chủ quán tự gắn tối đa 3 chủ đề và không cần duyệt lại.
- **Chỉnh sửa và sửa lỗi**: em chỉnh code do AI sinh ra và ghi lỗi đã gặp, cách sửa trong `NHAT_KY.md`.
- **Deploy và giám sát trên AWS**: em chạy script deploy, theo dõi máy chủ và thời gian phản hồi.
- **Build APK và chạy emulator**: em tự build APK, chạy trên emulator và điện thoại thật.
- **Kiểm thử chức năng**: em dùng app trên điện thoại để kiểm tra các tính năng, và kiểm tra trang admin có hoạt động đúng không.
- **Thử tải**: em đo thời gian phản hồi với 20 và 50 người dùng cùng lúc trên máy chủ thật (đợt 11 và 15 trong `NHAT_KY.md`).
- **Đối chiếu với đặc tả**: em đối chiếu code với đặc tả và tiêu chí chấm, ghi việc còn thiếu (đợt 12 trong `NHAT_KY.md`).

## 5. Mức độ hiểu code

- Em hiểu luồng chính của app và cách các phần ghép với nhau: màn hình, bản đồ, thông báo và trang admin.
- Phần cấu hình AWS, Google Cloud và Firebase em làm theo hướng dẫn của AI. Em nắm được từng bước đã làm và kết quả, nhưng chưa giải thích được hết lý do của mọi thiết lập. Em sẽ nói rõ điều này khi vấn đáp.
- Em không ghi chi tiết từng lần dùng AI (số lần sửa prompt). Nhật ký trong `zenzy_fromzero/` chỉ là bản làm thử và không thuộc phần nộp.

## 6. Thành viên khác trong nhóm

- Nhóm có 3 thành viên: Nguyễn Trần Hữu Đức (bản khai này), và hai thành viên khác phụ trách báo cáo, slide và tài liệu đặc tả.
- Bản khai này chỉ nói về phần việc của Đức. Các thành viên khác khai báo việc dùng AI của họ riêng.

---

Họ tên: Nguyễn Trần Hữu Đức
MSSV: 2252167
Ngày: 16/12/2026
