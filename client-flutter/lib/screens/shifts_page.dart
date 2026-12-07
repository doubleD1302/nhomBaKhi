import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../api.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';

class ShiftsPage extends StatefulWidget {
  const ShiftsPage({
    super.key,
    required this.apiClient,
    this.store,
  });

  final ApiClient apiClient;
  final StudentStore? store;

  @override
  State<ShiftsPage> createState() => _ShiftsPageState();
}

class _ShiftsPageState extends State<ShiftsPage> {
  List<OpenShiftItem> _openShifts = [];
  List<MyShiftItem> _myShifts = [];
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.apiClient.getOpenShifts(),
        widget.apiClient.getMyShifts(),
      ]);
      if (!mounted) return;
      setState(() {
        _openShifts = results[0] as List<OpenShiftItem>;
        _myShifts = results[1] as List<MyShiftItem>;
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
    final latController = TextEditingController(
      text: (shift.latitude ?? 10.7769).toStringAsFixed(6),
    );
    final lonController = TextEditingController(
      text: (shift.longitude ?? 106.7009).toStringAsFixed(6),
    );
    final formKey = GlobalKey<FormState>();

    final coords = await showDialog<(double, double)>(
      context: context,
      builder: (dialogContext) => AlertDialog(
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
                controller: latController,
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
                controller: lonController,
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
                  double.parse(latController.text.trim()),
                  double.parse(lonController.text.trim()),
                ));
              }
            },
            child: const Text('Gửi vị trí'),
          ),
        ],
      ),
    );
    latController.dispose();
    lonController.dispose();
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
          'Ngoài 200m · Chờ duyệt tay',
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

  String _weekdayFromWorkDate(String raw) {
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return '';
    return dayOfWeekLabel(parsed.toLocal().weekday);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Material(
            color: scheme.surface,
            child: const TabBar(
              tabs: [
                Tab(text: 'Ca đang mở'),
                Tab(text: 'Lịch ca của tôi'),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? AppStateView(
                        imageAsset: 'assets/images/offline_state.png',
                        title: 'Không tải được lịch ca',
                        subtitle: _error!,
                        actionLabel: 'Thử lại',
                        onAction: _loadAll,
                      )
                    : TabBarView(
                        children: [
                          _buildOpenShiftsTab(scheme),
                          _buildMyShiftsTab(scheme),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildOpenShiftsTab(ColorScheme scheme) {
    if (_openShifts.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadAll,
        child: ListView(
          children: const [
            SizedBox(height: 48),
            AppStateView(
              imageAsset: 'assets/images/empty_state.png',
              title: 'Chưa có ca làm mở mới',
              subtitle:
                  'Các ca làm khả dụng từ tin tuyển dụng sẽ hiển thị tại đây.',
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _openShifts.length,
        itemBuilder: (context, index) {
          final shift = _openShifts[index];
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
                  Text(
                    shift.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const AppIcon('ic_calendar', size: 15),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${_weekdayFromWorkDate(shift.workDate)}, '
                          '${formatDateLabel(shift.workDate)} · '
                          '${shift.startTime} - ${shift.endTime}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const AppIcon('ic_location', size: 15),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          shift.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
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
        },
      ),
    );
  }

  Widget _buildMyShiftsTab(ColorScheme scheme) {
    if (_myShifts.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadAll,
        child: ListView(
          children: const [
            SizedBox(height: 48),
            AppStateView(
              imageAsset: 'assets/images/empty_state.png',
              title: 'Bạn chưa nhận ca làm nào',
              subtitle:
                  'Sau khi đơn ứng tuyển được duyệt, bạn có thể nhận ca ở tab Ca đang mở.',
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _myShifts.length,
        itemBuilder: (context, index) {
          final shift = _myShifts[index];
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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          shift.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AppStatusPill(
                        label: statusLabel,
                        backgroundColor: bgColor,
                        textColor: fgColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const AppIcon('ic_calendar', size: 15),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${_weekdayFromWorkDate(shift.workDate)}, '
                          '${formatDateLabel(shift.workDate)} · '
                          '${shift.startTime} - ${shift.endTime}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const AppIcon('ic_location', size: 15),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          shift.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (shift.hourlyWage != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const AppIcon('ic_wage', size: 15),
                        const SizedBox(width: 6),
                        Text('Đơn giá: ${formatVnd(shift.hourlyWage!)}/giờ'),
                      ],
                    ),
                  ],
                  if (hasCheckedIn || hasCheckedOut || shift.totalHours != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (hasCheckedIn)
                            Text(
                              'Check-in: ${formatDateTimeLabel(shift.checkInAt)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          if (hasCheckedOut)
                            Text(
                              'Check-out: ${formatDateTimeLabel(shift.checkOutAt)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          if (shift.totalHours != null)
                            Text(
                              'Tổng giờ ghi nhận: ${shift.totalHours!.toStringAsFixed(2)} giờ',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (!hasCheckedIn)
                        FilledButton.icon(
                          onPressed:
                              _submitting ? null : () => _handleCheckIn(shift),
                          icon: const AppButtonBadgeIcon('ic_gps'),
                          label: const Text('Check-in GPS'),
                        ),
                      if (hasCheckedIn && !hasCheckedOut)
                        FilledButton.tonalIcon(
                          onPressed:
                              _submitting ? null : () => _handleCheckOut(shift),
                          icon: const AppIcon('ic_gps', size: 18),
                          label: const Text('Check-out GPS'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
