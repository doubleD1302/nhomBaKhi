import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets/app_ui.dart';
import 'job_detail_page.dart';

class ApplicationsPage extends StatefulWidget {
  const ApplicationsPage({super.key, required this.apiClient});

  final ApiClient apiClient;

  @override
  State<ApplicationsPage> createState() => _ApplicationsPageState();
}

class _ApplicationsPageState extends State<ApplicationsPage> {
  List<ApplicationItem> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadApplications();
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
        imageAsset: 'assets/images/offline_state.png',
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
              imageAsset: 'assets/images/empty_state.png',
              title: 'Chưa có đơn ứng tuyển',
              subtitle:
                  'Hãy chọn việc làm phù hợp ở tab Việc làm và nhấn Ứng tuyển ngay.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadApplications,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _items.length,
        itemBuilder: (context, index) {
          final item = _items[index];
          final (label, bgColor, fgColor) = _statusBadge(item.status);
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F4F1),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: const AppIcon('ic_applications', size: 22),
              ),
              title: Text(
                item.title,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Ứng tuyển lúc: ${formatDateTimeLabel(item.appliedAt)}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              trailing: AppStatusPill(
                label: label,
                backgroundColor: bgColor,
                textColor: fgColor,
              ),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => JobDetailPage(
                      apiClient: widget.apiClient,
                      jobId: item.jobId,
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
