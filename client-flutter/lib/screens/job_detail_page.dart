import '../widgets/loading_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../widgets/app_ui.dart';
import '../widgets/comment_section.dart';
import '../widgets/sheets.dart';
import '../widgets/shift_picker.dart';
import '../widgets/task_bar.dart';

enum JobDetailAction { applied, reported, blocked }

class JobDetailPage extends StatefulWidget {
  const JobDetailPage({
    super.key,
    required this.apiClient,
    required this.jobId,
    this.initialJob,
    this.showComments = false,
  });

  final ApiClient apiClient;
  final int jobId;
  final JobItem? initialJob;

  /// Mở từ thông báo bình luận thì cuộn thẳng tới phần hỏi đáp.
  final bool showComments;

  @override
  State<JobDetailPage> createState() => _JobDetailPageState();
}

class _JobDetailPageState extends State<JobDetailPage> {
  JobItem? _job;
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  bool _allShifts = false;
  final _commentsKey = GlobalKey();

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

  void _scrollToComments() {
    final target = _commentsKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(target,
        duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
  }

  /// Nút chính: gửi đơn khi chưa ứng tuyển, hoặc trạng thái của đơn đã gửi.
  Widget _applyButton(ColorScheme scheme) {
    final status = _job!.applicationStatus;
    if (status == null) {
      return FilledButton.icon(
        onPressed: _submitting ? null : _applyJob,
        icon: _submitting
            ? const SizedBox.square(
                dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.send_rounded, size: 19),
        label: const Text('Ứng tuyển ngay'),
      );
    }
    final (icon, label, color) = switch (status) {
      'DA_DUYET' => (
          Icons.check_circle_rounded,
          'Bạn đã được nhận',
          const Color(0xFF047857)
        ),
      'TU_CHOI' => (
          Icons.cancel_outlined,
          'Đơn không được chọn',
          const Color(0xFF64748B)
        ),
      _ => (
          Icons.hourglass_top_rounded,
          'Đang chờ duyệt đơn',
          const Color(0xFFB45309)
        ),
    };
    final ink = scheme.brightness == Brightness.dark
        ? Color.lerp(color, Colors.white, .6)!
        : color;
    return Container(
      height: 44,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 20, color: ink),
        const SizedBox(width: 8),
        Flexible(
            child: Text(label,
                style: TextStyle(
                    color: ink, fontSize: 15, fontWeight: FontWeight.w700))),
      ]),
    );
  }

  Future<void> _applyJob() async {
    final shiftIds = await pickShifts(context, _job!);
    if (shiftIds == null || !mounted) return;
    setState(() => _submitting = true);
    try {
      await widget.apiClient.applyJob(widget.jobId, shiftIds);
      if (!mounted) return;
      Navigator.of(context).pop(JobDetailAction.applied);
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _toggleSaved() async {
    final saved = !_job!.saved;
    try {
      await widget.apiClient.setSaved(widget.jobId, saved);
      await _loadDetail();
      if (mounted) {
        showAppSnackBar(context, saved ? 'Đã lưu tin.' : 'Đã bỏ lưu.');
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message);
    }
  }

  Future<void> _blockCompany() async {
    final ok = await confirmSheet(context,
        title: 'Chặn nhà tuyển dụng?',
        note:
            'Ẩn tin và ca mới của ${_job?.company}. Các ca đã nhận vẫn giữ nguyên. Bạn có thể bỏ chặn trong Tùy chọn.',
        action: 'Chặn',
        danger: true);
    if (!ok || !mounted) return;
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

  Future<void> _report() async {
    var description = '';
    var evidence = '';
    final formKey = GlobalKey<FormState>();

    final payload = await showSheet<Map<String, String>>(context,
        title: 'Báo cáo tin này',
        note: 'Quản trị viên sẽ kiểm tra tin và người đăng.',
        children: (ctx, _) => [
              Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(children: [
                  TextFormField(
                    onChanged: (value) => description = value,
                    minLines: 2,
                    maxLines: 5,
                    decoration: const InputDecoration(
                        labelText: 'Nội dung vi phạm',
                        hintText: 'Dấu hiệu lừa đảo bạn gặp'),
                    validator: (value) => (value ?? '').trim().length < 10
                        ? 'Vui lòng mô tả ít nhất 10 ký tự'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    onChanged: (value) => evidence = value,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                        labelText: 'Link bằng chứng (tùy chọn)',
                        hintText: 'https://...'),
                  ),
                ]),
              ),
              const SizedBox(height: 10),
              FilledButton(
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.pop(ctx, {
                        'description': description.trim(),
                        'evidenceUrl': evidence.trim(),
                      });
                    }
                  },
                  child: const Text('Gửi báo cáo')),
            ]);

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

  Future<void> _openMap() async {
    String? problem;
    try {
      await const MethodChannel('hakijob/workspace').invokeMethod<void>(
          'map', {'lat': _job!.latitude, 'lon': _job!.longitude});
    } on PlatformException {
      problem = 'Không thể mở Google Maps.';
    } on MissingPluginException {
      problem = 'Hãy mở bản đồ trên Android.';
    }
    if (mounted && problem != null) showAppSnackBar(context, problem);
  }

  Future<void> _showMenu() async {
    final action = await optionSheet<VoidCallback>(context,
        title: _job!.company,
        options: [
          SheetOption(_openMap, 'Mở Google Maps', icon: Icons.map_outlined),
          SheetOption(_report, 'Báo cáo lừa đảo',
              icon: Icons.flag_outlined, danger: true),
          SheetOption(_blockCompany, 'Chặn nhà tuyển dụng',
              icon: Icons.block_rounded, danger: true),
        ]);
    if (mounted) action?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết việc làm'), actions: [
        if (_job != null) ...[
          IconButton(
              tooltip: _job!.saved ? 'Bỏ lưu tin' : 'Lưu tin',
              onPressed: _toggleSaved,
              icon: Icon(_job!.saved
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_outline_rounded)),
          IconButton(
              tooltip: 'Thao tác khác',
              onPressed: _submitting ? null : _showMenu,
              icon: const Icon(Icons.more_horiz_rounded)),
        ],
      ]),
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
              child: SizedBox(
                  width: double.infinity,
                  child: _applyButton(theme.colorScheme)),
            ),
          ),
        StudentTabs.forRoute(context),
      ]),
    );
  }

  /// Cảnh báo khi quản trị viên đã gắn cờ tin.
  Widget _flagBanner(ThemeData theme) {
    final dark = theme.brightness == Brightness.dark;
    final ink = dark ? const Color(0xFFFFD08A) : const Color(0xFF8A3B06);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: dark ? const Color(0xFF3B2A14) : const Color(0xFFFFF3E0),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: dark ? const Color(0xFF6B4A1E) : const Color(0xFFFFD199))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.flag_rounded, color: ink, size: 21),
        const SizedBox(width: 10),
        Expanded(
            child: Text(
                'Quản trị viên đang kiểm tra tin này. Đừng chuyển tiền hoặc gửi giấy tờ trước khi nhận việc.',
                style: TextStyle(color: ink, fontSize: 14, height: 1.45))),
      ]),
    );
  }

  Widget _schedule(JobItem job, ThemeData theme) {
    const preview = 4;
    final shifts = _allShifts ? job.shifts : job.shifts.take(preview).toList();
    final matches = job.shifts.where((s) => s.matches && s.selectable).length;
    return Card(
        child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Lịch làm (${job.shifts.length} ca)',
            style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
            job.shifts.isEmpty
                ? 'Chưa có ca sắp tới. Bạn vẫn có thể gửi đơn để chờ ca mới.'
                : matches > 0
                    ? '$matches ca hợp với lịch rảnh của bạn'
                    : 'Xem giờ làm trước khi gửi đơn',
            style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        for (final shift in shifts) ShiftRow(shift),
        if (job.shifts.length > preview)
          Center(
              child: TextButton(
                  onPressed: () => setState(() => _allShifts = !_allShifts),
                  child: Text(_allShifts
                      ? 'Thu gọn'
                      : 'Xem thêm ${job.shifts.length - preview} ca'))),
      ]),
    ));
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
    return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (job.flagged) _flagBanner(theme),
          Card(
              child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                JobAvatar(job),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(job.company,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Wrap(spacing: 10, children: [
                        if (job.verified)
                          const InfoLine(Icons.verified_rounded, 'Đã xác minh'),
                        if (job.companyRating != null)
                          RatingText(
                              job.companyRating!, job.companyRatingCount),
                      ]),
                    ])),
              ]),
              const SizedBox(height: 12),
              Text(job.title, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('${formatVnd(job.hourlyWage)}/giờ',
                  style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.primary, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              InkWell(
                  onTap: _openMap,
                  child: InfoLine(Icons.place_outlined, job.location)),
              const SizedBox(height: 8),
              InfoLine(Icons.work_outline_rounded,
                  '${job.category}  ·  tuyển ${job.headcount} người'),
            ]),
          )),
          const SizedBox(height: 10),
          _schedule(job, theme),
          const SizedBox(height: 10),
          Card(
              child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Mô tả công việc', style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              Text(job.description,
                  style: const TextStyle(height: 1.55, fontSize: 14)),
            ]),
          )),
          const SizedBox(height: 10),
          CommentSection(
              key: _commentsKey,
              apiClient: widget.apiClient,
              jobId: widget.jobId,
              onLoaded: widget.showComments ? _scrollToComments : null),
        ]));
  }
}
