import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import 'design.dart';

/// Bản web chỉ có giao diện điện thoại: trên màn hình rộng (laptop, PC, tablet ngang) app được vẽ
/// trong một khung điện thoại 402 × 874 (đúng kích thước thiết kế) ở giữa trang; trên điện thoại thì
/// chiếm toàn màn hình như app Android. Không làm gì trên Android.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});
  final Widget child;

  /// Rộng hơn mức này thì coi là máy tính và hiện khung.
  static const _desktopMin = 600.0;
  static const _phoneHeight = 874.0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (!kIsWeb || mq.size.width < _desktopMin) return child;
    // Cửa sổ thấp hơn khung: thu nhỏ cả khung cho vừa, giữ tỉ lệ điện thoại.
    final available = mq.size.height - 48;
    final h = math.max(560.0, math.min(_phoneHeight, available));
    final frame = Size(designWidth, h);
    final scale = math.min(1.0, available / h);
    return ColoredBox(
      color: const Color(0xFFE9ECF2),
      child: Center(
        child: Transform.scale(
          scale: scale,
          child: Container(
            width: frame.width,
            height: frame.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(36),
              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 40, offset: Offset(0, 16))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(36),
              child: MediaQuery(
                data: mq.copyWith(
                  size: frame,
                  padding: EdgeInsets.zero,
                  viewPadding: EdgeInsets.zero,
                  viewInsets: EdgeInsets.zero,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
