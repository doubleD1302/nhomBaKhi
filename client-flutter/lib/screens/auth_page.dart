import 'package:flutter/foundation.dart' show kDebugMode;
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../api_config.dart';
import 'account_tools.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';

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

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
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

  Widget _buildHeroBanner() => const CareerBanner(
        title: 'Tìm việc và\ntuyển dụng',
        subtitle: 'Kết nối sinh viên với nhà tuyển dụng.',
      );

  Widget _roleChoice(AccountRole role, String label, IconData icon) {
    final theme = Theme.of(context);
    final selected = _role == role;
    final employer = role == AccountRole.employer;
    final dark = theme.brightness == Brightness.dark;
    final accent = employer
        ? (dark ? const Color(0xFF75E4BF) : const Color(0xFF04624B))
        : theme.colorScheme.primary;
    final tint = employer
        ? (dark ? const Color(0xFF123F36) : const Color(0xFFDBF6EA))
        : theme.colorScheme.primaryContainer;
    final radius = BorderRadius.circular(17);
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: selected ? tint : theme.colorScheme.surface,
          shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(
                  color: selected ? accent : theme.colorScheme.outlineVariant,
                  width: selected ? 1.6 : 1)),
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
                            Icon(icon, size: 25, color: accent),
                            Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 18,
                                color: selected
                                    ? accent
                                    : theme.colorScheme.outline),
                          ]),
                      const SizedBox(height: 10),
                      Text(label,
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_isRegister ? 'Tạo tài khoản' : 'Chào bạn!',
              style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
              edition == 'admin'
                  ? 'Dành cho nhà tuyển dụng và quản trị viên.'
                  : edition == 'client'
                      ? 'Dành cho sinh viên.'
                      : _isRegister
                          ? 'Chọn vai trò của bạn khi dùng HakiJob.'
                          : 'Dùng tài khoản sinh viên, nhà tuyển dụng hoặc quản trị viên.',
              style: theme.textTheme.bodySmall),
          if (_isRegister) ...[
            const SizedBox(height: 14),
            if (edition == 'all')
              IntrinsicHeight(
                  child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _roleChoice(
                      AccountRole.student, 'Sinh viên', Icons.school_outlined),
                  const SizedBox(width: 10),
                  _roleChoice(AccountRole.employer, 'Nhà tuyển dụng',
                      Icons.storefront_rounded),
                ],
              )),
            const SizedBox(height: 10),
            Text(
                _role == AccountRole.student
                    ? 'Tìm việc theo lịch học, ứng tuyển và nhận ca.'
                    : 'Gửi hồ sơ doanh nghiệp để được duyệt đăng tin.',
                style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: 20),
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
                        prefixIcon: const Icon(Icons.person_outline_rounded),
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
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(15),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Số điện thoại',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _emailController,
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
                      if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                          .hasMatch(text)) {
                        return 'Email không đúng định dạng';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _passwordController,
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
                        tooltip:
                            _obscurePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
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
                  const SizedBox(height: 16),
                  if (_errorMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                          color: theme.colorScheme.onErrorContainer,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  FilledButton(
                    onPressed: _loading ? null : _submit,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Text(_isRegister ? 'Tạo tài khoản' : 'Đăng nhập'),
                  ),
                ],
              ),
            ),
          ),
          if (!_isRegister && !cloudUsb && emailRecovery)
            TextButton(
                onPressed: _loading
                    ? null
                    : () async {
                        final email = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(
                                builder: (_) => RecoveryPage(
                                    api: widget.apiClient,
                                    email: _emailController.text)));
                        if (!mounted || email == null) return;
                        _emailController.text = email;
                        _passwordController.clear();
                        showAppSnackBar(context,
                            'Đã đổi mật khẩu. Vui lòng đăng nhập lại.');
                      },
                child: const Text('Quên mật khẩu?')),
          TextButton(
            onPressed: _loading
                ? null
                : () {
                    _formKey.currentState?.reset();
                    setState(() {
                      _isRegister = !_isRegister;
                      _role = edition == "admin"
                          ? AccountRole.employer
                          : AccountRole.student;
                      _errorMessage = null;
                      _obscurePassword = true;
                    });
                  },
            child: Text(_isRegister
                ? 'Đã có tài khoản? Đăng nhập'
                : 'Chưa có tài khoản? Đăng ký'),
          ),
          Wrap(alignment: WrapAlignment.center, children: [
            TextButton(
                onPressed: () =>
                    openPolicy(context, widget.apiClient, '/privacy'),
                child: const Text('Quyền riêng tư')),
            TextButton(
                onPressed: () =>
                    openPolicy(context, widget.apiClient, '/terms'),
                child: const Text('Điều khoản')),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = widget.store;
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
      bottomNavigationBar: demoBuild ||
              cloudUsb ||
              (onlineBuild && !emailRecovery)
          ? const SafeArea(
              child: Padding(
                  padding: EdgeInsets.all(8),
                  child: Text(
                      cloudUsb
                          ? 'SUPABASE · Dữ liệu thật qua USB\nChưa hỗ trợ khôi phục mật khẩu qua email'
                          : onlineBuild
                              ? 'Dữ liệu được lưu trên Supabase.\nChưa hỗ trợ khôi phục mật khẩu qua email.'
                              : 'BẢN THỬ NGHIỆM · Chỉ dùng dữ liệu giả',
                      textAlign: TextAlign.center)))
          : null,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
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
                        Expanded(flex: 3, child: _buildAuthFormSection(theme)),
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
                      if (!_isRegister) ...[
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
