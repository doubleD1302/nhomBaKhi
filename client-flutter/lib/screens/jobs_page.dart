import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets/app_ui.dart';
import 'job_detail_page.dart';

class JobsPage extends StatefulWidget {
  const JobsPage({super.key, required this.apiClient});

  final ApiClient apiClient;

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

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _areaController.dispose();
    _minWageController.dispose();
    super.dispose();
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
                color: const Color(0xFFE6F4F1),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFB8D2CB)),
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
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: Color(0xFF115E59),
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'Chạm vào từng tin để xem chi tiết địa điểm và ứng tuyển nhanh.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF52615F),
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
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => JobDetailPage(
                      apiClient: widget.apiClient,
                      jobId: job.id,
                      initialJob: job,
                    ),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            logoUrl,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Image.asset(
                              'assets/images/company_placeholder.png',
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                job.title,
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
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFF52615F),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFFE6F4F1) : const Color(0xFFF4F8F7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlight ? const Color(0xFFB8D2CB) : const Color(0xFFDCE7E4),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(iconName, size: 14),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
              color:
                  highlight ? const Color(0xFF0F766E) : const Color(0xFF334155),
            ),
          ),
        ],
      ),
    );
  }
}
