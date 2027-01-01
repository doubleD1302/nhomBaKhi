import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nhomxx_student_jobs/api.dart';
import 'package:nhomxx_student_jobs/screens/home_page.dart';
import 'package:nhomxx_student_jobs/screens/job_detail_page.dart';
import 'package:nhomxx_student_jobs/screens/notifications_page.dart';
import 'package:nhomxx_student_jobs/screens/payroll_page.dart';
import 'package:nhomxx_student_jobs/screens/profile_page.dart';
import 'package:nhomxx_student_jobs/screens/shifts_page.dart';
import 'package:nhomxx_student_jobs/state/notice_center.dart';
import 'package:nhomxx_student_jobs/state/student_store.dart';
import 'package:nhomxx_student_jobs/theme/app_theme.dart';
import 'package:nhomxx_student_jobs/widgets/week_calendar.dart';

class _NoToken implements TokenStorage {
  @override
  Future<String?> readToken() async => null;
  @override
  Future<void> writeToken(String token) async {}
  @override
  Future<void> deleteToken() async {}
}

http.Response _json(Object? data, [int code = 200]) =>
    http.Response.bytes(code == 204 ? [] : utf8.encode(jsonEncode(data)), code);

ApiClient _client(http.Response Function(http.Request) answer) => ApiClient(
    tokenStorage: _NoToken(), client: MockClient((req) async => answer(req)));

Map<String, Object?> _shift(int id, String date, String start, String end,
        {bool matches = false, bool conflicts = false, int claimed = 0}) =>
    {
      'id': id,
      'workDate': date,
      'startTime': '$start:00',
      'endTime': '$end:00',
      'neededWorkers': 2,
      'claimedWorkers': claimed,
      'matches': matches,
      'conflicts': conflicts,
    };

final _job = {
  'id': 7,
  'title': 'Nhân viên pha chế ca sáng cuối tuần',
  'company': 'Highlands Coffee Campus',
  'description': 'Pha chế',
  'location': 'Quận 1',
  'hourlyWage': 30000,
  'flagged': true,
  'commentCount': 1,
  'shifts': [
    _shift(1, '2027-01-09', '08:00', '12:00', matches: true),
    _shift(2, '2027-01-09', '10:00', '14:00'),
    _shift(3, '2027-01-10', '18:00', '21:00', conflicts: true),
    _shift(4, '2027-01-11', '18:00', '21:00', claimed: 2),
  ],
};

Map<String, Object?> _notice(int id, String type, {bool read = false}) => {
      'id': id,
      'type': type,
      'title': 'Thông báo $id',
      'body': 'Nội dung',
      'jobId': 7,
      'read': read,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    };

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> phone(WidgetTester tester, Widget home,
      {ThemeData? theme, double width = 360}) async {
    await tester.binding.setSurfaceSize(Size(width, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester
        .pumpWidget(MaterialApp(theme: theme ?? AppTheme.light(), home: home));
    await tester.pumpAndSettle();
  }

  test('Ca làm: số giờ, trùng giờ và nhãn ngày', () {
    final shifts = JobItem.fromJson(_job).shifts;
    expect(shifts.first.hours, 4);
    expect(shifts[0].overlaps(shifts[1]), isTrue);
    expect(shifts[0].overlaps(shifts[2]), isFalse);
    expect(shifts.map((s) => s.selectable), [true, true, false, false]);
    expect(formatShiftDay('2027-01-09'), 'Thứ 7, 09/01');
    final now = DateTime.utc(2027, 1, 9, 12);
    expect(timeAgo('2027-01-09T11:59:40Z', now: now), 'Vừa xong');
    expect(timeAgo('2027-01-09T09:00:00Z', now: now), '3 giờ trước');
    expect(timeAgo('2027-01-07T09:00:00Z', now: now), '2 ngày trước');
  });

  testWidgets('Xem lịch trước, chọn ca rồi mới gửi đơn', (tester) async {
    Object? sent;
    final client = _client((req) {
      if (req.url.path.endsWith('/comments')) return _json({'comments': []});
      if (req.method == 'POST') {
        sent = jsonDecode(req.body);
        return _json({'id': 1, 'jobId': 7}, 201);
      }
      return _json(_job);
    });
    await phone(tester, JobDetailPage(apiClient: client, jobId: 7), width: 320);
    expect(find.textContaining('đang kiểm tra tin này'), findsOneWidget);
    await tester.tap(find.text('Ứng tuyển ngay'));
    await tester.pumpAndSettle();
    // Ca hợp lịch được chọn sẵn.
    expect(
        find.textContaining('1 ca · 4 giờ · khoảng 120.000 đ'), findsOneWidget);
    // Chọn ca trùng giờ thì thay ca cũ, không cộng thêm.
    await tester.tap(find.descendant(
        of: find.byType(BottomSheet), matching: find.text('10:00 – 14:00')));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 ca · 4 giờ'), findsOneWidget);
    await tester.tap(find.text('Gửi đơn ứng tuyển'));
    await tester.pumpAndSettle();
    expect(sent, {
      'jobId': 7,
      'shiftIds': [2]
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hỏi đáp: gửi, trả lời và gắn cờ', (tester) async {
    final posts = <String, Object?>{};
    final client = _client((req) {
      if (req.method == 'POST') {
        posts[req.url.path] = jsonDecode(req.body);
        return _json({'id': 9}, 201);
      }
      if (req.url.path.endsWith('/comments')) {
        return _json({
          'comments': [
            {
              'id': 5,
              'parentId': null,
              'author': 'Trần Minh Khoa',
              'content': 'Có bao cơm không?',
              'createdAt': '2027-01-01T00:00:00Z',
              'mine': false
            }
          ]
        });
      }
      return _json(_job);
    });
    await phone(tester, JobDetailPage(apiClient: client, jobId: 7),
        theme: AppTheme.dark(), width: 320);
    final more = find.byTooltip('Thao tác với bình luận');
    await tester.scrollUntilVisible(more, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(more);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gắn cờ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spam hoặc quảng cáo'));
    await tester.pumpAndSettle();
    expect(posts['/api/comments/5/flag'], {'reason': 'Spam hoặc quảng cáo'});
    // Chờ thanh thông báo tắt, nó nằm ngay trên ô nhập.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Trả lời'));
    await tester.tap(find.text('Trả lời'));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await tester.ensureVisible(field);
    await tester.enterText(field, ' Có nhé ');
    await tester.tap(find.byTooltip('Gửi bình luận'));
    await tester.pumpAndSettle();
    expect(posts['/api/jobs/7/comments'], {'content': 'Có nhé', 'parentId': 5});
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ca đã làm: thấy vi phạm, giải trình rồi đánh giá',
      (tester) async {
    final posts = <String, Object?>{};
    final client = _client((req) {
      if (req.method == 'POST') {
        posts[req.url.path] = jsonDecode(req.body);
        return _json({'id': 1}, 201);
      }
      if (!req.url.path.endsWith('/my-shifts')) return _json([]);
      final explained = posts.containsKey('/api/shifts/5/explain');
      return _json([
        {
          'id': 5,
          'title': 'Pha chế ca sáng',
          'location': 'Quận 1',
          'workDate': dayKey(vietnamToday()),
          'startTime': '00:00:00',
          'endTime': '00:30:00',
          'hourlyWage': 30000,
          'state': 'DA_XONG',
          'timeRecordStatus': 'CHO_DUYET',
          'checkInAt': '2027-01-01T01:12:00Z',
          'checkOutAt': '2027-01-01T05:00:00Z',
          'totalHours': '3.8',
          'pay': 114000,
          'violations': [
            {'type': 'DI_TRE', 'label': 'Đi trễ 12 phút'}
          ],
          'explanation': explained ? 'Kẹt xe' : null,
          'canExplain': !explained,
          'canRate': true,
        }
      ]);
    });
    await phone(tester, Scaffold(body: ShiftsPage(apiClient: client)),
        theme: AppTheme.dark(), width: 320);
    expect(find.text('Đi trễ 12 phút'), findsOneWidget);
    expect(find.textContaining('114.000'), findsOneWidget);
    // Mỗi ca chỉ có một nút: giải trình trước, xong mới tới đánh giá.
    expect(find.text('Đánh giá'), findsNothing);
    await tester.tap(find.text('Giải trình'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' Kẹt xe ');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gửi'));
    await tester.pumpAndSettle();
    expect(posts['/api/shifts/5/explain'], {'content': 'Kẹt xe'});
    expect(find.text('Đi trễ 12 phút (đã giải trình)'), findsOneWidget);
    await tester.tap(find.text('Đánh giá'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('4 sao'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gửi đánh giá'));
    await tester.pumpAndSettle();
    expect(posts['/api/shifts/5/rating'], {'stars': 4});
    await tester.tap(find.text('Pha chế ca sáng'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn giải trình'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Thu nhập tháng: tạm tính, sắp tới và đổi tháng', (tester) async {
    final periods = <String?>[];
    final client = _client((req) {
      if (req.url.path.endsWith('/income')) {
        periods.add(req.url.queryParameters['period']);
        return _json({
          'approvedPay': 300000,
          'pendingPay': 120000,
          'hours': 14,
          'violations': 1,
          'upcomingShifts': 2,
          'upcomingPay': 240000
        });
      }
      return _json([]);
    });
    await phone(tester, Scaffold(body: PayrollPage(apiClient: client)),
        width: 320);
    expect(find.text('420.000 đ'), findsOneWidget);
    expect(find.textContaining('Còn 2 ca sắp tới'), findsOneWidget);
    await tester.tap(find.textContaining('Thu nhập tháng'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Tháng ').at(1));
    await tester.pumpAndSettle();
    expect(periods, hasLength(2));
    expect(periods.last!.compareTo(periods.first!), lessThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Trang chủ: cảnh báo gấp, việc gợi ý và mở đúng nơi',
      (tester) async {
    final client = _client((req) {
      final path = req.url.path;
      if (path.endsWith('/alerts')) {
        return _json({
          'alerts': [
            {
              'type': 'QUEN_RA_CA',
              'urgent': true,
              'title': 'Bạn quên ra ca',
              'body': 'Pha chế',
              'target': 'SHIFTS'
            },
            {
              'type': 'XAC_NHAN_LUONG',
              'urgent': false,
              'title': 'Bạn đã nhận được lương chưa?',
              'body': 'Highlands báo đã trả 384.000 đ',
              'target': 'PAYROLL'
            },
          ]
        });
      }
      if (path.endsWith('/suggested')) {
        return _json({
          'needsProfile': false,
          'jobs': [
            {
              ..._job,
              'reasons': ['2 ca hợp lịch rảnh', 'Ở Quận 1']
            }
          ]
        });
      }
      return _json([]);
    });
    await phone(tester, HomePage(apiClient: client, onLogout: () async {}),
        width: 320);
    expect(find.text('Hợp với bạn'), findsOneWidget);
    expect(find.text('2 ca hợp lịch rảnh'), findsOneWidget);
    expect(find.text('và 1 việc khác'), findsOneWidget);
    await tester.tap(find.text('Bạn quên ra ca'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bạn đã nhận được lương chưa?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Thu nhập tháng'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Lương: chọn cách nhận tiền rồi xác nhận đã nhận',
      (tester) async {
    Object? payout = {'method': null};
    Object? answer;
    final client = _client((req) {
      final path = req.url.path;
      if (path.endsWith('/payout')) {
        if (req.method == 'PUT') {
          payout = jsonDecode(req.body);
          if ((payout as Map)['account'] == '1') {
            return _json({'loi': 'Số điện thoại ví gồm 10 chữ số'}, 400);
          }
        }
        return _json(payout);
      }
      if (path.endsWith('/received')) {
        answer = jsonDecode(req.body);
        return _json({});
      }
      if (path.endsWith('/payroll')) {
        return _json([
          {
            'id': 4,
            'period': '2026-12',
            'totalHours': 12,
            'totalAmount': 384000,
            'status': 'DA_DUYET',
            'company': 'Highlands',
            'paidAt': '2026-12-31T10:00:00Z',
            'receivedAt': answer == null ? null : '2026-12-31T11:00:00Z',
          }
        ]);
      }
      return _json({});
    });
    await phone(tester, Scaffold(body: PayrollPage(apiClient: client)),
        width: 320);
    expect(find.text('Chưa chọn'), findsOneWidget);
    await tester.tap(find.text('Nhận lương qua'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ví điện tử'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Ví điện tử'), 'mom');
    await tester.pumpAndSettle();
    await tester.tap(find.text('MoMo'));
    await tester.pumpAndSettle();
    final phoneField = find.widgetWithText(TextFormField, 'Số điện thoại ví');
    await tester.enterText(phoneField, '1');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Tên chủ tài khoản'), 'AN');
    await tester.ensureVisible(find.text('Lưu'));
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Số điện thoại ví gồm 10 chữ số'), findsOneWidget);
    await tester.enterText(phoneField, '0900004567');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(payout, {
      'method': 'VI_DIEN_TU',
      'provider': 'MoMo',
      'account': '0900004567',
      'holder': 'AN'
    });
    expect(find.text('MoMo ··4567'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Xác nhận nhận tiền'));
    await tester.tap(find.text('Xác nhận nhận tiền'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã nhận đủ'));
    await tester.pumpAndSettle();
    expect(answer, {'received': true});
    expect(find.text('Đã nhận'), findsOneWidget);
    expect(find.text('Xác nhận nhận tiền'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Lần làm mới đầu tiên từ nơi khác cũng cập nhật bảng lương',
      (tester) async {
    var received = false;
    final store = StudentStore();
    addTearDown(store.dispose);
    final client = _client((req) => req.url.path.endsWith('/payroll')
        ? _json([
            {
              'id': 4,
              'period': '2026-12',
              'totalAmount': 384000,
              'status': 'DA_DUYET',
              'company': 'Highlands',
              'paidAt': '2026-12-31T10:00:00Z',
              'receivedAt': received ? '2026-12-31T11:00:00Z' : null,
            }
          ])
        : _json({}));
    await phone(
        tester, Scaffold(body: PayrollPage(apiClient: client, store: store)));
    expect(find.text('Đã trả'), findsOneWidget);
    received = true;
    store.notifyShiftUpdated();
    await tester.pumpAndSettle();
    expect(find.text('Đã nhận'), findsOneWidget);
  });

  testWidgets('Hồ sơ: sửa việc mong muốn không làm mất thông tin khác',
      (tester) async {
    Map<String, dynamic> profile = {
      'fullName': 'Hà Gia Bảo',
      'phone': '0900000001',
      'school': 'UEH',
      'major': 'Kế toán',
      'studyYear': 3,
      'skills': 'Pha chế',
      'bio': '',
      'birthDate': '2005-09-12',
      'area': '',
      'desiredWage': null,
      'categoryIds': <int>[],
    };
    final client = _client((req) {
      final path = req.url.path;
      if (path.endsWith('/profile')) {
        if (req.method == 'PATCH') {
          profile = jsonDecode(req.body) as Map<String, dynamic>;
        }
        return _json(profile);
      }
      if (path.endsWith('/categories')) {
        return _json([
          {'id': 3, 'name': 'Phục vụ'}
        ]);
      }
      return _json({});
    });
    await phone(tester, Scaffold(body: ProfilePage(apiClient: client)),
        width: 320);
    expect(find.text('12/09/2005'), findsOneWidget);
    await tester.tap(find.text('Việc mong muốn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Phục vụ'));
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Khu vực'), 'Quận 1');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Lương mong muốn'), '30000');
    await tester.ensureVisible(find.text('Lưu'));
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(profile['categoryIds'], [3]);
    expect(profile['desiredWage'], 30000);
    expect(profile['birthDate'], '2005-09-12');
    expect(profile['school'], 'UEH');
    expect(find.text('Phục vụ · Quận 1 · từ 30.000 đ/giờ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Cảnh báo gấp chỉ báo một lần, cảnh báo cũ lúc mở app không báo lại',
      () async {
    var bodies = ['Ca A'];
    final urgent = <String>[];
    final center = NoticeCenter(
        _client((_) => _json({
              'alerts': [
                for (final body in bodies)
                  {
                    'type': 'CHUA_VAO_CA',
                    'urgent': true,
                    'title': 'x',
                    'body': body
                  }
              ]
            })),
        onUrgent: (alert) => urgent.add(alert.body));
    await center.refreshAlerts();
    expect(urgent, isEmpty);
    bodies = ['Ca A', 'Ca B'];
    await center.refreshAlerts();
    await center.refreshAlerts();
    expect(urgent, ['Ca B']);
    bodies = [];
    await center.refreshAlerts();
    expect(center.alerts, isEmpty);
    center.dispose();
  });

  testWidgets('Chuông hiện số chưa đọc và mở đúng tab', (tester) async {
    var unread = 1;
    final client = _client((req) {
      final path = req.url.path;
      if (path.endsWith('/unread')) {
        return _json({
          'unread': unread,
          'latest': unread == 0 ? null : _notice(3, 'CA_LAM')
        });
      }
      if (path.endsWith('/read')) {
        unread = 0;
        return _json({'read': true});
      }
      if (path.endsWith('/notifications')) {
        return _json([_notice(3, 'CA_LAM'), _notice(2, 'LUONG', read: true)]);
      }
      return _json([]);
    });
    await phone(tester, HomePage(apiClient: client, onLogout: () async {}),
        width: 320);
    expect(find.byTooltip('Thông báo, 1 chưa đọc'), findsOneWidget);
    await tester.tap(find.byTooltip('Thông báo, 1 chưa đọc'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsPage), findsOneWidget);
    await tester.tap(find.text('Thông báo 3'));
    await tester.pumpAndSettle();
    expect(find.text('Lịch ca của tôi'), findsOneWidget);
    expect(find.byTooltip('Thông báo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Thông báo cũ không báo lại, thông báo mới chỉ báo một lần', () async {
    var latest = 4;
    final arrived = <int>[];
    final center = NoticeCenter(
        _client((_) =>
            _json({'unread': 1, 'latest': _notice(latest, 'UNG_TUYEN')})),
        onArrived: (notice) => arrived.add(notice.id));
    await center.refresh();
    expect(arrived, isEmpty);
    latest = 5;
    await center.refresh();
    await center.refresh();
    expect(arrived, [5]);
    center.dispose();
  });
}
