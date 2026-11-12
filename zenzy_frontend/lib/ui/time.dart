import 'package:intl/intl.dart';

import 'i18n.dart';

/// Thời gian lưu ở UTC, hiển thị theo múi giờ thiết bị (NFR-19).
class Time {
  static String get _locale => I18n.instance.vietnamese ? 'vi' : 'en';

  static DateTime? parse(String? iso) => iso == null || iso.isEmpty ? null : DateTime.tryParse(iso)?.toLocal();

  /// "vừa xong", "5 phút trước", "3 giờ trước", "Hôm qua", "12 Jan".
  static String ago(String? iso) {
    final t = parse(iso);
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return tr('just now');
    if (d.inMinutes < 60) return '${d.inMinutes} ${tr('min ago')}';
    if (d.inHours < 24) return '${d.inHours} ${tr('h ago')}';
    if (d.inDays < 2) return tr('Yesterday');
    if (d.inDays < 7) return '${d.inDays} ${tr('days ago')}';
    return DateFormat('d MMM', _locale).format(t);
  }

  static String clock(String? iso) {
    final t = parse(iso);
    return t == null ? '' : DateFormat('HH:mm', _locale).format(t);
  }

  static String day(String? iso) {
    final t = parse(iso);
    if (t == null) return '';
    final today = DateTime.now();
    final d0 = DateTime(today.year, today.month, today.day);
    final d = DateTime(t.year, t.month, t.day);
    final diff = d.difference(d0).inDays;
    if (diff == 0) return tr('Today');
    if (diff == 1) return tr('Tomorrow');
    if (diff == -1) return tr('Yesterday');
    return DateFormat('EEEE, d MMMM', _locale).format(t);
  }

  /// "Hôm nay, 17:00 – 18:30".
  static String range(String? start, String? end) {
    final s = parse(start);
    if (s == null) return '';
    final e = parse(end);
    String endText = '';
    if (e != null) {
      final sameDay = e.year == s.year && e.month == s.month && e.day == s.day;
      endText = sameDay ? ' – ${clock(end)}' : ' – ${day(end)} ${clock(end)}';
    }
    return '${day(start)}, ${clock(start)}$endText';
  }

  /// "1 h 20 min còn lại".
  static String remaining(int seconds) {
    if (seconds <= 0) return tr('Ended');
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    return h > 0 ? '$h h $m min ${tr('left')}' : '$m min ${tr('left')}';
  }

  static String inHours(double hours) => DateTime.now().toUtc().add(Duration(seconds: (hours * 3600).round())).toIso8601String();

  static String toIso(DateTime local) => local.toUtc().toIso8601String();

  static String formatLocal(DateTime t) => DateFormat('EEE d MMM, HH:mm', _locale).format(t);

  static String distance(double? meters) {
    if (meters == null) return '';
    if (meters < 1000) return '${meters.toInt()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }
}

String vnd(double price) => '${NumberFormat.decimalPattern('vi').format(price.round())} ₫';
