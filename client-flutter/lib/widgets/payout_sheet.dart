import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import 'app_ui.dart';
import 'sheets.dart';

const _wallets = [
  'MoMo',
  'ZaloPay',
  'Viettel Money',
  'VNPT Money',
  'ShopeePay'
];

/// Chọn cách nhận lương. Trả về cách vừa lưu, hoặc null khi đóng bảng.
Future<PayoutMethod?> editPayout(
    BuildContext context, ApiClient api, PayoutMethod current) async {
  final List<String> banks;
  try {
    banks = await api.getBanks();
  } on ApiException catch (e) {
    if (context.mounted) showAppSnackBar(context, e.message);
    return null;
  }
  if (!context.mounted) return null;
  var kind = current.kind ?? PayoutKind.bank;
  var provider = current.provider;
  var account = current.account;
  var holder = current.holder;
  var saving = false;
  String? error;

  return showSheet<PayoutMethod>(context,
      title: 'Nhận lương qua',
      note: 'Nhà tuyển dụng trả trực tiếp cho bạn. HakiJob không giữ tiền.',
      children: (ctx, update) {
    final bank = kind == PayoutKind.bank;
    Future<void> save() async {
      update(() {
        saving = true;
        error = null;
      });
      try {
        final saved = await api.savePayout(PayoutMethod(
            kind: kind, provider: provider, account: account, holder: holder));
        if (ctx.mounted) Navigator.pop(ctx, saved);
      } on ApiException catch (e) {
        if (ctx.mounted) {
          update(() {
            saving = false;
            error = e.message;
          });
        }
      }
    }

    return [
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final option in PayoutKind.values)
          ChoiceChip(
              label: Text(option.label),
              selected: kind == option,
              onSelected: (_) => update(() {
                    if (kind == option) return;
                    kind = option;
                    // Số tài khoản ngân hàng không dùng lại cho ví, và ngược lại.
                    final back = option == current.kind;
                    provider = back ? current.provider : '';
                    account = back ? current.account : '';
                    error = null;
                  })),
      ]),
      if (kind != PayoutKind.cash) ...[
        const SizedBox(height: 14),
        Autocomplete<String>(
          key: ValueKey('provider-$kind'),
          initialValue: TextEditingValue(text: provider),
          optionsBuilder: (value) {
            final typed = value.text.trim().toLowerCase();
            return (bank ? banks : _wallets).where((name) =>
                name.toLowerCase().contains(typed) &&
                name.toLowerCase() != typed);
          },
          onSelected: (value) => provider = value,
          fieldViewBuilder: (_, controller, focus, submit) => TextField(
              controller: controller,
              focusNode: focus,
              onChanged: (value) => provider = value,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                  labelText: bank ? 'Ngân hàng' : 'Ví điện tử',
                  helperText: bank ? 'Gõ tên rồi chọn trong danh sách' : null,
                  prefixIcon: Icon(bank
                      ? Icons.account_balance_outlined
                      : Icons.account_balance_wallet_outlined))),
        ),
        const SizedBox(height: 10),
        TextFormField(
            key: ValueKey('account-$kind'),
            initialValue: account,
            onChanged: (value) => account = value,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(bank ? 19 : 10)
            ],
            decoration: InputDecoration(
                labelText: bank ? 'Số tài khoản' : 'Số điện thoại ví',
                prefixIcon: Icon(
                    bank ? Icons.credit_card_rounded : Icons.phone_outlined))),
        const SizedBox(height: 10),
        TextFormField(
            key: const ValueKey('holder'),
            initialValue: holder,
            onChanged: (value) => holder = value,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
                labelText: 'Tên chủ tài khoản',
                prefixIcon: Icon(Icons.person_outline_rounded))),
      ],
      if (error != null) ...[
        const SizedBox(height: 10),
        Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
      ],
      const SizedBox(height: 16),
      FilledButton(
          onPressed: saving ? null : save,
          child: Text(saving ? 'Đang lưu…' : 'Lưu')),
    ];
  });
}
