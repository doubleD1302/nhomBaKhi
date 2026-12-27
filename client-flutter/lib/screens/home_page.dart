import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import '../api.dart';
import 'account_tools.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';
import '../widgets/task_bar.dart';
import 'about_page.dart';
import 'applications_page.dart';
import 'jobs_page.dart';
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
    with SingleTickerProviderStateMixin {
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
  }

  @override
  void dispose() {
    _enter.dispose();
    if (_ownsStore) {
      _store.dispose();
    }
    super.dispose();
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Đăng xuất'),
        content: const Text('Bạn có chắc chắn muốn đăng xuất khỏi tài khoản?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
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

  Future<void> _handleMenuAction(String value) async {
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
    final user = widget.apiClient.currentUser;
    final scheme = Theme.of(context).colorScheme;
    final name = user?.fullName.trim() ?? '';

    final pages = [
      JobsPage(
          apiClient: widget.apiClient,
          store: _store,
          tabs: _tabs,
          nextShift: _nextShift,
          openSchedule: () {
            _selectTab(2);
            _schedule.currentState?.showSchedule();
          }),
      ApplicationsPage(apiClient: widget.apiClient, store: _store, tabs: _tabs),
      ShiftsPage(
          key: _schedule,
          apiClient: widget.apiClient,
          store: _store,
          onNextShift: (shift) => setState(() => _nextShift = shift)),
      PayrollPage(apiClient: widget.apiClient),
      ProfilePage(apiClient: widget.apiClient, store: _store),
    ];

    return Scaffold(
      appBar: AppBar(
        centerTitle: _selectedIndex == 0,
        leading: Builder(
          builder: (ctx) => IconButton(
            tooltip: 'Menu',
            onPressed: () => Scaffold.of(ctx).openDrawer(),
            icon: const Icon(Icons.menu_rounded),
          ),
        ),
        title: FittedBox(
            fit: BoxFit.scaleDown,
            child: _selectedIndex == 0
                ? const HakiWordmark()
                : Text(_titles[_selectedIndex])),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Tùy chọn',
            onSelected: _handleMenuAction,
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'toggle_theme',
                child: Text(
                  _store.isDarkMode ? 'Chế độ sáng' : 'Chế độ tối',
                ),
              ),
              if (kDebugMode)
                const PopupMenuItem<String>(
                  value: 'api_config',
                  child: Text('Cấu hình máy chủ API'),
                ),
              const PopupMenuItem<String>(
                value: 'about',
                child: Text('Giới thiệu ứng dụng'),
              ),
              const PopupMenuItem<String>(
                  value: 'blocked', child: Text('Nhà tuyển dụng đã chặn')),
              const PopupMenuItem<String>(
                  value: 'privacy', child: Text('Quyền riêng tư')),
              const PopupMenuItem<String>(
                  value: 'delete', child: Text('Xóa tài khoản')),
              const PopupMenuDivider(),
              PopupMenuItem<String>(
                value: 'logout',
                child: Text(
                  'Đăng xuất',
                  style: TextStyle(color: scheme.error),
                ),
              ),
            ],
          ),
        ],
      ),
      drawer: NavigationDrawer(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          Navigator.of(context).pop();
          _selectTab(index);
        },
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 28, 16, 20),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(
                  radius: 28,
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  child: Text(
                      name.isEmpty
                          ? 'SV'
                          : name.split(' ').last.characters.first.toUpperCase(),
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold))),
              const SizedBox(height: 14),
              Text(name.isEmpty ? 'Sinh viên' : name,
                  style: Theme.of(context).textTheme.titleLarge),
              Text(user?.email ?? '',
                  style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
          const Divider(indent: 20, endIndent: 20),
          const SizedBox(height: 8),
          const NavigationDrawerDestination(
            icon: Icon(Icons.work_outline_rounded),
            label: Text('Tìm việc làm'),
          ),
          const NavigationDrawerDestination(
            icon: Icon(Icons.description_outlined),
            label: Text('Đơn ứng tuyển'),
          ),
          const NavigationDrawerDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: Text('Ca làm & Chấm công GPS'),
          ),
          const NavigationDrawerDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            label: Text('Bảng lương'),
          ),
          const NavigationDrawerDestination(
            icon: Icon(Icons.person_outline_rounded),
            label: Text('Hồ sơ & Lịch rảnh'),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Divider(),
          ),
          ListTile(
            leading: Icon(
              _store.isDarkMode ? Icons.light_mode : Icons.dark_mode,
            ),
            title: Text(
              _store.isDarkMode ? 'Giao diện sáng' : 'Giao diện tối',
            ),
            onTap: () {
              Navigator.of(context).pop();
              _store.toggleThemeMode();
            },
          ),
          if (kDebugMode)
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Cấu hình API'),
              subtitle: Text(
                widget.apiClient.effectiveBaseUrl,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () {
                Navigator.of(context).pop();
                _openApiConfigDialog();
              },
            ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Giới thiệu ứng dụng'),
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context)
                  .pushNamed(AboutPage.routeName, arguments: _tabs);
            },
          ),
          ListTile(
            leading: Icon(Icons.logout_rounded, color: scheme.error),
            title: Text(
              'Đăng xuất',
              style: TextStyle(color: scheme.error),
            ),
            onTap: () {
              Navigator.of(context).pop();
              _confirmLogout();
            },
          ),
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
