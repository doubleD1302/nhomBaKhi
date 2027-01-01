import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nhomxx_student_jobs/api.dart';
import 'package:nhomxx_student_jobs/main.dart';
import 'package:nhomxx_student_jobs/widgets/task_bar.dart';
import 'package:nhomxx_student_jobs/widgets/loading_view.dart';
import 'package:nhomxx_student_jobs/widgets/app_ui.dart' show validatePhone;
import 'package:nhomxx_student_jobs/widgets/week_calendar.dart';
import 'package:nhomxx_student_jobs/widgets/profile_photo.dart';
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
      if (request.url.path.endsWith('/auth/login') ||
          request.url.path.endsWith('/auth/me')) {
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

  for (final role in [AccountRole.student, AccountRole.employer]) {
    testWidgets('Register and sign in as ${role.code} on a small phone',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final calls = <String>[];
      final client = ApiClient(
        client: MockClient((req) async {
          final payload = jsonDecode(req.body) as Map;
          calls.add(req.url.path);
          if (req.url.path.endsWith('/register')) {
            expect(payload['role'], role.code);
          } else {
            expect(payload.containsKey('role'), isFalse);
          }
          return jsonResponse({
            'token': 'sample-token',
            'user': {
              'id': 5,
              'email': payload['email'],
              'fullName': 'An',
              'role': role.code
            }
          });
        }),
        tokenStorage: InMemoryTokenStorage(),
      );
      var signedIn = false;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home:
            AuthPage(apiClient: client, onAuthenticated: () => signedIn = true),
      ));
      final register = find.text('Đăng ký');
      await tester.ensureVisible(register);
      await tester.tap(register);
      await tester.pumpAndSettle();
      expect(find.text('Quản trị viên'), findsNothing);
      expect(find.text('Sinh viên'), findsOneWidget);
      final employer = find.text('Nhà tuyển dụng');
      expect(employer, findsOneWidget);
      if (role == AccountRole.employer) {
        await tester.ensureVisible(employer);
        await tester.tap(employer);
        await tester.pumpAndSettle();
        expect(find.text('Họ tên người đại diện'), findsOneWidget);
      }
      for (final (index, text)
          in ['An', '0900000000', 'an@example.test', 'Sample123'].indexed) {
        await tester.enterText(find.byType(TextFormField).at(index), text);
      }
      final submit = find.widgetWithText(FilledButton, 'Tạo tài khoản');
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(calls, ['/api/auth/register', '/api/auth/login']);
      expect(signedIn, isTrue);
      expect(client.currentUser?.role, role);
    });
  }

  test('Admin registration and unknown login roles are rejected', () async {
    final storage = InMemoryTokenStorage();
    final client = ApiClient(
      client: MockClient((req) async {
        expect(req.url.path, endsWith('/login'));
        return jsonResponse({
          'token': 'invalid',
          'user': {'role': 'OTHER'}
        });
      }),
      tokenStorage: storage,
    );
    await expectLater(
        client.register(
            email: 'an@example.test',
            password: 'Sample123',
            fullName: 'An',
            role: AccountRole.admin),
        throwsA(isA<ApiException>()));
    await expectLater(client.login('an@example.test', 'Sample123'),
        throwsA(isA<ApiException>()));
    expect(storage.value, isNull);
  });

  for (final role in [AccountRole.employer, AccountRole.admin]) {
    testWidgets('Restore ${role.code} from server and end the shared session',
        (tester) async {
      const channel = MethodChannel('hakijob/workspace');
      final messenger = tester.binding.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return role == AccountRole.admin ? 'expired' : 'logout';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      SharedPreferences.setMockInitialValues({
        'auth_user': jsonEncode({'role': 'SINH_VIEN'}),
        'custom_api_url': 'http://10.0.2.2:3000/api',
      });
      final storage = InMemoryTokenStorage()..value = 'example';
      final client = ApiClient(
        tokenStorage: storage,
        client: MockClient((req) async {
          expect(req.url.path, '/api/auth/me');
          expect(req.headers['Authorization'], 'Bearer example');
          return jsonResponse({
            'user': {
              'role': role.code,
              'id': 4,
              'email': 'demo@example.test',
              'fullName': 'An'
            }
          });
        }),
      );
      await tester.pumpWidget(StudentJobsApp(apiClient: client));
      await tester.pumpAndSettle();
      expect(calls.single.method, 'open');
      expect(calls.single.arguments['role'], role.code);
      expect(calls.single.arguments['baseUrl'], 'http://10.0.2.2:3000/api');
      expect(storage.value, isNull);
      expect(find.byType(AuthPage), findsOneWidget);
      expect(find.byType(HomePage), findsNothing);
      if (role == AccountRole.admin) {
        expect(
            find.textContaining('Phiên đăng nhập đã hết hạn'), findsOneWidget);
      }
    });
  }

  testWidgets('A rejected session never opens a privileged screen',
      (tester) async {
    final storage = InMemoryTokenStorage()..value = 'expired';
    final client = ApiClient(
        tokenStorage: storage,
        client: MockClient((req) async => jsonResponse({}, 401)));
    await tester.pumpWidget(StudentJobsApp(apiClient: client));
    await tester.pumpAndSettle();
    expect(storage.value, isNull);
    expect(find.byType(AuthPage), findsOneWidget);
    expect(find.textContaining('Phiên đăng nhập đã hết hạn'), findsOneWidget);
  });

  test('Changing API servers ends the old login before another request',
      () async {
    final storage = InMemoryTokenStorage();
    final client = ApiClient(
        tokenStorage: storage,
        client: MockClient((req) async => jsonResponse({
              'user': {'role': 'SINH_VIEN'},
              'token': 'test-session'
            })));
    await client.login('test@example.test', 'Sample123');
    await client.setCustomBaseUrl('http://localhost:3000/api');
    expect(client.currentUser, isNull);
    expect(storage.value, isNull);
  });

  testWidgets('Account task bar stays available on small screens and recovery',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final client = ApiClient(
      client: MockClient((_) async => jsonResponse({})),
      tokenStorage: InMemoryTokenStorage(),
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: AuthPage(apiClient: client, onAuthenticated: () {}),
    ));
    await tester.tap(find.text('Quên mật khẩu'));
    await tester.pumpAndSettle();
    expect(find.text('Đặt lại mật khẩu'), findsOneWidget);
    expect(tester.getBottomLeft(find.byType(TaskBar)).dy, 640);
    await tester.tap(find.text('Đăng ký'));
    await tester.pumpAndSettle();
    expect(find.text('Sinh viên'), findsOneWidget);
    await tester.tap(find.descendant(
        of: find.byType(TaskBar), matching: find.text('Đăng nhập')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Đăng nhập'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Login opens keyboard on email and Next focuses password',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: AuthPage(
            apiClient: ApiClient(tokenStorage: InMemoryTokenStorage()),
            onAuthenticated: () {})));
    await tester.pumpAndSettle();
    final fields = find.byType(EditableText);
    expect(
        tester.widget<EditableText>(fields.first).focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(fields.last).focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Week spans New Year and filters shifts in time order',
      (tester) async {
    var monday = mondayOf(DateTime.utc(2027, 1, 3));
    expect(dayKey(monday), '2026-12-28');
    String? selected;
    final slots = [
      for (final (date, start) in [
        ('2027-01-04', '07:00'),
        ('2027-01-03', '10:30'),
        ('2026-12-28', '09:00'),
        ('2027-01-03', '09:00')
      ])
        MyShiftItem.fromJson({
          'workDate': date,
          'startTime': start,
          'endTime': '11:00',
          'title': '$date $start'
        })
    ]..sort(compareSlots);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StatefulBuilder(
                builder: (context, update) => WeekCalendar<MyShiftItem>(
                      monday: monday,
                      selected: selected,
                      items: slots,
                      refresh: () async {},
                      empty: 'Trống',
                      itemBuilder: (s) => Text(s.title),
                      onChange: (date, filter) => update(() {
                        monday = date;
                        selected = filter;
                      }),
                    )))));
    expect(find.textContaining('3 ca  ·  4 giờ 30 phút'), findsOneWidget);
    expect(find.text('2027-01-04 07:00'), findsNothing);
    expect(tester.getTopLeft(find.text('2027-01-03 09:00')).dy,
        lessThan(tester.getTopLeft(find.text('2027-01-03 10:30')).dy));
    await tester.tap(find.byKey(const ValueKey('2027-01-03')));
    await tester.pumpAndSettle();
    expect(find.text('2026-12-28 09:00'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('2027-01-02')));
    await tester.pumpAndSettle();
    expect(find.text('Trống'), findsOneWidget);
    await tester.tap(find.text('Cả tuần'));
    await tester.pumpAndSettle();
    expect(find.text('2026-12-28 09:00'), findsOneWidget);
    await tester.tap(find.byTooltip('Tuần sau'));
    await tester.pumpAndSettle();
    expect(find.text('2027-01-04 07:00'), findsOneWidget);
    expect(find.text('2027-01-03 09:00'), findsNothing);
  });

  testWidgets(
      'Profile picture survives cancellation, resets per user and can be removed',
      (tester) async {
    const channel = MethodChannel('hakijob/workspace');
    final messenger = tester.binding.defaultBinaryMessenger;
    final data = File('assets/images/career.png').readAsBytesSync();
    final saved = <int, Uint8List>{};
    messenger.setMockMethodCallHandler(channel, (call) async {
      final user = call.arguments['userId'] as int;
      if (call.method == 'pickPhoto') {
        if (saved.containsKey(user)) return null;
        saved[user] = data;
      }
      if (call.method == 'deletePhoto') saved.remove(user);
      return saved[user];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Future<void> profile(int user) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: ProfilePhoto(
                  key: ValueKey(user), userId: user, initial: 'A'))));
      await tester.pumpAndSettle();
    }

    Future<void> action(String label) async {
      await tester.tap(find.byType(ProfilePhoto));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await profile(8);
    await action('Chọn ảnh');
    expect(find.text('A'), findsNothing);
    await action('Đổi ảnh');
    expect(find.text('A'), findsNothing);
    await profile(9);
    expect(find.text('A'), findsOneWidget);
    await profile(8);
    expect(find.text('A'), findsNothing);
    await action('Xóa ảnh');
    expect(find.text('A'), findsOneWidget);
    expect(saved, isEmpty);
  });

  test('Optional phone accepts only a complete local or international number',
      () {
    for (final value in ['', '0901234567', '+84901234567']) {
      expect(validatePhone(value), isNull);
    }
    for (final value in [
      '9',
      '++840901234567',
      '1234567890123456',
      'abc0987654321'
    ]) {
      expect(validatePhone(value), isNotNull);
    }
  });

  testWidgets('Loading respects small screens and reduced motion',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(300, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(body: HakiLoading()))));
    await tester.pumpAndSettle();
    expect(find.text('HakiJob'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home waits for individual tabs before fetching their data',
      (tester) async {
    final requests = <String>[];
    final client = ApiClient(
        tokenStorage: InMemoryTokenStorage(),
        client: MockClient((req) async {
          requests.add(req.url.path);
          return jsonResponse([]);
        }));
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: HomePage(apiClient: client, onLogout: () async {})));
    await tester.pumpAndSettle();
    // Tin, việc gợi ý, nhóm việc, ca của tôi, số chưa đọc và cảnh báo.
    expect(requests.length, 6, reason: requests.toString());
    expect(
        requests.any((path) => path.endsWith('/students/my-shifts')), isTrue);
    expect(requests.any((path) => path.endsWith('/shifts')), isFalse);
    await tester.tap(find.text('Ca làm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ca đang mở'));
    await tester.pumpAndSettle();
    expect(requests.where((path) => path.endsWith('/shifts')).length, 1);
    await tester.tap(find.text('Lương'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Việc làm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lương'));
    await tester.pumpAndSettle();
    expect(requests.where((path) => path.endsWith('/payroll')).length, 1);
    expect(requests.any((path) => path.endsWith('/profile')), isFalse);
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

  for (final (width, scale) in [(320.0, 1.0), (360.0, 1.4), (430.0, 1.0)]) {
    testWidgets('All job filters fit at $width dp, text scale $scale',
        (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const names = [
        'Phục vụ',
        'Bán hàng',
        'Giao hàng',
        'Gia sư',
        'Văn phòng',
        'Hỗ trợ sự kiện và chăm sóc khách hàng',
      ];
      final requests = <Map<String, String>>[];
      final client = ApiClient(
        tokenStorage: InMemoryTokenStorage(),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/jobs/categories')) {
            return jsonResponse([
              for (final (i, name) in names.indexed) {'id': i + 1, 'name': name}
            ]);
          }
          requests.add(request.url.queryParameters);
          return jsonResponse([]);
        }),
      );
      await tester.pumpWidget(MaterialApp(
        theme: scale > 1 ? AppTheme.dark() : AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
              size: Size(width, 740), textScaler: TextScaler.linear(scale)),
          child: Scaffold(body: JobsPage(apiClient: client)),
        ),
      ));
      await tester.pumpAndSettle();
      void fits(String label) {
        final target = find.text(label);
        expect(target, findsOneWidget);
        final box = tester.getRect(target);
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(width));
      }

      // Nhóm việc nằm trong bảng trượt, trên trang chỉ còn ba lựa chọn.
      for (final label in ['Lịch rảnh', 'Đã lưu', 'Nhóm việc ▾']) {
        fits(label);
      }
      await tester.tap(find.text('Nhóm việc ▾'));
      await tester.pumpAndSettle();
      for (final label in ['Tất cả', ...names]) {
        fits(label);
      }
      await tester.ensureVisible(find.text(names.last));
      await tester.tap(find.text(names.last));
      await tester.pumpAndSettle();
      expect(requests.last['category'], '6');
      fits('${names.last} ▾');
      await tester.tap(find.text('${names.last} ▾'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tất cả'));
      await tester.pumpAndSettle();
      expect(requests.last.containsKey('category'), isFalse);
      expect(tester.takeException(), isNull);
    });
  }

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

    await tester.enterText(find.byType(TextField), 'không khớp');
    await tester.pumpAndSettle();
    expect(find.text('Chưa có tin phù hợp'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'highLANDS');
    await tester.pumpAndSettle();
    expect(find.text('Pha chế Quận 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Xóa từ khóa'));
    await tester.pumpAndSettle();
    expect(seenQueries, hasLength(1));
    await tester.tap(find.text('Lịch rảnh'));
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
      if (request.url.path.endsWith('/students/payout')) {
        return jsonResponse({'method': 'TIEN_MAT'});
      }
      if (request.url.path.endsWith('/jobs/categories')) {
        return jsonResponse([]);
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

    expect(find.text('Xóa khung giờ này?'), findsOneWidget);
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
    await tester.tap(find.text('Hồ sơ'));
    await tester.pumpAndSettle();
    expect(find.text('Hồ sơ cá nhân'), findsOneWidget);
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
    await tester.tap(find.byTooltip('Bộ lọc'));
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

  testWidgets(
      'Next shift opens the personal schedule after browsing open shifts',
      (tester) async {
    final client = ApiClient(
      client: MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/my-shifts')) {
          return jsonResponse([
            for (final (day, title) in [
              ('2000-01-01', 'Ca đã qua'),
              ('2099-03-02', 'Ca sau'),
              ('2099-03-01', 'Ca sớm nhất')
            ])
              {
                'workDate': day,
                'startTime': '08:00:00',
                'endTime': '11:00:00',
                'title': title
              },
          ]);
        }
        if (path.endsWith('/profile')) return jsonResponse({});
        if (path.endsWith('/availability')) {
          return jsonResponse({'availability': []});
        }
        return jsonResponse([]);
      }),
      tokenStorage: InMemoryTokenStorage(),
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: HomePage(apiClient: client, onLogout: () async {}),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ca sớm nhất'), findsOneWidget);
    await tester.tap(find.text('Ca làm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ca đang mở'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Việc làm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ca tiếp theo'));
    await tester.pumpAndSettle();
    expect(find.text('Ca sớm nhất').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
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
    final listing = find.descendant(
        of: find.byType(Card), matching: find.text(job['title'] as String));
    await tester.scrollUntilVisible(listing, 160,
        scrollable: find
            .descendant(
                of: find.byType(JobsPage), matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
    await tester.tap(listing.hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Đã xác minh'), findsOneWidget);
    expect(tester.getBottomLeft(find.byType(TaskBar)).dy, 640);
    await tester.tap(find.text('Lương'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Thu nhập tháng'), findsOneWidget);
    expect(find.text('Chi tiết việc làm'), findsNothing);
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
    expect(find.text('Lưu hồ sơ'), findsNothing);
    await tester.tap(find.byTooltip('Sửa hồ sơ'));
    await tester.pumpAndSettle();
    expect(find.text('Lưu hồ sơ'), findsOneWidget);
    await tester.ensureVisible(find.text('Hủy'));
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(find.text('Lưu hồ sơ'), findsNothing);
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
    expect(find.byType(BottomSheet), findsNothing);
    expect(client.effectiveBaseUrl, 'http://10.0.2.2:3000/api');
    expect(tester.takeException(), isNull);
  });
}
