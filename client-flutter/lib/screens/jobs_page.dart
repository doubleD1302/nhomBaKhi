import '../widgets/loading_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';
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
  });

  final ApiClient apiClient;
  final StudentStore? store;
  final StudentTabs? tabs;
  final MyShiftItem? nextShift;
  final VoidCallback? openSchedule;

  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
  final _query = TextEditingController();
  String _area = '';
  String _minWage = '';

  List<JobCategory> _categories = [];
  List<JobItem> _jobs = [];
  int? _selectedCategoryId;
  bool _scheduleOnly = false;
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
      }
    }
  }

  int _request = 0;

  Future<void> _loadInitial() => _reloadJobs(loadCategories: true);

  Future<List<JobItem>> _fetchJobsInternal() {
    final minWageText = _minWage.trim();
    final minWage = minWageText.isEmpty ? null : int.tryParse(minWageText);
    return widget.apiClient.getJobs(
      area: _area.trim(),
      categoryId: _selectedCategoryId,
      minWage: minWage,
      scheduleOnly: _scheduleOnly,
    );
  }

  Future<void> _reloadJobs({bool loadCategories = false}) async {
    final request = ++_request;
    setState(() {
      _loading = true;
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
    if (result == null || !mounted) return;
    if (result == JobDetailAction.blocked) {
      widget.store?.notifyShiftUpdated();
      _reloadJobs();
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

  Future<void> _quickApply(JobItem job) async {
    try {
      await widget.apiClient.applyJob(job.id);
      if (!mounted) return;
      widget.store?.notifyApplicationSubmitted();
      showAppSnackBar(
        context,
        'Đã gửi hồ sơ ứng tuyển "${job.title}" thành công!',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message);
    }
  }

  void _showJobActionSheet(JobItem job) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
            child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                job.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${job.company} · ${formatVnd(job.hourlyWage)}/giờ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.work_outline_rounded),
              title: const Text('Xem chi tiết việc làm'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _openJobDetail(job);
              },
            ),
            ListTile(
              leading: const Icon(Icons.send_outlined),
              title: const Text('Ứng tuyển nhanh'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _quickApply(job);
              },
            ),
          ],
        )),
      ),
    );
  }

  Future<void> _editFilters() async {
    var area = _area;
    var wage = _minWage;
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Bộ lọc việc làm', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 20),
          TextFormField(
              initialValue: area,
              onChanged: (value) => area = value,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                  labelText: 'Khu vực',
                  hintText: 'Quận 1',
                  prefixIcon: Icon(Icons.place_outlined))),
          const SizedBox(height: 14),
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
          const SizedBox(height: 20),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, 'apply'),
              child: const Text('Áp dụng')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'reset'),
              child: const Text('Đặt lại tất cả')),
        ]),
      ),
    );
    if (mounted && choice == 'apply') {
      _area = area.trim();
      _minWage = wage.trim();
      _reloadJobs();
    } else if (mounted && choice == 'reset') {
      _clearFilters();
    }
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
          final art = (box.maxWidth * .35).clamp(72.0, 136.0);
          return Stack(children: [
            Positioned(
                right: 0,
                bottom: 0,
                width: art,
                height: art * .95,
                child: const CustomPaint(painter: Skyline())),
            Padding(
                padding: EdgeInsets.fromLTRB(16, 16, art + 6, 17),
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
                      const SizedBox(height: 6),
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('${shift.startTime} – ${shift.endTime}',
                              style: TextStyle(
                                  fontSize: 24,
                                  height: 1.2,
                                  letterSpacing: -.8,
                                  fontWeight: FontWeight.w800,
                                  color: ink))),
                      const SizedBox(height: 4),
                      Text(date, style: TextStyle(fontSize: 13, color: small)),
                      Text(shift.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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

  Widget _filters(int resultCount) {
    final next = widget.nextShift;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    TextStyle labelStyle(bool active) => TextStyle(
        color: active ? scheme.onPrimary : scheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
        fontSize: 13);
    final values = [
      if (_area.isNotEmpty) _area,
      if (_minWage.isNotEmpty) 'Từ ${formatVnd(int.parse(_minWage))}/giờ',
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (next != null)
        _schedulePreview(next)
      else
        const CareerBanner(title: 'Tìm việc\ntheo lịch học', subtitle: ''),
      const SizedBox(height: 14),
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
        const SizedBox(width: 10),
        IconButton.filled(
            tooltip: 'Bộ lọc',
            style: IconButton.styleFrom(
                minimumSize: const Size.square(50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12))),
            icon: Badge(
                isLabelVisible: values.isNotEmpty,
                child: const Icon(Icons.tune_rounded)),
            onPressed: _editFilters),
      ]),
      const SizedBox(height: 8),
      SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            FilterChip(
                avatar: Icon(Icons.event_available_outlined,
                    size: 18,
                    color: _scheduleOnly ? scheme.onPrimary : scheme.primary),
                label: Text('Lịch rảnh', style: labelStyle(_scheduleOnly)),
                selected: _scheduleOnly,
                onSelected: (selected) {
                  _scheduleOnly = selected;
                  _reloadJobs();
                }),
            for (final category in _categories)
              Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChoiceChip(
                      label: Text(category.name,
                          style:
                              labelStyle(category.id == _selectedCategoryId)),
                      selected: category.id == _selectedCategoryId,
                      onSelected: (selected) {
                        _selectedCategoryId = selected ? category.id : null;
                        _reloadJobs();
                      })),
          ])),
      if (values.isNotEmpty)
        Row(children: [
          Expanded(
              child:
                  Text(values.join('  ·  '), style: theme.textTheme.bodySmall)),
          TextButton(onPressed: _clearFilters, child: const Text('Đặt lại')),
        ]),
      const SizedBox(height: 4),
      if (!_loading && _error == null && resultCount > 0)
        Row(children: [
          Expanded(
              child: Text('Kết quả ($resultCount)',
                  style: theme.textTheme.titleLarge?.copyWith(fontSize: 19))),
          IconButton(
              tooltip: 'Tải lại',
              onPressed: _reloadJobs,
              icon: const Icon(Icons.refresh_rounded, size: 21)),
        ]),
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
        _area.isNotEmpty ||
        _minWage.isNotEmpty ||
        _selectedCategoryId != null;
    final count =
        _loading || _error != null || results.isEmpty ? 1 : results.length;
    return RefreshIndicator(
      onRefresh: _reloadJobs,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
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
            margin: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              onTap: () => _openJobDetail(job),
              onLongPress: () => _showJobActionSheet(job),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 12, 15),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        JobAvatar(job),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(job.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium),
                              const SizedBox(height: 3),
                              Row(children: [
                                Flexible(
                                    child: Text(job.company,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall)),
                                if (job.verified) ...[
                                  const SizedBox(width: 4),
                                  Icon(Icons.verified_rounded,
                                      color: theme.brightness == Brightness.dark
                                          ? const Color(0xFF55D6AF)
                                          : const Color(0xFF16876A),
                                      size: 16,
                                      semanticLabel: 'Đã xác minh'),
                                ],
                              ]),
                            ])),
                        IconButton(
                            tooltip: 'Thao tác với tin',
                            icon: const Icon(Icons.more_horiz_rounded),
                            onPressed: () => _showJobActionSheet(job)),
                      ]),
                      const SizedBox(height: 14),
                      InfoLine(Icons.place_outlined, job.location),
                      const Divider(height: 26),
                      Row(children: [
                        Expanded(
                            child: Text('${formatVnd(job.hourlyWage)}/giờ',
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(color: scheme.primary))),
                        Icon(Icons.arrow_forward_rounded,
                            color: scheme.primary, size: 22),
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
