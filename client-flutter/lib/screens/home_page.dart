import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets/app_ui.dart';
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
  });

  final ApiClient apiClient;
  final Future<void> Function() onLogout;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;

  static const List<String> _titles = [
    'Tìm việc làm',
    'Hồ sơ ứng tuyển',
    'Ca làm & Chấm công',
    'Bảng lương của tôi',
    'Hồ sơ & Lịch rảnh',
  ];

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
    final controller =
        TextEditingController(text: widget.apiClient.effectiveBaseUrl);
    final saved = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Địa chỉ máy chủ API'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'API Base URL',
            hintText: 'http://10.0.2.2:3000/api',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || saved == null) return;
    await widget.apiClient.setCustomBaseUrl(saved);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('API: ${widget.apiClient.effectiveBaseUrl}')),
    );
  }

  void _selectTab(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.apiClient.currentUser;
    final avatarSeed = Uri.encodeComponent(user?.email ?? 'student');
    final avatarUrl =
        'https://ui-avatars.com/api/?name=$avatarSeed&background=0F766E&color=FFFFFF&size=128';

    final pages = [
      JobsPage(apiClient: widget.apiClient),
      ApplicationsPage(apiClient: widget.apiClient),
      ShiftsPage(apiClient: widget.apiClient),
      PayrollPage(apiClient: widget.apiClient),
      ProfilePage(apiClient: widget.apiClient),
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
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              decoration: const BoxDecoration(color: Color(0xFF0F766E)),
              accountName: Text(user?.fullName ?? 'Sinh viên'),
              accountEmail: Text(user?.email ?? ''),
              currentAccountPicture: ClipOval(
                child: Image.network(
                  avatarUrl,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Image.asset(
                    'assets/images/student_avatar.png',
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
            ListTile(
              leading: const AppIcon('ic_jobs', size: 22),
              title: const Text('Tìm việc làm'),
              selected: _selectedIndex == 0,
              onTap: () {
                Navigator.of(context).pop();
                _selectTab(0);
              },
            ),
            ListTile(
              leading: const AppIcon('ic_applications', size: 22),
              title: const Text('Đơn ứng tuyển'),
              selected: _selectedIndex == 1,
              onTap: () {
                Navigator.of(context).pop();
                _selectTab(1);
              },
            ),
            ListTile(
              leading: const AppIcon('ic_shifts', size: 22),
              title: const Text('Ca làm & Chấm công GPS'),
              selected: _selectedIndex == 2,
              onTap: () {
                Navigator.of(context).pop();
                _selectTab(2);
              },
            ),
            ListTile(
              leading: const AppIcon('ic_payroll', size: 22),
              title: const Text('Bảng lương'),
              selected: _selectedIndex == 3,
              onTap: () {
                Navigator.of(context).pop();
                _selectTab(3);
              },
            ),
            ListTile(
              leading: const AppIcon('ic_profile', size: 22),
              title: const Text('Hồ sơ & Lịch rảnh'),
              selected: _selectedIndex == 4,
              onTap: () {
                Navigator.of(context).pop();
                _selectTab(4);
              },
            ),
            const Divider(),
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
