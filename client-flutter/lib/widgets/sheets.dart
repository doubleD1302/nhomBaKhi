import 'package:flutter/material.dart';

/// Bảng trượt dùng chung: mọi xác nhận, menu và biểu mẫu đều mở từ đây
/// nên có cùng tiêu đề, khoảng cách và nút.
Future<T?> showSheet<T>(
  BuildContext context, {
  required String title,
  String? note,
  required List<Widget> Function(BuildContext context, StateSetter update)
      children,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              18,
              0,
              18,
              16 +
                  MediaQuery.viewInsetsOf(ctx).bottom +
                  MediaQuery.viewPaddingOf(ctx).bottom),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title,
                    style: Theme.of(ctx)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontSize: 18)),
                if (note != null && note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(note, style: Theme.of(ctx).textTheme.bodySmall),
                ],
                const SizedBox(height: 12),
                ...children(ctx, update),
              ]),
        ),
      ),
    );

/// Hỏi lại trước khi làm. Kéo xuống hoặc chạm ra ngoài là không làm.
Future<bool> confirmSheet(
  BuildContext context, {
  required String title,
  required String note,
  required String action,
  bool danger = false,
}) async =>
    await showSheet<bool>(context,
        title: title,
        note: note,
        children: (ctx, _) => [
              FilledButton(
                  style: danger ? dangerButton(ctx) : null,
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(action)),
            ]) ??
    false;

ButtonStyle dangerButton(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(
      backgroundColor: scheme.error, foregroundColor: scheme.onError);
}

/// Một dòng trong menu. [value] được trả về khi chạm.
class SheetOption<T> {
  const SheetOption(this.value, this.label,
      {this.note, this.icon, this.danger = false, this.selected = false});
  final T value;
  final String label;

  /// Dòng giải thích nhỏ bên dưới.
  final String? note;
  final IconData? icon;
  final bool danger;
  final bool selected;
}

Future<T?> optionSheet<T>(
  BuildContext context, {
  required String title,
  String? note,
  required List<SheetOption<T>> options,
}) =>
    showSheet<T>(context, title: title, note: note, children: (ctx, _) {
      final scheme = Theme.of(ctx).colorScheme;
      return [
        for (final option in options)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.pop(ctx, option.value),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
              child: Row(children: [
                if (option.icon != null) ...[
                  Icon(option.icon,
                      size: 21,
                      color: option.danger
                          ? scheme.error
                          : scheme.onSurfaceVariant),
                  const SizedBox(width: 14),
                ],
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(option.label,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: option.selected
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: option.danger
                                  ? scheme.error
                                  : option.selected
                                      ? scheme.primary
                                      : scheme.onSurface)),
                      if (option.note != null)
                        Text(option.note!,
                            style: Theme.of(ctx).textTheme.bodySmall),
                    ])),
                if (option.selected)
                  Icon(Icons.check_rounded, size: 20, color: scheme.primary),
              ]),
            ),
          ),
      ];
    });
