// Quy tắc kiểm tra dữ liệu nhập dùng chung (giống quy tắc của server).

final _usernameRule = RegExp(r'^[a-z0-9_.]{3,30}$');
final _emailRule = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

/// 3–30 ký tự: chữ thường, số, `_` hoặc `.`.
bool validUsername(String u) => _usernameRule.hasMatch(u.trim().toLowerCase());

bool validEmail(String e) => _emailRule.hasMatch(e.trim());

/// Mật khẩu tối thiểu 8 ký tự.
bool validPassword(String p) => p.length >= 8;

/// Chỉ giữ lại chữ số (ô nhập mã 6 số).
String digitsOnly(String v) => v.replaceAll(RegExp(r'\D'), '');
