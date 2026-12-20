import 'package:flutter_test/flutter_test.dart';
import 'package:nhomxx_student_jobs/api_config.dart';

void main() {
  test('The cloud USB edition is isolated from demo and HTTPS builds', () {
    expect(checkedServer(cloudUsbUrl, demo: false, usb: true), cloudUsbUrl);
    expect(() => checkedServer(cloudUsbUrl, demo: false), throwsStateError);
    expect(() => checkedServer(cloudUsbUrl, demo: true, usb: true),
        throwsStateError);
    for (final url in [
      'http://127.0.0.1:3000/api',
      'https://jobs.example.org/api'
    ]) {
      expect(
          () => checkedServer(url, demo: false, usb: true), throwsStateError);
    }
  });
  test('The signed production build only accepts a fixed HTTPS API', () {
    const server = 'https://jobs.example.org/api';
    expect(checkedServer(server, demo: false), server);
    for (final value in [
      '',
      'http://jobs.example.org/api',
      'https://user@jobs.example.org/api',
      'https://jobs.example.org/api?debug=1',
      'https://jobs.example.org/api#test',
      'https://jobs.example.org/private',
    ]) {
      expect(() => checkedServer(value, demo: false), throwsStateError);
    }
  });

  test('The demo cannot be redirected to another host', () {
    const local = 'http://127.0.0.1:3000/api';
    expect(checkedServer(local, demo: true), local);
    expect(() => checkedServer('https://jobs.example.org/api', demo: true),
        throwsStateError);
  });
}
