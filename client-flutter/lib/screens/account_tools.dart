import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api.dart';
import '../api_config.dart';
import '../widgets/app_ui.dart';

Future<void> openPolicy(
    BuildContext context, ApiClient api, String path) async {
  final url = Uri.parse(api.effectiveBaseUrl).resolve(path).toString();
  try {
    await const MethodChannel('hakijob/workspace')
        .invokeMethod<void>('policy', {'url': url});
  } catch (_) {
    if (!context.mounted) return;
    showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('Mở trong trình duyệt'),
              content: SelectableText(url),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Đóng'))
              ],
            ));
  }
}

class RecoveryPage extends StatefulWidget {
  const RecoveryPage({super.key, required this.api, required this.email});
  final ApiClient api;
  final String email;
  @override
  State<RecoveryPage> createState() => _RecoveryState();
}

class _RecoveryState extends State<RecoveryPage> {
  late final email = TextEditingController(text: widget.email);
  final code = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  bool sent = false;
  String? error;
  @override
  void dispose() {
    email.dispose();
    code.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (sent) {
        await widget.api.resetPassword(email.text, code.text, password.text);
        if (mounted) Navigator.pop(context, email.text.trim());
      } else {
        await widget.api.forgotPassword(email.text);
        if (mounted) setState(() => sent = true);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Đặt lại mật khẩu')),
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(22), children: [
        Icon(Icons.lock_reset_rounded,
            size: 56, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 20),
        Text(sent
            ? (demoBuild
                ? 'Xem mã trên cửa sổ máy chủ thử nghiệm. Mã có hiệu lực trong 10 phút.'
                : 'Nếu email đã đăng ký, bạn sẽ nhận được mã có hiệu lực trong 10 phút. Kiểm tra cả thư rác.')
            : 'Nhập email đã đăng ký để nhận mã xác nhận.'),
        const SizedBox(height: 18),
        TextField(
            controller: email,
            enabled: !sent && !busy,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email')),
        if (sent) ...[
          const SizedBox(height: 14),
          TextField(
              controller: code,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(8)
              ],
              decoration: const InputDecoration(labelText: 'Mã 8 chữ số')),
          const SizedBox(height: 14),
          TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(
                  labelText: 'Mật khẩu mới', helperText: 'Tối thiểu 8 ký tự')),
        ],
        if (error != null)
          Text(error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        const SizedBox(height: 20),
        FilledButton(
            onPressed: busy ? null : submit,
            child: Text(busy
                ? 'Đang xử lý…'
                : sent
                    ? 'Đổi mật khẩu'
                    : 'Gửi mã')),
        if (sent)
          TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                        sent = false;
                        code.clear();
                        error = null;
                      }),
              child: const Text('Đổi email hoặc gửi lại sau 1 phút')),
      ])));
}

Future<void> manageBlocked(
    BuildContext context, ApiClient api, VoidCallback changed) async {
  try {
    final rows = await api.blockedCompanies();
    if (!context.mounted) return;
    await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) => AlertDialog(
                  title: const Text('Nhà tuyển dụng đã chặn'),
                  scrollable: true,
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (rows.isEmpty)
                      const Text('Bạn chưa chặn nhà tuyển dụng nào.'),
                    for (final row in rows)
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(row['company'].toString()),
                          trailing: TextButton(
                              onPressed: () async {
                                try {
                                  await api.unblockCompany(row['id'] as int);
                                  if (context.mounted) changed();
                                  if (ctx.mounted) {
                                    update(() => rows.remove(row));
                                  }
                                } on ApiException catch (e) {
                                  if (context.mounted) {
                                    showAppSnackBar(context, e.message);
                                  }
                                }
                              },
                              child: const Text('Bỏ chặn'))),
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Đóng'))
                  ],
                )));
  } on ApiException catch (e) {
    if (context.mounted) showAppSnackBar(context, e.message);
  }
}
