import 'package:flutter/material.dart';
import 'skyline.dart';
import 'app_ui.dart';

class HakiLoading extends StatefulWidget {
  const HakiLoading(
      {super.key, this.label = 'Đang mở HakiJob', this.compact = false});
  final String label;
  final bool compact;
  @override
  State<HakiLoading> createState() => _HakiLoadingState();
}

class _HakiLoadingState extends State<HakiLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1650));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.stop();
    } else if (!_motion.isAnimating) {
      _motion.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final quiet = MediaQuery.disableAnimationsOf(context);
    return Semantics(
        liveRegion: true,
        label: widget.label,
        child: ExcludeSemantics(
            child: Center(
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          if (!widget.compact) ...[
                            RepaintBoundary(
                                child: ClipRRect(
                                    borderRadius: BorderRadius.circular(26),
                                    child: ColoredBox(
                                        color:
                                            theme.brightness == Brightness.light
                                                ? const Color(0xffe5efff)
                                                : const Color(0xff203864),
                                        child: AnimatedBuilder(
                                            animation: _motion,
                                            builder: (_, child) => CustomPaint(
                                                size: const Size(150, 142),
                                                painter: Skyline(
                                                    phase: Curves.easeInOutSine
                                                        .transform(_motion
                                                            .value))))))),
                            const SizedBox(height: 24),
                            const HakiWordmark(),
                            const SizedBox(height: 24),
                          ],
                          if (widget.compact) ...[
                            for (final width in [176.0, 132.0, 156.0])
                              Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Container(
                                      width: width,
                                      height: 9,
                                      decoration: BoxDecoration(
                                          color: colors.outlineVariant
                                              .withValues(alpha: .55),
                                          borderRadius:
                                              BorderRadius.circular(8)))),
                            const SizedBox(height: 8)
                          ],
                          SizedBox(
                              width: 176,
                              child: LinearProgressIndicator(
                                  value: quiet ? .5 : null,
                                  minHeight: 4,
                                  borderRadius: BorderRadius.circular(4))),
                          const SizedBox(height: 13),
                          Text(widget.label,
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: colors.onSurfaceVariant))
                        ]))))));
  }
}
