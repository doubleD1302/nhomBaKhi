import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';
import 'job_detail_page.dart';

class JobsPage extends StatefulWidget {
  const JobsPage({
    super.key,
    required this.apiClient,
    this.store,
  });

  final ApiClient apiClient;
  final StudentStore? store;

  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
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

  IconData _categoryIcon(String? name) => switch (name?.toLowerCase()) {
        null => Icons.grid_view_rounded,
        'bán hàng' => Icons.shopping_bag_outlined,
        'gia sư' => Icons.school_outlined,
        'giao hàng' => Icons.delivery_dining_rounded,
        'phục vụ' => Icons.local_cafe_outlined,
        'sự kiện' => Icons.celebration_outlined,
        _ => Icons.work_outline_rounded,
      };

  Widget _filters() {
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
      const CareerBanner(
          title: 'Tìm việc theo\nlịch học',
          subtitle: 'Chọn ca làm vừa với thời gian rảnh của bạn.'),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 4, children: [
        ActionChip(
            avatar: Icon(Icons.tune_rounded, size: 18, color: scheme.primary),
            label: Text(values.isEmpty ? 'Bộ lọc' : 'Bộ lọc (${values.length})',
                style: labelStyle(false)),
            onPressed: _editFilters),
        FilterChip(
            avatar: Icon(Icons.event_available_outlined,
                size: 18,
                color: _scheduleOnly ? scheme.onPrimary : scheme.primary),
            label: Text('Phù hợp lịch rảnh', style: labelStyle(_scheduleOnly)),
            selected: _scheduleOnly,
            onSelected: (selected) {
              _scheduleOnly = selected;
              _reloadJobs();
            }),
      ]),
      if (values.isNotEmpty)
        Row(children: [
          Expanded(
              child:
                  Text(values.join('  ·  '), style: theme.textTheme.bodySmall)),
          TextButton(onPressed: _clearFilters, child: const Text('Đặt lại')),
        ]),
      if (_categories.isNotEmpty)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final category in <JobCategory?>[null, ..._categories])
              Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(_categoryIcon(category?.name),
                        size: 17,
                        color: category?.id == _selectedCategoryId
                            ? scheme.onPrimary
                            : scheme.onSurfaceVariant),
                    label: Text(category?.name ?? 'Tất cả',
                        style: labelStyle(category?.id == _selectedCategoryId)),
                    selected: category?.id == _selectedCategoryId,
                    onSelected: (_) {
                      _selectedCategoryId = category?.id;
                      _reloadJobs();
                    },
                  )),
          ]),
        ),
      const SizedBox(height: 4),
      if (!_loading && _error == null && _jobs.isNotEmpty)
        Row(children: [
          Expanded(
              child: Text('Việc làm (${_jobs.length})',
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
    final count =
        _loading || _error != null || _jobs.isEmpty ? 1 : _jobs.length;
    return RefreshIndicator(
      onRefresh: _reloadJobs,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        itemCount: count + 1,
        itemBuilder: (context, index) {
          if (index == 0) return _filters();
          if (_loading) {
            return const Padding(
                padding: EdgeInsets.all(36),
                child: Center(child: CircularProgressIndicator()));
          }
          if (_error != null) {
            return AppStateView(
                icon: Icons.cloud_off_outlined,
                title: 'Chưa tải được tin tuyển dụng',
                subtitle: _error!,
                actionLabel: 'Thử lại',
                onAction: _loadInitial);
          }
          if (_jobs.isEmpty) {
            return AppStateView(
                icon: Icons.inbox_outlined,
                title: 'Chưa có tin phù hợp',
                subtitle: 'Thử mở rộng khu vực hoặc tắt lọc theo lịch rảnh.',
                actionLabel: 'Đặt lại bộ lọc',
                onAction: _clearFilters);
          }
          final job = _jobs[index - 1];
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
                      const SizedBox(height: 7),
                      Wrap(spacing: 14, runSpacing: 6, children: [
                        InfoLine(Icons.category_outlined, job.category),
                        InfoLine(Icons.people_alt_outlined,
                            'Tuyển ${job.headcount} người'),
                      ]),
                      const SizedBox(height: 14),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                                child: DecoratedBox(
                                    decoration: BoxDecoration(
                                        color: scheme.primaryContainer,
                                        borderRadius:
                                            BorderRadius.circular(14)),
                                    child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 8),
                                        child: Text(
                                            '${formatVnd(job.hourlyWage)}/giờ',
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                                    color: scheme.primary))))),
                            Padding(
                                padding:
                                    const EdgeInsets.only(left: 10, right: 6),
                                child: CircleAvatar(
                                    radius: 18,
                                    backgroundColor: scheme.primary,
                                    child: Icon(Icons.arrow_outward_rounded,
                                        size: 20, color: scheme.onPrimary))),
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
