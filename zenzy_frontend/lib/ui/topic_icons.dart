import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart' show IconData;

// Biểu tượng theo chủ đề: môn thể thao, môn học, món ăn... Tên là `t/<mã>`, dùng được ở mọi chỗ nhận tên icon
// (`Svg('t/football')`). Mã của sở thích trùng với mã ở server (`zenzy_backend/src/core/interests.ts`).
// Hình lấy từ bộ Material có sẵn trong Flutter; ba hình bộ đó không có thì vẽ riêng trong `assets/svg/t/`:
// cầu lông, bóng bàn, trà sữa.

const topicIcons = <String, IconData>{
  // Loại sự kiện
  't/party': Icons.celebration_outlined,
  't/sports': Icons.sports_outlined,
  't/study': Icons.school_outlined,
  't/other': Icons.auto_awesome_outlined,
  // Thể thao
  't/football': Icons.sports_soccer,
  't/basketball': Icons.sports_basketball_outlined,
  't/running': Icons.directions_run,
  't/gym': Icons.fitness_center,
  't/swimming': Icons.pool,
  't/volleyball': Icons.sports_volleyball_outlined,
  't/tennis': Icons.sports_tennis,
  // Học tập
  't/programming': Icons.code,
  't/english': Icons.translate,
  't/languages': Icons.language,
  't/exam_prep': Icons.edit_note,
  't/design': Icons.palette_outlined,
  't/business': Icons.trending_up,
  // Ăn uống
  't/coffee': Icons.local_cafe_outlined,
  't/street_food': Icons.kebab_dining,
  't/restaurant': Icons.restaurant,
  't/bakery': Icons.bakery_dining_outlined,
  // Sở thích khác
  't/music': Icons.music_note,
  't/games': Icons.sports_esports_outlined,
  't/photography': Icons.photo_camera_outlined,
  't/movies': Icons.movie_outlined,
  't/reading': Icons.menu_book,
  't/shopping': Icons.shopping_bag_outlined,
  't/volunteering': Icons.volunteer_activism_outlined,
  't/travel': Icons.hiking,
  // Món trong thực đơn
  't/tea': Icons.emoji_food_beverage_outlined,
  't/juice': Icons.local_drink_outlined,
  't/beer': Icons.sports_bar_outlined,
  't/noodles': Icons.ramen_dining_outlined,
  't/rice': Icons.rice_bowl_outlined,
  't/sandwich': Icons.lunch_dining_outlined,
  't/pizza': Icons.local_pizza_outlined,
  't/cake': Icons.cake_outlined,
  't/ice_cream': Icons.icecream_outlined,
  't/clothes': Icons.checkroom,
};

/// Biểu tượng của loại sự kiện (EVENT | SPORTS | STUDY | OTHER).
String eventTypeIcon(String type) => switch (type) {
      'SPORTS' => 't/sports',
      'STUDY' => 't/study',
      'OTHER' => 't/other',
      _ => 't/party',
    };

const _sports = {'football', 'badminton', 'basketball', 'running', 'gym', 'swimming', 'volleyball', 'tennis', 'table_tennis'};
const _study = {'programming', 'english', 'languages', 'exam_prep', 'design', 'business'};
const _food = {'coffee', 'milk_tea', 'street_food', 'restaurant', 'bakery'};

/// Biểu tượng của sự kiện: theo môn / chủ đề trong [tags] nếu hợp với [type], không có thì theo loại.
/// Sự kiện thể thao hay học tập chỉ lấy thẻ trong nhóm đó ("Chạy bộ rồi cà phê" vẫn là chạy bộ).
String eventTopicIcon(String type, List<String> tags) {
  final tag = switch (type) {
    'SPORTS' => tags.where(_sports.contains),
    'STUDY' => tags.where(_study.contains),
    _ => tags,
  }
      .where(_known)
      .firstOrNull;
  return tag == null ? eventTypeIcon(type) : 't/$tag';
}

/// Biểu tượng của cửa hàng: món ăn uống trước, rồi chủ đề khác; không rõ thì hình cửa hàng.
String shopTopicIcon(List<String> tags) {
  final tag = tags.where(_food.contains).firstOrNull ?? tags.where(_known).firstOrNull;
  return tag == null ? 'shop/store' : 't/$tag';
}

const _drawn = {'badminton', 'table_tennis', 'milk_tea'};
bool _known(String tag) => _drawn.contains(tag) || topicIcons.containsKey('t/$tag');

/// Từ khoá (không dấu) của từng loại món, xét từ trên xuống: "bánh mì" phải đứng trước "mì".
const _menuWords = <(String, List<String>)>[
  ('t/milk_tea', ['tra sua', 'milk tea', 'tran chau', 'hong tra sua', 'sua tuoi']),
  ('t/sandwich', ['banh mi', 'burger', 'sandwich', 'hamburger']),
  ('t/pizza', ['pizza']),
  ('t/ice_cream', ['kem tuoi', 'kem oc que', 'kem dua', 'ice cream', 'gelato', 'kem', 'yaourt', 'sua chua']),
  ('t/bakery', ['croissant', 'banh sung bo']),
  ('t/cake', ['banh kem', 'banh ngot', 'banh flan', 'tiramisu', 'cheesecake', 'cookie', 'cake', 'mousse', 'macaron', 'brownie', 'donut']),
  ('t/coffee', ['ca phe', 'cafe', 'coffee', 'latte', 'espresso', 'cappuccino', 'americano', 'bac xiu', 'cold brew', 'mocha']),
  ('t/juice', ['nuoc ep', 'sinh to', 'nuoc cam', 'nuoc chanh', 'soda', 'smoothie', 'juice', 'nuoc mia', 'da xay', 'nuoc dua']),
  ('t/tea', ['tra', 'tea', 'matcha']),
  ('t/beer', ['bia', 'beer', 'cocktail']),
  ('t/street_food', ['xien', 'banh trang', 'ca vien', 'an vat', 'nem', 'cha gio', 'khoai tay']),
  ('t/rice', ['com', 'xoi', 'rice', 'sushi', 'chao']),
  ('t/noodles', ['pho', 'bun', 'mi', 'mien', 'hu tieu', 'banh canh', 'ramen', 'udon', 'spaghetti', 'pasta', 'noodle', 'noodles', 'mi quang']),
  ('t/restaurant', ['lau', 'nuong', 'ga', 'bo', 'heo', 'steak', 'salad', 'ca', 'tom', 'oc', 'banh']),
  ('t/clothes', ['ao', 'quan', 'vay', 'dam', 'hoodie', 'shirt', 'tote', 'non', 'giay']),
  ('t/reading', ['sach', 'truyen', 'vo', 'book', 'notebook']),
];

/// Biểu tượng của một món theo tên; null khi không đoán được (khi đó hiện chữ cái đầu).
String? menuItemIcon(String name) {
  final words = ' ${foldVietnamese(name).replaceAll(RegExp('[^a-z0-9]+'), ' ').trim()} ';
  for (final (icon, keys) in _menuWords) {
    if (keys.any((k) => words.contains(' $k '))) return icon;
  }
  return null;
}

const _accents = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};
final _plain = {for (final e in _accents.entries) for (final c in e.value.split('')) c: e.key};

/// Chữ thường, bỏ dấu tiếng Việt: "Cà Phê Đá" → "ca phe da".
String foldVietnamese(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[̀-ͯ]'), '')
    .split('')
    .map((c) => _plain[c] ?? c)
    .join();

/// Số từ 0 tới [n] - 1, luôn như nhau với cùng [key] trên mọi máy và mọi lần mở app (khác `hashCode`).
int stableIndex(String key, int n) {
  var h = 7;
  for (final c in key.codeUnits) {
    h = (h * 31 + c) % 1000003;
  }
  return h % n;
}

/// Nhãn ưu đãi trên ghim: chỉ là phần trăm ("Giảm 25%", "25% off") thì viết gọn thành "-25%", đọc được ở cả hai
/// ngôn ngữ; chữ khác ("Mua 1 tặng 1") thì giữ nguyên.
String shortDiscount(String discount) {
  final m = RegExp(r'^(?:giảm( giá)?|sale|off|-)?\s*(\d{1,3})\s*%\s*(?:off)?$', caseSensitive: false).firstMatch(discount.trim());
  return m == null ? discount : '-${m[2]}%';
}
