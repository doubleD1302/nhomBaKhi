import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/loading_view.dart';

import '../api.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';
import '../widgets/payout_sheet.dart';
import '../widgets/sheets.dart';
import '../widgets/week_calendar.dart';

class PayrollPage extends StatefulWidget {
  const PayrollPage({super.key, required this.apiClient, this.store});

  final ApiClient apiClient;
  final StudentStore? store;

  @override
  State<PayrollPage> createState() => _PayrollPageState();
}

class _PayrollPageState extends State<PayrollPage> {
  List<PayrollItem> _items = [];
  IncomeItem _income = const IncomeItem();
  PayoutMethod _payout = const PayoutMethod();
  int _revision = 0;
  String _period = dayKey(vietnamToday()).substring(0, 7);
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _revision = widget.store?.shiftsRevision ?? 0;
    widget.store?.addListener(_onStoreChanged);
    _loadPayroll();
  }

  @override
  void dispose() {
    widget.store?.removeListener(_onStoreChanged);
    super.dispose();
  }

  /// Vừa được trả lương hoặc vừa xong ca thì số liệu tự mới, không hiện vòng chờ.
  void _onStoreChanged() {
    final revision = widget.store!.shiftsRevision;
    if (revision == _revision) return;
    _revision = revision;
    _loadPayroll(quiet: true);
  }

  Future<void> _loadPayroll({bool quiet = false}) async {
    setState(() {
      _loading = !quiet;
      _error = null;
    });
    try {
      final (list, income, payout) = await (
        widget.apiClient.getPayroll(),
        widget.apiClient.getIncome(_period),
        widget.apiClient.getPayout()
      ).wait;
      if (!mounted) return;
      setState(() {
        _items = list;
        _income = income;
        _payout = payout;
        _loading = false;
      });
    } on ParallelWaitError<dynamic,
        (AsyncError?, AsyncError?, AsyncError?)> catch (e) {
      if (!mounted) return;
      final cause = (e.errors.$1 ?? e.errors.$2 ?? e.errors.$3)?.error;
      setState(() {
        _error =
            cause is ApiException ? cause.message : 'Không thể tải bảng lương.';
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

    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _loadPayroll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
          SummaryHeader(
            caption: 'Thu nhập ${_monthLabel(_period).toLowerCase()}',
            headline: formatVnd(_income.approvedPay + _income.pendingPay),
            facts: [
              ('Đã duyệt', formatVnd(_income.approvedPay)),
              ('Chờ duyệt', formatVnd(_income.pendingPay)),
              ('Giờ làm', '${formatHours(_income.hours)} giờ'),
            ],
            onTap: _pickPeriod,
          ),
          if (_income.upcomingShifts > 0)
            _note(
                Icons.event_outlined,
                'Còn ${_income.upcomingShifts} ca sắp tới, thêm khoảng '
                '${formatVnd(_income.upcomingPay)}'),
          if (_income.violations > 0)
            _note(Icons.error_outline_rounded,
                '${_income.violations} vi phạm trong tháng, xem ở mục Ca làm'),
          const SizedBox(height: 10),
          Card(
            clipBehavior: Clip.antiAlias,
            child: SettingRow(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Nhận lương qua',
                value: _payout.summary,
                onTap: _editPayout),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
            child: Text('Kỳ lương', style: theme.textTheme.titleMedium),
          ),
          if (_items.isEmpty)
            Text('Chưa có kỳ lương nào.', style: theme.textTheme.bodySmall),
          for (final item in _items) _payroll(item, theme),
        ],
      ),
    );
  }

  static String _monthLabel(String period) =>
      'Tháng ${int.parse(period.substring(5))}/${period.substring(0, 4)}';

  Future<void> _pickPeriod() async {
    final now = vietnamToday();
    final picked =
        await optionSheet<String>(context, title: 'Xem thu nhập', options: [
      for (var back = 0; back < 6; back++)
        if (dayKey(DateTime.utc(now.year, now.month - back)).substring(0, 7)
            case final period)
          SheetOption(period, _monthLabel(period), selected: period == _period),
    ]);
    if (picked == null || picked == _period || !mounted) return;
    _period = picked;
    await _loadPayroll();
  }

  Future<void> _editPayout() async {
    final saved = await editPayout(context, widget.apiClient, _payout);
    if (saved == null || !mounted) return;
    setState(() => _payout = saved);
    widget.store?.notifyShiftUpdated();
    showAppSnackBar(context, 'Đã lưu cách nhận lương.');
  }

  /// Nhà tuyển dụng báo đã trả: sinh viên trả lời đã thấy tiền hay chưa.
  Future<void> _confirmPaid(PayrollItem item) async {
    final received = await optionSheet<bool>(context,
        title: 'Bạn nhận được ${formatVnd(item.totalAmount)} chưa?',
        note: '${item.company}, ${_monthLabel(item.period).toLowerCase()}',
        options: const [
          SheetOption(true, 'Đã nhận đủ', icon: Icons.check_circle_outline),
          SheetOption(false, 'Chưa nhận được',
              note: 'Báo lại nhà tuyển dụng và quản trị viên',
              icon: Icons.error_outline_rounded,
              danger: true),
        ]);
    if (received == null || !mounted) return;
    try {
      await widget.apiClient.confirmPaid(item.id, received: received);
      if (!mounted) return;
      showAppSnackBar(
          context,
          received
              ? 'Đã xác nhận nhận lương.'
              : 'Đã báo chưa nhận được lương.');
      if (widget.store case final store?) {
        store.notifyShiftUpdated();
      } else {
        await _loadPayroll(quiet: true);
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message);
    }
  }

  static const _green = Color(0xFF047857);
  static const _amber = Color(0xFFB45309);

  /// Bốn bước của một kỳ lương: chốt, trả, xác nhận, xong.
  static (String, Color) _stage(PayrollItem item) {
    if (item.receivedAt != null) return ('Đã nhận', _green);
    if (item.paidAt != null) return ('Đã trả', _green);
    return (item.status == 'DA_DUYET' ? 'Chờ trả' : 'Chờ chốt', _amber);
  }

  Widget _note(IconData icon, String text) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
      child: InfoLine(icon, text));

  Widget _payroll(PayrollItem item, ThemeData theme) {
    final (stage, color) = _stage(item);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(item.company,
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                      '${_monthLabel(item.period)}  ·  ${formatHours(item.totalHours)} giờ',
                      style: theme.textTheme.bodySmall),
                ])),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(formatVnd(item.totalAmount),
                  style: theme.textTheme.titleMedium
                      ?.copyWith(color: theme.colorScheme.primary)),
              const SizedBox(height: 4),
              AppStatusPill(
                  label: stage,
                  backgroundColor: color.withValues(alpha: .1),
                  textColor: color),
            ]),
          ]),
          if (item.awaitingConfirm) ...[
            const SizedBox(height: 12),
            FilledButton(
                onPressed: () => _confirmPaid(item),
                child: const Text('Xác nhận nhận tiền')),
          ],
        ]),
      ),
    );
  }
}
