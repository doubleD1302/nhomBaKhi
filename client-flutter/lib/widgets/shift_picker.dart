import 'package:flutter/material.dart';

import '../api.dart';
import 'app_ui.dart';

/// Một dòng ca làm: ngày, giờ, số chỗ và nhãn cho biết có hợp lịch không.
class ShiftRow extends StatelessWidget {
  const ShiftRow(this.shift, {super.key, this.selected, this.onTap});

  final JobShift shift;

  /// Null là chỉ xem. Khác null là đang chọn ca để ứng tuyển.
  final bool? selected;
  final VoidCallback? onTap;

  (String, Color)? get _tag {
    if (shift.mine) return ('Đã nhận', const Color(0xFF1E49E2));
    if (shift.full) return ('Đủ người', const Color(0xFF64748B));
    if (shift.conflicts) return ('Trùng ca', const Color(0xFFB42318));
    if (shift.matches) return ('Hợp lịch', const Color(0xFF047857));
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final day = DateTime.tryParse(shift.workDate);
    final picked = selected == true;
    final usable = selected == null || shift.selectable;
    final tag = _tag;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Opacity(
        opacity: usable ? 1 : .55,
        child: Material(
          color: picked ? scheme.primaryContainer : scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                  color: picked ? scheme.primary : Colors.transparent)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: usable ? onTap : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 7, 10, 7),
              child: Row(children: [
                SizedBox(
                    width: 42,
                    child: Column(children: [
                      Text(day == null ? '' : _shortWeekday(day.weekday),
                          style: theme.textTheme.bodySmall
                              ?.copyWith(fontSize: 11.5)),
                      Text(day == null ? '–' : '${day.day}',
                          style: TextStyle(
                              fontSize: 18,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              color: scheme.primary)),
                    ])),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      // Máy hẹp thì chữ thu nhỏ, không xuống dòng giữa giờ làm.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('${shift.startTime} – ${shift.endTime}',
                            style: const TextStyle(
                                fontSize: 14.5, fontWeight: FontWeight.w700)),
                      ),
                      Text(
                          'Còn ${(shift.neededWorkers - shift.claimedWorkers).clamp(0, 999)}/${shift.neededWorkers} chỗ',
                          style: theme.textTheme.bodySmall),
                    ])),
                const SizedBox(width: 8),
                if (tag != null)
                  AppStatusPill(
                      label: tag.$1,
                      backgroundColor: tag.$2.withValues(alpha: .1),
                      textColor: tag.$2),
                if (selected != null) ...[
                  const SizedBox(width: 8),
                  Icon(
                      picked
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      color: picked ? scheme.primary : scheme.outline),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }

  static String _shortWeekday(int day) => day == 7 ? 'CN' : 'Th ${day + 1}';
}

/// Chọn ca rồi mới gửi đơn. Trả về mã các ca đã chọn, hoặc null khi đóng lại.
Future<List<int>?> pickShifts(BuildContext context, JobItem job) =>
    showModalBottomSheet<List<int>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ShiftPicker(job),
    );

class _ShiftPicker extends StatefulWidget {
  const _ShiftPicker(this.job);
  final JobItem job;
  @override
  State<_ShiftPicker> createState() => _ShiftPickerState();
}

class _ShiftPickerState extends State<_ShiftPicker> {
  final _picked = <JobShift>[];

  @override
  void initState() {
    super.initState();
    // Chọn sẵn các ca hợp lịch rảnh, sinh viên chỉ cần bỏ bớt.
    for (final shift in widget.job.shifts) {
      if (shift.matches && shift.selectable && !_picked.any(shift.overlaps)) {
        _picked.add(shift);
      }
    }
  }

  void _toggle(JobShift shift) {
    if (_picked.contains(shift)) {
      setState(() => _picked.remove(shift));
      return;
    }
    setState(() {
      // Hai ca trùng giờ không thể cùng làm, nên ca vừa chạm thay cho ca cũ.
      _picked.removeWhere(shift.overlaps);
      _picked.add(shift);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shifts = widget.job.shifts;
    final canPick = shifts.any((shift) => shift.selectable);
    final hours = _picked.fold(0.0, (sum, shift) => sum + shift.hours);
    return ConstrainedBox(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .82),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            16, 0, 16, 16 + MediaQuery.viewPaddingOf(context).bottom),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Chọn ca bạn làm được', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                  canPick
                      ? 'Khi được duyệt, các ca này vào thẳng lịch của bạn.'
                      : 'Các ca hiện đã đủ người hoặc trùng lịch của bạn.',
                  style: theme.textTheme.bodySmall),
              const SizedBox(height: 14),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final shift in shifts)
                    ShiftRow(shift,
                        selected: _picked.contains(shift),
                        onTap: () => _toggle(shift)),
                ]),
              ),
              if (_picked.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 2),
                  child: Text(
                      '${_picked.length} ca · ${formatHours(hours)} giờ · khoảng ${formatVnd(hours * widget.job.hourlyWage)}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(color: theme.colorScheme.primary)),
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _picked.isEmpty && shifts.any((s) => !s.full)
                    ? null
                    : () => Navigator.pop(
                        context, [for (final shift in _picked) shift.id]),
                icon: const Icon(Icons.send_rounded, size: 19),
                label: Text(shifts.every((s) => s.full)
                    ? 'Gửi đơn, chờ ca mới'
                    : 'Gửi đơn ứng tuyển'),
              ),
            ]),
      ),
    );
  }
}
