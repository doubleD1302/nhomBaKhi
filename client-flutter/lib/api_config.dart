import 'package:flutter/foundation.dart';

const edition = String.fromEnvironment('HAKI_EDITION', defaultValue: 'all');
const demoBuild = bool.fromEnvironment('HAKI_DEMO');
const cloudUsb = bool.fromEnvironment('HAKI_CLOUD_USB');
const onlineBuild = bool.fromEnvironment('HAKI_ONLINE');
const emailRecovery =
    bool.fromEnvironment('HAKI_EMAIL_RECOVERY', defaultValue: true);
const cloudUsbUrl = 'http://127.0.0.1:3310/api';
const apiBaseUrl = cloudUsb
    ? cloudUsbUrl
    : demoBuild
        ? 'http://127.0.0.1:3000/api'
        : String.fromEnvironment('API_BASE_URL',
            defaultValue: kDebugMode ? 'http://10.0.2.2:3000/api' : '');

String checkedServer(String value, {required bool demo, bool usb = false}) {
  final uri = Uri.tryParse(value);
  final allowed = usb
      ? !demo && value == cloudUsbUrl
      : demo
          ? value == 'http://127.0.0.1:3000/api'
          : uri?.scheme == 'https';
  if (uri == null ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      uri.path != '/api' ||
      !allowed) {
    throw StateError('Thiếu máy chủ HakiJob hợp lệ.');
  }
  return value;
}
