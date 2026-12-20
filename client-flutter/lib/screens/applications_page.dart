import 'package:flutter/material.dart';

import '../api.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';
import 'job_detail_page.dart';

class ApplicationsPage extends StatefulWidget {
  const ApplicationsPage({
    super.key,
    required this.apiClient,
    this.store,
  });

  final ApiClient apiClient;
  final StudentStore? store;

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

  Future<void> _loadApplications() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.apiClient.getApplications();
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải danh sách ứng tuyển.';
        _loading = false;
      });
    }
  }

  Future<void> _openJobDetail(ApplicationItem item) async {
    final result = await Navigator.of(context).push<JobDetailAction>(
      MaterialPageRoute(
        builder: (_) => JobDetailPage(
          apiClient: widget.apiClient,
          jobId: item.jobId,
        ),
      ),
    );
    if (result == null || !mounted) return;
    await _loadApplications();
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
      return const Center(child: CircularProgressIndicator());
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
              subtitle:
                  'Hãy chọn việc làm phù hợp ở tab Việc làm và nhấn Ứng tuyển ngay.',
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
        padding: const EdgeInsets.all(16),
        itemCount: _items.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Text(
                    '${_items.length} đơn đã gửi  ·  $approved đã duyệt',
                    style: theme.textTheme.titleMedium));
          }
          final item = _items[index - 1];
          final (label, bg, fg) = _statusBadge(item.status);
          return Card(
            clipBehavior: Clip.antiAlias,
            margin: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              onTap: () => _openJobDetail(item),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const ColoredBoxWithIcon(
                            child: Icon(Icons.description_outlined)),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Text(item.title,
                                style: theme.textTheme.titleMedium)),
                        const Icon(Icons.chevron_right_rounded),
                      ]),
                      const Divider(height: 24),
                      Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AppStatusPill(
                                label: label,
                                backgroundColor: bg,
                                textColor: fg),
                            InfoLine(Icons.schedule_rounded,
                                formatDateTimeLabel(item.appliedAt)),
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
