import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nhomxx_student_jobs/api.dart';
import 'package:nhomxx_student_jobs/main.dart';
import 'package:nhomxx_student_jobs/theme/app_theme.dart';
import 'package:nhomxx_student_jobs/screens/about_page.dart';
import 'package:nhomxx_student_jobs/screens/auth_page.dart';
import 'package:nhomxx_student_jobs/screens/home_page.dart';
import 'package:nhomxx_student_jobs/screens/jobs_page.dart';
import 'package:nhomxx_student_jobs/screens/profile_page.dart';
import 'package:nhomxx_student_jobs/state/student_store.dart';

class InMemoryTokenStorage implements TokenStorage {
  String? value;

  @override
  Future<String?> readToken() async => value;

  @override
  Future<void> writeToken(String token) async {
    value = token;
  }

  @override
  Future<void> deleteToken() async {
    value = null;
  }
}

http.Response jsonResponse(Object data, [int statusCode = 200]) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(data)),
    statusCode,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ApiClient stores JWT in TokenStorage instead of SharedPreferences',
      () async {
    final tokenStorage = InMemoryTokenStorage();
    final mockHttp = MockClient((request) async {
      if (request.url.path.endsWith('/auth/login')) {
        return jsonResponse({
          'token': 'jwt-secret-token',
          'user': {
            'id': 1,
            'email': 'sv@nhombakhi.edu.vn',
            'fullName': 'Hà Gia Bảo',
            'role': 'SINH_VIEN',
          },
        });
      }
      return jsonResponse({}, 404);
    });

    final client = ApiClient(client: mockHttp, tokenStorage: tokenStorage);
    await client.login('sv@nhombakhi.edu.vn', 'MatKhau123');

    expect(tokenStorage.value, 'jwt-secret-token');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('auth_token'), isNull);

    final restoredClient =
        ApiClient(client: mockHttp, tokenStorage: tokenStorage);
    expect(await restoredClient.restoreSession(), isTrue);
    expect(restoredClient.token, 'jwt-secret-token');
  });

  testWidgets('AuthPage validates empty email and short password',
      (tester) async {
    final client = ApiClient(
      client: MockClient((_) async => http.Response('{}', 200)),
      tokenStorage: InMemoryTokenStorage(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AuthPage(
          apiClient: client,
          onAuthenticated: () {},
        ),
      ),
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pump();

    expect(find.text('Vui lòng nhập email'), findsOneWidget);
    expect(find.text('Vui lòng nhập mật khẩu'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'sv@nhombakhi.edu.vn',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mật khẩu'),
      '123',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pump();

    expect(find.text('Mật khẩu phải có ít nhất 8 ký tự'), findsOneWidget);
  });

  testWidgets(
      'JobsPage renders ListView.builder and sends schedule=true filter',
      (tester) async {
    final seenQueries = <Map<String, String>>[];
    final mockHttp = MockClient((request) async {
      if (request.url.path.endsWith('/jobs/categories')) {
        return jsonResponse([
          {'id': 1, 'name': 'Phục vụ'},
        ]);
      }
      if (request.url.path.endsWith('/jobs')) {
        seenQueries.add(request.url.queryParameters);
        return jsonResponse([
          {
            'id': 10,
            'title': 'Pha chế Quận 1',
            'description': 'Làm theo ca',
            'location': 'Quận 1',
            'latitude': 10.77,
            'longitude': 106.70,
            'hourlyWage': 35000,
            'headcount': 2,
            'category': 'Phục vụ',
            'company': 'Highlands',
            'verified': true,
          },
        ]);
      }
      return jsonResponse({}, 404);
    });

    final client = ApiClient(
      client: mockHttp,
      tokenStorage: InMemoryTokenStorage(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: JobsPage(apiClient: client)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pha chế Quận 1'), findsOneWidget);
    expect(find.text('35.000 đ/giờ'), findsOneWidget);

    await tester.tap(find.text('Phù hợp lịch rảnh'));
    await tester.pumpAndSettle();

    expect(seenQueries.last['schedule'], 'true');
  });

  testWidgets(
      'ProfilePage confirms availability deletion and supports Undo via SnackBar',
      (tester) async {
    var currentAvailability = <Map<String, dynamic>>[
      {'dayOfWeek': 2, 'startTime': '08:00:00', 'endTime': '12:00:00'},
    ];
    final savedPayloads = <List<dynamic>>[];

    final mockHttp = MockClient((request) async {
      if (request.url.path.endsWith('/students/profile')) {
        return jsonResponse({
          'fullName': 'Hà Gia Bảo',
          'phone': '0981000001',
          'school': 'ĐH KHTN',
          'major': 'CNTT',
          'studyYear': 3,
          'skills': 'Flutter',
          'bio': 'Sinh viên năm 3',
        });
      }
      if (request.url.path.endsWith('/students/availability') &&
          request.method == 'GET') {
        return jsonResponse({'availability': currentAvailability});
      }
      if (request.url.path.endsWith('/students/availability') &&
          request.method == 'PUT') {
        final decoded = jsonDecode(request.body) as Map<String, dynamic>;
        final next = decoded['availability'] as List<dynamic>;
        savedPayloads.add(next);
        currentAvailability = next.cast<Map<String, dynamic>>().toList();
        return jsonResponse({'message': 'Đã cập nhật khung giờ rảnh'});
      }
      return jsonResponse({}, 404);
    });

    final client = ApiClient(
      client: mockHttp,
      tokenStorage: InMemoryTokenStorage(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfilePage(apiClient: client)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Thứ 3'), findsOneWidget);
    expect(find.text('08:00 – 12:00'), findsOneWidget);

    final deleteButton = find.byTooltip('Xóa khung giờ');
    await tester.ensureVisible(deleteButton);
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();

    expect(find.text('Xác nhận xóa khung giờ'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
    await tester.pumpAndSettle();

    expect(find.text('Thứ 3'), findsNothing);
    expect(savedPayloads.length, 1);
    expect(savedPayloads.first, isEmpty);

    expect(find.text('Hoàn tác'), findsOneWidget);
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();

    expect(find.text('Thứ 3'), findsOneWidget);
    expect(savedPayloads.length, 2);
    expect(savedPayloads.last.length, 1);
    expect(savedPayloads.last.first['startTime'], '08:00');
  });

  testWidgets('JobsPage shows network error and retry button offline',
      (tester) async {
    final mockHttp = MockClient((_) async {
      throw const SocketException('No internet');
    });

    final client = ApiClient(
      client: mockHttp,
      tokenStorage: InMemoryTokenStorage(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: JobsPage(apiClient: client)),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Không thể kết nối máy chủ. Kiểm tra Wi-Fi/mạng và thử lại.'),
      findsOneWidget,
    );
    expect(find.text('Thử lại'), findsOneWidget);
  });

  testWidgets(
      'HomePage syncs NavigationDrawer, dark mode toggle, and About named route',
      (tester) async {
    final mockHttp = MockClient((request) async {
      if (request.url.path.endsWith('/jobs/categories')) {
        return jsonResponse([]);
      }
      if (request.url.path.endsWith('/jobs')) return jsonResponse([]);
      if (request.url.path.endsWith('/students/applications')) {
        return jsonResponse([]);
      }
      if (request.url.path.endsWith('/shifts')) return jsonResponse([]);
      if (request.url.path.endsWith('/students/my-shifts')) {
        return jsonResponse([]);
      }
      if (request.url.path.endsWith('/students/payroll')) {
        return jsonResponse([]);
      }
      if (request.url.path.endsWith('/students/profile')) {
        return jsonResponse({
          'fullName': 'Hà Gia Bảo',
          'phone': '0981000001',
          'school': 'ĐH KHTN',
          'major': 'CNTT',
          'studyYear': 3,
          'skills': 'Flutter',
          'bio': '',
        });
      }
      if (request.url.path.endsWith('/students/availability')) {
        return jsonResponse({'availability': []});
      }
      return jsonResponse({}, 404);
    });

    final client = ApiClient(
      client: mockHttp,
      tokenStorage: InMemoryTokenStorage(),
    );
    final store = StudentStore();

    await tester.pumpWidget(
      ListenableBuilder(
        listenable: store,
        builder: (_, __) => MaterialApp(
          themeMode: store.themeMode,
          routes: {
            AboutPage.routeName: (_) => AboutPage(apiClient: client),
          },
          home: HomePage(
            apiClient: client,
            store: store,
            onLogout: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Tùy chọn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chế độ tối'));
    await tester.pumpAndSettle();
    expect(store.isDarkMode, isTrue);

    await tester.tap(find.byTooltip('Tùy chọn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Giới thiệu ứng dụng'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nhóm Bá Khí · Đề tài 25'), findsOneWidget);
  });

  testWidgets('StudentJobsApp builds cleanly with Store', (tester) async {
    final tokenStorage = InMemoryTokenStorage();
    final client = ApiClient(
      client: MockClient((_) async => jsonResponse({})),
      tokenStorage: tokenStorage,
    );
    final store = StudentStore();

    await tester.pumpWidget(StudentJobsApp(apiClient: client, store: store));
    await tester.pumpAndSettle();

    expect(find.text('HakiJob'), findsOneWidget);
    expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).title, 'HakiJob');
  });

  testWidgets(
      'Area and wage filters apply together and reset on a small screen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final requests = <Map<String, String>>[];
    final client = ApiClient(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/jobs')) {
          requests.add(request.url.queryParameters);
        }
        return jsonResponse([]);
      }),
      tokenStorage: InMemoryTokenStorage(),
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: JobsPage(apiClient: client)),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bộ lọc'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Khu vực'), 'Quận 3');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Lương tối thiểu'), '32000');
    await tester.tap(find.text('Áp dụng'));
    await tester.pumpAndSettle();
    expect(requests.last, {'area': 'Quận 3', 'minWage': '32000'});
    await tester.tap(find.text('Đặt lại'));
    await tester.pumpAndSettle();
    expect(requests.last, isEmpty);
  });

  testWidgets('All five tabs fit a small phone with dark theme and long data',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final job = {
      'id': 8,
      'jobId': 8,
      'title': 'Nhân viên phục vụ cửa hàng bánh ngọt vào cuối tuần',
      'company': 'Công ty cổ phần dịch vụ tuyển dụng Thành phố Hồ Chí Minh',
      'location': '123 Đường Nguyễn Thị Minh Khai, Quận 1, TP.HCM',
      'workDate': '2026-12-24',
      'startTime': '08:00',
      'endTime': '12:00',
      'hourlyWage': 30000,
      'status': 'DA_DUYET',
      'timeRecordStatus': 'CAN_DUYET_THU_CONG',
      'totalAmount': 123456789,
      'totalHours': 80,
      'period': '2026-12',
      'verified': true,
    };
    final client = ApiClient(
      client: MockClient((req) async {
        final path = req.url.path;
        if (path.endsWith('/students/profile')) {
          return jsonResponse({'studyYear': 3});
        }
        if (path.endsWith('/students/availability')) {
          return jsonResponse({'availability': []});
        }
        if (path.endsWith('/jobs/categories')) {
          return jsonResponse([
            {'id': 1, 'name': 'Dịch vụ'}
          ]);
        }
        if (path.endsWith('/jobs/8')) return jsonResponse(job);
        return jsonResponse([job]);
      }),
      tokenStorage: InMemoryTokenStorage(),
    );
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: HomePage(apiClient: client, onLogout: () async {})));
    await tester.pumpAndSettle();
    expect(find.text('HakiJob'), findsOneWidget);
    await tester.scrollUntilVisible(find.text(job['title'] as String), 160,
        scrollable: find
            .descendant(
                of: find.byType(JobsPage), matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(job['title'] as String).hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Đã xác minh'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    for (final label in [
      'Ứng tuyển',
      'Ca làm',
      'Lịch ca của tôi',
      'Lương',
      'Hồ sơ'
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
    }
    expect(find.text('Thông tin sinh viên'), findsOneWidget);
  });

  testWidgets(
      'Saving a focused API field closes the dialog and preserves the URL',
      (tester) async {
    final client = ApiClient(
      client: MockClient((_) async => jsonResponse({})),
      tokenStorage: InMemoryTokenStorage(),
    );
    await tester.pumpWidget(StudentJobsApp(apiClient: client));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cấu hình API'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'API Base URL'),
        'http://10.0.2.2:3000/api/');
    await tester.tap(find.widgetWithText(FilledButton, 'Lưu'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(client.effectiveBaseUrl, 'http://10.0.2.2:3000/api');
    expect(tester.takeException(), isNull);
  });
}
