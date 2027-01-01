import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api.dart';
import '../api_config.dart';
import '../widgets/app_ui.dart';
import '../widgets/sheets.dart';
import '../widgets/task_bar.dart';

Future<void> openPolicy(
    BuildContext context, ApiClient api, String path) async {
  final url = Uri.parse(api.effectiveBaseUrl).resolve(path).toString();
  try {
    await const MethodChannel('hakijob/workspace')
        .invokeMethod<void>('policy', {'url': url});
  } catch (_) {
    if (!context.mounted) return;
    showSheet<void>(context,
        title: 'Mở trong trình duyệt',
        children: (_, __) => [SelectableText(url)]);
  }
}

const List<Destination> accountDestinations = [
  ('Đăng nhập', Icons.login_rounded, Icons.login_rounded),
  ('Đăng ký', Icons.person_add_alt_outlined, Icons.person_add_alt_1_rounded),
  if (!cloudUsb && emailRecovery)
    ('Quên mật khẩu', Icons.lock_reset_rounded, Icons.lock_reset_rounded),
];

class RecoveryPage extends StatefulWidget {
  const RecoveryPage(
      {super.key,
      required this.api,
      required this.email,
      required this.onSelect});
  final ValueChanged<int> onSelect;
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
      bottomNavigationBar: TaskBar(
          items: accountDestinations,
          selected: 2,
          onSelect: busy
              ? null
              : (i) {
                  if (i != 2) {
                    Navigator.pop(context);
                    widget.onSelect(i);
                  }
                }),
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(22), children: [
        Icon(Icons.lock_reset_rounded,
            size: 44, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 20),
        Text(sent
            ? (demoBuild
                ? 'Xem mã trên cửa sổ máy chủ thử nghiệm. Mã có hiệu lực trong 10 phút.'
                : 'Kiểm tra email. Mã có hiệu lực trong 10 phút.')
            : 'Nhập email để nhận mã.'),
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

/// Đổi mật khẩu khi đang đăng nhập. Trả về true khi đã đổi xong.
Future<bool> changePassword(BuildContext context, ApiClient api) async {
  var current = '';
  var next = '';
  var busy = false;
  String? error;
  return await showSheet<bool>(context,
          title: 'Đổi mật khẩu',
          note: 'Các thiết bị khác sẽ bị đăng xuất.', children: (ctx, update) {
        Future<void> submit() async {
          if (next.length < 8) {
            return update(() => error = 'Mật khẩu mới cần ít nhất 8 ký tự');
          }
          update(() {
            busy = true;
            error = null;
          });
          try {
            await api.changePassword(current, next);
            if (ctx.mounted) Navigator.pop(ctx, true);
          } on ApiException catch (e) {
            if (ctx.mounted) {
              update(() {
                busy = false;
                error = e.message;
              });
            }
          }
        }

        return [
          TextField(
              obscureText: true,
              onChanged: (value) => current = value,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.password],
              decoration:
                  const InputDecoration(labelText: 'Mật khẩu hiện tại')),
          const SizedBox(height: 10),
          TextField(
              obscureText: true,
              onChanged: (value) => next = value,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(
                  labelText: 'Mật khẩu mới', helperText: 'Tối thiểu 8 ký tự')),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(error!,
                style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
          ],
          const SizedBox(height: 14),
          FilledButton(
              onPressed: busy ? null : submit,
              child: Text(busy ? 'Đang đổi…' : 'Đổi mật khẩu')),
        ];
      }) ??
      false;
}

Future<void> manageBlocked(
    BuildContext context, ApiClient api, VoidCallback changed) async {
  try {
    final rows = await api.blockedCompanies();
    if (!context.mounted) return;
    await showSheet<void>(context,
        title: 'Nhà tuyển dụng đã chặn',
        note: rows.isEmpty ? 'Bạn chưa chặn nhà tuyển dụng nào.' : null,
        children: (ctx, update) => [
              for (final row in rows)
                Row(children: [
                  Expanded(child: Text(row['company'].toString())),
                  TextButton(
                      onPressed: () async {
                        try {
                          await api.unblockCompany(row['id'] as int);
                          if (context.mounted) changed();
                          if (ctx.mounted) update(() => rows.remove(row));
                        } on ApiException catch (e) {
                          if (context.mounted) {
                            showAppSnackBar(context, e.message);
                          }
                        }
                      },
                      child: const Text('Bỏ chặn')),
                ]),
            ]);
  } on ApiException catch (e) {
    if (context.mounted) showAppSnackBar(context, e.message);
  }
}
