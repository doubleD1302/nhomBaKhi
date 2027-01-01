import '../widgets/loading_view.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';
import '../widgets/sheets.dart';
import '../widgets/task_bar.dart';
import 'job_detail_page.dart';

class ApplicationsPage extends StatefulWidget {
  const ApplicationsPage({
    super.key,
    required this.apiClient,
    this.store,
    this.tabs,
  });

  final ApiClient apiClient;
  final StudentStore? store;
  final StudentTabs? tabs;

  @override
  State<ApplicationsPage> createState() => _ApplicationsPageState();
}

class _ApplicationsPageState extends State<ApplicationsPage> {
  List<ApplicationItem> _items = [];
  bool _loading = true;
  String? _error;
  int _lastRevision = 0;

  @override
  void initState() {
    super.initState();
    _lastRevision = widget.store?.applicationsRevision ?? 0;
    widget.store?.addListener(_onStoreChanged);
    _loadApplications();
  }

  @override
  void dispose() {
    widget.store?.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() {
    final store = widget.store;
    if (store == null || !mounted) return;
    if (store.applicationsRevision != _lastRevision) {
      _lastRevision = store.applicationsRevision;
      _loadApplications();
    }
  }

  int _request = 0;
  Future<void> _loadApplications() async {
    final request = ++_request;
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final list = await widget.apiClient.getApplications();
      if (!mounted || request != _request) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = 'Không thể tải danh sách ứng tuyển.';
        _loading = false;
      });
    }
  }

  Future<void> _openJobDetail(ApplicationItem item) async {
    final result = await Navigator.of(context).push<JobDetailAction>(
      MaterialPageRoute(
        settings: RouteSettings(arguments: widget.tabs),
        builder: (_) => JobDetailPage(
          apiClient: widget.apiClient,
          jobId: item.jobId,
        ),
      ),
    );
    if (result == null || !mounted) return;
    await _loadApplications();
  }

  Future<void> _withdraw(ApplicationItem item) async {
    final ok = await confirmSheet(context,
        title: 'Rút đơn ứng tuyển?',
        note: '${item.title}. Bạn có thể nộp lại và chọn ca khác.',
        action: 'Rút đơn',
        danger: true);
    if (!ok) return;
    try {
      await widget.apiClient.withdrawApplication(item.id);
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message);
    }
    if (mounted) await _loadApplications();
  }

  (String, Color, Color) _statusBadge(String status) {
    switch (status) {
      case 'DA_DUYET':
        return (
          'Đã duyệt',
          const Color(0xFFECFDF5),
          const Color(0xFF047857),
        );
      case 'TU_CHOI':
        return (
          'Từ chối',
          const Color(0xFFFEF2F2),
          const Color(0xFFB42318),
        );
      default:
        return (
          'Chờ duyệt',
          const Color(0xFFFFFBEB),
          const Color(0xFFB45309),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const HakiLoading(label: 'Đang tải đơn ứng tuyển', compact: true);
    }
    if (_error != null) {
      return AppStateView(
        icon: Icons.cloud_off_outlined,
        title: 'Không tải được hồ sơ ứng tuyển',
        subtitle: _error!,
        actionLabel: 'Thử lại',
        onAction: _loadApplications,
      );
    }
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadApplications,
        child: ListView(
          children: const [
            SizedBox(height: 48),
            AppStateView(
              icon: Icons.inbox_outlined,
              title: 'Chưa có đơn ứng tuyển',
              subtitle: '',
            ),
          ],
        ),
      );
    }

    final theme = Theme.of(context);
    final approved = _items.where((item) => item.status == 'DA_DUYET').length;
    return RefreshIndicator(
      onRefresh: _loadApplications,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        itemCount: _items.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SummaryHeader(
                  caption: 'Đơn ứng tuyển',
                  headline: '${_items.length} đơn',
                  facts: [
                    ('Đã duyệt', '$approved'),
                    (
                      'Chờ duyệt',
                      '${_items.where((i) => i.status == 'CHO_DUYET').length}'
                    ),
                    (
                      'Từ chối',
                      '${_items.where((i) => i.status == 'TU_CHOI').length}'
                    ),
                  ]),
            );
          }
          final item = _items[index - 1];
          final (label, bg, fg) = _statusBadge(item.status);
          return Card(
            clipBehavior: Clip.antiAlias,
            margin: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => _openJobDetail(item),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                                child: Text(item.title,
                                    style: theme.textTheme.titleMedium)),
                            const SizedBox(width: 8),
                            AppStatusPill(
                                label: label,
                                backgroundColor: bg,
                                textColor: fg),
                          ]),
                      const SizedBox(height: 2),
                      Row(children: [
                        Expanded(
                            child: Text(
                                [
                                  if (item.company.isNotEmpty) item.company,
                                  if (item.shiftCount > 0)
                                    '${item.shiftCount} ca',
                                  'gửi ${formatDateTimeLabel(item.appliedAt).split(' ').last}',
                                ].join('  ·  '),
                                style: theme.textTheme.bodySmall)),
                        if (item.status == 'CHO_DUYET')
                          TextButton(
                              onPressed: () => _withdraw(item),
                              child: const Text('Rút đơn')),
                      ]),
                    ]),
              ),
            ),
          );
        },
      ),
    );
  }
}
