import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api.dart';
import 'screens/about_page.dart';
import 'screens/auth_page.dart';
import 'screens/home_page.dart';
import 'state/student_store.dart';
import 'theme/app_theme.dart';
import 'widgets/app_ui.dart';
import 'widgets/loading_view.dart';
import 'widgets/task_bar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final store = StudentStore();
  await store.loadPreferences();
  runApp(
    StudentJobsApp(
      apiClient: ApiClient.instance,
      store: store,
    ),
  );
}

class StudentJobsApp extends StatelessWidget {
  StudentJobsApp({
    super.key,
    required this.apiClient,
    StudentStore? store,
  }) : store = store ?? StudentStore();

  final ApiClient apiClient;
  final StudentStore store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        return MaterialApp(
          title: 'HakiJob',
          debugShowCheckedModeBanner: false,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('vi', 'VN'),
            Locale('en', 'US'),
          ],
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: store.themeMode,
          routes: {
            AboutPage.routeName: (_) => AboutPage(apiClient: apiClient),
          },
          home: AuthGate(apiClient: apiClient, store: store),
        );
      },
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.apiClient,
    required this.store,
  });

  final ApiClient apiClient;
  final StudentStore store;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  static const _workspace = MethodChannel('hakijob/workspace');
  static const _expired = 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.';
  bool _checking = true;
  bool _studentHome = false;
  String? _notice;
  String? _problem;

  @override
  void initState() {
    super.initState();
    widget.apiClient.onUnauthorized = _handleUnauthorized;
    _restoreSession();
  }

  @override
  void dispose() {
    if (widget.apiClient.onUnauthorized == _handleUnauthorized) {
      widget.apiClient.onUnauthorized = null;
    }
    super.dispose();
  }

  void _handleUnauthorized() => _showLogin(_expired);

  void _showLogin([String? notice]) {
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.store.resetSessionRevisions();
    setState(() {
      _checking = false;
      _studentHome = false;
      _problem = null;
      _notice = notice;
    });
  }

  Future<void> _restoreSession() async {
    if (_problem != null) setState(() => _problem = null);
    try {
      final restored = await widget.apiClient.restoreSession();
      if (!mounted) return;
      if (restored) {
        _onLoginSuccess();
      } else {
        setState(() => _checking = false);
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _problem = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _problem = 'Không thể khôi phục phiên đăng nhập.');
      }
    }
  }

  void _onLoginSuccess() {
    final user = widget.apiClient.currentUser;
    if (user == null) {
      _showLogin('Không xác minh được tài khoản.');
      return;
    }
    widget.store.resetSessionRevisions();
    setState(() {
      _studentHome = user.role == AccountRole.student;
      _checking = !_studentHome;
      _notice = null;
      _problem = null;
    });
    if (!_studentHome) _openManagement(user);
  }

  Future<void> _openManagement(UserInfo user) async {
    try {
      final result = await _workspace.invokeMethod<String>('open', {
        'role': user.role.code,
        'token': widget.apiClient.token,
        'email': user.email,
        'fullName': user.fullName,
        'baseUrl': widget.apiClient.effectiveBaseUrl,
        'dark': widget.store.isDarkMode,
      });
      if (!mounted) return;
      if (result == 'logout' || result == 'expired') {
        await _onLogout(result == 'expired' ? _expired : null);
      } else {
        setState(() => _problem = 'Trang quản lý đã đóng.');
      }
    } on PlatformException {
      if (mounted) setState(() => _problem = 'Không mở được trang quản lý.');
    } on MissingPluginException {
      if (mounted) {
        setState(() =>
            _problem = 'Hãy sử dụng HakiJob trên Android để mở trang quản lý.');
      }
    }
  }

  Future<void> _onLogout([String? notice]) async {
    await widget.apiClient.clearSession();
    _showLogin(notice);
  }

  @override
  Widget build(BuildContext context) {
    if (_problem != null) {
      return Scaffold(
        bottomNavigationBar: TaskBar(
            items: const [
              ('Thử lại', Icons.refresh_rounded, Icons.refresh_rounded),
              ('Đăng nhập lại', Icons.login_rounded, Icons.login_rounded),
            ],
            selected: -1,
            onSelect: (i) => i == 0 ? _restoreSession() : _onLogout()),
        body: SafeArea(
            child: AppStateView(
                icon: Icons.cloud_off_outlined,
                title: 'Chưa mở được HakiJob',
                subtitle: _problem!)),
      );
    }
    if (_checking) {
      final role = widget.apiClient.currentUser?.role;
      return Scaffold(
          body: HakiLoading(
              label: role == AccountRole.employer
                  ? 'Đang mở trang tuyển dụng'
                  : role == AccountRole.admin
                      ? 'Đang mở trang quản trị'
                      : 'Đang mở HakiJob'));
    }
    if (_studentHome) {
      return HomePage(
        apiClient: widget.apiClient,
        store: widget.store,
        onLogout: _onLogout,
      );
    }
    return AuthPage(
      apiClient: widget.apiClient,
      store: widget.store,
      initialNotice: _notice,
      onAuthenticated: _onLoginSuccess,
    );
  }
}
