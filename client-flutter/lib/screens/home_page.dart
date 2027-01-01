import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import '../api.dart';
import 'account_tools.dart';
import '../state/notice_center.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';
import '../widgets/payout_sheet.dart';
import '../widgets/sheets.dart';
import '../widgets/task_bar.dart';
import 'about_page.dart';
import 'applications_page.dart';
import 'job_detail_page.dart';
import 'jobs_page.dart';
import 'notifications_page.dart';
import 'payroll_page.dart';
import 'profile_page.dart';
import 'shifts_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.apiClient,
    required this.onLogout,
    StudentStore? store,
  }) : _externalStore = store;

  final ApiClient apiClient;
  final Future<void> Function() onLogout;
  final StudentStore? _externalStore;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _enter = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 190), value: 1);
  late final _fade = _enter
      .drive(CurveTween(curve: Curves.easeOutCubic))
      .drive(Tween(begin: .58, end: 1.0));
  int _selectedIndex = 0;
  // The job feed also needs the next shift. Other tabs start on first use.
  final _visited = <int>{0, 2};
  MyShiftItem? _nextShift;
  final _schedule = GlobalKey<ShiftsPageState>();
  late final StudentStore _store;
  late final bool _ownsStore;
  late final _notices =
      NoticeCenter(widget.apiClient, onArrived: _onNotice, onUrgent: _onUrgent);

  static const List<String> _titles = [
    'Tìm việc làm',
    'Hồ sơ ứng tuyển',
    'Ca làm việc',
    'Bảng lương',
    'Hồ sơ cá nhân',
  ];

  @override
  void initState() {
    super.initState();
    _ownsStore = widget._externalStore == null;
    _store = widget._externalStore ?? StudentStore();
    WidgetsBinding.instance.addObserver(this);
    _store.addListener(_notices.refreshAlerts);
    _notices.start();
  }

  // Ứng dụng xuống nền thì ngừng hỏi máy chủ, mở lại thì hỏi ngay.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _notices.start();
    } else {
      _notices.pause();
    }
  }

  /// Thông báo vừa tới: làm mới dữ liệu liên quan và hiện thanh báo.
  void _onNotice(NoticeItem notice) {
    if (!mounted) return;
    _store.notifyApplicationSubmitted();
    _store.notifyShiftUpdated();
    showAppSnackBar(context, notice.title,
        action:
            SnackBarAction(label: 'Xem', onPressed: () => _openNotice(notice)));
  }

  void _onUrgent(AlertItem alert) {
    if (!mounted) return;
    showAppSnackBar(context, alert.title,
        action:
            SnackBarAction(label: 'Xem', onPressed: () => _openAlert(alert)));
  }

  Future<void> _openAlert(AlertItem alert) async {
    if (!mounted) return;
    final jobId = alert.jobId;
    switch (alert.target) {
      case 'SHIFTS':
        _selectTab(2);
        _schedule.currentState?.showSchedule();
      case 'PAYROLL':
        _selectTab(3);
      case 'PAYOUT':
        final saved =
            await editPayout(context, widget.apiClient, const PayoutMethod());
        if (saved == null || !mounted) return;
        _store.notifyShiftUpdated();
        showAppSnackBar(context, 'Nhận lương qua ${saved.summary}.');
      case 'JOB' when jobId != null:
        Navigator.of(context).push(MaterialPageRoute<void>(
            settings: RouteSettings(arguments: _tabs),
            builder: (_) =>
                JobDetailPage(apiClient: widget.apiClient, jobId: jobId)));
    }
  }

  Future<void> _openInbox() async {
    final notice = await Navigator.of(context).push<NoticeItem>(
        MaterialPageRoute(
            settings: RouteSettings(arguments: _tabs),
            builder: (_) => NotificationsPage(apiClient: widget.apiClient)));
    await _notices.refresh();
    if (notice != null) _openNotice(notice);
  }

  /// Mỗi loại thông báo mở đúng nơi cần xem.
  void _openNotice(NoticeItem notice) {
    if (!mounted) return;
    final jobId = notice.jobId;
    switch (notice.type) {
      case 'UNG_TUYEN':
        _selectTab(1);
      case 'CA_LAM':
        _selectTab(2);
      case 'LUONG':
        _selectTab(3);
      case _ when jobId != null:
        Navigator.of(context).push(MaterialPageRoute<void>(
            settings: RouteSettings(arguments: _tabs),
            builder: (_) => JobDetailPage(
                apiClient: widget.apiClient,
                jobId: jobId,
                showComments: notice.type == 'BINH_LUAN')));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.removeListener(_notices.refreshAlerts);
    _notices.dispose();
    _enter.dispose();
    if (_ownsStore) {
      _store.dispose();
    }
    super.dispose();
  }

  Future<void> _confirmLogout() async {
    final confirmed = await confirmSheet(context,
        title: 'Đăng xuất?',
        note: widget.apiClient.currentUser?.email ?? '',
        action: 'Đăng xuất',
        danger: true);
    if (confirmed) {
      await widget.onLogout();
    }
  }

  Future<void> _openApiConfigDialog() async {
    final updated = await showApiConfigDialog(context, widget.apiClient);
    if (updated && mounted) {
      if (widget.apiClient.token == null) return widget.onLogout();
      setState(() {});
    }
  }

  void _selectTab(int index) {
    if (!mounted || _selectedIndex == index) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _visited.add(index);
      _selectedIndex = index;
    });
    if (!MediaQuery.disableAnimationsOf(context)) _enter.forward(from: 0);
  }

  Future<void> _openMenu() async {
    final user = widget.apiClient.currentUser;
    final name = user?.fullName.trim() ?? '';
    final value = await optionSheet<String>(context,
        title: name.isEmpty ? 'Tùy chọn' : name,
        note: user?.email,
        options: [
          SheetOption(
              'toggle_theme', _store.isDarkMode ? 'Chế độ sáng' : 'Chế độ tối',
              icon: _store.isDarkMode
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined),
          const SheetOption('blocked', 'Nhà tuyển dụng đã chặn',
              icon: Icons.block_rounded),
          const SheetOption('privacy', 'Quyền riêng tư',
              icon: Icons.lock_outline_rounded),
          const SheetOption('about', 'Giới thiệu ứng dụng',
              icon: Icons.info_outline_rounded),
          if (kDebugMode)
            const SheetOption('api_config', 'Cấu hình máy chủ API',
                icon: Icons.settings_outlined),
          const SheetOption('delete', 'Xóa tài khoản',
              icon: Icons.delete_outline_rounded, danger: true),
          const SheetOption('logout', 'Đăng xuất',
              icon: Icons.logout_rounded, danger: true),
        ]);
    if (!mounted || value == null) return;
    switch (value) {
      case 'toggle_theme':
        await _store.toggleThemeMode();
      case 'api_config':
        await _openApiConfigDialog();
      case 'privacy':
        await openPolicy(context, widget.apiClient, '/privacy');
      case 'delete':
        await openPolicy(context, widget.apiClient, '/delete-account');
      case 'blocked':
        await manageBlocked(context, widget.apiClient, () {
          _store.notifyAvailabilityChanged();
          _store.notifyShiftUpdated();
        });
      case 'about':
        await Navigator.of(context)
            .pushNamed(AboutPage.routeName, arguments: _tabs);
      case 'logout':
        await _confirmLogout();
    }
  }

  StudentTabs get _tabs => StudentTabs(_selectedIndex, _selectTab);

  @override
  Widget build(BuildContext context) {
    final pages = [
      JobsPage(
          apiClient: widget.apiClient,
          store: _store,
          tabs: _tabs,
          nextShift: _nextShift,
          notices: _notices,
          onAlert: _openAlert,
          openSchedule: () {
            _selectTab(2);
            _schedule.currentState?.showSchedule();
          }),
      ApplicationsPage(apiClient: widget.apiClient, store: _store, tabs: _tabs),
      ShiftsPage(
          key: _schedule,
          apiClient: widget.apiClient,
          store: _store,
          tabs: _tabs,
          onNextShift: (shift) => setState(() => _nextShift = shift)),
      PayrollPage(apiClient: widget.apiClient, store: _store),
      ProfilePage(apiClient: widget.apiClient, store: _store),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        toolbarHeight: 52,
        title: FittedBox(
            fit: BoxFit.scaleDown,
            child: _selectedIndex == 0
                ? const HakiWordmark()
                : Text(_titles[_selectedIndex])),
        actions: [
          ListenableBuilder(
            listenable: _notices,
            builder: (_, __) => IconButton(
              tooltip: _notices.unread == 0
                  ? 'Thông báo'
                  : 'Thông báo, ${_notices.unread} chưa đọc',
              onPressed: _openInbox,
              icon: Badge.count(
                  count: _notices.unread,
                  isLabelVisible: _notices.unread > 0,
                  child: Icon(_notices.unread > 0
                      ? Icons.notifications_rounded
                      : Icons.notifications_none_rounded)),
            ),
          ),
          IconButton(
              tooltip: 'Tùy chọn',
              onPressed: _openMenu,
              icon: const Icon(Icons.more_horiz_rounded)),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
          top: false,
          bottom: false,
          child: Center(
              child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxWidth: _selectedIndex == 4 ? 1080 : 760),
                  child: FadeTransition(
                      opacity: _fade,
                      child: IndexedStack(index: _selectedIndex, children: [
                        for (int i = 0; i < pages.length; i++)
                          TickerMode(
                              enabled: i == _selectedIndex,
                              child: _visited.contains(i)
                                  ? pages[i]
                                  : const SizedBox.shrink())
                      ]))))),
      bottomNavigationBar: TaskBar(
          items: StudentTabs.destinations,
          selected: _selectedIndex,
          onSelect: _selectTab),
    );
  }
}
