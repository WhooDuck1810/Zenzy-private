// Nút "Sign in with Google" do Google vẽ. Trình duyệt bắt buộc dùng nút này (không mở được hộp
// chọn tài khoản bằng code); Android dùng nút của app nên bản io chỉ là ô trống.
//   Widget googleWebButton({double width})
export 'google_button_io.dart' if (dart.library.js_interop) 'google_button_web.dart';
