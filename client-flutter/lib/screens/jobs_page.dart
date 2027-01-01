import '../widgets/loading_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../state/notice_center.dart';
import '../state/student_store.dart';
import '../widgets/alert_card.dart';
import '../widgets/app_ui.dart';
import '../widgets/sheets.dart';
import '../widgets/task_bar.dart';
import '../widgets/skyline.dart';
import '../theme/app_theme.dart';
import 'job_detail_page.dart';

class JobsPage extends StatefulWidget {
  const JobsPage({
    super.key,
    required this.apiClient,
    this.store,
    this.tabs,
    this.nextShift,
    this.openSchedule,
    this.notices,
    this.onAlert,
  });

  final ApiClient apiClient;
  final StudentStore? store;
  final StudentTabs? tabs;
  final MyShiftItem? nextShift;
  final VoidCallback? openSchedule;
  final NoticeCenter? notices;
  final ValueChanged<AlertItem>? onAlert;

  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
  final _query = TextEditingController();
  String _area = '';
  String _minWage = '';

  List<JobCategory> _categories = [];
  List<JobItem> _jobs = [];
  List<JobItem> _suggested = [];
  bool _needsProfile = false;
  int? _selectedCategoryId;
  bool _scheduleOnly = false;
  bool _savedOnly = false;
  bool _loading = true;
  String? _error;
  int _lastJobsRevision = 0;

  @override
  void initState() {
    super.initState();
    _lastJobsRevision = widget.store?.jobsRevision ?? 0;
    widget.store?.addListener(_onStoreChanged);
    _loadInitial();
  }

  @override
  void dispose() {
    widget.store?.removeListener(_onStoreChanged);
    _query.dispose();
    super.dispose();
  }

  void _onStoreChanged() {
    final store = widget.store;
    if (store == null || !mounted) return;
    if (store.jobsRevision != _lastJobsRevision) {
      _lastJobsRevision = store.jobsRevision;
      if (_scheduleOnly) {
        _reloadJobs();
      } else {
        _loadSuggested();
      }
    }
  }

  int _request = 0;

  /// Gợi ý chỉ là phần thêm: lỗi thì giữ nguyên, danh sách chính vẫn dùng được.
  Future<void> _loadSuggested() async {
    try {
      final (jobs, needsProfile) = await widget.apiClient.getSuggestedJobs();
      if (!mounted) return;
      setState(() {
        _suggested = jobs;
        _needsProfile = needsProfile;
      });
    } on ApiException {
      // Bỏ qua.
    }
  }

  Future<void> _loadInitial() => _reloadJobs(loadCategories: true);

  Future<List<JobItem>> _fetchJobsInternal() {
    final minWageText = _minWage.trim();
    final minWage = minWageText.isEmpty ? null : int.tryParse(minWageText);
    return widget.apiClient.getJobs(
      area: _area.trim(),
      categoryId: _selectedCategoryId,
      minWage: minWage,
      scheduleOnly: _scheduleOnly,
      savedOnly: _savedOnly,
    );
  }

  /// [quiet] giữ danh sách đang xem trong lúc tải, để không mất chỗ cuộn.
  Future<void> _reloadJobs(
      {bool loadCategories = false, bool quiet = false}) async {
    final request = ++_request;
    _loadSuggested();
    setState(() {
      _loading = !quiet;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _fetchJobsInternal(),
        if (loadCategories || _categories.isEmpty)
          widget.apiClient.getCategories(),
      ]);
      if (!mounted || request != _request) return;
      setState(() {
        _jobs = results.first as List<JobItem>;
        if (results.length > 1) _categories = results.last as List<JobCategory>;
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
        _error = 'Không thể tải danh sách việc làm.';
        _loading = false;
      });
    }
  }

  void _clearFilters() {
    _query.clear();
    _area = '';
    _minWage = '';
    setState(() {
      _selectedCategoryId = null;
      _scheduleOnly = false;
      _savedOnly = false;
    });
    _reloadJobs();
  }

  Future<void> _openJobDetail(JobItem job) async {
    final result = await Navigator.of(context).push<JobDetailAction>(
      MaterialPageRoute(
        settings: RouteSettings(arguments: widget.tabs),
        builder: (_) => JobDetailPage(
          apiClient: widget.apiClient,
          jobId: job.id,
          initialJob: job,
        ),
      ),
    );
    if (!mounted) return;
    _reloadJobs(quiet: true);
    if (result == JobDetailAction.blocked) {
      widget.store?.notifyShiftUpdated();
      showAppSnackBar(context, 'Đã chặn nhà tuyển dụng.');
    }
    if (result == JobDetailAction.applied) {
      widget.store?.notifyApplicationSubmitted();
      showAppSnackBar(
        context,
        'Đã gửi hồ sơ ứng tuyển "${job.title}" thành công!',
      );
    }
  }

  Future<void> _toggleSaved(JobItem job) async {
    try {
      await widget.apiClient.setSaved(job.id, !job.saved);
      if (mounted) await _reloadJobs(quiet: true);
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message);
    }
  }

  Future<void> _editFilters() async {
    var area = _area;
    var wage = _minWage;
    final choice = await showSheet<String>(context,
        title: 'Khu vực và lương',
        children: (ctx, _) => [
              TextFormField(
                  initialValue: area,
                  onChanged: (value) => area = value,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                      labelText: 'Khu vực',
                      hintText: 'Quận 1',
                      prefixIcon: Icon(Icons.place_outlined))),
              const SizedBox(height: 10),
              TextFormField(
                  initialValue: wage,
                  onChanged: (value) => wage = value,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(9)
                  ],
                  decoration: const InputDecoration(
                      labelText: 'Lương tối thiểu',
                      suffixText: 'đ/giờ',
                      prefixIcon: Icon(Icons.payments_outlined)),
                  onFieldSubmitted: (_) => Navigator.pop(ctx, 'apply')),
              const SizedBox(height: 14),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, 'apply'),
                  child: const Text('Áp dụng')),
            ]);
    if (mounted && choice == 'apply') {
      _area = area.trim();
      _minWage = wage.trim();
      _reloadJobs();
    }
  }

  /// Chọn một nhóm việc trong bảng trượt thay vì bày hết ra màn hình.
  /// Số 0 là bỏ chọn, vì null nghĩa là đóng bảng mà không chọn gì.
  Future<void> _pickCategory() async {
    final picked =
        await optionSheet<int>(context, title: 'Nhóm việc', options: [
      SheetOption(0, 'Tất cả', selected: _selectedCategoryId == null),
      for (final category in _categories)
        SheetOption(category.id, category.name,
            selected: category.id == _selectedCategoryId),
    ]);
    if (!mounted || picked == null) return;
    _selectedCategoryId = picked == 0 ? null : picked;
    _reloadJobs();
  }

  /// Ca gần nhất, và tổng số ca nếu có nhiều hơn một.
  String _scheduleSummary(List<JobShift> shifts) {
    final first = shifts.first;
    final more = shifts.length > 1 ? ' · ${shifts.length} ca' : '';
    return '${formatShiftDay(first.workDate)}, ${first.startTime}–${first.endTime}$more';
  }

  Widget _schedulePreview(MyShiftItem shift) {
    final date = formatDateLabel(shift.workDate);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Colors.white : AppTheme.navy;
    final small = dark ? const Color(0xffd6e4ff) : const Color(0xff314c77);
    return Material(
      color: dark ? AppTheme.navy : const Color(0xffe0ebff),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.openSchedule,
        child: LayoutBuilder(builder: (context, box) {
          final art = (box.maxWidth * .3).clamp(64.0, 104.0);
          return Stack(children: [
            Positioned(
                right: 0,
                bottom: 0,
                width: art,
                height: art * .95,
                child: const CustomPaint(painter: Skyline())),
            Padding(
                padding: EdgeInsets.fromLTRB(14, 12, art + 6, 12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                            child: Text('Ca tiếp theo',
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: small))),
                        const SizedBox(width: 6),
                        Icon(Icons.arrow_forward_rounded,
                            size: 16, color: small),
                      ]),
                      const SizedBox(height: 2),
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('${shift.startTime} – ${shift.endTime}',
                              style: TextStyle(
                                  fontSize: 20,
                                  height: 1.2,
                                  letterSpacing: -.8,
                                  fontWeight: FontWeight.w800,
                                  color: ink))),
                      const SizedBox(height: 4),
                      Text(date, style: TextStyle(fontSize: 13, color: small)),
                      Text(shift.title,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: ink)),
                    ])),
          ]);
        }),
      ),
    );
  }

  /// Hàng việc hợp với sinh viên, kèm lý do. Chưa có gì để so thì mời điền hồ sơ.
  Widget _suggestions(ThemeData theme) {
    if (_needsProfile && widget.tabs != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => widget.tabs!.select(4),
          child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: InfoLine(Icons.auto_awesome_outlined,
                  'Thêm giờ rảnh trong Hồ sơ để được gợi ý việc')),
        ),
      );
    }
    if (_suggested.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
          child: Text('Hợp với bạn', style: theme.textTheme.titleMedium)),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final job in _suggested)
              SizedBox(
                width: 236,
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  margin: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => _openJobDetail(job),
                    child: Padding(
                      padding: const EdgeInsets.all(13),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(job.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontSize: 14.5)),
                            const SizedBox(height: 3),
                            Text('${formatVnd(job.hourlyWage)}/giờ',
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: theme.colorScheme.primary)),
                            const SizedBox(height: 6),
                            for (final reason in job.reasons.take(3))
                              Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: InfoLine(Icons.check_rounded, reason)),
                          ]),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
      const SizedBox(height: 14),
    ]);
  }

  Widget _filters(int resultCount) {
    final next = widget.nextShift;
    final theme = Theme.of(context);
    final values = [
      if (_area.isNotEmpty) _area,
      if (_minWage.isNotEmpty) 'Từ ${formatVnd(int.parse(_minWage))}/giờ',
    ];
    final plain = values.isEmpty &&
        _query.text.trim().isEmpty &&
        !_scheduleOnly &&
        !_savedOnly &&
        _selectedCategoryId == null;
    final category =
        _categories.where((c) => c.id == _selectedCategoryId).firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (widget.notices case final notices?)
        ListenableBuilder(
            listenable: notices,
            builder: (_, __) => notices.alerts.isEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AlertCard(
                        alerts: notices.alerts,
                        onOpen: (alert) => widget.onAlert?.call(alert)))),
      if (next != null)
        _schedulePreview(next)
      else
        const CareerBanner(title: 'Tìm việc\ntheo lịch học', subtitle: ''),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
            child: TextField(
          controller: _query,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Tìm việc, công ty',
            isDense: true,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _query.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Xóa từ khóa',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(_query.clear)),
          ),
        )),
        const SizedBox(width: 4),
        IconButton(
            tooltip: 'Bộ lọc',
            icon: Badge(
                isLabelVisible: values.isNotEmpty,
                child: const Icon(Icons.tune_rounded)),
            onPressed: _editFilters),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 4, children: [
        ChoiceChip(
            label: const Text('Lịch rảnh'),
            selected: _scheduleOnly,
            onSelected: (_) {
              _scheduleOnly = !_scheduleOnly;
              _reloadJobs();
            }),
        ChoiceChip(
            label: const Text('Đã lưu'),
            selected: _savedOnly,
            onSelected: (_) {
              _savedOnly = !_savedOnly;
              _reloadJobs();
            }),
        if (_categories.isNotEmpty)
          ChoiceChip(
              label: Text('${category?.name ?? 'Nhóm việc'} ▾'),
              selected: category != null,
              onSelected: (_) => _pickCategory()),
      ]),
      if (values.isNotEmpty)
        Row(children: [
          Expanded(
              child:
                  Text(values.join('  ·  '), style: theme.textTheme.bodySmall)),
          TextButton(onPressed: _clearFilters, child: const Text('Đặt lại')),
        ]),
      const SizedBox(height: 8),
      if (plain && !_loading && _error == null) _suggestions(theme),
      if (!_loading && _error == null && resultCount > 0)
        Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 2),
            child: Text('$resultCount việc đang tuyển',
                style: theme.textTheme.bodySmall)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final keyword = _query.text.trim().toLowerCase();
    final results = keyword.isEmpty
        ? _jobs
        : _jobs
            .where((job) =>
                job.title.toLowerCase().contains(keyword) ||
                job.company.toLowerCase().contains(keyword))
            .toList();
    final filtered = keyword.isNotEmpty ||
        _scheduleOnly ||
        _savedOnly ||
        _area.isNotEmpty ||
        _minWage.isNotEmpty ||
        _selectedCategoryId != null;
    final count =
        _loading || _error != null || results.isEmpty ? 1 : results.length;
    return RefreshIndicator(
      onRefresh: _reloadJobs,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: count + 1,
        itemBuilder: (context, index) {
          if (index == 0) return _filters(results.length);
          if (_loading) {
            return const HakiLoading(label: 'Đang tìm việc', compact: true);
          }
          if (_error != null) {
            return AppStateView(
                icon: Icons.cloud_off_outlined,
                title: 'Chưa tải được tin tuyển dụng',
                subtitle: _error!,
                actionLabel: 'Thử lại',
                onAction: _loadInitial);
          }
          if (results.isEmpty) {
            return AppStateView(
                icon: Icons.inbox_outlined,
                title: filtered ? 'Chưa có tin phù hợp' : 'Chưa có việc mới',
                subtitle: '',
                actionLabel: filtered ? 'Đặt lại bộ lọc' : 'Tải lại',
                onAction: filtered ? _clearFilters : _reloadJobs);
          }
          final job = results[index - 1];
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          return Card(
            clipBehavior: Clip.antiAlias,
            margin: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => _openJobDetail(job),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 6, 13),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      JobAvatar(job),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(job.title, style: theme.textTheme.titleMedium),
                            const SizedBox(height: 2),
                            Wrap(
                                spacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(job.company,
                                      style: theme.textTheme.bodySmall),
                                  if (job.verified)
                                    Icon(Icons.verified_rounded,
                                        size: 15,
                                        semanticLabel: 'Đã xác minh',
                                        color: scheme.primary),
                                  if (job.companyRating != null)
                                    RatingText(job.companyRating!,
                                        job.companyRatingCount),
                                ]),
                            const SizedBox(height: 6),
                            Text('${formatVnd(job.hourlyWage)}/giờ',
                                style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: scheme.primary)),
                            const SizedBox(height: 2),
                            Text(
                                [
                                  job.location,
                                  if (job.shifts.isNotEmpty)
                                    _scheduleSummary(job.shifts),
                                ].join('\n'),
                                style: theme.textTheme.bodySmall),
                            _JobTags(job),
                          ])),
                      IconButton(
                          tooltip: job.saved ? 'Bỏ lưu tin' : 'Lưu tin',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _toggleSaved(job),
                          icon: Icon(
                              job.saved
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_outline_rounded,
                              size: 21,
                              color: job.saved
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant)),
                    ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Nhãn ngắn trên thẻ tin: hợp lịch, đang bị kiểm tra, đã ứng tuyển, đã lưu.
class _JobTags extends StatelessWidget {
  const _JobTags(this.job);
  final JobItem job;

  @override
  Widget build(BuildContext context) {
    final tags = [
      if (job.flagged)
        ('Đang kiểm tra', const Color(0xFFFFF3E0), const Color(0xFFB45309)),
      if (job.shifts.any((s) => s.matches && s.selectable))
        ('Hợp lịch rảnh', const Color(0xFFECFDF5), const Color(0xFF047857)),
      if (job.applicationStatus != null)
        ('Đã ứng tuyển', const Color(0xFFE6EEFF), const Color(0xFF1E49E2)),
    ];
    if (tags.isEmpty && job.commentCount == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Wrap(
          spacing: 7,
          runSpacing: 7,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final (label, background, ink) in tags)
              AppStatusPill(
                  label: label, backgroundColor: background, textColor: ink),
            if (job.commentCount > 0)
              InfoLine(Icons.forum_outlined, '${job.commentCount} hỏi đáp'),
          ]),
    );
  }
}
