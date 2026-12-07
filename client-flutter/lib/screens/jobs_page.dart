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
  final _areaController = TextEditingController();
  final _minWageController = TextEditingController();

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
    _areaController.dispose();
    _minWageController.dispose();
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

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.apiClient.getCategories(),
        _fetchJobsInternal(),
      ]);
      if (!mounted) return;
      setState(() {
        _categories = results[0] as List<JobCategory>;
        _jobs = results[1] as List<JobItem>;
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
        _error = 'Không thể tải danh sách việc làm.';
        _loading = false;
      });
    }
  }

  Future<List<JobItem>> _fetchJobsInternal() {
    final minWageText = _minWageController.text.trim();
    final minWage = minWageText.isEmpty ? null : int.tryParse(minWageText);
    return widget.apiClient.getJobs(
      area: _areaController.text.trim(),
      categoryId: _selectedCategoryId,
      minWage: minWage,
      scheduleOnly: _scheduleOnly,
    );
  }

  Future<void> _reloadJobs() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final jobs = await _fetchJobsInternal();
      if (!mounted) return;
      setState(() {
        _jobs = jobs;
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
        _error = 'Không thể tải danh sách việc làm.';
        _loading = false;
      });
    }
  }

  void _clearFilters() {
    _areaController.clear();
    _minWageController.clear();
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
              leading: const AppIcon('ic_jobs', size: 20),
              title: const Text('Xem chi tiết việc làm'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _openJobDetail(job);
              },
            ),
            ListTile(
              leading: const AppIcon('ic_send', size: 20),
              title: const Text('Ứng tuyển nhanh'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _quickApply(job);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _areaController,
                          decoration: const InputDecoration(
                            labelText: 'Khu vực',
                            hintText: 'VD: Quận 1',
                            prefixIcon: Padding(
                              padding: EdgeInsets.all(11),
                              child: AppIcon('ic_location', size: 18),
                            ),
                            isDense: true,
                          ),
                          onSubmitted: (_) => _reloadJobs(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _minWageController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(9),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Lương tối thiểu',
                            hintText: '30000',
                            prefixIcon: Padding(
                              padding: EdgeInsets.all(11),
                              child: AppIcon('ic_wage', size: 18),
                            ),
                            isDense: true,
                          ),
                          onSubmitted: (_) => _reloadJobs(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      FilterChip(
                        avatar: const AppIcon('ic_schedule', size: 16),
                        label: const Text('Phù hợp lịch rảnh'),
                        selected: _scheduleOnly,
                        onSelected: (selected) {
                          setState(() => _scheduleOnly = selected);
                          _reloadJobs();
                        },
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: _clearFilters,
                        child: const Text('Đặt lại'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _reloadJobs,
                        icon: const AppIcon('ic_search', size: 17),
                        label: const Text('Lọc'),
                      ),
                    ],
                  ),
                  if (_categories.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 38,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: const Text('Tất cả'),
                              selected: _selectedCategoryId == null,
                              onSelected: (_) {
                                setState(() => _selectedCategoryId = null);
                                _reloadJobs();
                              },
                            ),
                          ),
                          ..._categories.map(
                            (cat) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(cat.name),
                                selected: _selectedCategoryId == cat.id,
                                onSelected: (_) {
                                  setState(() => _selectedCategoryId = cat.id);
                                  _reloadJobs();
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Expanded(child: _buildBody()),
      ],
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return AppStateView(
        imageAsset: 'assets/images/offline_state.png',
        title: 'Chưa kết nối được dữ liệu',
        subtitle: _error!,
        actionLabel: 'Thử lại',
        onAction: _loadInitial,
      );
    }
    if (_jobs.isEmpty) {
      return RefreshIndicator(
        onRefresh: _reloadJobs,
        child: ListView(
          children: [
            const SizedBox(height: 32),
            AppStateView(
              imageAsset: 'assets/images/empty_state.png',
              title: 'Chưa có tin phù hợp',
              subtitle:
                  'Thử nới lỏng bộ lọc khu vực hoặc tắt lọc lịch rảnh để xem thêm công việc.',
              actionLabel: 'Tải lại',
              onAction: _clearFilters,
            ),
          ],
        ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: _reloadJobs,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        itemCount: _jobs.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/images/hero_student.png',
                      width: 112,
                      height: 60,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_jobs.length} việc làm đã xác minh',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Chạm để xem chi tiết, giữ lâu để mở nhanh thao tác ứng tuyển.',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }

          final job = _jobs[index - 1];
          final logoUrl =
              'https://ui-avatars.com/api/?name=${Uri.encodeComponent(job.company)}&background=E6F4F1&color=0F766E&size=96';
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _openJobDetail(job),
              onLongPress: () => _showJobActionSheet(job),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppNetworkImage(
                          url: logoUrl,
                          fallbackAsset: 'assets/images/company_placeholder.png',
                          width: 48,
                          height: 48,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                job.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      job.company,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (job.verified) ...[
                                    const SizedBox(width: 6),
                                    const AppIcon('ic_verified', size: 16),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _InfoTag(
                          iconName: 'ic_wage',
                          label: '${formatVnd(job.hourlyWage)}/giờ',
                          highlight: true,
                        ),
                        _InfoTag(
                          iconName: 'ic_location',
                          label: job.location,
                        ),
                        _InfoTag(
                          iconName: 'ic_category',
                          label: job.category,
                        ),
                        _InfoTag(
                          iconName: 'ic_group',
                          label: 'Tuyển ${job.headcount}',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _InfoTag extends StatelessWidget {
  const _InfoTag({
    required this.iconName,
    required this.label,
    this.highlight = false,
  });

  final String iconName;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: highlight
            ? scheme.primaryContainer.withValues(alpha: 0.5)
            : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlight ? scheme.primary.withValues(alpha: 0.4) : scheme.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(iconName, size: 14),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
                color: highlight ? scheme.primary : scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
