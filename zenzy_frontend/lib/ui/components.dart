import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' show CircularProgressIndicator, InputDecoration, RefreshIndicator, TextField;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../data/api.dart';
import '../data/models.dart';
import 'design/design.dart';
import 'i18n.dart';
import 'nav.dart';
import 'topic_icons.dart' show stableIndex;

// Các khối dựng chung cho màn hình, vẽ bằng token Figma (màu Z, chữ T, icon Svg).
// Vùng chạm tối thiểu 48 và có nhãn cho trình đọc màn hình (NFR-13).

const softShadow = Color(0x0D000000);
const blush = Color(0xFFFFECEC);
const mint = Color(0xFFE4F1EA);
const peach = Color(0xFFFFF0E4);
const sky = Color(0xFFEAF2FF);
const green = Color(0xFF15713C);
const orange = Color(0xFFA9540F);

/// Câu thông báo cho người dùng từ mọi lỗi mà repository ném ra.
String errorText(Object e) => switch (e) {
      OfflineException() => tr("You're offline. Check your Wi-Fi or mobile data."),
      ApiException(:final code, :final message) => trError(code, message),
      _ => tr('Something went wrong'),
    };

// ---- toast -----------------------------------------------------------------------------------

OverlayEntry? _toast;
Timer? _toastTimer;

/// Thông báo ngắn ở đầu màn hình.
void toast(String message) {
  final overlay = Nav.key.currentState?.overlay;
  if (overlay == null) return;
  _toast?.remove();
  _toastTimer?.cancel();
  final entry = OverlayEntry(
    builder: (context) => Positioned(
      left: 16,
      right: 16,
      top: MediaQuery.paddingOf(context).top + 16,
      child: Center(
        child: Bx(
          r: 14,
          bg: Z.navy,
          shadow: zShadow(alpha(Z.navy, 0.2), 12, 6),
          pad: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          onTap: () {
            _toast?.remove();
            _toast = null;
          },
          child: T(message, 13, Z.white, w: semiBold, align: TextAlign.center),
        ),
      ),
    ),
  );
  _toast = entry;
  overlay.insert(entry);
  _toastTimer = Timer(const Duration(milliseconds: 2800), () {
    if (_toast == entry) {
      entry.remove();
      _toast = null;
    }
  });
}

// ---- khung màn hình ------------------------------------------------------------------------

/// Khung màn hình: nền + nội dung chiếm hết chiều cao.
class Screen extends StatelessWidget {
  const Screen({super.key, this.bg = Z.canvas, required this.child, this.font});
  final Color bg;
  final Widget child;
  final String? font;

  @override
  Widget build(BuildContext context) {
    Widget c = ColoredBox(color: bg, child: SizedBox.expand(child: child));
    if (font != null) c = DefaultTextStyle.merge(style: TextStyle(fontFamily: font), child: c);
    return c;
  }
}

/// Vùng cuộn dọc chiếm phần còn lại của cột.
class Scroll extends StatelessWidget {
  const Scroll({super.key, required this.child, this.pad});
  final Widget child;
  final EdgeInsetsGeometry? pad;
  @override
  Widget build(BuildContext context) => Expanded(
        child: SingleChildScrollView(
          padding: pad,
          physics: const ClampingScrollPhysics(),
          child: SizedBox(width: double.infinity, child: child),
        ),
      );
}

/// Thân trang cuộn được, lề chuẩn, các khối cách nhau 16.
class PageBody extends StatelessWidget {
  const PageBody(this.children, {super.key, this.pad = const EdgeInsets.all(20), this.gap = 16});
  final List<Widget> children;
  final EdgeInsetsGeometry pad;
  final double gap;
  @override
  Widget build(BuildContext context) => Scroll(pad: pad, child: Col(children, gap: gap, fill: true));
}

Widget gap(double h) => SizedBox(height: h);

/// Đầu màn hình: mũi tên quay lại, tiêu đề, các nút bên phải.
class TopBar extends StatelessWidget {
  const TopBar(this.title, {super.key, this.onBack, this.subtitle, this.actions = const []});
  final String title;
  final VoidCallback? onBack;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Z.white,
        child: Col([
          const StatusBarSpace(),
          SizedBox(
            height: 60,
            child: Padding(
              padding: EdgeInsets.only(left: onBack != null ? 8 : 24, right: 16),
              child: Rw([
                if (onBack != null)
                  Semantics(
                    button: true,
                    label: tr('Back'),
                    child: Bx(w: 48, h: 48, align: Alignment.center, onTap: onBack, child: const Svg('s07/arrow_left')),
                  ),
                Expanded(
                  child: Col([
                    T(title, 20, Z.navy, w: extraBold, maxLines: 1, ls: -0.4),
                    if (subtitle != null) T(subtitle!, 12, Z.secondary, maxLines: 1),
                  ], gap: 2),
                ),
                ...actions,
              ], gap: 6, fill: true),
            ),
          ),
          const HLine(Z.line),
        ], fill: true),
      );
}

/// Tiêu đề lớn của các tab (Messages, Notifications...).
class HeaderTitle extends StatelessWidget {
  const HeaderTitle(this.title, {super.key, this.actions = const []});
  final String title;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Z.white,
        child: Col([
          const StatusBarSpace(),
          SizedBox(
            height: 60,
            child: Padding(
              padding: const EdgeInsets.only(left: 24, right: 12),
              child: Rw([Expanded(child: T(title, 24, Z.navy, w: extraBold)), ...actions], fill: true),
            ),
          ),
        ], fill: true),
      );
}

/// Nút icon tròn 40, vùng chạm 48.
class IconBtn extends StatelessWidget {
  const IconBtn(this.icon, this.label, this.onTap, {super.key, this.bg = Z.lavender, this.tint, this.badge = false});
  final String icon;
  final String label;
  final VoidCallback onTap;
  final Color bg;
  final Color? tint;
  final bool badge;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: tr(label),
        child: Bx(
          w: 48,
          h: 48,
          onTap: onTap,
          child: Stack(alignment: Alignment.center, children: [
            Bx(w: 40, h: 40, circle: true, bg: bg, align: Alignment.center, child: Svg(icon, w: 20, h: 20, tint: tint)),
            if (badge)
              const Positioned(right: 8, top: 8, child: Bx(w: 9, h: 9, circle: true, bg: Z.coralBright, border: Z.white, bw: 1.5)),
          ]),
        ),
      );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label, this.onTap, {super.key, this.enabled = true, this.loading = false, this.icon, this.color = Z.coral});
  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final bool loading;
  final String? icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: enabled,
        child: Bx(
          w: double.infinity,
          h: 50,
          r: 16,
          bg: color,
          shadow: enabled ? zShadow(alpha(color, 0.22), 12, 6) : null,
          opacity: enabled ? 1 : 0.45,
          onTap: () {
            if (enabled && !loading) onTap();
          },
          child: Rw([
            if (icon != null && !loading) Svg(icon!, w: 18, h: 18, tint: Z.white),
            Flexible(child: T(loading ? 'Please wait…' : label, 15, Z.white, w: semiBold, maxLines: 1)),
          ], gap: 8, fill: true, main: MainAxisAlignment.center),
        ),
      );
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton(this.label, this.onTap, {super.key, this.color = Z.navy, this.enabled = true, this.icon});
  final String label;
  final VoidCallback onTap;
  final Color color;
  final bool enabled;
  final String? icon;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: enabled,
        child: Bx(
          w: double.infinity,
          h: 48,
          r: 16,
          bg: Z.white,
          border: Z.border,
          opacity: enabled ? 1 : 0.45,
          onTap: () {
            if (enabled) onTap();
          },
          child: Rw([
            if (icon != null) Svg(icon!, w: 18, h: 18, tint: color),
            Flexible(child: T(label, 14, color, w: bold, maxLines: 1)),
          ], gap: 8, fill: true, main: MainAxisAlignment.center),
        ),
      );
}

/// Nút nhỏ bo tròn ("Join", "Accept"...).
class Pill extends StatelessWidget {
  const Pill(this.label, this.onTap, {super.key, this.filled = true, this.color = Z.coral, this.enabled = true});
  final String label;
  final VoidCallback onTap;
  final bool filled;
  final Color color;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Bx(
          minH: 36,
          r: 12,
          bg: filled ? color : Z.white,
          border: filled ? null : color,
          opacity: enabled ? 1 : 0.45,
          pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          align: Alignment.center,
          onTap: () {
            if (enabled) onTap();
          },
          child: T(label, 12, filled ? Z.white : color, w: bold),
        ),
      );
}

/// Chip chọn/bỏ chọn (bộ lọc, sở thích): nền san hô khi đang chọn.
class SelectChip extends StatelessWidget {
  const SelectChip(this.label, this.selected, this.onTap, {super.key, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? icon;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: Bx(
          minH: 40,
          circle: true,
          bg: selected ? Z.coral : Z.white,
          border: selected ? null : Z.border,
          pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          onTap: onTap,
          child: Rw([
            if (icon != null) Svg(icon!, w: 16, h: 16, tint: selected ? Z.white : Z.navy),
            T(label, 12, selected ? Z.white : Z.navy, w: semiBold),
          ], gap: 6),
        ),
      );
}

/// Hàng sao 1–5. Có [onRate] thì mỗi sao là một nút (vùng chạm 44).
class Stars extends StatelessWidget {
  const Stars(this.value, {super.key, this.size = 14, this.onRate});
  final double value;
  final double size;
  final ValueChanged<int>? onRate;

  @override
  Widget build(BuildContext context) {
    final rate = onRate;
    return Semantics(
      label: '${value.toStringAsFixed(value % 1 == 0 ? 0 : 1)} / 5',
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          rate == null
              ? Padding(padding: const EdgeInsets.only(right: 1), child: _star(i))
              : Semantics(
                  button: true,
                  selected: i <= value,
                  label: '$i ${tr(i == 1 ? 'star' : 'stars')}',
                  child: Bx(w: 44, h: 44, align: Alignment.center, onTap: () => rate(i), child: _star(i)),
                ),
      ]),
    );
  }

  Widget _star(int i) => T(i <= value.round() ? '★' : '☆', size, i <= value.round() ? const Color(0xFFF5A623) : Z.border, w: bold);
}

class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, this.bg = Z.lavender, this.fg = Z.purple});
  final String label;
  final Color bg;
  final Color fg;
  @override
  Widget build(BuildContext context) =>
      Bx(r: 100, bg: bg, pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), child: T(label, 12, fg, w: semiBold));
}

/// Ô nhập có nhãn, kiểu thẻ của màn đăng nhập. Giữ [value] đồng bộ với bên ngoài (ví dụ xoá sau khi gửi).
class Field extends StatefulWidget {
  const Field(
    this.value,
    this.onChanged,
    this.placeholder, {
    super.key,
    this.label,
    this.icon,
    this.password = false,
    this.keyboard,
    this.singleLine = true,
    this.minHeight = 52,
    this.maxLength = 500,
    this.error,
    this.hint,
    this.digitsOnly = false,
    this.readOnly = false,
  });
  final String value;
  final ValueChanged<String> onChanged;
  final String placeholder;
  final String? label;
  final String? icon;
  final bool password;
  final TextInputType? keyboard;
  final bool singleLine;
  final double minHeight;
  final int maxLength;
  final String? error;
  final String? hint;
  final bool digitsOnly;

  /// Chỉ xem: vẫn chọn và sao chép được nhưng không sửa được (vẽ mờ đi).
  final bool readOnly;

  @override
  State<Field> createState() => _FieldState();
}

class _FieldState extends State<Field> {
  late final controller = TextEditingController(text: widget.value);
  bool reveal = false;

  @override
  void didUpdateWidget(Field old) {
    super.didUpdateWidget(old);
    if (widget.value != controller.text) {
      controller.value = TextEditingValue(text: widget.value, selection: TextSelection.collapsed(offset: widget.value.length));
    }
  }

  @override
  void dispose() {
    controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    I18n.watch(context);
    final style = zStyle(15, Z.navy);
    final input = TextField(
      controller: controller,
      focusNode: _focus,
      style: style,
      cursorColor: Z.coral,
      cursorWidth: 1.5,
      readOnly: widget.readOnly,
      obscureText: widget.password && !reveal,
      keyboardType: widget.password
          ? TextInputType.visiblePassword
          : widget.keyboard ?? (widget.singleLine ? TextInputType.text : TextInputType.multiline),
      maxLines: widget.singleLine ? 1 : null,
      inputFormatters: [
        LengthLimitingTextInputFormatter(widget.maxLength),
        if (widget.digitsOnly) FilteringTextInputFormatter.digitsOnly,
      ],
      decoration: InputDecoration.collapsed(hintText: tr(widget.placeholder), hintStyle: style.copyWith(color: alpha(Z.purple, 0.8))),
      onChanged: widget.onChanged,
    );
    return Col([
      if (widget.label != null) T(widget.label!, 13, Z.navy, w: bold),
      Semantics(
        textField: true,
        label: tr(widget.label ?? widget.placeholder),
        child: Bx(
          w: double.infinity,
          minH: widget.minHeight,
          r: 16,
          bg: widget.readOnly ? alpha(Z.lavender, 0.35) : Z.white,
          border: widget.error != null ? Z.coral : Z.inputBorder,
          shadow: zShadow(const Color(0x0A1A1B2F), 8, 3),
          pad: EdgeInsets.symmetric(horizontal: 16, vertical: widget.singleLine ? 0 : 12),
          onTap: () => _focus.requestFocus(),
          child: Rw([
            if (widget.icon != null) Svg(widget.icon!),
            Expanded(child: input),
            if (widget.password)
              Bx(
                w: 32,
                h: 32,
                align: Alignment.center,
                onTap: () => setState(() => reveal = !reveal),
                child: Svg('s02/eye', tint: reveal ? Z.coral : null),
              ),
          ], gap: 10, fill: true, cross: widget.singleLine ? CrossAxisAlignment.center : CrossAxisAlignment.start),
        ),
      ),
      if (widget.error != null)
        T(widget.error!, 12, Z.coral)
      else if (widget.hint != null)
        T(widget.hint!, 12, Z.purple),
    ], gap: 6, fill: true);
  }

  final _focus = FocusNode();
}

/// Avatar từ URL, hoặc chữ cái đầu trên nền màu khi không có ảnh.
class Avatar extends StatelessWidget {
  const Avatar(this.user, this.size, {super.key, this.ring, this.onTap});
  final PublicUser? user;
  final double size;
  final Color? ring;
  final VoidCallback? onTap;

  static const _palette = [
    (Z.lavender, Z.purple),
    (mint, green),
    (peach, orange),
    (blush, Z.coralDeep),
    (sky, Color(0xFF3A6FD8)),
  ];

  @override
  Widget build(BuildContext context) {
    final name = user?.displayName ?? '?';
    final (bg, fg) = _palette[stableIndex(user?.id ?? '', _palette.length)];
    final initials = name.split(' ').where((w) => w.trim().isNotEmpty).take(2).map((w) => w.trim()[0].toUpperCase()).join();
    final url = user?.avatarUrl;
    return Semantics(
      image: true,
      label: name,
      child: Bx(
        w: size,
        h: size,
        circle: true,
        bg: bg,
        border: ring,
        bw: 2,
        clip: true,
        onTap: onTap,
        child: Stack(alignment: Alignment.center, fit: StackFit.expand, children: [
          Center(child: T(initials.isEmpty ? '?' : initials, (size * 0.36).clamp(10, 60).toDouble(), fg, w: semiBold)),
          if (url != null && url.isNotEmpty) netPicture(url, cacheWidth: size <= 64 ? 200 : null),
        ]),
      ),
    );
  }
}

/// Ảnh từ mạng phủ kín khung; lỗi thì hiện [fallback] (mặc định: để trống, thấy nền phía sau).
/// Android: lưu trên máy để lần sau không tải lại và vẫn xem được khi mất mạng (spec: media cache).
/// Web: trình duyệt đã có bộ nhớ đệm riêng.
Widget netPicture(String url, {int? cacheWidth, Widget fallback = const SizedBox()}) => kIsWeb
    ? Image.network(url, fit: BoxFit.cover, cacheWidth: cacheWidth, errorBuilder: (_, _, _) => fallback)
    : CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        memCacheWidth: cacheWidth,
        fadeInDuration: const Duration(milliseconds: 150),
        errorWidget: (_, _, _) => fallback,
      );

/// Ảnh mạng có nền giữ chỗ.
class NetImage extends StatelessWidget {
  const NetImage(this.url, {super.key, this.w, this.h, this.r = 0, this.placeholder = Z.lavender, this.cacheWidth});
  final String? url;
  final double? w;
  final double? h;
  final double r;
  final Color placeholder;

  /// Giải mã ảnh ở chiều rộng này (px) cho ảnh nhỏ, đỡ tốn bộ nhớ.
  final int? cacheWidth;
  @override
  Widget build(BuildContext context) => Bx(
        w: w,
        h: h,
        r: r,
        bg: placeholder,
        clip: true,
        child: url == null || url!.isEmpty
            ? const SizedBox.expand()
            : SizedBox.expand(
                child: netPicture(url!, cacheWidth: cacheWidth),
              ),
      );
}

class ZCard extends StatelessWidget {
  const ZCard(this.children, {super.key, this.pad = 16, this.border = Z.line, this.gap = 10});
  final List<Widget> children;
  final double pad;
  final Color? border;
  final double gap;
  @override
  Widget build(BuildContext context) => Bx(
        w: double.infinity,
        r: 16,
        bg: Z.white,
        border: border,
        shadow: zShadow(softShadow, 8, 3),
        pad: EdgeInsets.all(pad),
        child: Col(children, gap: gap, fill: true),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.label, {super.key, this.action, this.onAction});
  final String label;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Rw([
        Expanded(child: T(label, 16, Z.navy, w: bold)),
        if (action != null) Bx(minH: 40, align: Alignment.center, onTap: onAction, child: T(action!, 12, Z.coral, w: semiBold)),
      ], fill: true);
}

class ZDivider extends StatelessWidget {
  const ZDivider({super.key});
  @override
  Widget build(BuildContext context) => const HLine(Z.line);
}

/// Công tắc kiểu iOS vẽ bằng asset toggle của Figma.
class Toggle extends StatelessWidget {
  const Toggle(this.on, this.label, this.onChanged, {super.key, this.enabled = true});
  final bool on;
  final String label;
  final ValueChanged<bool> onChanged;
  final bool enabled;
  @override
  Widget build(BuildContext context) => Semantics(
        toggled: on,
        label: tr(label),
        child: Bx(
          w: 56,
          h: 48,
          align: Alignment.center,
          opacity: enabled ? 1 : 0.4,
          onTap: () {
            if (enabled) onChanged(!on);
          },
          child: Svg(on ? 's07/toggle_on' : 's07/toggle_off'),
        ),
      );
}

class SettingRow extends StatelessWidget {
  const SettingRow(this.title, {super.key, this.subtitle, this.icon, this.danger = false, this.onTap, this.trailing});
  final String title;
  final String? subtitle;
  final String? icon;
  final bool danger;
  final VoidCallback? onTap;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Bx(
        w: double.infinity,
        minH: 56,
        pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        onTap: onTap,
        child: Rw([
          if (icon != null)
            Bx(w: 36, h: 36, r: 12, bg: danger ? blush : Z.lavender, align: Alignment.center, child: Svg(icon!, w: 18, h: 18, tint: danger ? Z.coral : Z.purple)),
          Expanded(
            child: Col([
              T(title, 14, danger ? Z.coral : Z.navy, w: semiBold),
              if (subtitle != null) T(subtitle!, 12, Z.secondary, lh: 1.35),
            ], gap: 3),
          ),
          ?trailing,
        ], gap: 12, fill: true),
      );
}

// ---- trạng thái đang tải / rỗng / lỗi / offline (NFR-17) -------------------------------------

class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.rows = 4});
  final int rows;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Col([
          for (var i = 0; i < rows; i++)
            const Bx(
              w: double.infinity,
              h: 72,
              r: 16,
              bg: Z.white,
              border: Z.line,
              pad: EdgeInsets.symmetric(horizontal: 16),
              child: Rw([
                Bx(w: 44, h: 44, circle: true, bg: Color(0xFFE6E8EF)),
                Expanded(
                  child: Col([
                    Bx(w: 140, h: 11, r: 5, bg: Color(0xFFE6E8EF)),
                    Bx(w: 200, h: 8, r: 5, bg: Color(0xFFEFF0F5)),
                  ], gap: 9),
                ),
              ], gap: 12, fill: true),
            ),
        ], gap: 12, fill: true),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.title, this.message, {super.key, this.action, this.icon = 's04/sparkles', this.onAction});
  final String title;
  final String message;
  final String? action;
  final String icon;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Col([
          Bx(w: 72, h: 72, circle: true, bg: Z.lavender, align: Alignment.center, child: Svg(icon, w: 32, h: 32, tint: Z.purple)),
          T(title, 20, Z.navy, w: extraBold, align: TextAlign.center),
          T(message, 14, Z.secondary, lh: 1.5, align: TextAlign.center),
          if (action != null)
            Padding(padding: const EdgeInsets.only(top: 8), child: SizedBox(width: 240, child: PrimaryButton(action!, onAction ?? () {}))),
        ], gap: 12, cross: CrossAxisAlignment.center, fill: true),
      );
}

class ErrorState extends StatelessWidget {
  const ErrorState(this.message, this.onRetry, {super.key});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Bx(
        margin: const EdgeInsets.all(24),
        w: double.infinity,
        r: 16,
        bg: Z.white,
        border: Z.lavender,
        pad: const EdgeInsets.all(20),
        child: Col([
          const Rw([Svg('s06/wifi_off'), T('Let’s reconnect', 18, Z.navy, w: bold)], gap: 10),
          T(message, 13, Z.secondary, lh: 1.5),
          PrimaryButton('Retry connection', onRetry, icon: 's06/refresh_cw'),
        ], gap: 14, fill: true),
      );
}

/// Hiện phía trên dữ liệu đã lưu khi mất mạng (NFR-05).
class OfflineBanner extends StatelessWidget {
  const OfflineBanner(this.visible, {super.key, this.onRetry});
  final bool visible;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => AnimatedSize(
        duration: const Duration(milliseconds: 200),
        child: !visible
            ? const SizedBox(width: double.infinity)
            : Bx(
                w: double.infinity,
                bg: peach,
                pad: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                onTap: onRetry,
                child: const Rw([
                  Svg('s06/wifi_off'),
                  Expanded(child: T("You're offline · showing saved data", 12, Z.navy, w: semiBold)),
                  T('Retry', 12, Z.coral, w: bold),
                ], gap: 10, fill: true),
              ),
      );
}

/// Lựa chọn dạng đoạn ("Event · Sports · Study · Other").
class Segmented extends StatelessWidget {
  const Segmented(this.options, this.selected, this.onSelect, {super.key});
  final List<String> options;
  final int selected;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) => Bx(
        w: double.infinity,
        r: 16,
        bg: Z.lavender,
        pad: const EdgeInsets.all(4),
        child: Rw([
          for (final (i, label) in options.indexed)
            Expanded(
              child: Semantics(
                selected: i == selected,
                button: true,
                child: Bx(
                  h: 40,
                  r: 12,
                  bg: i == selected ? Z.coral : null,
                  align: Alignment.center,
                  onTap: () => onSelect(i),
                  child: T(label, 12, i == selected ? Z.white : Z.navy, w: bold, maxLines: 1),
                ),
              ),
            ),
        ], gap: 4, fill: true),
      );
}

/// Tab gạch chân ("All · Groups · Event chats").
class Tabs extends StatelessWidget {
  const Tabs(this.options, this.selected, this.onSelect, {super.key});
  final List<String> options;
  final int selected;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) => Col([
        Bx(
          w: double.infinity,
          bg: Z.white,
          pad: const EdgeInsets.symmetric(horizontal: 24),
          child: Rw([
            for (final (i, label) in options.indexed)
              Semantics(
                selected: i == selected,
                button: true,
                child: Bx(
                  minH: 44,
                  pad: const EdgeInsets.only(top: 12),
                  onTap: () => onSelect(i),
                  child: Col([
                    T(label, 14, i == selected ? Z.navy : Z.purple, w: i == selected ? bold : medium),
                    Bx(w: 24, h: 3, r: 1.5, bg: i == selected ? Z.coral : const Color(0x00000000)),
                  ], gap: 8, cross: CrossAxisAlignment.center),
                ),
              ),
          ], gap: 22, fill: true, cross: CrossAxisAlignment.start),
        ),
        const ZDivider(),
      ], fill: true);
}

/// Nút "+" nổi góc phải dưới.
class Fab extends StatelessWidget {
  const Fab(this.onTap, this.label, {super.key});
  final VoidCallback onTap;
  final String label;
  @override
  Widget build(BuildContext context) => Positioned(
        right: 20,
        bottom: 20 + MediaQuery.paddingOf(context).bottom,
        child: Semantics(
          button: true,
          label: tr(label),
          child: Bx(
            w: 56,
            h: 56,
            circle: true,
            bg: Z.coral,
            shadow: zShadow(alpha(Z.coral, 0.3), 12, 6),
            align: Alignment.center,
            onTap: onTap,
            child: const Svg('s03/plus'),
          ),
        ),
      );
}

/// Kéo xuống để làm mới danh sách.
class Refreshable extends StatelessWidget {
  const Refreshable({super.key, required this.onRefresh, required this.child});
  final Future<void> Function() onRefresh;
  final Widget child;
  @override
  Widget build(BuildContext context) => RefreshIndicator(color: Z.coral, onRefresh: onRefresh, child: child);
}

class Spinner extends StatelessWidget {
  const Spinner({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5, color: Z.coral)));
}

// ---- sheet và hộp thoại ---------------------------------------------------------------------

/// Bottom sheet trên nền tối toàn màn hình. [builder] nhận `setState` để cập nhật nội dung sheet.
Future<R?> showSheet<R>(Widget Function(BuildContext context, StateSetter setState) builder) {
  final nav = Nav.key.currentState!;
  return nav.push<R>(PageRouteBuilder<R>(
    opaque: false,
    barrierDismissible: true,
    barrierColor: alpha(Z.navy, 0.45),
    transitionDuration: const Duration(milliseconds: 200),
    reverseTransitionDuration: const Duration(milliseconds: 150),
    pageBuilder: (context, _, _) => _SheetBody(builder),
    transitionsBuilder: (_, a, _, child) =>
        SlideTransition(position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(a), child: child),
  ));
}

class _SheetBody extends StatelessWidget {
  const _SheetBody(this.builder);
  final Widget Function(BuildContext, StateSetter) builder;
  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(child: GestureDetector(onTap: () => Navigator.of(context).maybePop())),
        Align(
          alignment: Alignment.bottomCenter,
          child: ImePadding(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
              child: Bx(
                w: double.infinity,
                br: const BorderRadius.vertical(top: Radius.circular(28)),
                bg: Z.white,
                pad: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                onTap: () {},
                child: SingleChildScrollView(
                  child: StatefulBuilder(
                    builder: (context, setState) => Col([
                      const Center(child: Bx(w: 40, h: 4, r: 2, bg: Z.line)),
                      builder(context, setState),
                      const NavBarSpace(top: 12),
                    ], gap: 14, fill: true),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]);
}

/// Đóng sheet ngay (không phải `maybePop`: nó đóng trễ một nhịp, nên mở màn mới liền sau đó thì sheet không đóng nữa).
void closeSheet(BuildContext context) {
  if (ModalRoute.isCurrentOf(context) ?? false) Navigator.of(context).pop();
}

/// Hộp xác nhận cho thao tác phá huỷ hoặc không hoàn tác được. Trả về true nếu người dùng xác nhận.
Future<bool> showConfirm(String title, String message, String confirm, {bool danger = true, Widget? content}) async {
  final nav = Nav.key.currentState!;
  final r = await nav.push<bool>(PageRouteBuilder<bool>(
    opaque: false,
    barrierDismissible: true,
    barrierColor: alpha(Z.navy, 0.45),
    pageBuilder: (context, _, _) => Stack(children: [
      Positioned.fill(child: GestureDetector(onTap: () => Navigator.of(context).pop(false))),
      Center(
        child: ImePadding(
          child: Bx(
            margin: const EdgeInsets.symmetric(horizontal: 28),
            w: double.infinity,
            r: 24,
            bg: Z.white,
            pad: const EdgeInsets.all(22),
            onTap: () {},
            child: Col([
              T(title, 18, Z.navy, w: extraBold),
              T(message, 14, Z.secondary, lh: 1.45),
              ?content,
              Rw([
                Expanded(child: SecondaryButton('Cancel', () => Navigator.of(context).pop(false))),
                Expanded(child: PrimaryButton(confirm, () => Navigator.of(context).pop(true), color: danger ? Z.coral : Z.purple)),
              ], gap: 10, fill: true),
            ], gap: 14, fill: true),
          ),
        ),
      ),
    ]),
    transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
  ));
  return r == true;
}
