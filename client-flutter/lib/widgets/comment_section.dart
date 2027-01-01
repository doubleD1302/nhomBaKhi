import 'package:flutter/material.dart';

import '../api.dart';
import 'app_ui.dart';
import 'sheets.dart';

const commentFlagReasons = [
  'Đòi tiền hoặc đặt cọc',
  'Quấy rối, xúc phạm',
  'Lộ thông tin cá nhân',
  'Spam hoặc quảng cáo',
  'Thông tin sai sự thật',
];

/// Hỏi đáp dưới tin tuyển dụng: câu hỏi và một cấp trả lời.
class CommentSection extends StatefulWidget {
  const CommentSection(
      {super.key, required this.apiClient, required this.jobId, this.onLoaded});

  final ApiClient apiClient;
  final int jobId;

  /// Gọi một lần, sau khi bình luận đã hiện lên.
  final VoidCallback? onLoaded;

  @override
  State<CommentSection> createState() => _CommentSectionState();
}

class _CommentSectionState extends State<CommentSection> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  List<CommentItem>? _comments;
  CommentItem? _replyTo;
  bool _failed = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load().then((_) {
      if (!mounted || widget.onLoaded == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onLoaded!());
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final comments = await widget.apiClient.getComments(widget.jobId);
      if (mounted) {
        setState(() {
          _comments = comments;
          _failed = false;
        });
      }
    } on ApiException {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Chạy một thao tác rồi tải lại. Lỗi thì báo bằng thanh thông báo.
  Future<bool> _run(Future<void> Function() action, [String? done]) async {
    setState(() => _sending = true);
    try {
      await action();
      await _load();
      if (mounted && done != null) showAppSnackBar(context, done);
      return true;
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message);
      return false;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _send() async {
    final content = _text.text.trim();
    if (content.isEmpty || _sending) return;
    final sent = await _run(() async {
      await widget.apiClient
          .addComment(widget.jobId, content, parentId: _replyTo?.id);
    });
    if (!sent || !mounted) return;
    _text.clear();
    _focus.unfocus();
    setState(() => _replyTo = null);
  }

  void _reply(CommentItem comment) {
    setState(() => _replyTo = comment);
    _focus.requestFocus();
  }

  Future<void> _flag(CommentItem comment) async {
    final reason = await optionSheet<String>(context,
        title: 'Vì sao gắn cờ bình luận này?',
        options: [
          for (final reason in commentFlagReasons) SheetOption(reason, reason)
        ]);
    if (reason == null || !mounted) return;
    await _run(() => widget.apiClient.flagComment(comment.id, reason),
        'Đã gửi quản trị viên kiểm tra.');
  }

  /// Các thao tác ít dùng nằm sau nút ⋯ để mỗi bình luận chỉ còn "Trả lời".
  Future<void> _more(CommentItem comment) async {
    final action = await optionSheet<String>(context,
        title: comment.mine ? 'Bình luận của bạn' : comment.author,
        note: comment.content,
        options: [
          comment.mine
              ? const SheetOption('delete', 'Xóa',
                  icon: Icons.delete_outline_rounded, danger: true)
              : const SheetOption('flag', 'Gắn cờ', icon: Icons.flag_outlined),
        ]);
    if (!mounted) return;
    if (action == 'flag') await _flag(comment);
    if (action == 'delete') {
      await _run(() => widget.apiClient.deleteComment(comment.id),
          'Đã xóa bình luận.');
    }
  }

  Widget _comment(CommentItem comment) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = comment.author.trim();
    return Padding(
      padding:
          EdgeInsets.only(left: comment.parentId == null ? 0 : 34, top: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
            radius: comment.parentId == null ? 16 : 13,
            backgroundColor: comment.fromEmployer
                ? scheme.primary
                : scheme.surfaceContainerHigh,
            foregroundColor:
                comment.fromEmployer ? scheme.onPrimary : scheme.onSurface,
            child: Text(
                name.isEmpty
                    ? '?'
                    : name.split(' ').last.characters.first.toUpperCase(),
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800))),
        const SizedBox(width: 10),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(comment.mine ? 'Bạn' : name,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700)),
                if (comment.fromEmployer)
                  const AppStatusPill(
                      label: 'Người đăng tin',
                      backgroundColor: Color(0xFFE6EEFF),
                      textColor: Color(0xFF1E49E2)),
                Text(timeAgo(comment.createdAt),
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 12)),
              ]),
          const SizedBox(height: 4),
          Text(comment.content,
              style: const TextStyle(fontSize: 14, height: 1.4)),
          TextButton(
              onPressed: _sending ? null : () => _reply(comment),
              style: TextButton.styleFrom(
                  minimumSize: const Size(44, 36),
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerLeft,
                  foregroundColor: scheme.onSurfaceVariant,
                  textStyle: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w600)),
              child: const Text('Trả lời')),
        ])),
        IconButton(
            tooltip: 'Thao tác với bình luận',
            visualDensity: VisualDensity.compact,
            onPressed: _sending ? null : () => _more(comment),
            icon: Icon(Icons.more_horiz_rounded,
                size: 19, color: scheme.onSurfaceVariant)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final comments = _comments;
    final replyTo = _replyTo;
    return Card(
        child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            comments == null || comments.isEmpty
                ? 'Hỏi đáp'
                : 'Hỏi đáp (${comments.length})',
            style: theme.textTheme.titleMedium),
        if (_failed)
          TextButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Chưa tải được, thử lại'))
        else if (comments == null)
          const Padding(
              padding: EdgeInsets.only(top: 14),
              child: LinearProgressIndicator(minHeight: 2))
        else if (comments.isEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                  'Hỏi người đăng về công việc, trang phục, chỗ gửi xe…',
                  style: theme.textTheme.bodySmall))
        else
          for (final comment in comments) _comment(comment),
        const SizedBox(height: 14),
        if (replyTo != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InputChip(
                label: Text('Trả lời ${replyTo.mine ? 'bạn' : replyTo.author}'),
                onDeleted: () => setState(() => _replyTo = null)),
          ),
        TextField(
          controller: _text,
          focusNode: _focus,
          maxLength: 500,
          minLines: 1,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Viết bình luận',
            counterText: '',
            suffixIcon: IconButton(
                tooltip: 'Gửi bình luận',
                onPressed: _sending ? null : _send,
                icon:
                    Icon(Icons.send_rounded, color: theme.colorScheme.primary)),
          ),
        ),
      ]),
    ));
  }
}
