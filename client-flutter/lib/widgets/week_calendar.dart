import 'package:flutter/material.dart';
import '../api.dart';

/// Use UTC as a date-only representation, independent of the device's DST.
DateTime vietnamToday() {
  final local = DateTime.now().toUtc().add(const Duration(hours: 7));
  return DateTime.utc(local.year, local.month, local.day);
}

DateTime mondayOf(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day - date.weekday + 1);
String dayKey(DateTime day) => day.toIso8601String().substring(0, 10);
String _short(DateTime day) => '${day.day}/${day.month}';

int compareSlots(ShiftSlot a, ShiftSlot b) {
  final date = a.workDate.compareTo(b.workDate);
  if (date != 0) return date;
  final time = a.startTime.compareTo(b.startTime);
  return time != 0 ? time : a.id.compareTo(b.id);
}

int _minutes(String time) {
  final parts = time.split(':');
  if (parts.length < 2) return 0;
  return (int.tryParse(parts.first) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
}

class WeekCalendar<T extends ShiftSlot> extends StatelessWidget {
  const WeekCalendar(
      {super.key,
      required this.items,
      required this.monday,
      required this.selected,
      required this.onChange,
      required this.refresh,
      required this.itemBuilder,
      required this.empty});
  final List<T> items;
  final DateTime monday;
  final String? selected;
  final void Function(DateTime, String?) onChange;
  final Future<void> Function() refresh;
  final Widget Function(T item) itemBuilder;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final today = vietnamToday();
    final days = List.generate(7, (i) => monday.add(Duration(days: i)));
    final counts = {for (final d in days) dayKey(d): 0};
    final visible = <T>[];
    int minutes = 0;
    for (final s in items) {
      if (!counts.containsKey(s.workDate)) continue;
      counts[s.workDate] = counts[s.workDate]! + 1;
      if (selected != null && s.workDate != selected) continue;
      visible.add(s);
      minutes += (_minutes(s.endTime) - _minutes(s.startTime)).clamp(0, 1440);
    }
    final duration = [
      if (minutes >= 60) '${minutes ~/ 60} giờ',
      if (minutes % 60 > 0) '${minutes % 60} phút'
    ].join(' ');
    final next = items
        .where((s) => s.workDate.compareTo(counts.keys.last) > 0)
        .firstOrNull;
    Future<void> pick() async {
      final chosen = await showDatePicker(
          context: context,
          initialDate: monday,
          firstDate: DateTime(1900),
          lastDate: DateTime(2200),
          helpText: 'Chọn tuần',
          cancelText: 'Hủy',
          confirmText: 'Xem lịch');
      if (chosen != null && context.mounted) onChange(mondayOf(chosen), null);
    }

    Widget dateButton(DateTime day) {
      final key = dayKey(day);
      final active = selected == key;
      final current = day == today;
      final count = counts[key]!;
      final ink = active
          ? colors.onPrimary
          : current
              ? colors.primary
              : colors.onSurface;
      return Expanded(
          child: Semantics(
              button: true,
              selected: active,
              label: '${dayOfWeekLabel(day.weekday)} ${_short(day)}, $count ca',
              child: ExcludeSemantics(
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          decoration: BoxDecoration(
                              color: active
                                  ? colors.primary
                                  : current
                                      ? colors.primaryContainer
                                      : colors.surface,
                              borderRadius: BorderRadius.circular(12)),
                          child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                  key: ValueKey(key),
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () =>
                                      onChange(monday, active ? null : key),
                                  child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 5),
                                      child: Column(children: [
                                        Text(
                                            day.weekday == 7
                                                ? 'CN'
                                                : 'T${day.weekday + 1}',
                                            style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: active
                                                    ? ink
                                                    : colors.onSurfaceVariant)),
                                        Text('${day.day}',
                                            style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w800,
                                                color: ink)),
                                        const SizedBox(height: 4),
                                        Container(
                                            height: 5,
                                            width: count > 1 ? 12 : 5,
                                            decoration: BoxDecoration(
                                                color: count == 0
                                                    ? Colors.transparent
                                                    : active
                                                        ? ink
                                                        : colors.primary,
                                                borderRadius:
                                                    BorderRadius.circular(5)))
                                      ])))))))));
    }

    return RefreshIndicator(
        onRefresh: refresh,
        child: ListView.builder(
            key: ValueKey('$monday/$selected'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 16),
            itemCount: 1 + (visible.isEmpty ? 1 : visible.length),
            itemBuilder: (context, i) {
              if (i == 0) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 10, top: 2),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 0),
                    child: Column(children: [
                      Row(children: [
                        IconButton(
                            tooltip: 'Tuần trước',
                            onPressed: () => onChange(
                                monday.subtract(const Duration(days: 7)), null),
                            icon: const Icon(Icons.chevron_left_rounded)),
                        Expanded(
                            child: InkWell(
                                onTap: pick,
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Row(children: [
                                          Icon(Icons.calendar_month_rounded,
                                              size: 18, color: colors.primary),
                                          const SizedBox(width: 8),
                                          Text(
                                              '${_short(monday)} – ${_short(days.last)}/${days.last.year}',
                                              style:
                                                  theme.textTheme.titleMedium)
                                        ]))))),
                        IconButton(
                            tooltip: 'Tuần sau',
                            onPressed: () => onChange(
                                monday.add(const Duration(days: 7)), null),
                            icon: const Icon(Icons.chevron_right_rounded))
                      ]),
                      Row(children: days.map(dateButton).toList()),
                      const SizedBox(height: 2),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(children: [
                          Expanded(
                              child: Text(
                                  [
                                    '${visible.length} ca',
                                    if (duration.isNotEmpty) duration
                                  ].join('  ·  '),
                                  style: theme.textTheme.labelLarge)),
                          if (selected != null)
                            TextButton(
                                onPressed: () => onChange(monday, null),
                                child: const Text('Cả tuần')),
                          TextButton(
                              onPressed: () =>
                                  onChange(mondayOf(today), dayKey(today)),
                              child: const Text('Hôm nay'))
                        ]),
                      )
                    ]),
                  ),
                );
              }
              if (visible.isEmpty) {
                return Padding(
                    padding: const EdgeInsets.only(top: 22),
                    child: Column(children: [
                      Icon(Icons.event_available_outlined,
                          color: colors.onSurfaceVariant, size: 34),
                      const SizedBox(height: 10),
                      Text(empty, style: theme.textTheme.titleMedium),
                      if (selected == null && next != null)
                        TextButton(
                            onPressed: () => onChange(
                                mondayOf(DateTime.parse(next.workDate)), null),
                            child: Text(
                                'Xem tuần có ca · ${_short(DateTime.parse(next.workDate))}'))
                    ]));
              }
              final slot = visible[i - 1];
              final day = DateTime.parse(slot.workDate);
              final heading =
                  day == today ? 'Hôm nay' : dayOfWeekLabel(day.weekday);
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (i == 1 || visible[i - 2].workDate != slot.workDate)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 8, left: 3),
                          child: Row(children: [
                            Text('$heading, ${_short(day)}',
                                style: theme.textTheme.labelLarge?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(width: 12),
                            const Expanded(child: Divider())
                          ])),
                    itemBuilder(slot)
                  ]);
            }));
  }
}
