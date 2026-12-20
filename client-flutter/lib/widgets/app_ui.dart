import 'package:flutter/material.dart';

import '../api.dart';
import '../theme/app_theme.dart';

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

/// Hộp thoại cấu hình địa chỉ API dùng chung giữa màn đăng nhập và màn chính.
Future<bool> showApiConfigDialog(
  BuildContext context,
  ApiClient apiClient,
) async {
  var baseUrl = apiClient.effectiveBaseUrl;
  final formKey = GlobalKey<FormState>();
  final saved = await showDialog<String>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        scrollable: true,
        title: const Text('Cấu hình máy chủ API'),
        content: Form(
          key: formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                initialValue: baseUrl,
                onChanged: (value) => baseUrl = value,
                decoration: const InputDecoration(
                  labelText: 'API Base URL',
                  hintText: 'http://10.0.2.2:3000/api',
                ),
                keyboardType: TextInputType.url,
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.isEmpty) return null;
                  if (!text.startsWith('http://') &&
                      !text.startsWith('https://')) {
                    return 'URL phải bắt đầu bằng http:// hoặc https://';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Text(
                'Emulator: http://10.0.2.2:3000/api\nĐể trống để dùng cấu hình mặc định.',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(baseUrl.trim());
              }
            },
            child: const Text('Lưu'),
          ),
        ],
      );
    },
  );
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

class CareerBanner extends StatelessWidget {
  const CareerBanner({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
          gradient: AppTheme.banner, borderRadius: BorderRadius.circular(24)),
      padding: const EdgeInsets.fromLTRB(20, 18, 10, 18),
      child: LayoutBuilder(
          builder: (context, constraints) => Row(children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 24,
                              height: 1.2,
                              letterSpacing: -0.6,
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
                      const SizedBox(height: 8),
                      Text(subtitle,
                          style: const TextStyle(
                              fontSize: 14,
                              height: 1.45,
                              color: Color(0xFFE5E7FF))),
                    ])),
                const SizedBox(width: 6),
                Image.asset('assets/images/career.png',
                    width: (constraints.maxWidth * 0.36).clamp(72, 144),
                    excludeFromSemantics: true),
              ])),
    );
  }
}

class JobAvatar extends StatelessWidget {
  const JobAvatar(this.job, {super.key, this.size = 50});
  final JobItem job;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tint = const [
      Color(0xFFE5EDFF),
      Color(0xFFFFEAD2),
      Color(0xFFD1F6E9),
      Color(0xFFF4E4FF)
    ][job.id % 4];
    final hex = tint.toARGB32().toRadixString(16).substring(2);
    return ColoredBoxWithIcon(
      size: size,
      color: tint,
      child: AppNetworkImage(
        url:
            'https://ui-avatars.com/api/?name=${Uri.encodeComponent(job.company)}&background=$hex&color=282653&size=128&bold=true',
        width: size,
        height: size,
        borderRadius: 15,
        fallback: Text(
            job.company.trim().isEmpty
                ? '–'
                : job.company.trim().characters.first.toUpperCase(),
            style: const TextStyle(
                color: Color(0xFF282653),
                fontSize: 22,
                fontWeight: FontWeight.w800)),
      ),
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
            borderRadius: BorderRadius.circular(15)),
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
      Icon(icon, size: 17, color: theme.colorScheme.onSurfaceVariant),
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
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: dark ? textColor.withValues(alpha: 0.28) : backgroundColor,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(label,
          style:
              TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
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
    return Center(
        child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ColoredBoxWithIcon(size: 72, child: Icon(icon, size: 32)),
        const SizedBox(height: 18),
        Text(title,
            textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
        Text(subtitle,
            textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 18),
          FilledButton.tonalIcon(
              onPressed: onAction,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(actionLabel!)),
        ],
      ]),
    ));
  }
}
