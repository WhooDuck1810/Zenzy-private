import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../../data/models.dart';
import '../../../../ui/components.dart';
import '../../../../ui/design/design.dart';
import '../../../../ui/i18n.dart';
import '../../../../ui/time.dart';

/// Đếm ngược flash deal (US-13: thời gian còn lại; huy hiệu biến mất khi deal kết thúc).
class DealBanner extends StatefulWidget {
  const DealBanner(this.d, {super.key});
  final Deal d;
  @override
  State<DealBanner> createState() => _DealBannerState();
}

class _DealBannerState extends State<DealBanner> {
  late int left = widget.d.remainingSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (left <= 0) return _timer?.cancel();
      setState(() => left--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    if (left <= 0 && d.status == 'ACTIVE') return const SizedBox.shrink();
    return Bx(
      w: double.infinity,
      r: 16,
      bg: Z.white,
      border: blush,
      shadow: zShadow(alpha(Z.coral, 0.12), 12, 6),
      pad: const EdgeInsets.all(13),
      child: Rw([
        const Bx(w: 40, h: 40, r: 12, bg: blush, align: Alignment.center, child: Svg('s08/zap', tint: Z.coral)),
        Expanded(
          child: Col([
            Rw([const T('FLASH DEAL', 10, Z.coral, w: extraBold, ls: 0.8), Tag(d.discount, bg: Z.coral, fg: Z.white)], gap: 8),
            T(d.title, 14, Z.navy, w: semiBold),
            T(d.status == 'ACTIVE' ? Time.remaining(left) : tr(d.status[0] + d.status.substring(1).toLowerCase()), 11, Z.secondary),
          ], gap: 4),
        ),
      ], gap: 10, fill: true),
    );
  }
}
