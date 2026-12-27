import '../widgets/loading_view.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../api.dart';
import '../widgets/week_calendar.dart';
import '../api_config.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';

class ShiftsPage extends StatefulWidget {
  const ShiftsPage({
    super.key,
    required this.apiClient,
    this.store,
    this.onNextShift,
  });

  final ApiClient apiClient;
  final StudentStore? store;
  final ValueChanged<MyShiftItem?>? onNextShift;

  @override
  State<ShiftsPage> createState() => ShiftsPageState();
}

class ShiftsPageState extends State<ShiftsPage>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 2, vsync: this);

  DateTime _monday = mondayOf(vietnamToday());
  String? _selected;
  MyShiftItem? _next;
  void _change(DateTime monday, String? selected) => setState(() {
        _monday = monday;
        _selected = selected;
      });

  void showSchedule() {
    _tabs.index = 0;
    final next = _next;
    if (next != null) {
      _change(mondayOf(DateTime.parse(next.workDate)), next.workDate);
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  List<OpenShiftItem> _openShifts = [];
  List<MyShiftItem> _myShifts = [];
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(_openWhenNeeded);
    _loadAll();
  }

  bool _hasOpen = false;
  bool _loadingOpen = false;
  String? _openError;
  void _openWhenNeeded() {
    if (_tabs.index == 1 && !_hasOpen && !_loadingOpen && _openError == null) {
      _loadOpen();
    }
  }

  Future<void> _loadOpen() async {
    if (_loadingOpen) return;
    setState(() {
      _loadingOpen = true;
      _openError = null;
    });
    try {
      final shifts =
          List<OpenShiftItem>.of(await widget.apiClient.getOpenShifts())
            ..sort(compareSlots);
      if (!mounted) return;
      setState(() {
        _openShifts = shifts;
        _hasOpen = true;
      });
    } catch (_) {
      if (mounted) setState(() => _openError = 'Không tải được ca đang mở.');
    } finally {
      if (mounted) setState(() => _loadingOpen = false);
    }
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final mine = List<MyShiftItem>.of(await widget.apiClient.getMyShifts())
        ..sort(compareSlots);
      if (!mounted) return;
      final now = DateTime.now();
      _next = mine.where((shift) {
        final end =
            DateTime.tryParse('${shift.workDate}T${shift.endTime}:00+07:00');
        return shift.checkOutAt == null && end != null && now.isBefore(end);
      }).firstOrNull;
      widget.onNextShift?.call(_next);
      setState(() {
        _myShifts = mine;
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
        _error = 'Không thể tải dữ liệu ca làm.';
        _loading = false;
      });
    }
  }

  Future<void> _claimShift(OpenShiftItem shift) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text('Xác nhận nhận ca'),
        content: Text(
          'Nhận ca "${shift.title}" ngày ${formatDateLabel(shift.workDate)} '
          '(${shift.startTime} - ${shift.endTime})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Nhận ca'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _submitting = true);
    try {
      await widget.apiClient.claimShift(shift.id);
      if (!mounted) return;
      showAppSnackBar(context, 'Nhận ca thành công!');
      _loadOpen();
      widget.store?.notifyShiftUpdated();
      await _loadAll();
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<(double, double)?> _resolvePosition(MyShiftItem shift) async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        return await _promptManualCoordinates(
          shift,
          'Dịch vụ GPS đang tắt trên thiết bị.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return await _promptManualCoordinates(
          shift,
          'Ứng dụng chưa được cấp quyền vị trí.',
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return (position.latitude, position.longitude);
    } catch (_) {
      return _promptManualCoordinates(
        shift,
        'Không lấy được tín hiệu GPS hiện tại.',
      );
    }
  }

  Future<(double, double)?> _promptManualCoordinates(
    MyShiftItem shift,
    String reason,
  ) async {
    if (!mounted) return null;
    if (!kDebugMode && !demoBuild) {
      showAppSnackBar(
          context, '$reason Hãy bật vị trí và thử lại để chấm công.');
      return null;
    }
    var latitude = (shift.latitude ?? 10.7769).toStringAsFixed(6);
    var longitude = (shift.longitude ?? 106.7009).toStringAsFixed(6);
    final formKey = GlobalKey<FormState>();

    final coords = await showDialog<(double, double)>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text('Nhập tọa độ kiểm thử GPS'),
        content: Form(
          key: formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(reason),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: latitude,
                onChanged: (value) => latitude = value,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration:
                    const InputDecoration(labelText: 'Vĩ độ (latitude)'),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  if (n == null || n < -90 || n > 90) {
                    return 'Vĩ độ hợp lệ từ -90 đến 90';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: longitude,
                onChanged: (value) => longitude = value,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration:
                    const InputDecoration(labelText: 'Kinh độ (longitude)'),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  if (n == null || n < -180 || n > 180) {
                    return 'Kinh độ hợp lệ từ -180 đến 180';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop((
                  double.parse(latitude.trim()),
                  double.parse(longitude.trim()),
                ));
              }
            },
            child: const Text('Gửi vị trí'),
          ),
        ],
      ),
    );
    return coords;
  }

  Future<void> _handleCheckIn(MyShiftItem shift) async {
    final coords = await _resolvePosition(shift);
    if (!mounted || coords == null) return;
    setState(() => _submitting = true);
    try {
      final result =
          await widget.apiClient.checkIn(shift.id, coords.$1, coords.$2);
      if (!mounted) return;
      final note = result.status == 'CAN_DUYET_THU_CONG'
          ? 'Cách điểm làm ${result.distanceMeters}m (>200m), đã chuyển quản trị duyệt thủ công.'
          : 'Check-in thành công (cách điểm làm ${result.distanceMeters}m).';
      showAppSnackBar(context, note);
      await _loadAll();
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handleCheckOut(MyShiftItem shift) async {
    final coords = await _resolvePosition(shift);
    if (!mounted || coords == null) return;
    setState(() => _submitting = true);
    try {
      final result =
          await widget.apiClient.checkOut(shift.id, coords.$1, coords.$2);
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Check-out thành công · Tổng giờ: ${result.totalHours.toStringAsFixed(2)}h',
      );
      await _loadAll();
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  (String, Color, Color) _attendanceBadge(String? status) {
    switch (status) {
      case 'DA_DUYET':
        return (
          'Đã duyệt công',
          const Color(0xFFECFDF5),
          const Color(0xFF047857),
        );
      case 'CAN_DUYET_THU_CONG':
        return (
          'Cần kiểm tra',
          const Color(0xFFFFF7ED),
          const Color(0xFFC2410C),
        );
      case 'TU_CHOI':
        return (
          'Từ chối công',
          const Color(0xFFFEF2F2),
          const Color(0xFFB42318),
        );
      case 'CHO_DUYET':
        return (
          'Chờ duyệt công',
          const Color(0xFFFFFBEB),
          const Color(0xFFB45309),
        );
      default:
        return (
          'Chưa chấm công',
          const Color(0xFFF1F5F9),
          const Color(0xFF475569),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        TabBar(
          controller: _tabs,
          indicatorSize: TabBarIndicatorSize.tab,
          indicatorWeight: 3,
          labelColor: scheme.primary,
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          unselectedLabelColor: scheme.onSurfaceVariant,
          dividerColor: scheme.outlineVariant,
          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
          tabs: const [Tab(text: 'Lịch ca của tôi'), Tab(text: 'Ca đang mở')],
        ),
        Expanded(
          child: _loading
              ? const HakiLoading(label: 'Đang tải lịch ca', compact: true)
              : _error != null
                  ? AppStateView(
                      icon: Icons.cloud_off_outlined,
                      title: 'Không tải được lịch ca',
                      subtitle: _error!,
                      actionLabel: 'Thử lại',
                      onAction: _loadAll,
                    )
                  : TabBarView(
                      controller: _tabs,
                      children: [
                        _buildMyShiftsTab(scheme),
                        _buildOpenShiftsTab(scheme),
                      ],
                    ),
        ),
      ],
    );
  }

  Widget _shiftHeader(String start, String end, String title, String location) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.schedule_rounded,
            size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
            child: Text('$start – $end',
                style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 19,
                    letterSpacing: -.4,
                    color: theme.colorScheme.primary)))
      ]),
      const SizedBox(height: 5),
      Text(title, style: theme.textTheme.titleMedium),
      const SizedBox(height: 6),
      InfoLine(Icons.place_outlined, location),
    ]);
  }

  Widget _buildOpenShiftsTab(ColorScheme scheme) {
    if (_loadingOpen && !_hasOpen) {
      return const HakiLoading(label: 'Đang tải ca trống', compact: true);
    }
    if (_openError != null) {
      return AppStateView(
          icon: Icons.cloud_off_outlined,
          title: _openError!,
          subtitle: '',
          actionLabel: 'Thử lại',
          onAction: _loadOpen);
    }

    return WeekCalendar<OpenShiftItem>(
        items: _openShifts,
        monday: _monday,
        selected: _selected,
        onChange: _change,
        refresh: _loadOpen,
        empty: 'Chưa có ca trống',
        itemBuilder: (shift) {
          final progress = shift.neededWorkers > 0
              ? (shift.claimedWorkers / shift.neededWorkers).clamp(0.0, 1.0)
              : 0.0;
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _shiftHeader(shift.startTime, shift.endTime, shift.title,
                      shift.location),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Đã nhận: ${shift.claimedWorkers}/${shift.neededWorkers} người',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 5),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 7,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed:
                            _submitting ? null : () => _claimShift(shift),
                        child: const Text('Nhận ca'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        });
  }

  Widget _buildMyShiftsTab(ColorScheme scheme) {
    return WeekCalendar<MyShiftItem>(
        items: _myShifts,
        monday: _monday,
        selected: _selected,
        onChange: _change,
        refresh: _loadAll,
        empty: 'Không có ca làm',
        itemBuilder: (shift) {
          final (statusLabel, bgColor, fgColor) =
              _attendanceBadge(shift.timeRecordStatus);
          final hasCheckedIn = shift.checkInAt != null;
          final hasCheckedOut = shift.checkOutAt != null;

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _shiftHeader(shift.startTime, shift.endTime, shift.title,
                      shift.location),
                  if (shift.hourlyWage != null) ...[
                    const SizedBox(height: 8),
                    InfoLine(Icons.payments_outlined,
                        '${formatVnd(shift.hourlyWage!)}/giờ'),
                  ],
                  if (hasCheckedIn ||
                      hasCheckedOut ||
                      shift.totalHours != null ||
                      shift.timeRecordStatus != null) ...[
                    const Divider(height: 22),
                    Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AppStatusPill(
                              label: statusLabel,
                              backgroundColor: bgColor,
                              textColor: fgColor),
                          if (shift.totalHours != null)
                            Text('${formatHours(shift.totalHours!)} giờ',
                                style: TextStyle(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w700)),
                        ]),
                    if (hasCheckedIn || hasCheckedOut)
                      Theme(
                          data: Theme.of(context)
                              .copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              dense: true,
                              title: const Text('Chi tiết chấm công'),
                              expandedCrossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                if (hasCheckedIn)
                                  InfoLine(Icons.login_rounded,
                                      formatDateTimeLabel(shift.checkInAt)),
                                if (hasCheckedOut)
                                  InfoLine(Icons.logout_rounded,
                                      formatDateTimeLabel(shift.checkOutAt)),
                              ])),
                  ],
                  if (!hasCheckedOut) const SizedBox(height: 12),
                  Wrap(
                    children: [
                      if (!hasCheckedIn)
                        FilledButton.icon(
                          onPressed:
                              _submitting ? null : () => _handleCheckIn(shift),
                          icon: const Icon(Icons.my_location_rounded),
                          label: const Text('Vào ca'),
                        ),
                      if (hasCheckedIn && !hasCheckedOut)
                        FilledButton.tonalIcon(
                          onPressed:
                              _submitting ? null : () => _handleCheckOut(shift),
                          icon: const Icon(Icons.my_location_rounded),
                          label: const Text('Tan ca'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        });
  }
}
