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
  static const _expired = 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.';
  bool _checking = true;
  bool _signedIn = false;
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
      _signedIn = false;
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
    } on WrongAppException catch (error) {
      // Bản trước dùng chung cho ba vai trò nên máy có thể còn phiên cũ.
      await _onLogout(error.message);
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
      _signedIn = true;
      _checking = false;
      _notice = null;
      _problem = null;
    });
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
      return const Scaffold(body: HakiLoading(label: 'Đang mở HakiJob'));
    }
    if (_signedIn) {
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
