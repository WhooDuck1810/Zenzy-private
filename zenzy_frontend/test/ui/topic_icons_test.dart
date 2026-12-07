import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/core/config/env.dart';
import 'package:zenzy_frontend/features/interests/interests.dart';
import 'package:zenzy_frontend/ui/topic_icons.dart';

void main() {
  test('every interest has an icon', () {
    for (final id in interestIds) {
      expect(topicIcons.containsKey('t/$id') || File('assets/svg/t/$id.svg').existsSync(), isTrue, reason: id);
    }
  });

  test('an event shows its sport or subject, not a general icon', () {
    expect(eventTopicIcon('SPORTS', ['running']), 't/running');
    expect(eventTopicIcon('SPORTS', ['coffee', 'badminton']), 't/badminton');
    expect(eventTopicIcon('SPORTS', ['coffee']), 't/sports');
    expect(eventTopicIcon('STUDY', ['english']), 't/english');
    expect(eventTopicIcon('EVENT', ['music']), 't/music');
    expect(eventTopicIcon('EVENT', ['not_known_yet']), 't/party');
  });

  test('a shop shows what it serves', () {
    expect(shopTopicIcon(['reading', 'milk_tea']), 't/milk_tea');
    expect(shopTopicIcon(['reading']), 't/reading');
    expect(shopTopicIcon([]), 'shop/store');
  });

  test('menu items get an icon from their name, with or without accents', () {
    expect(menuItemIcon('Cà Phê Sữa Đá'), 't/coffee');
    expect(menuItemIcon('tra sua tran chau'), 't/milk_tea');
    expect(menuItemIcon('Bánh mì thịt'), 't/sandwich');
    expect(menuItemIcon('Mì Quảng'), 't/noodles');
    expect(menuItemIcon('Phở bò'), 't/noodles');
    expect(menuItemIcon('Cơm tấm'), 't/rice');
    expect(menuItemIcon('Trà đào'), 't/tea');
    expect(menuItemIcon('Combo 1'), isNull);
    for (final name in ['Phở', 'Kem dừa', 'Áo thun', 'Bia', 'Pizza', 'Nước ép cam']) {
      final icon = menuItemIcon(name)!;
      expect(topicIcons.containsKey(icon) || File('assets/svg/$icon.svg').existsSync(), isTrue, reason: name);
    }
  });

  test('stableIndex is the same on every run and stays in range', () {
    expect(stableIndex('68f0a1b2c3d4e5f601234567', 5), stableIndex('68f0a1b2c3d4e5f601234567', 5));
    expect({for (var i = 0; i < 50; i++) stableIndex('user$i', 5)}, {0, 1, 2, 3, 4});
  });

  test('a plain percentage is written the same in both languages', () {
    expect(shortDiscount('Giảm 25%'), '-25%');
    expect(shortDiscount('giảm giá 10 %'), '-10%');
    expect(shortDiscount('30% off'), '-30%');
    expect(shortDiscount('-20%'), '-20%');
    expect(shortDiscount('Mua 1 tặng 1'), 'Mua 1 tặng 1');
  });

  test('the version in Settings matches pubspec.yaml', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: $appVersion+'));
  });
}
