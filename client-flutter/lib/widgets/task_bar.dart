import 'package:flutter/material.dart';

typedef Destination = (String, IconData, IconData);

class TaskBar extends StatelessWidget {
  const TaskBar(
      {super.key,
      required this.items,
      required this.selected,
      required this.onSelect});

  final List<Destination> items;
  final int selected;
  final ValueChanged<int>? onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Divider(height: 1),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, item) in items.indexed)
                Expanded(
                    child: Semantics(
                  selected: i == selected,
                  button: true,
                  child: InkWell(
                    onTap: onSelect == null
                        ? null
                        : () {
                            FocusManager.instance.primaryFocus?.unfocus();
                            onSelect!(i);
                          },
                    child: Builder(builder: (context) {
                      final active = i == selected;
                      final color =
                          active ? scheme.primary : scheme.onSurfaceVariant;
                      return Column(mainAxisSize: MainAxisSize.min, children: [
                        const SizedBox(height: 5),
                        AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOut,
                            width: 46,
                            height: 28,
                            decoration: BoxDecoration(
                                color: active
                                    ? scheme.primaryContainer
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(16)),
                            child: Icon(active ? item.$3 : item.$2,
                                size: 21, color: color)),
                        const SizedBox(height: 2),
                        Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(item.$1,
                                    maxLines: 1,
                                    style: TextStyle(
                                        color: color,
                                        fontSize: 11.5,
                                        fontWeight: active
                                            ? FontWeight.w800
                                            : FontWeight.w500)))),
                        const SizedBox(height: 6),
                      ]);
                    }),
                  ),
                )),
            ]),
          ])),
    );
  }
}

class StudentTabs {
  const StudentTabs(this.index, this.select);
  final int index;
  final ValueChanged<int> select;
  static const destinations = [
    ('Việc làm', Icons.work_outline_rounded, Icons.work_rounded),
    ('Ứng tuyển', Icons.description_outlined, Icons.description_rounded),
    ('Ca làm', Icons.calendar_month_outlined, Icons.calendar_month_rounded),
    (
      'Lương',
      Icons.account_balance_wallet_outlined,
      Icons.account_balance_wallet_rounded
    ),
    ('Hồ sơ', Icons.person_outline_rounded, Icons.person_rounded),
  ];
  // Details and the About route live above the home scaffold.
  static Widget forRoute(BuildContext context) {
    final tabs = ModalRoute.of(context)?.settings.arguments;
    if (tabs is! StudentTabs) return const SizedBox.shrink();
    return TaskBar(
        items: destinations,
        selected: tabs.index,
        onSelect: (i) {
          Navigator.pop(context);
          tabs.select(i);
        });
  }
}
