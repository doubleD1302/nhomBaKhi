import 'package:flutter/foundation.dart' show kDebugMode;
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../api_config.dart';
import 'account_tools.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';
import '../widgets/loading_view.dart';
import '../widgets/task_bar.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({
    super.key,
    required this.apiClient,
    required this.onAuthenticated,
    this.store,
    this.initialNotice,
  });

  final ApiClient apiClient;
  final VoidCallback onAuthenticated;
  final StudentStore? store;
  final String? initialNotice;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> with WidgetsBindingObserver {
  Timer? _keyboardRetry;
  bool _openingLogin = true;
  final _formKey = GlobalKey<FormState>();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();

  AccountRole _role =
      edition == "admin" ? AccountRole.employer : AccountRole.student;
  bool _isRegister = false;
  bool _loading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _errorMessage = widget.initialNotice;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scheduleKeyboard();
    });
  }

  // On Android the initial autofocus can precede the window's IME connection.
  // Retry once after resume, never on later app switches or after dismissal.
  void _scheduleKeyboard() {
    if (!_openingLogin ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _keyboardRetry?.cancel();
    _keyboardRetry = Timer(const Duration(milliseconds: 380), () {
      if (!mounted ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      _openingLogin = false;
      if (_emailFocus.hasPrimaryFocus &&
          !_isRegister &&
          !_loading &&
          View.of(context).viewInsets.bottom == 0 &&
          ModalRoute.of(context)?.isCurrent == true) {
        SystemChannels.textInput.invokeMethod<void>('TextInput.show');
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _scheduleKeyboard();
  }

  @override
  void didChangeMetrics() {
    if (_openingLogin && mounted && View.of(context).viewInsets.bottom > 0) {
      _openingLogin = false;
      _keyboardRetry?.cancel();
    }
  }

  @override
  void didUpdateWidget(covariant AuthPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialNotice != oldWidget.initialNotice &&
        widget.initialNotice != null) {
      _errorMessage = widget.initialNotice;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _keyboardRetry?.cancel();
    _scroll.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _openApiConfigDialog() async {
    final updated = await showApiConfigDialog(context, widget.apiClient);
    if (updated && mounted) {
      setState(() {});
    }
  }

  Future<void> _submit() async {
    if (_loading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    FocusScope.of(context).unfocus();
    var created = false;
    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      if (_isRegister) {
        await widget.apiClient.register(
          email: email,
          password: password,
          fullName: _fullNameController.text.trim(),
          phone: _phoneController.text.trim(),
          role: _role,
        );
        created = true;
      }
      await widget.apiClient.login(email, password);
      if (!mounted) return;
      widget.onAuthenticated();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (created) _isRegister = false;
        _errorMessage =
            created ? 'Đã tạo tài khoản. Vui lòng đăng nhập lại.' : e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage = 'Không thể thực hiện yêu cầu. Vui lòng thử lại.',
      );
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  final _scroll = ScrollController();

  Future<void> _selectPage(int index) async {
    if (_loading) return;
    if (index == 2) {
      final email = await Navigator.push<String>(
          context,
          MaterialPageRoute(
              builder: (_) => RecoveryPage(
                  api: widget.apiClient,
                  email: _emailController.text,
                  onSelect: _selectPage)));
      if (!mounted || email == null) return;
      await _selectPage(0);
      if (!mounted) return;
      _emailController.text = email;
      _passwordController.clear();
      _passwordFocus.requestFocus();
      showAppSnackBar(context, 'Đã đổi mật khẩu. Vui lòng đăng nhập lại.');
      return;
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (index == 0) {
      _emailFocus.requestFocus();
    } else {
      FocusScope.of(context).unfocus();
    }
    if (_isRegister == (index == 1)) return;
    _formKey.currentState?.reset();
    setState(() {
      _isRegister = index == 1;
      _role = edition == 'admin' ? AccountRole.employer : AccountRole.student;
      _errorMessage = null;
      _obscurePassword = true;
    });
  }

  Widget _buildHeroBanner() => const CareerBanner(
        title: 'Việc làm\nbán thời gian',
        subtitle: '',
      );

  Widget _roleChoice(AccountRole role, String label, IconData icon) {
    final theme = Theme.of(context);
    final selected = _role == role;
    final employer = role == AccountRole.employer;
    final dark = theme.brightness == Brightness.dark;
    final accent = employer
        ? (dark ? const Color(0xFF6FE0C5) : const Color(0xFF066B54))
        : theme.colorScheme.primary;
    final tint = employer
        ? (dark ? const Color(0xFF123B35) : const Color(0xFFDFF5ED))
        : theme.colorScheme.primaryContainer;
    final radius = BorderRadius.circular(16);
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: selected ? tint : theme.colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(
                  color: selected ? accent : theme.colorScheme.outlineVariant,
                  width: selected ? 1.8 : 1)),
          child: InkWell(
            borderRadius: radius,
            onTap: _loading
                ? null
                : () => setState(() {
                      _role = role;
                      _errorMessage = null;
                    }),
            child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: selected
                                    ? accent.withValues(
                                        alpha: dark ? 0.25 : 0.14)
                                    : theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(icon, size: 21, color: accent),
                            ),
                            Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 20,
                                color: selected
                                    ? accent
                                    : theme.colorScheme.outline),
                          ]),
                      const SizedBox(height: 10),
                      Text(label,
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: selected
                                  ? accent
                                  : theme.colorScheme.onSurface)),
                    ])),
          ),
        ),
      ),
    );
  }

  Widget _buildAuthFormSection(ThemeData theme) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isRegister ? 'Chọn vai trò' : 'Chào mừng trở lại',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                edition != 'all'
                    ? (edition == 'admin'
                        ? 'Nhà tuyển dụng và quản trị viên'
                        : 'Sinh viên')
                    : (_isRegister
                        ? 'Tạo tài khoản mới để bắt đầu trên HakiJob'
                        : 'Đăng nhập để tiếp tục tìm việc và quản lý ca làm'),
                style: theme.textTheme.bodySmall,
              ),
              if (_isRegister) ...[
                const SizedBox(height: 14),
                if (edition == 'all')
                  IntrinsicHeight(
                      child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _roleChoice(AccountRole.student, 'Sinh viên',
                          Icons.school_outlined),
                      const SizedBox(width: 10),
                      _roleChoice(AccountRole.employer, 'Nhà tuyển dụng',
                          Icons.storefront_rounded),
                    ],
                  )),
              ],
              SizedBox(height: _isRegister ? 18 : 16),
              AutofillGroup(
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_isRegister) ...[
                        TextFormField(
                          controller: _fullNameController,
                          textInputAction: TextInputAction.next,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: _role == AccountRole.employer
                                ? 'Họ tên người đại diện'
                                : 'Họ và tên sinh viên',
                            prefixIcon:
                                const Icon(Icons.person_outline_rounded),
                          ),
                          validator: (value) {
                            if (!_isRegister) return null;
                            final text = (value ?? '').trim();
                            if (text.isEmpty) return 'Vui lòng nhập họ và tên';
                            if (text.length > 150) {
                              return 'Họ tên tối đa 150 ký tự';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _phoneController,
                          textInputAction: TextInputAction.next,
                          keyboardType: TextInputType.phone,
                          validator: validatePhone,
                          decoration: const InputDecoration(
                            labelText: 'Số điện thoại',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextFormField(
                        key: const ValueKey('account-email'),
                        controller: _emailController,
                        focusNode: _emailFocus,
                        autofocus: !_isRegister,
                        onEditingComplete: _passwordFocus.requestFocus,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          hintText: 'ban@example.com',
                          prefixIcon: Icon(Icons.alternate_email_rounded),
                        ),
                        validator: (value) {
                          final text = (value ?? '').trim();
                          if (text.isEmpty) return 'Vui lòng nhập email';
                          if (text.length > 254)
                            return 'Email tối đa 254 ký tự';
                          if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                              .hasMatch(text)) {
                            return 'Email không đúng định dạng';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const ValueKey('account-password'),
                        controller: _passwordController,
                        focusNode: _passwordFocus,
                        autofillHints: [
                          _isRegister
                              ? AutofillHints.newPassword
                              : AutofillHints.password
                        ],
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _loading ? null : _submit(),
                        decoration: InputDecoration(
                          labelText: 'Mật khẩu',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            tooltip: _obscurePassword
                                ? 'Hiện mật khẩu'
                                : 'Ẩn mật khẩu',
                            onPressed: () {
                              setState(
                                  () => _obscurePassword = !_obscurePassword);
                            },
                            icon: Icon(_obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined),
                          ),
                        ),
                        validator: (value) {
                          final text = value ?? '';
                          if (text.isEmpty) return 'Vui lòng nhập mật khẩu';
                          if (text.length < 8) {
                            return 'Mật khẩu phải có ít nhất 8 ký tự';
                          }
                          if (utf8.encode(text).length > 72) {
                            return 'Mật khẩu vượt quá 72 byte UTF-8';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),
                      if (_errorMessage != null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(
                              color: theme.colorScheme.onErrorContainer,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      FilledButton(
                        onPressed: _loading ? null : _submit,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                        ),
                        child:
                            Text(_isRegister ? 'Tạo tài khoản' : 'Đăng nhập'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.center, children: [
        TextButton(
            onPressed: () => openPolicy(context, widget.apiClient, '/privacy'),
            child: const Text('Quyền riêng tư')),
        TextButton(
            onPressed: () => openPolicy(context, widget.apiClient, '/terms'),
            child: const Text('Điều khoản')),
      ]),
      if (demoBuild || cloudUsb || (onlineBuild && !emailRecovery))
        Text(
            demoBuild
                ? 'Bản thử nghiệm · Chỉ dùng dữ liệu giả'
                : 'Dữ liệu lưu trên Supabase. Chưa hỗ trợ khôi phục qua email.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = widget.store;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const FittedBox(fit: BoxFit.scaleDown, child: HakiWordmark()),
        actions: [
          if (store != null)
            IconButton(
              tooltip: store.isDarkMode
                  ? 'Chuyển giao diện sáng'
                  : 'Chuyển giao diện tối',
              onPressed: _loading ? null : store.toggleThemeMode,
              icon: Icon(
                store.isDarkMode ? Icons.light_mode : Icons.dark_mode_outlined,
              ),
            ),
          if (kDebugMode)
            IconButton(
              tooltip: 'Cấu hình API',
              onPressed: _loading ? null : _openApiConfigDialog,
              icon: const Icon(Icons.settings_outlined),
            ),
        ],
      ),
      bottomNavigationBar: TaskBar(
          items: accountDestinations,
          selected: _isRegister ? 1 : 0,
          onSelect: _loading ? null : _selectPage),
      body: _loading
          ? HakiLoading(
              label: _isRegister ? 'Đang tạo tài khoản' : 'Đang đăng nhập')
          : SafeArea(
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth >= 700 && !_isRegister) {
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 920),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 2, child: _buildHeroBanner()),
                              const SizedBox(width: 20),
                              Expanded(
                                  flex: 3, child: _buildAuthFormSection(theme)),
                            ],
                          ),
                        ),
                      );
                    }
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!_isRegister && !keyboardOpen) ...[
                              _buildHeroBanner(),
                              const SizedBox(height: 16),
                            ],
                            _buildAuthFormSection(theme),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
    );
  }
}
