import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api.dart';
import 'screens/about_page.dart';
import 'screens/auth_page.dart';
import 'screens/home_page.dart';
import 'state/student_store.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
          title: 'Nhóm Bá Khí · Việc làm sinh viên',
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
  bool _checking = true;
  bool _authenticated = false;
  String? _expiredNotice;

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

  void _handleUnauthorized() {
    if (!mounted) return;
    widget.store.resetSessionRevisions();
    setState(() {
      _authenticated = false;
      _expiredNotice = 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.';
    });
  }

  Future<void> _restoreSession() async {
    final restored = await widget.apiClient.restoreSession();
    if (!mounted) return;
    setState(() {
      _authenticated = restored;
      _checking = false;
    });
  }

  void _onLoginSuccess() {
    widget.store.resetSessionRevisions();
    setState(() {
      _authenticated = true;
      _expiredNotice = null;
    });
  }

  Future<void> _onLogout() async {
    await widget.apiClient.clearSession();
    if (!mounted) return;
    widget.store.resetSessionRevisions();
    setState(() {
      _authenticated = false;
      _expiredNotice = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/brand_logo.png',
                width: 72,
                height: 72,
              ),
              const SizedBox(height: 16),
              const CircularProgressIndicator(),
            ],
          ),
        ),
      );
    }
    if (_authenticated) {
      return HomePage(
        apiClient: widget.apiClient,
        store: widget.store,
        onLogout: _onLogout,
      );
    }
    return AuthPage(
      apiClient: widget.apiClient,
      store: widget.store,
      initialNotice: _expiredNotice,
      onAuthenticated: _onLoginSuccess,
    );
  }
}
