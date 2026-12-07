import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets/app_ui.dart';

class PayrollPage extends StatefulWidget {
  const PayrollPage({super.key, required this.apiClient});

  final ApiClient apiClient;

  @override
  State<PayrollPage> createState() => _PayrollPageState();
}

class _PayrollPageState extends State<PayrollPage> {
  List<PayrollItem> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPayroll();
  }

  Future<void> _loadPayroll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.apiClient.getPayroll();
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
        _error = 'Không thể tải bảng lương.';
        _loading = false;
      });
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
        title: 'Không tải được bảng lương',
        subtitle: _error!,
        actionLabel: 'Thử lại',
        onAction: _loadPayroll,
      );
    }

    var approvedAmount = 0;
    var pendingAmount = 0;
    var totalHours = 0.0;
    for (final item in _items) {
      totalHours += item.totalHours;
      if (item.status == 'DA_DUYET') {
        approvedAmount += item.totalAmount;
      } else {
        pendingAmount += item.totalAmount;
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F766E), Color(0xFF115E59)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TỔNG QUAN THU NHẬP',
                        style: TextStyle(
                          color: Color(0xFFCCFBF1),
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        formatVnd(approvedAmount),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Chờ duyệt: ${formatVnd(pendingAmount)} · '
                        '${totalHours.toStringAsFixed(2)} giờ',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    'assets/images/brand_logo.png',
                    width: 52,
                    height: 52,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _items.isEmpty
              ? RefreshIndicator(
                  onRefresh: _loadPayroll,
                  child: ListView(
                    children: const [
                      SizedBox(height: 36),
                      AppStateView(
                        imageAsset: 'assets/images/empty_state.png',
                        title: 'Chưa có bảng lương',
                        subtitle:
                            'Bảng lương sẽ xuất hiện sau khi chấm công được duyệt và tổng hợp theo kỳ.',
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadPayroll,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      final approved = item.status == 'DA_DUYET';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE6F4F1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: const AppIcon('ic_payroll', size: 22),
                          ),
                          title: Text(
                            item.company,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            'Kỳ ${item.period} · ${item.totalHours.toStringAsFixed(2)} giờ',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                formatVnd(item.totalAmount),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              AppStatusPill(
                                label: approved ? 'Đã duyệt' : 'Chờ duyệt',
                                backgroundColor: approved
                                    ? const Color(0xFFECFDF5)
                                    : const Color(0xFFFFFBEB),
                                textColor: approved
                                    ? const Color(0xFF047857)
                                    : const Color(0xFFB45309),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
