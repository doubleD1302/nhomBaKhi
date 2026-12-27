import '../widgets/loading_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../widgets/app_ui.dart';
import '../widgets/task_bar.dart';

enum JobDetailAction { applied, reported, blocked }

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
        scrollable: true,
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

  Future<void> _blockCompany() async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Chặn nhà tuyển dụng?'),
                content: Text(
                    'Ẩn tin và ca mới của ${_job?.company}. Các ca đã nhận vẫn giữ nguyên. Bạn có thể bỏ chặn trong Tùy chọn.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Hủy')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Chặn'))
                ]));
    if (ok != true || !mounted) return;
    setState(() => _submitting = true);
    try {
      await widget.apiClient.blockCompany(widget.jobId);
      if (mounted) Navigator.pop(context, JobDetailAction.blocked);
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openReportDialog() async {
    var description = '';
    var evidence = '';
    final formKey = GlobalKey<FormState>();

    final payload = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Báo cáo tin hoặc người đăng'),
        content: Form(
          key: formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  onChanged: (value) => description = value,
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
                  onChanged: (value) => evidence = value,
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
                  'description': description.trim(),
                  'evidenceUrl': evidence.trim(),
                });
              }
            },
            child: const Text('Gửi báo cáo'),
          ),
        ],
      ),
    );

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
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết việc làm')),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740),
        child: _buildBody(theme),
      ))),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_job != null)
          Material(
            color: theme.colorScheme.surface,
            child: SafeArea(
              top: false,
              bottom: false,
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(children: [
                IconButton.outlined(
                    tooltip: 'Báo cáo lừa đảo',
                    icon: const Icon(Icons.flag_outlined),
                    style: IconButton.styleFrom(
                        foregroundColor: theme.colorScheme.error,
                        minimumSize: const Size.square(50),
                        side: BorderSide(
                            color: theme.colorScheme.outlineVariant)),
                    onPressed: _submitting ? null : _openReportDialog),
                const SizedBox(width: 12),
                Expanded(
                    child: FilledButton.icon(
                  onPressed: _submitting ? null : _applyJob,
                  icon: _submitting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.send_rounded, size: 19),
                  label: const Text('Ứng tuyển ngay'),
                )),
              ]),
            ),
          ),
        StudentTabs.forRoute(context),
      ]),
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_loading) {
      return const HakiLoading(label: 'Đang tải công việc', compact: true);
    }
    if (_job == null) {
      return AppStateView(
        icon: Icons.cloud_off_outlined,
        title: 'Không tải được chi tiết',
        subtitle: _error!,
        actionLabel: 'Thử lại',
        onAction: _loadDetail,
      );
    }
    final job = _job!;
    final scheme = theme.colorScheme;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(
          child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            JobAvatar(job, size: 56),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(job.company, style: theme.textTheme.titleMedium),
                  if (job.verified)
                    const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: InfoLine(Icons.verified_rounded, 'Đã xác minh')),
                ])),
          ]),
          const SizedBox(height: 20),
          Text(job.title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text('${formatVnd(job.hourlyWage)}/giờ',
              style:
                  theme.textTheme.titleMedium?.copyWith(color: scheme.primary)),
          const Divider(height: 32),
          InfoLine(Icons.place_outlined, job.location),
          const SizedBox(height: 12),
          InfoLine(Icons.category_outlined, job.category),
          const SizedBox(height: 12),
          InfoLine(
              Icons.people_alt_outlined, 'Tuyển ${job.headcount} sinh viên'),
          TextButton.icon(
            icon: const Icon(Icons.map_outlined),
            label: const Text('Mở Google Maps'),
            onPressed: () async {
              try {
                await const MethodChannel('hakijob/workspace')
                    .invokeMethod<void>(
                        'map', {'lat': job.latitude, 'lon': job.longitude});
              } on PlatformException {
                if (mounted) {
                  showAppSnackBar(context, 'Không thể mở Google Maps.');
                }
              } on MissingPluginException {
                if (mounted) {
                  showAppSnackBar(context, 'Hãy mở bản đồ trên Android.');
                }
              }
            },
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            dense: true,
            leading: const Icon(Icons.my_location_rounded, size: 18),
            title: const Text('Điểm chấm công'),
            children: [
              SelectableText(
                  '${job.latitude.toStringAsFixed(5)}, ${job.longitude.toStringAsFixed(5)}')
            ],
          ),
        ]),
      )),
      const SizedBox(height: 14),
      Card(
          child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Mô tả công việc', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          Text(job.description,
              style: const TextStyle(height: 1.55, fontSize: 15)),
        ]),
      )),
      const SizedBox(height: 12),
      TextButton.icon(
          onPressed: _submitting ? null : _blockCompany,
          icon: const Icon(Icons.block),
          label: const Text('Chặn nhà tuyển dụng')),
    ]);
  }
}
