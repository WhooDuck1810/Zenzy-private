/// Danh sách sở thích cố định, cùng mã với server (`zenzy_backend/src/core/interests.ts`). Nhãn tiếng Anh là
/// khoá dịch của [tr]; thứ tự nhóm và mục là thứ tự hiện trên màn chọn.
class InterestGroup {
  const InterestGroup(this.label, this.icon, this.items);
  final String label;
  final String icon;

  /// Mã sở thích → nhãn tiếng Anh.
  final Map<String, String> items;
}

const interestGroups = <InterestGroup>[
  InterestGroup('Sports', 'flow/basketball', {
    'football': 'Football',
    'badminton': 'Badminton',
    'basketball': 'Basketball',
    'running': 'Running',
    'gym': 'Gym & yoga',
    'swimming': 'Swimming',
    'volleyball': 'Volleyball',
    'tennis': 'Tennis & pickleball',
    'table_tennis': 'Table tennis',
  }),
  InterestGroup('Study', 's10/calendar', {
    'programming': 'Programming',
    'english': 'English',
    'languages': 'Other languages',
    'exam_prep': 'Exam prep',
    'design': 'Design',
    'business': 'Business & marketing',
  }),
  InterestGroup('Food & drink', 's03/coffee', {
    'coffee': 'Coffee',
    'milk_tea': 'Milk tea',
    'street_food': 'Street food',
    'restaurant': 'Restaurants',
    'bakery': 'Bakery & desserts',
  }),
  InterestGroup('Hobbies', 's08/star', {
    'music': 'Music',
    'games': 'Games',
    'photography': 'Photography',
    'movies': 'Movies',
    'reading': 'Reading',
    'shopping': 'Shopping',
    'volunteering': 'Volunteering',
    'travel': 'Travel',
  }),
];

/// Mọi mã sở thích hợp lệ.
final interestIds = {for (final g in interestGroups) ...g.items.keys};

/// Nhãn tiếng Anh của một mã (mã lạ thì trả lại chính nó).
String interestLabel(String id) {
  for (final g in interestGroups) {
    final l = g.items[id];
    if (l != null) return l;
  }
  return id;
}
