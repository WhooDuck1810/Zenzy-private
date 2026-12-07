# Đánh giá giao diện Zenzy (05/12/2026, bản 1.8.1)

Góc nhìn: designer sản phẩm, xét **dễ dùng**, **đẹp mắt**, **rõ ràng** và **có cá tính riêng hay bị "bê tông hoá"**
(trông như mọi app template khác). Màn đã xem trên bản web chạy local (khung 400×860, dữ liệu seed):
bản đồ, thẻ ghim, chi tiết cửa hàng, tìm kiếm + bộ lọc, menu Tạo, tạo sự kiện, tạo cửa hàng, Feed, Tin nhắn,
Hồ sơ, Sự kiện của tôi, chi tiết sự kiện.

## Đã làm tới bản 1.12.0 (08/12/2026)

- ✅ Ảnh sự kiện; ghim hiện ảnh cửa hàng / sự kiện; nền màu theo loại khi chưa có ảnh.
- ✅ Bản đồ màu riêng (`zenzy_frontend/assets/map/zenzy_style.json`), gom cụm ghim (1.10.0).
- ✅ Thẻ địa điểm và "Đi cùng" trong bài check-in (chưa có bản đồ thu nhỏ); "Chỉ đường" và "Rủ bạn" ở trang cửa hàng.
- ✅ Icon tim, toạ độ thô, chọn loại sự kiện, nút Edit Profile, màn tìm kiếm trống, "1 requests waiting".
- ✅ Tương phản: coral cho nút và chữ là `#D32F45`, tím `#6A53CF`, viền ô nhập `#8E91A9`; có test tự động
  (`test/ui/contrast_test.dart`). `#FF5C5C` chỉ còn để trang trí.
- Đính chính: ba chip trên bản đồ **có** phân biệt bật (coral) và tắt (trắng); nhận xét "luôn tô đặc" bên dưới là sai.
- ✅ 1.12.0: icon theo từng môn / chủ đề / món (`lib/ui/topic_icons.dart`), chữ tối thiểu 12 px (nhãn ghim và thanh dưới
  11 px), giọng văn, logo ghim chữ Z, mặc định tiếng Việt, tên đường tiếng Việt, nhãn ưu đãi "-25%".
- ✅ 1.12.0: tìm kiếm một hàng chip + sheet khoảng cách + tìm nhanh, chạm hàng mở chi tiết; sheet Tạo đóng đúng; "Huỷ sự
  kiện" vào menu ⋯; chip bản đồ có số lượng; ghim live có vòng sáng và số người; quán có ưu đãi viền đỏ; tim nảy nhẹ; hồ
  sơ có thẻ vị trí / sự kiện sắp tới; màu avatar cố định theo id; còn hai kiểu chọn (segmented và chip).
- Làm khác đề xuất: bản đồ thu nhỏ chỉ ở trang bài viết, trang và form sự kiện, không ở từng thẻ trong bảng tin (mỗi cái
  là một bản đồ thật, quá nặng cho danh sách). Viền ghim bạn bè theo trạng thái: chưa làm. Chọn "Đang diễn ra / Hẹn
  trước" vẫn là segmented, không đổi thành công tắc.

## Ấn tượng chung

Khung sườn sạch, nhất quán (thẻ bo góc 16, một màu nhấn coral, chữ navy, khoảng trắng hợp lý), luồng chính
(bản đồ → thẻ → chi tiết) ngắn và dễ hiểu. Vấn đề lớn nhất không nằm ở bố cục mà ở **nội dung hình ảnh**: gần như
mọi chỗ lẽ ra có ảnh hoặc dấu ấn riêng (đầu trang cửa hàng, sự kiện, món trong menu, bài viết, ghim) đều đang là
**icon minh hoạ chung chung trên khối màu phẳng**. Vì vậy app trông "đúng chuẩn" nhưng chưa có hồn, chưa ra chất
"bản đồ sống của sinh viên Sài Gòn".

## Khả năng sử dụng

| Vấn đề | Mức độ | Đề xuất |
|---|---|---|
| **Tìm không dấu không ra kết quả**: gõ "cafe" hay "ca phe" thì "Sân Vườn Cà Phê Xanh" không hiện, phải gõ đủ "cà phê". Người Việt gõ không dấu rất thường xuyên. | 🔴 Nghiêm trọng | ✅ **Đã sửa ở 1.8.2**: `vietnameseRegex()` bỏ dấu từ khoá và khớp mọi biến thể có dấu; "cafe"/"coffee" khớp "cà phê". |
| **Chạm kết quả tìm kiếm thì bản đồ không bay tới điểm đó** (thử với sự kiện cách 4,7 km). Nguyên nhân: màn bản đồ cũ nằm dưới màn tìm kiếm nhận `mapFocus` rồi xoá nó, sau đó `Nav.tab` dựng màn bản đồ mới nên không còn gì để bay tới. Lỗi xảy ra cả trên điện thoại. | 🔴 Nghiêm trọng | ✅ **Đã sửa ở 1.8.2**: `takeMapFocus` chỉ lấy điểm khi màn bản đồ đang hiện trên cùng (`ModalRoute.isCurrentOf`), có widget test. |
| Màn tìm kiếm khi chưa gõ gì và chưa bật vị trí: **trống trơn**, không gợi ý gì. | 🟡 Vừa | Empty state: "Bật vị trí để xem quanh bạn" và vài gợi ý nhanh ("Cà phê học bài", "Bóng rổ tối nay", "Đang giảm giá"). |
| **Nút "Thích" trong Feed dùng icon trái tim bị gạch chéo** (`s10/heart_off`), kể cả khi đã thích. Người dùng sẽ hiểu là "bỏ thích / ẩn". | 🟡 Vừa | Dùng trái tim viền khi chưa thích và trái tim tô coral khi đã thích, có hiệu ứng nảy nhẹ khi bấm. |
| Tạo sự kiện: ô Địa điểm hiện **toạ độ thô** "10.80350, 106.73500". | 🟡 Vừa | Hiện tên đường/khu (reverse geocode) hoặc "Vị trí đã ghim trên bản đồ" kèm bản đồ thu nhỏ. |
| Tạo sự kiện: **hai hàng nút chọn chồng nhau** (Live/Scheduled, rồi Event/Sports/Study/Other) cùng kiểu và cùng màu coral, khó phân biệt đâu là chế độ, đâu là loại. Placeholder "Give your pin a title" sai ngữ cảnh khi chọn Scheduled. | 🟡 Vừa | Loại sự kiện thành chip có icon/emoji (🏀 Thể thao, 📚 Học nhóm, 🎉 Sự kiện); chế độ thành công tắc "Bắt đầu ngay". Placeholder đổi theo chế độ. |
| **Chưa có ảnh cho sự kiện** (form tạo cửa hàng có "Add cover photo", form sự kiện thì không). | 🟡 Vừa | Đã nằm trong việc còn lại: thêm ảnh bìa cho sự kiện, dùng lại component ảnh bìa của cửa hàng. |
| Ba chip Bạn bè / Sự kiện / Cửa hàng trên bản đồ **luôn tô đặc coral**, nên không biết chip nào đang bật hay tắt. | 🟡 Vừa | Bật thì tô đặc, tắt thì viền xám và icon xám, cộng thêm số lượng ("Sự kiện · 12"). |
| Màn tìm kiếm có **ba tầng lọc** (Tất cả/Shops/Events/People, rồi chip loại, rồi thanh khoảng cách) với hai kiểu chip khác nhau. Chip "With a deal" bị cắt chữ. | 🟢 Nhỏ | Gộp chip loại và "Có ưu đãi" vào một hàng cuộn. Thanh khoảng cách thu thành một chip "≤ 3 km ▾" mở sheet. |
| Hàng kết quả tìm kiếm: chạm cả hàng thì về bản đồ, còn mũi tên ↗ nhỏ thì mở chi tiết. Mũi tên ↗ hay được hiểu là "mở link ngoài". | 🟢 Nhỏ | Chạm hàng thì mở chi tiết (điều người dùng mong đợi); thêm nút icon ghim "Xem trên bản đồ". |
| Sau khi bấm quay lại từ form Tạo, **sheet Tạo vẫn mở**. | 🟢 Nhỏ | Đóng sheet khi mở form, hoặc giữ nếu cố ý nhưng làm tối nền bớt. |
| Chi tiết sự kiện: "Cancel event" cùng màu coral với hành động chính; "1 requests waiting" sai ngữ pháp. | 🟢 Nhỏ | Huỷ sự kiện thành nút chữ đỏ hoặc nằm trong menu ⋯; sửa số nhiều (tiếng Việt thì không có vấn đề này). |

## Thứ bậc thị giác

- **Thứ hút mắt đầu tiên**:
  - Bản đồ: thẻ "See who's around you" và nút coral "Allow location". Đúng với người mới.
  - Hồ sơ của chính mình: nút **Edit Profile** coral to nhất màn. Sai: đây là hành động hiếm dùng.
    Nên để nút viền nhỏ; chỗ nổi bật dành cho thứ "sống" (đang chia sẻ vị trí với ai, sự kiện sắp tới).
- **Luồng đọc**: chi tiết cửa hàng và chi tiết sự kiện đọc tốt từ tiêu đề → thời gian/địa điểm → hành động.
  Thẻ Flash Deal có viền hồng là điểm sáng.
- **Nhấn mạnh sai chỗ**:
  - Khối đầu trang navy/tím chiếm ~20% màn hình chỉ để chứa một icon.
  - Cửa hàng không có hành động chính nào (chỉ ô viền "View on map"), dù người dùng ở đây để **đi đến** hoặc **rủ bạn**.
    Nên có nút chính "Chỉ đường", nút phụ "Rủ bạn" (mở chat kèm thẻ cửa hàng).

## Tính nhất quán

| Thành phần | Vấn đề | Đề xuất |
|---|---|---|
| Ngôn ngữ | Giao diện tiếng Anh nhưng nhãn ghim là "Giảm 25%", tên đường lẫn tiếng Anh ("Road No.1 Lang") và tiếng Việt. Web mặc định tiếng Anh. | Mặc định tiếng Việt cho người dùng VN; nhãn ưu đãi lấy qua `tr()`. |
| Chip/segmented | Ít nhất 3 kiểu: chip coral đặc (bản đồ), segmented nền tím nhạt (tìm kiếm, tạo sự kiện), chip viền trắng (bộ lọc). | Chốt 2 kiểu: segmented cho chế độ loại trừ nhau, chip cho bộ lọc bật/tắt, cùng trạng thái chọn. |
| Icon loại sự kiện | Mọi sự kiện Sports đều là quả bóng rổ (kể cả "Chạy 10K"). Món trong menu đều là cùng một cốc cà phê. | Icon theo môn (chạy, bóng đá, cầu lông…) hoặc emoji do người tạo chọn. Món ăn không có ảnh thì dùng chữ cái đầu trên màu ngẫu nhiên ổn định, hoặc không có icon. |
| Avatar | Chữ cái đầu trong vòng màu pastel: ổn, nhưng hồ sơ dùng xanh lá còn Feed dùng xanh dương/cam. | Màu avatar suy ra từ id người dùng, giống nhau ở mọi nơi. |

## Khả năng truy cập

- **Tương phản màu** (WCAG AA cần 4,5:1 cho chữ thường):
  - Chữ trắng trên nút coral `#FF5C5C`: **3,03:1**, ❌ trượt với chữ 14–16px.
    Sửa bằng coral đậm hơn cho nút (vd. `#E5484D`, ~4,5:1) và giữ `#FF5C5C` cho mảng trang trí.
  - Chữ coral trên nền trắng ("Change", "Directions", "Manage"): **3,03:1**, ❌ trượt.
  - Chữ tím `#7C66DC` trên trắng (giờ đăng, tab phụ, placeholder): **4,38:1**, ⚠️ sát ngưỡng; chữ 11px thì trượt.
    Trên nền lavender còn **3,63:1**.
  - Xám phụ `#6B7085` trên trắng: **4,90:1**, ✅ đạt.
  - Viền ô nhập `#EBEFF5` trên trắng: **1,15:1**. Ô nhập gần như vô hình; WCAG 1.4.11 cần 3:1 cho ranh giới điều khiển.
- **Vùng chạm**: phần lớn ≥ 44px (nút like/comment có `minH: 44`), tốt. Các chip lọc ~32px nên nâng lên 40px.
- **Cỡ chữ**: nhiều meta 11px (giờ, khoảng cách, địa chỉ). Nên tối thiểu 12px, nhất là màu tím.

## Điều đang làm tốt

- Một màu nhấn duy nhất và hệ thẻ bo góc giống nhau xuyên suốt; app trông gọn và "một nhà".
- Thẻ ghim dưới bản đồ (tên, deal, nút View, nút đóng) gọn, đọc lướt được.
- Thẻ Flash Deal có đồng hồ đếm ("21 h 5 min left"), tạo cảm giác gấp mà không ồn ào.
- Chi tiết sự kiện có đủ: thời gian, địa điểm + khoảng cách + Chỉ đường, chủ sự kiện, người tham gia, chat nhóm.
- Thông báo xin vị trí giải thích rõ lý do ("chỉ khi đang mở app"), đúng tinh thần quyền riêng tư.

## Vì sao trông "bê tông hoá" và cách thoát

1. **Bản đồ xám mặc định.** Style OpenFreeMap Positron đẹp nhưng ai cũng dùng. Có thể sửa style JSON
   (miễn phí): nước xanh ngọc nhạt, công viên xanh lá ấm, đường chính kem, POI sinh viên (trường, thư viện, sân)
   tô nhẹ. Một bản đồ có màu riêng là nhận diện mạnh nhất của một app bản đồ.
2. **Ghim đều là đĩa đen + icon.** Nên để ghim kể chuyện:
   - Sự kiện đang diễn ra: vòng sáng nhấp nháy và số người.
   - Cửa hàng có deal: ghim coral, nhãn "-25%".
   - Bạn bè: ảnh đại diện với viền theo trạng thái.
   - Cụm ghim: số lượng thay vì chồng lên nhau.
3. **Không có ảnh.** Ảnh bìa sự kiện/cửa hàng, ảnh món, ảnh trong bài check-in sẽ thay đổi cảm nhận nhiều hơn mọi chỉnh sửa
   khác. Khi chưa có ảnh, đừng dùng khối navy + icon xám. Dùng **gradient theo loại**
   (thể thao cam→đỏ, học tím→xanh, ăn uống vàng→coral) với emoji lớn, hoặc một bản đồ tĩnh thu nhỏ đúng vị trí đó.
4. **Feed toàn chữ, mọi thẻ cùng một khuôn.** Bài check-in nên có "chip địa điểm" lớn: mini-map, tên quán, khoảng cách
   và nút "Đi cùng" thay cho câu "Ai muốn đi cùng thì nhắn mình nhé!". Đó là hành động thật của app, không chỉ là chữ.
5. **Giọng văn.** "Happening now, nearby people can join" đúng nhưng nhạt. Viết bằng giọng sinh viên Việt:
   "Đang có kèo gần đây", "Rủ hội đi", "Còn 3 chỗ".
6. **Logo/chấm "zenzy".** Wordmark chữ thường kèm chấm coral ổn nhưng màn chào chỉ có một khối vuông coral.
   Nên có biểu tượng riêng (ví dụ ghim bản đồ cách điệu thành chữ Z).

## Ưu tiên đề xuất

1. ~~**Sửa hai lỗi 🔴**: tìm kiếm không dấu (server) và kết quả tìm kiếm không đưa bản đồ tới điểm (app).~~
   ✅ Đã sửa ở 1.8.2.
2. **Ảnh cho sự kiện + header không ảnh có cá tính.** Thêm ảnh bìa sự kiện (đang trong kế hoạch); header fallback
   dùng gradient + emoji theo loại thay cho khối navy + icon. Đây là thay đổi làm app "hết bê tông" rõ nhất.
3. **Ghim và bản đồ có nhận diện riêng.** Ghim theo trạng thái (live, deal, bạn bè, cụm) và một style bản đồ màu riêng.
4. **Sửa tương phản coral và viền ô nhập.** Coral đậm cho nút và chữ, viền ô nhập ≥ 3:1. Ít công, đạt AA.
5. **Dọn các chỗ khó hiểu nhỏ**: icon tim gạch chéo, toạ độ thô, chip luôn tô đặc, tiếng Anh lẫn tiếng Việt,
   nút Edit Profile quá nổi.
