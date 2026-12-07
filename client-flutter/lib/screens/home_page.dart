import 'package:flutter/material.dart';

import '../api.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';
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

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;
  late final StudentStore _store;
  late final bool _ownsStore;

  static const List<String> _titles = [
    'Tìm việc làm',
    'Hồ sơ ứng tuyển',
    'Ca làm & Chấm công',
    'Bảng lương của tôi',
    'Hồ sơ & Lịch rảnh',
  ];

  @override
  void initState() {
    super.initState();
    _ownsStore = widget._externalStore == null;
    _store = widget._externalStore ?? StudentStore();
  }

  @override
  void dispose() {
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
      setState(() {});
    }
  }

  void _selectTab(int index) {
    setState(() => _selectedIndex = index);
  }

  Future<void> _handleMenuAction(String value) async {
    switch (value) {
      case 'toggle_theme':
        await _store.toggleThemeMode();
      case 'api_config':
        await _openApiConfigDialog();
      case 'about':
        await Navigator.of(context).pushNamed(AboutPage.routeName);
      case 'logout':
        await _confirmLogout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.apiClient.currentUser;
    final avatarSeed = Uri.encodeComponent(user?.email ?? 'student');
    final avatarUrl =
        'https://ui-avatars.com/api/?name=$avatarSeed&background=0F766E&color=FFFFFF&size=128';

    final pages = [
      JobsPage(apiClient: widget.apiClient, store: _store),
      ApplicationsPage(apiClient: widget.apiClient, store: _store),
      ShiftsPage(apiClient: widget.apiClient, store: _store),
      PayrollPage(apiClient: widget.apiClient),
      ProfilePage(apiClient: widget.apiClient, store: _store),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (ctx) => IconButton(
            tooltip: 'Menu',
            onPressed: () => Scaffold.of(ctx).openDrawer(),
            icon: const AppIcon('ic_menu', size: 22),
          ),
        ),
        title: Text(_titles[_selectedIndex]),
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
              const PopupMenuItem<String>(
                value: 'api_config',
                child: Text('Cấu hình máy chủ API'),
              ),
              const PopupMenuItem<String>(
                value: 'about',
                child: Text('Giới thiệu ứng dụng'),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Text(
                  'Đăng xuất',
                  style: TextStyle(color: Color(0xFFB42318)),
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
          UserAccountsDrawerHeader(
            margin: EdgeInsets.zero,
            decoration: const BoxDecoration(color: Color(0xFF0F766E)),
            accountName: Text(user?.fullName ?? 'Sinh viên'),
            accountEmail: Text(user?.email ?? ''),
            currentAccountPicture: AppNetworkImage(
              url: avatarUrl,
              fallbackAsset: 'assets/images/student_avatar.png',
              width: 64,
              height: 64,
              borderRadius: 999,
            ),
          ),
          const SizedBox(height: 8),
          const NavigationDrawerDestination(
            icon: AppIcon('ic_jobs', size: 22),
            label: Text('Tìm việc làm'),
          ),
          const NavigationDrawerDestination(
            icon: AppIcon('ic_applications', size: 22),
            label: Text('Đơn ứng tuyển'),
          ),
          const NavigationDrawerDestination(
            icon: AppIcon('ic_shifts', size: 22),
            label: Text('Ca làm & Chấm công GPS'),
          ),
          const NavigationDrawerDestination(
            icon: AppIcon('ic_payroll', size: 22),
            label: Text('Bảng lương'),
          ),
          const NavigationDrawerDestination(
            icon: AppIcon('ic_profile', size: 22),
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
          ListTile(
            leading: const AppIcon('ic_settings', size: 22),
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
              Navigator.of(context).pushNamed(AboutPage.routeName);
            },
          ),
          ListTile(
            leading: const AppIcon(
              'ic_logout',
              size: 22,
              color: Color(0xFFB42318),
            ),
            title: const Text(
              'Đăng xuất',
              style: TextStyle(color: Color(0xFFB42318)),
            ),
            onTap: () {
              Navigator.of(context).pop();
              _confirmLogout();
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: AppIcon('ic_jobs', size: 22),
            selectedIcon: AppIcon('ic_jobs', size: 24),
            label: 'Việc làm',
          ),
          NavigationDestination(
            icon: AppIcon('ic_applications', size: 22),
            selectedIcon: AppIcon('ic_applications', size: 24),
            label: 'Ứng tuyển',
          ),
          NavigationDestination(
            icon: AppIcon('ic_shifts', size: 22),
            selectedIcon: AppIcon('ic_shifts', size: 24),
            label: 'Ca làm',
          ),
          NavigationDestination(
            icon: AppIcon('ic_payroll', size: 22),
            selectedIcon: AppIcon('ic_payroll', size: 24),
            label: 'Lương',
          ),
          NavigationDestination(
            icon: AppIcon('ic_profile', size: 22),
            selectedIcon: AppIcon('ic_profile', size: 24),
            label: 'Hồ sơ',
          ),
        ],
      ),
    );
  }
}
