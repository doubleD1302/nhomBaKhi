import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api.dart';
import 'screens/auth_page.dart';
import 'screens/home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(StudentJobsApp(apiClient: ApiClient.instance));
}

class StudentJobsApp extends StatelessWidget {
  const StudentJobsApp({super.key, required this.apiClient});

  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0F766E),
      brightness: Brightness.light,
    );
    return MaterialApp(
      title: 'NHOMXX · Việc làm sinh viên',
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
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme.copyWith(
          primary: const Color(0xFF0F766E),
          secondary: const Color(0xFFF59E0B),
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F8F7),
        textTheme: ThemeData.light().textTheme.apply(
              bodyColor: const Color(0xFF17332F),
              displayColor: const Color(0xFF17332F),
            ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF4F8F7),
          foregroundColor: Color(0xFF17332F),
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            color: Color(0xFF17332F),
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFDCE7E4)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 46),
            side: const BorderSide(color: Color(0xFFB8D2CB)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFDCE7E4)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFDCE7E4)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF0F766E), width: 1.8),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: Colors.white,
          selectedColor: const Color(0xFFD9F1EB),
          side: const BorderSide(color: Color(0xFFDCE7E4)),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          labelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Color(0xFF17332F),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: const Color(0xFFD9F1EB),
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF17332F),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        dividerTheme: const DividerThemeData(color: Color(0xFFDCE7E4)),
      ),
      home: AuthGate(apiClient: apiClient),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.apiClient});

  final ApiClient apiClient;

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
    setState(() {
      _authenticated = true;
      _expiredNotice = null;
    });
  }

  Future<void> _onLogout() async {
    await widget.apiClient.clearSession();
    if (!mounted) return;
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
        onLogout: _onLogout,
      );
    }
    return AuthPage(
      apiClient: widget.apiClient,
      initialNotice: _expiredNotice,
      onAuthenticated: _onLoginSuccess,
    );
  }
}
