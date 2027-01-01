import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets/app_ui.dart';
import '../widgets/loading_view.dart';
import '../widgets/task_bar.dart';

/// Hộp thư thông báo. Chạm một dòng thì đóng trang và trả dòng đó về,
/// trang chủ quyết định mở tab hay tin nào.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.apiClient});
  final ApiClient apiClient;
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<NoticeItem>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.apiClient.getNotices();
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _readAll() async {
    try {
      await widget.apiClient.markAllRead();
      await _load();
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message);
    }
  }

  void _open(NoticeItem item) {
    // Không chờ: đánh dấu hỏng thì thông báo chỉ hiện chưa đọc thêm một lần.
    if (!item.read) widget.apiClient.markRead(item.id).ignore();
    Navigator.of(context).pop(item);
  }

  static (IconData, Color) _look(String type) => switch (type) {
        'UNG_TUYEN' => (Icons.description_rounded, const Color(0xFF1E49E2)),
        'CA_LAM' => (Icons.calendar_month_rounded, const Color(0xFF0E7490)),
        'BINH_LUAN' => (Icons.forum_rounded, const Color(0xFF7C3AED)),
        'GAN_CO' => (Icons.flag_rounded, const Color(0xFFC2410C)),
        'LUONG' => (Icons.payments_rounded, const Color(0xFF047857)),
        'BAO_CAO' => (Icons.shield_rounded, const Color(0xFFB42318)),
        _ => (Icons.notifications_rounded, const Color(0xFF475569)),
      };

  static bool _isToday(NoticeItem item) {
    final at = DateTime.tryParse(item.createdAt)?.toLocal();
    final now = DateTime.now();
    return at != null &&
        at.year == now.year &&
        at.month == now.month &&
        at.day == now.day;
  }

  Widget _row(NoticeItem item) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (icon, color) = _look(item.type);
    final dark = theme.brightness == Brightness.dark;
    final ink = dark ? Color.lerp(color, Colors.white, .55)! : color;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: item.read ? scheme.surface : scheme.primaryContainer,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14), side: BorderSide.none),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(item),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                      color: color.withValues(alpha: dark ? .3 : .12),
                      borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, color: ink, size: 18)),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(item.title,
                        style: TextStyle(
                            fontSize: 14,
                            height: 1.3,
                            fontWeight:
                                item.read ? FontWeight.w600 : FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(item.body, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 5),
                    Text(timeAgo(item.createdAt),
                        style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 12,
                            color: item.read ? null : scheme.primary)),
                  ])),
              if (!item.read)
                Padding(
                    padding: const EdgeInsets.only(left: 8, top: 5),
                    child: Semantics(
                        label: 'Chưa đọc',
                        child: CircleAvatar(
                            radius: 4.5, backgroundColor: scheme.primary))),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    final items = _items;
    if (items == null && _error == null) {
      return const HakiLoading(label: 'Đang tải thông báo', compact: true);
    }
    if (items == null) {
      return AppStateView(
          icon: Icons.cloud_off_outlined,
          title: 'Chưa tải được thông báo',
          subtitle: _error!,
          actionLabel: 'Thử lại',
          onAction: _load);
    }
    final today = items.where(_isToday).toList();
    final older = items.where((item) => !_isToday(item)).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (items.isEmpty)
              const AppStateView(
                  icon: Icons.notifications_none_rounded,
                  title: 'Chưa có thông báo',
                  subtitle:
                      'Kết quả ứng tuyển, ca làm và trả lời sẽ hiện ở đây.'),
            for (final (label, group) in [
              ('Hôm nay', today),
              ('Trước đó', older)
            ])
              if (group.isNotEmpty) ...[
                Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                    child: Text(label,
                        style: Theme.of(context).textTheme.titleMedium)),
                for (final item in group) _row(item),
                const SizedBox(height: 8),
              ],
          ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Thông báo'), actions: [
          if (_items?.any((item) => !item.read) ?? false)
            TextButton(onPressed: _readAll, child: const Text('Đọc hết')),
          const SizedBox(width: 8),
        ]),
        body: SafeArea(
            top: false,
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 740),
                    child: _body()))),
        bottomNavigationBar: StudentTabs.forRoute(context),
      );
}
