import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nhomxx_student_jobs/api.dart';
import 'package:nhomxx_student_jobs/screens/auth_page.dart';
import 'package:nhomxx_student_jobs/screens/jobs_page.dart';
import 'package:nhomxx_student_jobs/screens/profile_page.dart';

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

  testWidgets('AuthPage validates empty email and short password',
      (tester) async {
    final client = ApiClient(
      client: MockClient((_) async => http.Response('{}', 200)),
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

  testWidgets('JobsPage renders ListView.builder and sends schedule=true filter',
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

    final client = ApiClient(client: mockHttp);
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

    final client = ApiClient(client: mockHttp);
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

    final client = ApiClient(client: mockHttp);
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
}
