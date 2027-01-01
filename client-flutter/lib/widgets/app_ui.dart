import 'package:flutter/material.dart';

import '../api.dart';
import '../theme/app_theme.dart';
import 'sheets.dart';
import 'skyline.dart';

String? validatePhone(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty || RegExp(r'^\+?[0-9]{9,15}$').hasMatch(text)) return null;
  return 'Nhập 9–15 chữ số, có thể bắt đầu bằng +';
}

String formatHours(double value) => value
    .toStringAsFixed(2)
    .replaceFirst(RegExp(r'\.?0+$'), '')
    .replaceFirst('.', ',');

/// Hiển thị thông báo SnackBar mới sau khi ẩn thông báo cũ để tránh chồng chất.
void showAppSnackBar(
  BuildContext context,
  String message, {
  SnackBarAction? action,
  Duration duration = const Duration(seconds: 4),
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        action: action,
        duration: duration,
      ),
    );
}

/// Bảng cấu hình địa chỉ API dùng chung giữa màn đăng nhập và màn chính.
Future<bool> showApiConfigDialog(
  BuildContext context,
  ApiClient apiClient,
) async {
  var baseUrl = apiClient.effectiveBaseUrl;
  final formKey = GlobalKey<FormState>();
  final saved = await showSheet<String>(context,
      title: 'Cấu hình máy chủ API',
      note: 'Để trống để dùng cấu hình mặc định.',
      children: (ctx, _) => [
            Form(
              key: formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: TextFormField(
                initialValue: baseUrl,
                onChanged: (value) => baseUrl = value,
                decoration: const InputDecoration(
                  labelText: 'API Base URL',
                  hintText: 'http://10.0.2.2:3000/api',
                ),
                keyboardType: TextInputType.url,
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.isEmpty ||
                      text.startsWith('http://') ||
                      text.startsWith('https://')) {
                    return null;
                  }
                  return 'URL phải bắt đầu bằng http:// hoặc https://';
                },
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
                onPressed: () {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.pop(ctx, baseUrl.trim());
                  }
                },
                child: const Text('Lưu')),
          ]);
  if (!context.mounted || saved == null) return false;
  await apiClient.setCustomBaseUrl(saved);
  if (!context.mounted) return false;
  showAppSnackBar(
    context,
    'Đã cập nhật API: ${apiClient.effectiveBaseUrl}',
  );
  return true;
}

class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage({
    super.key,
    required this.url,
    required this.fallback,
    required this.width,
    required this.height,
    this.borderRadius = 12,
  });

  final String url;
  final Widget fallback;
  final double width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.network(
        url,
        width: width,
        height: height,
        fit: BoxFit.cover,
        frameBuilder: (_, child, frame, __) => frame == null ? fallback : child,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            width: width,
            height: height,
            color: scheme.surfaceContainerHighest,
            alignment: Alignment.center,
            child: SizedBox(
              width: width * 0.35,
              height: width * 0.35,
              child: const CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        },
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

class HakiWordmark extends StatelessWidget {
  const HakiWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      const CustomPaint(size: Size.square(28), painter: _HakiMark()),
      const SizedBox(width: 9),
      Text('HakiJob',
          style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: -1.1,
              color: Theme.of(context).colorScheme.onSurface)),
    ]);
  }
}

class _HakiMark extends CustomPainter {
  const _HakiMark();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32, size.height / 32);
    final paint = Paint()..color = AppTheme.brand;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(0, 0, 32, 32), const Radius.circular(9)),
        paint);
    paint.color = Colors.white;
    canvas.drawPath(
        Path()
          ..moveTo(6, 7)
          ..quadraticBezierTo(6, 5, 8, 5)
          ..lineTo(11.5, 5)
          ..lineTo(11.5, 25)
          ..quadraticBezierTo(11.5, 27, 9.5, 27)
          ..lineTo(6, 27)
          ..close()
          ..moveTo(20.5, 13)
          ..lineTo(26, 13)
          ..lineTo(26, 25)
          ..quadraticBezierTo(26, 27, 24, 27)
          ..lineTo(20.5, 27)
          ..close(),
        paint);
    paint.color = const Color(0xFFFFCD4C);
    canvas.drawPath(
        Path()
          ..moveTo(11.5, 15)
          ..lineTo(20.5, 10.5)
          ..lineTo(20.5, 16.5)
          ..lineTo(11.5, 21)
          ..close(),
        paint);
    canvas.drawCircle(const Offset(23.3, 7), 3.3, paint);
  }

  @override
  bool shouldRepaint(_HakiMark oldDelegate) => false;
}

class CareerBanner extends StatelessWidget {
  const CareerBanner({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? const [AppTheme.navy, Color(0xFF183A84), Color(0xFF214CC4)]
                : const [
                    Color(0xFFE9F1FF),
                    Color(0xFFD5E5FF),
                    Color(0xFFC3DAFF)
                  ],
          ),
          border: Border.all(
            color: dark ? const Color(0xFF2B4A8A) : const Color(0xFFC2D7FF),
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: LayoutBuilder(builder: (context, bounds) {
          final compact = bounds.maxWidth < 320 ||
              MediaQuery.textScalerOf(context).scale(14) > 18;
          final art =
              (bounds.maxWidth * (compact ? .32 : .39)).clamp(60.0, 112.0);
          return ConstrainedBox(
              constraints: BoxConstraints(
                  minWidth: bounds.maxWidth, minHeight: art * .95),
              child: Stack(children: [
                Positioned(
                    right: 0,
                    bottom: 0,
                    width: art,
                    height: art * .95,
                    child: const CustomPaint(painter: Skyline())),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, art + 8, 14),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: TextStyle(
                                fontSize: compact ? 19 : 22,
                                height: 1.15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -.8,
                                color: dark ? Colors.white : AppTheme.navy)),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(subtitle,
                              style: TextStyle(
                                  fontSize: 13,
                                  height: 1.45,
                                  color: dark
                                      ? const Color(0xffd6e4ff)
                                      : const Color(0xff2B4673))),
                        ]
                      ]),
                ),
              ]));
        }),
      ),
    );
  }
}

class JobAvatar extends StatelessWidget {
  const JobAvatar(this.job, {super.key, this.size = 42});
  final JobItem job;
  final double size;

  @override
  Widget build(BuildContext context) {
    final company = job.company.replaceFirst(RegExp(r'^\[MẪU\]\s*'), '').trim();
    final tint = const [
      Color(0xFFE5EDFF),
      Color(0xFFFFEAD2),
      Color(0xFFD1F6E9),
      Color(0xFFFFECD9)
    ][company.runes.fold<int>(0, (sum, c) => sum + c) % 4];
    return ColoredBoxWithIcon(
      size: size,
      color: tint,
      child: Text(
          company.isEmpty ? '–' : company.characters.first.toUpperCase(),
          style: const TextStyle(
              color: Color(0xFF162C52),
              fontSize: 18,
              fontWeight: FontWeight.w800)),
    );
  }
}

class ColoredBoxWithIcon extends StatelessWidget {
  const ColoredBoxWithIcon(
      {super.key, required this.child, this.size = 46, this.color});
  final Widget child;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: color ?? scheme.primaryContainer,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.65))),
        child: IconTheme(
            data: IconThemeData(color: scheme.primary, size: 23),
            child: child));
  }
}

class InfoLine extends StatelessWidget {
  const InfoLine(this.icon, this.label, {super.key});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: theme.textTheme.bodySmall)),
    ]);
  }
}

class AppStatusPill extends StatelessWidget {
  const AppStatusPill({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.textColor,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark ? Color.lerp(textColor, Colors.white, 0.66)! : textColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: dark ? textColor.withValues(alpha: 0.26) : backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label,
          style: TextStyle(
              color: fg, fontSize: 11.5, fontWeight: FontWeight.w700)),
    );
  }
}

/// "★ 4,6 (12)", dùng cho điểm của công ty.
class RatingText extends StatelessWidget {
  const RatingText(this.rating, this.count, {super.key});
  final double rating;
  final int count;
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.star_rounded, size: 16, color: Color(0xFFF5A623)),
        const SizedBox(width: 2),
        Text('${rating.toStringAsFixed(1).replaceFirst('.', ',')} ($count)',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(fontWeight: FontWeight.w700)),
      ]);
}

/// Thẻ số liệu đầu trang: một con số chính và vài số phụ bên dưới.
class SummaryHeader extends StatelessWidget {
  const SummaryHeader(
      {super.key,
      required this.caption,
      required this.headline,
      required this.facts,
      this.onTap});
  final String caption;
  final String headline;
  final List<(String, String)> facts;

  /// Có thì hiện mũi tên cạnh dòng chú thích, chạm để đổi.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const soft = Color(0xFFC9D8FF);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                colors: [AppTheme.navy, Color(0xFF1A3EA8), AppTheme.royal],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight)),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                    child: Text(caption,
                        style: const TextStyle(
                            color: soft,
                            fontSize: 13,
                            fontWeight: FontWeight.w600))),
                if (onTap != null)
                  const Icon(Icons.expand_more_rounded, color: soft, size: 19),
              ]),
              const SizedBox(height: 2),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(headline,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          letterSpacing: -.7,
                          fontWeight: FontWeight.w800))),
              if (facts.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (label, value) in facts)
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(label,
                              style:
                                  const TextStyle(color: soft, fontSize: 12)),
                          const SizedBox(height: 1),
                          FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(value,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700))),
                        ])),
                ]),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// Một dòng cài đặt: nhãn, giá trị hiện tại và mũi tên để sửa.
class SettingRow extends StatelessWidget {
  const SettingRow(
      {super.key,
      required this.icon,
      required this.label,
      this.value = '',
      required this.onTap});
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        child: Row(children: [
          Icon(icon, size: 21, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 14.5, fontWeight: FontWeight.w600)),
                if (value.isNotEmpty)
                  Text(value, style: theme.textTheme.bodySmall),
              ])),
          Icon(Icons.chevron_right_rounded,
              size: 20, color: scheme.onSurfaceVariant),
        ]),
      ),
    );
  }
}

class AppStateView extends StatelessWidget {
  const AppStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
        child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 36, color: scheme.onSurfaceVariant),
        const SizedBox(height: 10),
        Text(title,
            textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(subtitle,
              textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        ],
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 18),
          FilledButton.tonal(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ]),
    ));
  }
}
