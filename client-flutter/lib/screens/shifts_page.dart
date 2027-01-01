import '../widgets/loading_view.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../api.dart';
import '../widgets/week_calendar.dart';
import '../api_config.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';
import '../widgets/sheets.dart';
import '../widgets/task_bar.dart';
import 'job_detail_page.dart';

class ShiftsPage extends StatefulWidget {
  const ShiftsPage({
    super.key,
    required this.apiClient,
    this.store,
    this.onNextShift,
    this.tabs,
  });

  final ApiClient apiClient;
  final StudentStore? store;
  final ValueChanged<MyShiftItem?>? onNextShift;
  final StudentTabs? tabs;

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
    widget.store?.removeListener(_onStoreChanged);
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
    _lastRevision = widget.store?.shiftsRevision ?? 0;
    widget.store?.addListener(_onStoreChanged);
    _loadAll();
  }

  int _lastRevision = 0;
  // Trang chủ báo có thay đổi về ca (vừa được duyệt, vừa chặn nhà tuyển dụng).
  void _onStoreChanged() {
    final revision = widget.store!.shiftsRevision;
    if (!mounted || revision == _lastRevision) return;
    _lastRevision = revision;
    _loadAll();
    if (_hasOpen) _loadOpen();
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
      _loading = _myShifts.isEmpty;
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
    final confirmed = await confirmSheet(context,
        title: 'Nhận ca này?',
        note:
            '${shift.title}, ${shift.startTime} – ${shift.endTime} ${formatShiftDay(shift.workDate)}',
        action: 'Nhận ca');
    if (!confirmed || !mounted) return;
    setState(() => _submitting = true);
    try {
      await widget.apiClient.claimShift(shift.id);
      if (!mounted) return;
      showAppSnackBar(context, 'Nhận ca thành công!');
      _loadOpen();
      await _loadAll();
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _cancelShift(MyShiftItem shift) async {
    final ok = await confirmSheet(context,
        title: 'Hủy ca này?',
        note:
            '${shift.title}, ${shift.startTime} – ${shift.endTime} ${formatShiftDay(shift.workDate)}. Nhà tuyển dụng sẽ được báo để tìm người thay.',
        action: 'Hủy ca',
        danger: true);
    if (!ok || !mounted) return;
    setState(() => _submitting = true);
    try {
      await widget.apiClient.cancelShift(shift.id);
      if (!mounted) return;
      showAppSnackBar(context, 'Đã hủy ca.');
      if (_hasOpen) _loadOpen();
      await _loadAll();
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// Chưa ứng tuyển thì mở tin để xem và gửi đơn.
  Future<void> _openJob(OpenShiftItem shift) async {
    final result = await Navigator.of(context).push<JobDetailAction>(
        MaterialPageRoute(
            settings: RouteSettings(arguments: widget.tabs),
            builder: (_) => JobDetailPage(
                apiClient: widget.apiClient, jobId: shift.jobId)));
    if (!mounted || result == null) return;
    widget.store?.notifyApplicationSubmitted();
    _loadOpen();
  }

  (String, Color)? _openStatus(OpenShiftItem shift) {
    if (shift.conflicts) return ('Trùng ca', const Color(0xFFB42318));
    if (shift.applicationStatus == 'CHO_DUYET') {
      return ('Đơn chờ duyệt', const Color(0xFFB45309));
    }
    if (shift.matches) return ('Hợp lịch', const Color(0xFF047857));
    return null;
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

    Widget field(String label, String value, double limit,
            ValueChanged<String> onChanged) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextFormField(
              initialValue: value,
              onChanged: onChanged,
              keyboardType: const TextInputType.numberWithOptions(
                  decimal: true, signed: true),
              decoration: InputDecoration(labelText: label),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                return n == null || n.abs() > limit
                    ? 'Nhập số từ -${limit.toInt()} đến ${limit.toInt()}'
                    : null;
              }),
        );
    return showSheet<(double, double)>(context,
        title: 'Nhập tọa độ thử nghiệm',
        note: reason,
        children: (ctx, _) => [
              Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(children: [
                  field('Vĩ độ', latitude, 90, (v) => latitude = v),
                  field('Kinh độ', longitude, 180, (v) => longitude = v),
                ]),
              ),
              FilledButton(
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.pop(ctx, (
                        double.parse(latitude.trim()),
                        double.parse(longitude.trim())
                      ));
                    }
                  },
                  child: const Text('Gửi vị trí')),
            ]);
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
          ? 'Đã vào ca, cách nơi làm ${result.distanceMeters} m. Nhà tuyển dụng sẽ kiểm tra lại.'
          : 'Đã vào ca.';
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
        'Đã ra ca, làm ${formatHours(result.totalHours)} giờ.',
      );
      await _loadAll();
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// Gửi [send] rồi tải lại lịch. Lỗi thì báo bằng thanh thông báo.
  Future<void> _submit(Future<void> Function() send, String done) async {
    setState(() => _submitting = true);
    try {
      await send();
      if (mounted) showAppSnackBar(context, done);
      await _loadAll();
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// Vi phạm thì giải trình với nhà tuyển dụng, công bị từ chối thì nhờ
  /// quản trị viên xem lại.
  Future<void> _explain(MyShiftItem shift) async {
    final rejected = shift.timeRecordStatus == 'TU_CHOI';
    var content = '';
    final sent = await showSheet<bool>(context,
        title: rejected ? 'Khiếu nại công bị từ chối' : 'Giải trình',
        note: rejected
            ? 'Lý do từ chối: ${shift.rejectReason ?? 'không ghi rõ'}. Quản trị viên sẽ quyết định, bạn chỉ gửi được một lần.'
            : shift.violations.join(', '),
        children: (ctx, update) => [
              TextField(
                  autofocus: true,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 500,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (value) => update(() => content = value.trim()),
                  decoration: const InputDecoration(
                      hintText: 'Chuyện gì đã xảy ra?', counterText: '')),
              const SizedBox(height: 14),
              FilledButton(
                  onPressed:
                      content.isEmpty ? null : () => Navigator.pop(ctx, true),
                  child: const Text('Gửi')),
            ]);
    if (sent != true || !mounted) return;
    await _submit(() => widget.apiClient.explainShift(shift.id, content),
        rejected ? 'Đã gửi quản trị viên.' : 'Đã gửi nhà tuyển dụng.');
  }

  Future<void> _rate(MyShiftItem shift) async {
    var stars = 0;
    var comment = '';
    final sent = await showSheet<bool>(context,
        title: 'Ca làm này thế nào?',
        note: 'Điểm trung bình sẽ hiện trên tin của công ty.',
        children: (ctx, update) => [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                      tooltip: '$i sao',
                      onPressed: () => update(() => stars = i),
                      icon: Icon(
                          i <= stars
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 34,
                          color: const Color(0xFFF5A623))),
              ]),
              const SizedBox(height: 8),
              TextField(
                  maxLength: 300,
                  onChanged: (value) => comment = value.trim(),
                  decoration: const InputDecoration(
                      hintText: 'Nhận xét (không bắt buộc)', counterText: '')),
              const SizedBox(height: 14),
              FilledButton(
                  onPressed: stars == 0 ? null : () => Navigator.pop(ctx, true),
                  child: const Text('Gửi đánh giá')),
            ]);
    if (sent != true || !mounted) return;
    await _submit(() => widget.apiClient.rateShift(shift.id, stars, comment),
        'Cảm ơn bạn đã đánh giá.');
  }

  /// Một nhãn duy nhất cho mỗi ca: đang ở bước nào, hoặc công đã được xử lý ra sao.
  (String, Color)? _status(MyShiftItem shift) {
    const green = Color(0xFF047857), amber = Color(0xFFB45309);
    const red = Color(0xFFB42318), blue = Color(0xFF1E49E2);
    return switch (shift.state) {
      'CHUA_VAO' => ('Chưa vào ca', amber),
      'DANG_LAM' => ('Đang làm', blue),
      'VANG_MAT' => ('Vắng mặt', red),
      _ => switch (shift.timeRecordStatus) {
          'DA_DUYET' => ('Đã duyệt công', green),
          'TU_CHOI' => ('Công bị từ chối', red),
          'CAN_DUYET_THU_CONG' => ('Cần kiểm tra', amber),
          'CHO_DUYET' => ('Chờ duyệt công', amber),
          _ => null,
        },
    };
  }

  /// Việc cần làm tiếp theo của ca. Mỗi ca chỉ có nhiều nhất một nút.
  (String, VoidCallback)? _nextStep(MyShiftItem shift) {
    final today = shift.workDate == dayKey(vietnamToday());
    if (shift.checkInAt == null) {
      return today && shift.state != 'VANG_MAT'
          ? ('Vào ca', () => _handleCheckIn(shift))
          : null;
    }
    if (shift.checkOutAt == null && shift.timeRecordStatus != 'TU_CHOI') {
      return ('Tan ca', () => _handleCheckOut(shift));
    }
    if (shift.canExplain) {
      return (
        shift.timeRecordStatus == 'TU_CHOI' ? 'Khiếu nại' : 'Giải trình',
        () => _explain(shift)
      );
    }
    if (shift.canRate) return ('Đánh giá', () => _rate(shift));
    return null;
  }

  /// Chạm vào thẻ để xem giờ vào ra, tiền công, vi phạm và các thao tác phụ.
  Future<void> _openDetails(MyShiftItem shift) async {
    String clock(String? raw) => raw == null
        ? 'Chưa có'
        : formatDateTimeLabel(raw).split(' ').firstWhere(
            (part) => part.contains(':'),
            orElse: () => formatDateTimeLabel(raw));
    final next = _nextStep(shift)?.$1;
    final facts = [
      if (shift.checkInAt != null) ('Vào ca', clock(shift.checkInAt)),
      if (shift.checkInAt != null) ('Ra ca', clock(shift.checkOutAt)),
      if (shift.totalHours != null)
        ('Giờ làm', '${formatHours(shift.totalHours!)} giờ'),
      if (shift.hourlyWage != null)
        ('Lương', '${formatVnd(shift.hourlyWage!)}/giờ'),
      if (shift.pay > 0) ('Tiền công', formatVnd(shift.pay)),
      if (shift.violations.isNotEmpty) ('Vi phạm', shift.violations.join('\n')),
      if (shift.explanation != null) ('Bạn giải trình', shift.explanation!),
      if (shift.rejectReason != null) ('Lý do từ chối', shift.rejectReason!),
      if (shift.myStars != null) ('Bạn đánh giá', '${shift.myStars} sao'),
    ];
    final action = await showSheet<VoidCallback>(context,
        title: shift.title,
        note:
            '${formatShiftDay(shift.workDate)}, ${shift.startTime} – ${shift.endTime}\n${shift.location}',
        children: (ctx, _) {
      final theme = Theme.of(ctx);
      return [
        for (final (label, value) in facts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: theme.textTheme.bodySmall),
              const SizedBox(width: 16),
              Expanded(
                  child: Text(value,
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600))),
            ]),
          ),
        // Nút chính đã có trên thẻ, ở đây chỉ thêm những việc còn lại.
        if (shift.canExplain && next != 'Giải trình' && next != 'Khiếu nại')
          OutlinedButton(
              onPressed: () => Navigator.pop(ctx, () => _explain(shift)),
              child: const Text('Giải trình')),
        if (shift.canRate && next != 'Đánh giá')
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton(
                onPressed: () => Navigator.pop(ctx, () => _rate(shift)),
                child: const Text('Đánh giá ca làm')),
          ),
        if (shift.canCancel)
          TextButton(
              style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error),
              onPressed: () => Navigator.pop(ctx, () => _cancelShift(shift)),
              child: const Text('Hủy ca')),
      ];
    });
    if (mounted) action?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(13),
            ),
            child: TabBar(
              controller: _tabs,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              splashBorderRadius: BorderRadius.circular(10),
              indicator: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              labelColor: scheme.primary,
              unselectedLabelColor: scheme.onSurfaceVariant,
              labelStyle:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              unselectedLabelStyle:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
              labelPadding: const EdgeInsets.symmetric(horizontal: 6),
              tabs: const [
                Tab(
                    height: 34,
                    child: FittedBox(
                        fit: BoxFit.scaleDown, child: Text('Lịch ca của tôi'))),
                Tab(
                    height: 34,
                    child: FittedBox(
                        fit: BoxFit.scaleDown, child: Text('Ca đang mở'))),
              ],
            ),
          ),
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
                        _buildMyShiftsTab(),
                        _buildOpenShiftsTab(),
                      ],
                    ),
        ),
      ],
    );
  }

  /// Khung chung của một ca: giờ, nhãn, tên việc, dòng phụ và nhiều nhất một nút.
  Widget _card({
    required ShiftSlot slot,
    required String title,
    required String subtitle,
    (String, Color)? status,
    String? warning,
    Widget? action,
    VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text('${slot.startTime} – ${slot.endTime}',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(color: scheme.primary)))),
              if (status != null)
                AppStatusPill(
                    label: status.$1,
                    backgroundColor: status.$2.withValues(alpha: .1),
                    textColor: status.$2),
            ]),
            const SizedBox(height: 3),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: theme.textTheme.bodySmall),
                    if (warning != null)
                      Text(warning,
                          style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: scheme.brightness == Brightness.dark
                                  ? const Color(0xFFFFC069)
                                  : const Color(0xFFB45309))),
                  ])),
              if (action != null) ...[
                const SizedBox(width: 10),
                SizedBox(height: 36, child: action),
              ],
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _buildOpenShiftsTab() {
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
        itemBuilder: (shift) => _card(
              slot: shift,
              title: shift.title,
              subtitle:
                  '${shift.location}\nCòn ${(shift.neededWorkers - shift.claimedWorkers).clamp(0, 999)}/${shift.neededWorkers} chỗ',
              status: _openStatus(shift),
              action: shift.applicationStatus == 'DA_DUYET' && !shift.conflicts
                  ? FilledButton(
                      onPressed: _submitting ? null : () => _claimShift(shift),
                      child: const Text('Nhận ca'))
                  : null,
              onTap: () => _openJob(shift),
            ));
  }

  Widget _buildMyShiftsTab() => WeekCalendar<MyShiftItem>(
      items: _myShifts,
      monday: _monday,
      selected: _selected,
      onChange: _change,
      refresh: _loadAll,
      empty: 'Không có ca làm',
      itemBuilder: (shift) {
        final next = _nextStep(shift);
        final main = next?.$1 == 'Vào ca' || next?.$1 == 'Tan ca';
        final onPressed = _submitting ? null : next?.$2;
        return _card(
          slot: shift,
          title: shift.title,
          subtitle: shift.pay > 0
              ? '${formatHours(shift.totalHours ?? 0)} giờ  ·  ${formatVnd(shift.pay)}'
              : shift.location,
          status: _status(shift),
          // "Vắng mặt" đã có ở nhãn trạng thái.
          warning: shift.violations.isEmpty || shift.state == 'VANG_MAT'
              ? null
              : shift.violations.join(', ') +
                  (shift.explanation == null ? '' : ' (đã giải trình)'),
          action: next == null
              ? null
              : main
                  ? FilledButton(onPressed: onPressed, child: Text(next.$1))
                  : FilledButton.tonal(
                      onPressed: onPressed, child: Text(next.$1)),
          onTap: () => _openDetails(shift),
        );
      });
}
