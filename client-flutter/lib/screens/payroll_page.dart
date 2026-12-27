import '../widgets/loading_view.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../theme/app_theme.dart';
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
      return const HakiLoading(label: 'Đang tải bảng lương', compact: true);
    }
    if (_error != null) {
      return AppStateView(
        icon: Icons.cloud_off_outlined,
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

    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _loadPayroll,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _items.isEmpty ? 2 : _items.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Container(
              margin: const EdgeInsets.only(bottom: 18),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                  color: AppTheme.navy,
                  borderRadius: BorderRadius.circular(16)),
              child: DefaultTextStyle(
                style: const TextStyle(
                    color: Colors.white, fontSize: 14, height: 1.4),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(children: [
                        Icon(Icons.account_balance_wallet_outlined,
                            color: AppTheme.sun),
                        SizedBox(width: 8),
                        Expanded(child: Text('Thu nhập đã duyệt')),
                      ]),
                      const SizedBox(height: 8),
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(formatVnd(approvedAmount),
                              style: const TextStyle(
                                  fontSize: 34,
                                  letterSpacing: -1,
                                  fontWeight: FontWeight.w800))),
                      const Divider(height: 30, color: Colors.white30),
                      Wrap(runSpacing: 10, spacing: 22, children: [
                        Text('Chờ duyệt\n${formatVnd(pendingAmount)}'),
                        Text('Giờ làm\n${formatHours(totalHours)} giờ'),
                      ]),
                    ]),
              ),
            );
          }
          if (_items.isEmpty) {
            return const AppStateView(
                icon: Icons.inbox_outlined,
                title: 'Chưa có bảng lương',
                subtitle: 'Chờ tổng hợp giờ làm.');
          }
          final item = _items[index - 1];
          final approved = item.status == 'DA_DUYET';
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InfoLine(Icons.calendar_today_outlined,
                        'Kỳ ${item.period}  ·  ${formatHours(item.totalHours)} giờ'),
                    const SizedBox(height: 10),
                    Text(item.company, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(formatVnd(item.totalAmount),
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(color: theme.colorScheme.primary)),
                          AppStatusPill(
                              label: approved ? 'Đã duyệt' : 'Chờ duyệt',
                              backgroundColor: approved
                                  ? const Color(0xFFD8F8EC)
                                  : const Color(0xFFFFF0CF),
                              textColor: approved
                                  ? const Color(0xFF006950)
                                  : const Color(0xFF864703)),
                        ]),
                  ]),
            ),
          );
        },
      ),
    );
  }
}
