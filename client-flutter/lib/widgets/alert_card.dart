import 'package:flutter/material.dart';

import '../api.dart';
import 'sheets.dart';

/// Một thẻ cảnh báo ở đầu trang. Có nhiều cảnh báo thì chạm để xem danh sách.
class AlertCard extends StatelessWidget {
  const AlertCard({super.key, required this.alerts, required this.onOpen});

  /// Máy chủ đã xếp việc gấp lên trước. Không được rỗng.
  final List<AlertItem> alerts;
  final ValueChanged<AlertItem> onOpen;

  static IconData iconOf(AlertItem alert) => switch (alert.target) {
        'JOB' => Icons.flag_rounded,
        'PAYROLL' || 'PAYOUT' => Icons.account_balance_wallet_rounded,
        _ => alert.urgent ? Icons.alarm_rounded : Icons.schedule_rounded,
      };

  Future<void> _open(BuildContext context) async {
    if (alerts.length == 1) return onOpen(alerts.first);
    final picked =
        await optionSheet<AlertItem>(context, title: 'Cần chú ý', options: [
      for (final alert in alerts)
        SheetOption(alert, alert.title,
            note: alert.body, icon: iconOf(alert), danger: alert.urgent),
    ]);
    if (picked != null) onOpen(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final first = alerts.first;
    final (fill, ink) = first.urgent
        ? dark
            ? (const Color(0xFF3A1E22), const Color(0xFFFFB4AB))
            : (const Color(0xFFFFEDEA), const Color(0xFFB3261E))
        : (theme.colorScheme.primaryContainer, theme.colorScheme.primary);
    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
          child: Row(children: [
            Icon(iconOf(first), size: 22, color: ink),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(first.title,
                      style: TextStyle(
                          fontSize: 14,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          color: ink)),
                  const SizedBox(height: 1),
                  Text(first.body, style: theme.textTheme.bodySmall),
                  if (alerts.length > 1)
                    Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text('và ${alerts.length - 1} việc khác',
                            style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: ink))),
                ])),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, size: 20, color: ink),
          ]),
        ),
      ),
    );
  }
}
