import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api.dart';

/// Hỏi máy chủ theo chu kỳ xem có thông báo mới không, rồi báo cho giao diện.
///
/// Chuông đọc [unread]. Khi có thông báo mới tới trong lúc đang mở ứng dụng,
/// [onArrived] được gọi đúng một lần để hiện thanh thông báo.
class NoticeCenter extends ChangeNotifier {
  NoticeCenter(this._api, {this.onArrived, this.onUrgent});

  static const interval = Duration(seconds: 20);

  final ApiClient _api;
  final ValueChanged<NoticeItem>? onArrived;

  /// Gọi một lần khi có cảnh báo gấp mới, ví dụ sắp tới giờ làm.
  final ValueChanged<AlertItem>? onUrgent;
  Timer? _timer;
  bool _closed = false;
  int? _lastSeenId;
  int _ticks = 0;
  Set<String>? _knownUrgent;
  int unread = 0;
  List<AlertItem> alerts = const [];

  void start() {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) {
      refresh();
      // Cảnh báo tính theo phút nên một phút hỏi một lần là đủ.
      if (++_ticks % 3 == 0) refreshAlerts();
    });
    refresh();
    refreshAlerts();
  }

  void pause() => _timer?.cancel();

  Future<void> refresh() async {
    try {
      final (count, latest) = await _api.getUnread();
      if (_closed) return;
      final latestId = latest?.id ?? 0;
      // Lần hỏi đầu chỉ ghi mốc, để không báo lại thư cũ mỗi khi mở ứng dụng.
      final arrived = _lastSeenId != null && latestId > _lastSeenId!;
      if (_lastSeenId == null || arrived) _lastSeenId = latestId;
      if (count != unread) {
        unread = count;
        notifyListeners();
      }
      if (arrived) onArrived?.call(latest!);
    } on ApiException {
      // Mất mạng thì giữ số cũ, chu kỳ sau hỏi lại.
    }
  }

  Future<void> refreshAlerts() async {
    try {
      final next = await _api.getAlerts();
      if (_closed) return;
      String key(AlertItem alert) => '${alert.type}|${alert.body}';
      final urgent = next.where((alert) => alert.urgent).toList();
      final fresh = _knownUrgent == null
          ? null
          : urgent
              .where((alert) => !_knownUrgent!.contains(key(alert)))
              .firstOrNull;
      _knownUrgent = urgent.map(key).toSet();
      if (alerts.isNotEmpty || next.isNotEmpty) {
        alerts = next;
        notifyListeners();
      }
      if (fresh != null) onUrgent?.call(fresh);
    } on ApiException {
      // Mất mạng thì giữ cảnh báo cũ, lần sau hỏi lại.
    }
  }

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    super.dispose();
  }
}
