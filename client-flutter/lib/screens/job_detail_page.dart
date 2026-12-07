import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets/app_ui.dart';

enum JobDetailAction { applied, reported }

class JobDetailPage extends StatefulWidget {
  const JobDetailPage({
    super.key,
    required this.apiClient,
    required this.jobId,
    this.initialJob,
  });

  final ApiClient apiClient;
  final int jobId;
  final JobItem? initialJob;

  @override
  State<JobDetailPage> createState() => _JobDetailPageState();
}

class _JobDetailPageState extends State<JobDetailPage> {
  JobItem? _job;
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _job = widget.initialJob;
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _loading = _job == null;
      _error = null;
    });
    try {
      final job = await widget.apiClient.getJobDetail(widget.jobId);
      if (!mounted) return;
      setState(() {
        _job = job;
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
        _error = 'Không thể tải chi tiết tin tuyển dụng.';
        _loading = false;
      });
    }
  }

  Future<void> _applyJob() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xác nhận ứng tuyển'),
        content: Text(
          'Gửi hồ sơ ứng tuyển vào vị trí "${_job?.title ?? ''}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Ứng tuyển'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _submitting = true);
    try {
      await widget.apiClient.applyJob(widget.jobId);
      if (!mounted) return;
      Navigator.of(context).pop(JobDetailAction.applied);
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openReportDialog() async {
    final descController = TextEditingController();
    final evidenceController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final payload = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Báo cáo tin nghi lừa đảo'),
        content: Form(
          key: formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: descController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Nội dung vi phạm',
                    hintText:
                        'Mô tả dấu hiệu nghi lừa đảo (tối thiểu 10 ký tự)',
                  ),
                  validator: (value) {
                    if ((value ?? '').trim().length < 10) {
                      return 'Vui lòng mô tả ít nhất 10 ký tự';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: evidenceController,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Link bằng chứng (tùy chọn)',
                    hintText: 'https://...',
                  ),
                ),
              ],
            ),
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
                Navigator.of(dialogContext).pop({
                  'description': descController.text.trim(),
                  'evidenceUrl': evidenceController.text.trim(),
                });
              }
            },
            child: const Text('Gửi báo cáo'),
          ),
        ],
      ),
    );
    descController.dispose();
    evidenceController.dispose();

    if (!mounted || payload == null) return;
    setState(() => _submitting = true);
    try {
      await widget.apiClient.reportJob(
        widget.jobId,
        payload['description']!,
        evidenceUrl: payload['evidenceUrl'],
      );
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Đã gửi báo cáo tới Quản trị viên xem xét.',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết việc làm'),
        actions: [
          IconButton(
            tooltip: 'Báo cáo lừa đảo',
            onPressed: _submitting || _job == null ? null : _openReportDialog,
            icon: const AppIcon('ic_report', size: 22),
          ),
        ],
      ),
      body: _buildBody(),
      bottomNavigationBar: _job == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _submitting ? null : _openReportDialog,
                      icon: const AppIcon('ic_report', size: 18),
                      label: const Text('Báo cáo'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _submitting ? null : _applyJob,
                        icon: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const AppButtonBadgeIcon('ic_send'),
                        label: const Text('Ứng tuyển ngay'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _job == null) {
      return AppStateView(
        imageAsset: 'assets/images/offline_state.png',
        title: 'Không tải được chi tiết',
        subtitle: _error!,
        actionLabel: 'Thử lại',
        onAction: _loadDetail,
      );
    }
    final job = _job!;
    final scheme = Theme.of(context).colorScheme;
    final logoUrl =
        'https://ui-avatars.com/api/?name=${Uri.encodeComponent(job.company)}&background=E6F4F1&color=0F766E&size=128';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppNetworkImage(
                        url: logoUrl,
                        fallbackAsset: 'assets/images/company_placeholder.png',
                        width: 56,
                        height: 56,
                        borderRadius: 14,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              job.title,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    job.company,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: scheme.primary,
                                    ),
                                  ),
                                ),
                                if (job.verified) ...[
                                  const SizedBox(width: 6),
                                  const AppIcon('ic_verified', size: 17),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth < 300
                          ? constraints.maxWidth
                          : (constraints.maxWidth - 10) / 2;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          SizedBox(
                            width: width,
                            child: _DetailTile(
                              iconName: 'ic_wage',
                              label: 'Mức lương',
                              value: '${formatVnd(job.hourlyWage)} / giờ',
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: _DetailTile(
                              iconName: 'ic_category',
                              label: 'Nhóm việc',
                              value: job.category,
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: _DetailTile(
                              iconName: 'ic_group',
                              label: 'Số lượng cần tuyển',
                              value: '${job.headcount} sinh viên',
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: _DetailTile(
                              iconName: 'ic_location',
                              label: 'Địa điểm',
                              value: job.location,
                            ),
                          ),
                          SizedBox(
                            width: constraints.maxWidth,
                            child: _DetailTile(
                              iconName: 'ic_gps',
                              label: 'Tọa độ chấm công GPS',
                              value:
                                  '${job.latitude.toStringAsFixed(5)}, ${job.longitude.toStringAsFixed(5)}',
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Mô tả công việc',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    job.description,
                    style: const TextStyle(height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailTile extends StatelessWidget {
  const _DetailTile({
    required this.iconName,
    required this.label,
    required this.value,
  });

  final String iconName;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(iconName, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
