import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ProfilePhoto extends StatefulWidget {
  const ProfilePhoto({super.key, required this.userId, required this.initial});
  final int userId;
  final String initial;
  @override
  State<ProfilePhoto> createState() => _ProfilePhotoState();
}

class _ProfilePhotoState extends State<ProfilePhoto> {
  static const _channel = MethodChannel('hakijob/workspace');
  Uint8List? _photo;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _run('readPhoto');
  }

  Future<void> _run(String action) async {
    if (_busy || widget.userId <= 0) return;
    setState(() => _busy = true);
    try {
      final bytes = await _channel
          .invokeMethod<Uint8List>(action, {'userId': widget.userId});
      if (mounted && (bytes != null || action != 'pickPhoto')) {
        setState(() => _photo = bytes);
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Không thể xử lý ảnh. Hãy thử lại.')));
      }
    } on MissingPluginException {
      if (mounted && action != 'readPhoto') {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Thiết bị chưa hỗ trợ chọn ảnh.')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    final action = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Ảnh đại diện', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text('Chỉ hiện trên thiết bị này',
                  style: Theme.of(ctx).textTheme.bodySmall),
              if (_photo != null)
                Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: CircleAvatar(
                        radius: 54, backgroundImage: MemoryImage(_photo!))),
              ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: Text(_photo == null ? 'Chọn ảnh' : 'Đổi ảnh'),
                  onTap: () => Navigator.pop(ctx, 'pickPhoto')),
              if (_photo != null)
                ListTile(
                    leading: const Icon(Icons.delete_outline),
                    title: const Text('Xóa ảnh'),
                    onTap: () => Navigator.pop(ctx, 'deletePhoto'))
            ])));
    if (action != null && mounted) await _run(action);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
        message: 'Ảnh đại diện',
        child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _busy || widget.userId <= 0 ? null : _edit,
            child: Stack(children: [
              CircleAvatar(
                  radius: 28,
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.primary,
                  foregroundImage: _photo == null ? null : MemoryImage(_photo!),
                  child: _photo == null
                      ? Text(widget.initial,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 19))
                      : null),
              Positioned(
                  right: 0,
                  bottom: 0,
                  child: CircleAvatar(
                      backgroundColor: scheme.primary,
                      radius: 11,
                      child: _busy
                          ? SizedBox.square(
                              dimension: 12,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: scheme.onPrimary))
                          : Icon(Icons.add_a_photo_outlined,
                              size: 13, color: scheme.onPrimary)))
            ])));
  }
}
