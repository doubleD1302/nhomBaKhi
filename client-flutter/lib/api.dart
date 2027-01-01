import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_config.dart';

/// Lưu trữ JWT an toàn trên thiết bị thay cho SharedPreferences.
abstract class TokenStorage {
  Future<String?> readToken();
  Future<void> writeToken(String token);
  Future<void> deleteToken();
}

/// Cài đặt mặc định dùng flutter_secure_storage.
class SecureTokenStorage implements TokenStorage {
  const SecureTokenStorage([
    FlutterSecureStorage? storage,
  ]) : _storage = storage ?? const FlutterSecureStorage();

  static const String _tokenKey = 'auth_token';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> readToken() => _storage.read(key: _tokenKey);

  @override
  Future<void> writeToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> deleteToken() => _storage.delete(key: _tokenKey);
}

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

double _toDouble(dynamic value, {double fallback = 0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

double? _toNullableDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

int _toInt(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    return int.tryParse(value) ?? double.tryParse(value)?.toInt() ?? fallback;
  }
  return fallback;
}

String _toHm(dynamic value) {
  final text = (value ?? '').toString().trim();
  if (text.length >= 5) return text.substring(0, 5);
  return text;
}

List<T> _toList<T>(dynamic value, T Function(Map<String, dynamic>) parse) =>
    value is List
        ? value.whereType<Map<String, dynamic>>().map(parse).toList()
        : <T>[];

String formatVnd(num amount) {
  final rounded = amount.round();
  final sign = rounded < 0 ? '-' : '';
  final digits = rounded.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    buffer.write(digits[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) {
      buffer.write('.');
    }
  }
  return '$sign${buffer.toString()} đ';
}

String formatDateLabel(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final datePart = trimmed.length >= 10 ? trimmed.substring(0, 10) : trimmed;
  final parts = datePart.split('-');
  if (parts.length == 3) {
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }
  return trimmed;
}

String formatDateTimeLabel(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '';
  final parsed = DateTime.tryParse(raw.trim());
  if (parsed == null) return raw;
  final local = parsed.toLocal();
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  final dd = local.day.toString().padLeft(2, '0');
  final mo = local.month.toString().padLeft(2, '0');
  return '$hh:$mm $dd/$mo/${local.year}';
}

String dayOfWeekLabel(int day) {
  switch (day) {
    case 1:
      return 'Thứ 2';
    case 2:
      return 'Thứ 3';
    case 3:
      return 'Thứ 4';
    case 4:
      return 'Thứ 5';
    case 5:
      return 'Thứ 6';
    case 6:
      return 'Thứ 7';
    case 7:
      return 'Chủ nhật';
    default:
      return 'Thứ $day';
  }
}

/// Ví dụ: Thứ 7, 02/01. Ngày sai định dạng thì trả lại nguyên văn.
String formatShiftDay(String workDate) {
  final day = DateTime.tryParse(workDate);
  if (day == null) return workDate;
  return '${dayOfWeekLabel(day.weekday)}, ${formatDateLabel(workDate).substring(0, 5)}';
}

/// Ví dụ: Vừa xong, 5 phút trước, 3 giờ trước. Quá một tuần thì ghi ngày.
String timeAgo(String raw, {DateTime? now}) {
  final at = DateTime.tryParse(raw);
  if (at == null) return '';
  final gap = (now ?? DateTime.now()).difference(at);
  if (gap.inMinutes < 1) return 'Vừa xong';
  if (gap.inHours < 1) return '${gap.inMinutes} phút trước';
  if (gap.inDays < 1) return '${gap.inHours} giờ trước';
  if (gap.inDays < 7) return '${gap.inDays} ngày trước';
  return formatDateLabel(at.toLocal().toIso8601String());
}

enum AccountRole {
  student('SINH_VIEN'),
  employer('NHA_TUYEN_DUNG'),
  admin('QUAN_TRI');

  const AccountRole(this.code);
  final String code;

  static AccountRole parse(Object? code) => values.firstWhere(
        (role) => role.code == code,
        orElse: () =>
            throw ApiException('Vai trò tài khoản không được hỗ trợ.'),
      );
}

class UserInfo {
  const UserInfo({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
  });

  final int id;
  final String email;
  final String fullName;
  final AccountRole role;

  factory UserInfo.fromJson(Map<String, dynamic> json) {
    return UserInfo(
      id: _toInt(json['id']),
      email: (json['email'] ?? '').toString(),
      fullName: (json['fullName'] ?? '').toString(),
      role: AccountRole.parse(json['role']),
    );
  }
}

class JobCategory {
  const JobCategory({required this.id, required this.name});

  final int id;
  final String name;

  factory JobCategory.fromJson(Map<String, dynamic> json) {
    return JobCategory(
      id: _toInt(json['id']),
      name: (json['name'] ?? '').toString(),
    );
  }
}

class JobItem {
  const JobItem({
    required this.id,
    required this.title,
    required this.description,
    required this.location,
    required this.latitude,
    required this.longitude,
    required this.hourlyWage,
    required this.headcount,
    required this.category,
    required this.company,
    required this.verified,
    this.shifts = const [],
    this.flagged = false,
    this.saved = false,
    this.commentCount = 0,
    this.applicationStatus,
    this.companyRating,
    this.companyRatingCount = 0,
    this.reasons = const [],
  });

  final int id;
  final String title;
  final String description;
  final String location;
  final double latitude;
  final double longitude;
  final int hourlyWage;
  final int headcount;
  final String category;
  final String company;
  final bool verified;

  /// Lịch làm có sẵn từ lúc đăng tin, chỉ gồm các ca còn mở.
  final List<JobShift> shifts;

  /// Quản trị viên đang kiểm tra tin này.
  final bool flagged;
  final bool saved;
  final int commentCount;

  /// Trạng thái đơn của sinh viên đang đăng nhập, null nếu chưa ứng tuyển.
  final String? applicationStatus;

  /// Điểm trung bình sinh viên chấm cho công ty, null nếu chưa có đánh giá.
  final double? companyRating;
  final int companyRatingCount;

  /// Vì sao được gợi ý, ví dụ "2 ca hợp lịch rảnh". Chỉ có ở mục gợi ý.
  final List<String> reasons;

  factory JobItem.fromJson(Map<String, dynamic> json) {
    return JobItem(
      id: _toInt(json['id']),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      location: (json['location'] ?? '').toString(),
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      hourlyWage: _toInt(json['hourlyWage']),
      headcount: _toInt(json['headcount'], fallback: 1),
      category: (json['category'] ?? '').toString(),
      company: (json['company'] ?? '').toString(),
      verified: json['verified'] == true,
      shifts: _toList(json['shifts'], JobShift.fromJson),
      flagged: json['flagged'] == true,
      saved: json['saved'] == true,
      commentCount: _toInt(json['commentCount']),
      applicationStatus: json['applicationStatus']?.toString(),
      companyRating: _toNullableDouble(json['companyRating']),
      companyRatingCount: _toInt(json['companyRatingCount']),
      reasons: [
        if (json['reasons'] case final List list)
          for (final reason in list) reason.toString()
      ],
    );
  }
}

/// Một ca trong lịch của tin tuyển dụng, nhìn từ phía sinh viên.
class JobShift implements ShiftSlot {
  const JobShift({
    required this.id,
    required this.workDate,
    required this.startTime,
    required this.endTime,
    required this.neededWorkers,
    required this.claimedWorkers,
    this.matches = false,
    this.conflicts = false,
    this.mine = false,
  });

  @override
  final int id;
  @override
  final String workDate;
  @override
  final String startTime;
  @override
  final String endTime;
  final int neededWorkers;
  final int claimedWorkers;

  /// Nằm trọn trong một khung giờ rảnh.
  final bool matches;

  /// Trùng giờ với một ca khác đã nhận.
  final bool conflicts;
  final bool mine;

  bool get full => claimedWorkers >= neededWorkers;
  bool get selectable => !full && !conflicts && !mine;

  factory JobShift.fromJson(Map<String, dynamic> json) => JobShift(
        id: _toInt(json['id']),
        workDate: (json['workDate'] ?? '').toString(),
        startTime: _toHm(json['startTime']),
        endTime: _toHm(json['endTime']),
        neededWorkers: _toInt(json['neededWorkers'], fallback: 1),
        claimedWorkers: _toInt(json['claimedWorkers']),
        matches: json['matches'] == true,
        conflicts: json['conflicts'] == true,
        mine: json['mine'] == true,
      );
}

class CommentItem {
  const CommentItem({
    required this.id,
    required this.parentId,
    required this.author,
    required this.content,
    required this.createdAt,
    required this.mine,
    required this.fromEmployer,
  });

  final int id;

  /// Khác null khi đây là câu trả lời. Chỉ có một cấp trả lời.
  final int? parentId;
  final String author;
  final String content;
  final String createdAt;
  final bool mine;
  final bool fromEmployer;

  factory CommentItem.fromJson(Map<String, dynamic> json) => CommentItem(
        id: _toInt(json['id']),
        parentId: json['parentId'] == null ? null : _toInt(json['parentId']),
        author: (json['author'] ?? '').toString(),
        content: (json['content'] ?? '').toString(),
        createdAt: (json['createdAt'] ?? '').toString(),
        mine: json['mine'] == true,
        fromEmployer: json['fromEmployer'] == true,
      );
}

class NoticeItem {
  const NoticeItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.jobId,
    required this.read,
    required this.createdAt,
  });

  final int id;

  /// Mã loại từ máy chủ: UNG_TUYEN, CA_LAM, BINH_LUAN, GAN_CO, LUONG, ...
  final String type;
  final String title;
  final String body;
  final int? jobId;
  final bool read;
  final String createdAt;

  factory NoticeItem.fromJson(Map<String, dynamic> json) => NoticeItem(
        id: _toInt(json['id']),
        type: (json['type'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        body: (json['body'] ?? '').toString(),
        jobId: json['jobId'] == null ? null : _toInt(json['jobId']),
        read: json['read'] == true,
        createdAt: (json['createdAt'] ?? '').toString(),
      );
}

/// Việc sinh viên cần để ý ngay. Máy chủ tính lại mỗi lần hỏi.
class AlertItem {
  const AlertItem({
    required this.type,
    required this.urgent,
    required this.title,
    required this.body,
    required this.target,
    this.jobId,
  });

  final String type;
  final bool urgent;
  final String title;
  final String body;

  /// Nơi cần mở: SHIFTS, JOB, PAYROLL hoặc PAYOUT.
  final String target;
  final int? jobId;

  factory AlertItem.fromJson(Map<String, dynamic> json) => AlertItem(
        type: (json['type'] ?? '').toString(),
        urgent: json['urgent'] == true,
        title: (json['title'] ?? '').toString(),
        body: (json['body'] ?? '').toString(),
        target: (json['target'] ?? '').toString(),
        jobId: json['jobId'] == null ? null : _toInt(json['jobId']),
      );
}

enum PayoutKind {
  cash('TIEN_MAT', 'Tiền mặt'),
  bank('NGAN_HANG', 'Ngân hàng'),
  wallet('VI_DIEN_TU', 'Ví điện tử');

  const PayoutKind(this.code, this.label);
  final String code;
  final String label;
}

/// Cách sinh viên muốn nhận lương. [kind] là null khi chưa chọn.
class PayoutMethod {
  const PayoutMethod(
      {this.kind, this.provider = '', this.account = '', this.holder = ''});
  final PayoutKind? kind;
  final String provider;
  final String account;
  final String holder;

  /// Chỉ hiện bốn số cuối, ví dụ "MoMo ··4567".
  String get summary => switch (kind) {
        null => 'Chưa chọn',
        PayoutKind.cash => 'Tiền mặt',
        _ =>
          '$provider ··${account.length > 4 ? account.substring(account.length - 4) : account}',
      };

  factory PayoutMethod.fromJson(Map<String, dynamic> json) => PayoutMethod(
        kind: PayoutKind.values
            .where((kind) => kind.code == json['method'])
            .firstOrNull,
        provider: (json['provider'] ?? '').toString(),
        account: (json['account'] ?? '').toString(),
        holder: (json['holder'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'method': kind?.code,
        'provider': provider.trim(),
        'account': account.trim(),
        'holder': holder.trim(),
      };
}

class StudentProfile {
  const StudentProfile({
    required this.fullName,
    required this.phone,
    required this.school,
    required this.major,
    required this.studyYear,
    required this.skills,
    required this.bio,
    this.birthDate,
    this.area = '',
    this.desiredWage,
    this.categoryIds = const [],
  });

  final String fullName;
  final String phone;
  final String school;
  final String major;
  final int? studyYear;
  final String skills;
  final String bio;

  /// Dạng 2005-09-12, null khi chưa nhập.
  final String? birthDate;

  // Việc mong muốn, dùng để gợi ý tin.
  final String area;
  final int? desiredWage;
  final List<int> categoryIds;

  StudentProfile copyWith({
    String? fullName,
    String? phone,
    String? school,
    String? major,
    int? studyYear,
    String? skills,
    String? bio,
    String? Function()? birthDate,
    String? area,
    int? Function()? desiredWage,
    List<int>? categoryIds,
  }) {
    return StudentProfile(
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      school: school ?? this.school,
      major: major ?? this.major,
      studyYear: studyYear ?? this.studyYear,
      skills: skills ?? this.skills,
      bio: bio ?? this.bio,
      birthDate: birthDate == null ? this.birthDate : birthDate(),
      area: area ?? this.area,
      desiredWage: desiredWage == null ? this.desiredWage : desiredWage(),
      categoryIds: categoryIds ?? this.categoryIds,
    );
  }

  Map<String, dynamic> toJson() => {
        'fullName': fullName.trim(),
        'phone': phone.trim(),
        'school': school.trim(),
        'major': major.trim(),
        'studyYear': studyYear ?? 1,
        'skills': skills.trim(),
        'bio': bio.trim(),
        'birthDate': birthDate,
        'area': area.trim(),
        'desiredWage': desiredWage,
        'categoryIds': categoryIds,
      };

  factory StudentProfile.fromJson(Map<String, dynamic> json) {
    final yearRaw = json['studyYear'];
    return StudentProfile(
      fullName: (json['fullName'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      school: (json['school'] ?? '').toString(),
      major: (json['major'] ?? '').toString(),
      studyYear: yearRaw == null ? null : _toInt(yearRaw),
      skills: (json['skills'] ?? '').toString(),
      bio: (json['bio'] ?? '').toString(),
      birthDate: json['birthDate']?.toString(),
      area: (json['area'] ?? '').toString(),
      desiredWage:
          json['desiredWage'] == null ? null : _toInt(json['desiredWage']),
      categoryIds: [
        if (json['categoryIds'] case final List list)
          for (final id in list) _toInt(id)
      ],
    );
  }
}

class AvailabilitySlot {
  const AvailabilitySlot({
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
  });

  final int dayOfWeek;
  final String startTime;
  final String endTime;

  factory AvailabilitySlot.fromJson(Map<String, dynamic> json) {
    return AvailabilitySlot(
      dayOfWeek: _toInt(json['dayOfWeek'], fallback: 1),
      startTime: _toHm(json['startTime']),
      endTime: _toHm(json['endTime']),
    );
  }

  Map<String, dynamic> toJson() => {
        'dayOfWeek': dayOfWeek,
        'startTime': _toHm(startTime),
        'endTime': _toHm(endTime),
      };
}

class ApplicationItem {
  const ApplicationItem({
    required this.id,
    required this.jobId,
    required this.title,
    required this.status,
    required this.appliedAt,
    this.company = '',
    this.shiftCount = 0,
  });

  final int id;
  final int jobId;
  final String title;
  final String status;
  final String appliedAt;
  final String company;
  final int shiftCount;

  factory ApplicationItem.fromJson(Map<String, dynamic> json) {
    return ApplicationItem(
      id: _toInt(json['id']),
      jobId: _toInt(json['jobId']),
      title: (json['title'] ?? '').toString(),
      status: (json['status'] ?? 'CHO_DUYET').toString(),
      appliedAt: (json['appliedAt'] ?? '').toString(),
      company: (json['company'] ?? '').toString(),
      shiftCount: _toInt(json['shiftCount']),
    );
  }
}

abstract interface class ShiftSlot {
  int get id;
  String get workDate;
  String get startTime;
  String get endTime;
}

extension ShiftTimes on ShiftSlot {
  double get hours {
    int minutes(String hm) {
      final parts = hm.split(':');
      return parts.length < 2 ? 0 : _toInt(parts[0]) * 60 + _toInt(parts[1]);
    }

    return (minutes(endTime) - minutes(startTime)) / 60;
  }

  bool overlaps(ShiftSlot other) =>
      workDate == other.workDate &&
      startTime.compareTo(other.endTime) < 0 &&
      other.startTime.compareTo(endTime) < 0;
}

class OpenShiftItem implements ShiftSlot {
  const OpenShiftItem({
    required this.id,
    required this.jobId,
    required this.title,
    required this.location,
    required this.workDate,
    required this.startTime,
    required this.endTime,
    required this.neededWorkers,
    required this.claimedWorkers,
    this.applicationStatus,
    this.matches = false,
    this.conflicts = false,
  });

  @override
  final int id;
  final int jobId;
  final String title;
  final String location;
  @override
  final String workDate;
  @override
  final String startTime;
  @override
  final String endTime;
  final int neededWorkers;
  final int claimedWorkers;
  final String? applicationStatus;
  final bool matches;
  final bool conflicts;

  factory OpenShiftItem.fromJson(Map<String, dynamic> json) {
    return OpenShiftItem(
      id: _toInt(json['id']),
      jobId: _toInt(json['jobId']),
      title: (json['title'] ?? '').toString(),
      location: (json['location'] ?? '').toString(),
      workDate: (json['workDate'] ?? '').toString(),
      startTime: _toHm(json['startTime']),
      endTime: _toHm(json['endTime']),
      neededWorkers: _toInt(json['neededWorkers'], fallback: 1),
      claimedWorkers: _toInt(json['claimedWorkers']),
      applicationStatus: json['applicationStatus']?.toString(),
      matches: json['matches'] == true,
      conflicts: json['conflicts'] == true,
    );
  }
}

class MyShiftItem implements ShiftSlot {
  const MyShiftItem({
    required this.id,
    required this.title,
    required this.workDate,
    required this.startTime,
    required this.endTime,
    required this.location,
    this.latitude,
    this.longitude,
    this.hourlyWage,
    this.timeRecordStatus,
    this.checkInAt,
    this.checkOutAt,
    this.totalHours,
    this.canCancel = false,
    this.state = '',
    this.violations = const [],
    this.pay = 0,
    this.explanation,
    this.rejectReason,
    this.myStars,
    this.canExplain = false,
    this.canRate = false,
  });

  @override
  final int id;
  final String title;
  @override
  final String workDate;
  @override
  final String startTime;
  @override
  final String endTime;
  final String location;
  final double? latitude;
  final double? longitude;
  final int? hourlyWage;
  final String? timeRecordStatus;
  final String? checkInAt;
  final String? checkOutAt;
  final double? totalHours;

  /// Còn đủ xa giờ làm để tự hủy. Máy chủ quyết định, ứng dụng chỉ hiện nút.
  final bool canCancel;

  /// SAP_TOI, CHUA_VAO, VANG_MAT, DANG_LAM, THIEU_GIO_RA hoặc DA_XONG.
  final String state;

  /// Lỗi máy chủ tự phát hiện, ví dụ "Đi trễ 12 phút".
  final List<String> violations;

  /// Tiền công tạm tính theo giờ thực làm.
  final int pay;
  final String? explanation;
  final String? rejectReason;
  final int? myStars;
  final bool canExplain;
  final bool canRate;

  factory MyShiftItem.fromJson(Map<String, dynamic> json) {
    return MyShiftItem(
      id: _toInt(json['id']),
      title: (json['title'] ?? '').toString(),
      workDate: (json['workDate'] ?? '').toString(),
      startTime: _toHm(json['startTime']),
      endTime: _toHm(json['endTime']),
      location: (json['location'] ?? '').toString(),
      latitude: _toNullableDouble(json['latitude']),
      longitude: _toNullableDouble(json['longitude']),
      hourlyWage:
          json['hourlyWage'] == null ? null : _toInt(json['hourlyWage']),
      timeRecordStatus: json['timeRecordStatus']?.toString(),
      checkInAt: json['checkInAt']?.toString(),
      checkOutAt: json['checkOutAt']?.toString(),
      totalHours: _toNullableDouble(json['totalHours']),
      canCancel: json['canCancel'] == true,
      state: (json['state'] ?? '').toString(),
      violations:
          _toList(json['violations'], (item) => item['label'].toString()),
      pay: _toInt(json['pay']),
      explanation: json['explanation']?.toString(),
      rejectReason: json['rejectReason']?.toString(),
      myStars: json['myStars'] == null ? null : _toInt(json['myStars']),
      canExplain: json['canExplain'] == true,
      canRate: json['canRate'] == true,
    );
  }
}

class CheckInResult {
  const CheckInResult({
    required this.id,
    required this.distanceMeters,
    required this.status,
  });

  final int id;
  final int distanceMeters;
  final String status;

  factory CheckInResult.fromJson(Map<String, dynamic> json) {
    return CheckInResult(
      id: _toInt(json['id']),
      distanceMeters: _toInt(json['distanceMeters']),
      status: (json['status'] ?? '').toString(),
    );
  }
}

class CheckOutResult {
  const CheckOutResult({
    required this.id,
    required this.totalHours,
    required this.status,
  });

  final int id;
  final double totalHours;
  final String status;

  factory CheckOutResult.fromJson(Map<String, dynamic> json) {
    return CheckOutResult(
      id: _toInt(json['id']),
      totalHours: _toDouble(json['totalHours']),
      status: (json['status'] ?? '').toString(),
    );
  }
}

class PayrollItem {
  const PayrollItem({
    required this.id,
    required this.period,
    required this.totalHours,
    required this.totalAmount,
    required this.status,
    required this.company,
    this.paidAt,
    this.receivedAt,
  });

  final int id;
  final String period;
  final double totalHours;
  final int totalAmount;
  final String status;
  final String company;

  /// Lúc nhà tuyển dụng đánh dấu đã trả, và lúc sinh viên xác nhận.
  final String? paidAt;
  final String? receivedAt;

  bool get awaitingConfirm => paidAt != null && receivedAt == null;

  factory PayrollItem.fromJson(Map<String, dynamic> json) {
    return PayrollItem(
      id: _toInt(json['id']),
      period: (json['period'] ?? '').toString(),
      totalHours: _toDouble(json['totalHours']),
      totalAmount: _toInt(json['totalAmount']),
      status: (json['status'] ?? 'CHO_DUYET').toString(),
      company: (json['company'] ?? '').toString(),
      paidAt: json['paidAt']?.toString(),
      receivedAt: json['receivedAt']?.toString(),
    );
  }
}

/// Thu nhập tạm tính của một tháng, cộng từ các ca chứ không chờ chốt lương.
class IncomeItem {
  const IncomeItem({
    this.approvedPay = 0,
    this.pendingPay = 0,
    this.hours = 0,
    this.violations = 0,
    this.upcomingShifts = 0,
    this.upcomingPay = 0,
  });

  final int approvedPay;
  final int pendingPay;
  final double hours;
  final int violations;
  final int upcomingShifts;
  final int upcomingPay;

  factory IncomeItem.fromJson(Map<String, dynamic> json) => IncomeItem(
        approvedPay: _toInt(json['approvedPay']),
        pendingPay: _toInt(json['pendingPay']),
        hours: _toDouble(json['hours']),
        violations: _toInt(json['violations']),
        upcomingShifts: _toInt(json['upcomingShifts']),
        upcomingPay: _toInt(json['upcomingPay']),
      );
}

class ApiClient {
  ApiClient({
    http.Client? client,
    TokenStorage? tokenStorage,
  })  : _httpClient = client ?? http.Client(),
        _tokenStorage = tokenStorage ?? const SecureTokenStorage();

  static final ApiClient instance = ApiClient();

  static const String _legacyTokenKey = 'auth_token';
  static const String _userKey = 'auth_user';
  static const String _sessionUrlKey = 'auth_server';
  static const String _customUrlKey = 'custom_api_url';

  final http.Client _httpClient;
  final TokenStorage _tokenStorage;
  String? _token;
  UserInfo? _user;
  String? _customBaseUrl;
  void Function()? onUnauthorized;

  UserInfo? get currentUser => _user;
  String? get token => _token;

  String get effectiveBaseUrl {
    if (!kDebugMode || cloudUsb) {
      return checkedServer(apiBaseUrl, demo: demoBuild, usb: cloudUsb);
    }
    final raw = (_customBaseUrl != null && _customBaseUrl!.trim().isNotEmpty)
        ? _customBaseUrl!.trim()
        : apiBaseUrl;
    return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
  }

  Future<bool> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    if (!kDebugMode) await prefs.remove(_customUrlKey);
    _customBaseUrl = kDebugMode ? prefs.getString(_customUrlKey) : null;

    var savedToken = await _tokenStorage.readToken();
    final legacyToken = prefs.getString(_legacyTokenKey);
    if ((savedToken == null || savedToken.isEmpty) &&
        legacyToken != null &&
        legacyToken.isNotEmpty) {
      savedToken = legacyToken;
      await _tokenStorage.writeToken(legacyToken);
    }
    if (legacyToken != null) {
      await prefs.remove(_legacyTokenKey);
    }

    // Previous versions cached the user's role in preferences. Only the API
    // can decide which workspace a restored session may open.
    await prefs.remove(_userKey);
    final server = prefs.getString(_sessionUrlKey);
    if (server != null && server != effectiveBaseUrl) {
      await clearSession();
      return false;
    }
    _token = savedToken;
    _user = null;
    if (savedToken == null || savedToken.isEmpty) return false;
    try {
      await getMe();
      await prefs.setString(_sessionUrlKey, effectiveBaseUrl);
      return true;
    } on ApiException catch (e) {
      if (e.statusCode == 401) return false;
      rethrow;
    }
  }

  Future<void> setCustomBaseUrl(String? url) async {
    if (!kDebugMode) throw ApiException("Không thể thay đổi máy chủ.");
    final prefs = await SharedPreferences.getInstance();
    final trimmed = url?.trim() ?? '';
    final previous = effectiveBaseUrl;
    _customBaseUrl = trimmed.isEmpty ? null : trimmed;
    if (_token != null && previous != effectiveBaseUrl) await clearSession();
    if (trimmed.isEmpty) {
      await prefs.remove(_customUrlKey);
    } else {
      await prefs.setString(_customUrlKey, trimmed);
    }
  }

  Future<void> clearSession() async {
    _token = null;
    _user = null;
    await _tokenStorage.deleteToken();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_legacyTokenKey);
    await prefs.remove(_userKey);
    await prefs.remove(_sessionUrlKey);
  }

  Future<void> _saveSession(String token, UserInfo user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_legacyTokenKey);
    await prefs.setString(_sessionUrlKey, effectiveBaseUrl);
    await _tokenStorage.writeToken(token);
    _token = token;
    _user = user;
  }

  Uri _buildUri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final baseUri = Uri.parse('$effectiveBaseUrl$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return baseUri;
    }
    return baseUri.replace(queryParameters: queryParameters);
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? queryParameters,
    Object? body,
    bool auth = true,
  }) async {
    final uri = _buildUri(path, queryParameters);
    final requestToken = _token;
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (auth && _token != null && _token!.isNotEmpty)
        'Authorization': 'Bearer $_token',
    };

    http.Response response;
    try {
      final request = http.Request(method, uri)
        ..followRedirects = false
        ..headers.addAll(headers);
      if (body != null) {
        request.body = jsonEncode(body);
      }
      final streamed =
          await _httpClient.send(request).timeout(const Duration(seconds: 90));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException(
        'Máy chủ phản hồi quá lâu. Vui lòng kiểm tra kết nối mạng và thử lại.',
      );
    } on SocketException {
      throw ApiException(
        'Không thể kết nối máy chủ. Kiểm tra Wi-Fi/mạng và thử lại.',
      );
    } on http.ClientException {
      throw ApiException(
        'Không thể kết nối máy chủ. Kiểm tra Wi-Fi/mạng và thử lại.',
      );
    } catch (_) {
      throw ApiException('Đã xảy ra lỗi kết nối mạng.');
    }

    dynamic decoded;
    if (response.bodyBytes.isNotEmpty) {
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        decoded = null;
      }
    }

    if (response.statusCode == 401) {
      final serverMessage = decoded is Map && decoded['loi'] != null
          ? decoded['loi'].toString()
          : 'Phiên đăng nhập đã hết hạn hoặc không hợp lệ.';
      if (auth && _token != null && requestToken == _token) {
        await clearSession();
        onUnauthorized?.call();
      }
      throw ApiException(serverMessage, statusCode: 401);
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final serverMessage = decoded is Map && decoded['loi'] != null
          ? decoded['loi'].toString()
          : 'Yêu cầu thất bại (mã ${response.statusCode}).';
      throw ApiException(serverMessage, statusCode: response.statusCode);
    }

    return decoded;
  }

  /// Đổi mật khẩu rồi dùng ngay token mới, vì token cũ của mọi máy đều hết hiệu lực.
  Future<void> changePassword(String current, String next) async {
    final data = await _send('PATCH', '/auth/password',
        body: {'currentPassword': current, 'newPassword': next});
    if (data is! Map || data['token'] is! String) {
      throw ApiException('Phản hồi đổi mật khẩu không hợp lệ.');
    }
    await _tokenStorage.writeToken(data['token'] as String);
    _token = data['token'] as String;
  }

  Future<void> forgotPassword(String email) async {
    await _send('POST', '/auth/forgot-password',
        body: {'email': email.trim()}, auth: false);
  }

  Future<void> resetPassword(String email, String code, String password) async {
    await _send('POST', '/auth/reset-password',
        body: {
          'email': email.trim(),
          'code': code.trim(),
          'password': password
        },
        auth: false);
  }

  Future<void> blockCompany(int jobId) async {
    await _send('POST', '/students/blocked', body: {'jobId': jobId});
  }

  Future<List<Map<String, dynamic>>> blockedCompanies() async {
    final result = await _send('GET', '/students/blocked');
    return (result as List).whereType<Map<String, dynamic>>().toList();
  }

  Future<void> unblockCompany(int id) async {
    await _send('DELETE', '/students/blocked/$id');
  }

  void _checkEdition(AccountRole role) {
    if (edition == 'admin' && role == AccountRole.student) {
      throw ApiException('Hãy đăng nhập bằng HakiJob Client.');
    }
    if (edition == 'client' && role != AccountRole.student) {
      throw ApiException('Hãy đăng nhập bằng HakiJob Admin.');
    }
  }

  Future<UserInfo> login(String email, String password) async {
    final data = await _send(
      'POST',
      '/auth/login',
      body: {'email': email.trim(), 'password': password},
      auth: false,
    );
    if (data is! Map<String, dynamic> ||
        data['token'] is! String ||
        (data['token'] as String).trim().isEmpty ||
        data['user'] is! Map<String, dynamic>) {
      throw ApiException('Phản hồi đăng nhập không hợp lệ.');
    }
    final user = UserInfo.fromJson(data['user'] as Map<String, dynamic>);
    _checkEdition(user.role);
    await _saveSession(data['token'] as String, user);
    return user;
  }

  Future<UserInfo> register({
    required String email,
    required String password,
    required String fullName,
    String phone = '',
    required AccountRole role,
  }) async {
    if (role == AccountRole.admin) {
      throw ApiException('Tài khoản quản trị do hệ thống cấp.');
    }
    final data = await _send(
      'POST',
      '/auth/register',
      body: {
        'email': email.trim(),
        'password': password,
        'fullName': fullName.trim(),
        'phone': phone.trim(),
        'role': role.code,
      },
      auth: false,
    );
    if (data is! Map<String, dynamic> ||
        data['user'] is! Map<String, dynamic>) {
      throw ApiException('Phản hồi đăng ký không hợp lệ.');
    }
    return UserInfo.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<UserInfo> getMe() async {
    final data = await _send('GET', '/auth/me');
    if (data is! Map<String, dynamic> ||
        data['user'] is! Map<String, dynamic>) {
      throw ApiException(
          'Không xác minh được tài khoản. Vui lòng đăng nhập lại.');
    }
    final user = UserInfo.fromJson(data['user'] as Map<String, dynamic>);
    _checkEdition(user.role);
    _user = user;
    return user;
  }

  Future<List<JobCategory>> getCategories() async {
    final data = await _send('GET', '/jobs/categories', auth: false);
    if (data is! List) return [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(JobCategory.fromJson)
        .toList();
  }

  Future<List<JobItem>> getJobs({
    String? area,
    int? categoryId,
    int? minWage,
    bool scheduleOnly = false,
    bool savedOnly = false,
  }) async {
    final query = <String, String>{};
    if (area != null && area.trim().isNotEmpty) query['area'] = area.trim();
    if (categoryId != null) query['category'] = categoryId.toString();
    if (minWage != null && minWage > 0) query['minWage'] = minWage.toString();
    if (scheduleOnly) query['schedule'] = 'true';
    if (savedOnly) query['saved'] = 'true';

    final data = await _send(
      'GET',
      '/jobs',
      queryParameters: query,
      auth: true,
    );
    if (data is! List) return [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(JobItem.fromJson)
        .toList();
  }

  /// Việc hợp nhất, và có cần điền thêm lịch rảnh hoặc nhóm việc không.
  Future<(List<JobItem>, bool)> getSuggestedJobs() async {
    final data = await _send('GET', '/jobs/suggested');
    if (data is! Map) return (const <JobItem>[], false);
    return (
      _toList(data['jobs'], JobItem.fromJson),
      data['needsProfile'] == true
    );
  }

  Future<List<AlertItem>> getAlerts() async {
    final data = await _send('GET', '/students/alerts');
    return _toList(data is Map ? data['alerts'] : null, AlertItem.fromJson);
  }

  Future<PayoutMethod> getPayout() async {
    final data = await _send('GET', '/students/payout');
    return data is Map<String, dynamic>
        ? PayoutMethod.fromJson(data)
        : const PayoutMethod();
  }

  /// Ngân hàng có mã VietQR, để nhà tuyển dụng quét mã khi trả lương.
  Future<List<String>> getBanks() async {
    final data = await _send('GET', '/students/banks');
    return data is List ? data.whereType<String>().toList() : const [];
  }

  Future<PayoutMethod> savePayout(PayoutMethod method) async {
    final data = await _send('PUT', '/students/payout', body: method.toJson());
    return PayoutMethod.fromJson(data as Map<String, dynamic>);
  }

  /// [received] false là báo chưa thấy tiền, kỳ lương quay về "chờ trả".
  Future<void> confirmPaid(int payrollId, {required bool received}) =>
      _send('POST', '/students/payroll/$payrollId/received',
          body: {'received': received});

  Future<JobItem> getJobDetail(int jobId) async {
    final data = await _send('GET', '/jobs/$jobId');
    return JobItem.fromJson(data as Map<String, dynamic>);
  }

  Future<StudentProfile> getProfile() async {
    final data = await _send('GET', '/students/profile');
    return StudentProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<void> updateProfile(StudentProfile profile) async {
    await _send('PATCH', '/students/profile', body: profile.toJson());
    if (_user != null) {
      final updated = UserInfo(
        id: _user!.id,
        email: _user!.email,
        fullName: profile.fullName.trim(),
        role: _user!.role,
      );
      _user = updated;
    }
  }

  Future<List<AvailabilitySlot>> getAvailability() async {
    final data = await _send('GET', '/students/availability');
    final list = (data as Map<String, dynamic>)['availability'];
    if (list is! List) return [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(AvailabilitySlot.fromJson)
        .toList();
  }

  Future<void> saveAvailability(List<AvailabilitySlot> slots) async {
    await _send(
      'PUT',
      '/students/availability',
      body: {'availability': slots.map((s) => s.toJson()).toList()},
    );
  }

  Future<List<ApplicationItem>> getApplications() async {
    final data = await _send('GET', '/students/applications');
    if (data is! List) return [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(ApplicationItem.fromJson)
        .toList();
  }

  Future<ApplicationItem> applyJob(int jobId, List<int> shiftIds) async {
    final data = await _send(
      'POST',
      '/students/applications',
      body: {'jobId': jobId, 'shiftIds': shiftIds},
    );
    return ApplicationItem.fromJson(data as Map<String, dynamic>);
  }

  Future<void> withdrawApplication(int id) =>
      _send('DELETE', '/students/applications/$id');

  Future<void> setSaved(int jobId, bool saved) =>
      _send(saved ? 'PUT' : 'DELETE', '/students/saved/$jobId');

  Future<List<CommentItem>> getComments(int jobId) async {
    final data = await _send('GET', '/jobs/$jobId/comments');
    return _toList(data is Map ? data['comments'] : null, CommentItem.fromJson);
  }

  Future<CommentItem> addComment(int jobId, String content,
      {int? parentId}) async {
    final data = await _send('POST', '/jobs/$jobId/comments', body: {
      'content': content.trim(),
      if (parentId != null) 'parentId': parentId,
    });
    return CommentItem.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteComment(int id) => _send('DELETE', '/comments/$id');

  Future<void> flagComment(int id, String reason) =>
      _send('POST', '/comments/$id/flag', body: {'reason': reason});

  Future<List<NoticeItem>> getNotices() async =>
      _toList(await _send('GET', '/notifications'), NoticeItem.fromJson);

  /// Số chưa đọc và thông báo mới nhất trong số đó.
  Future<(int, NoticeItem?)> getUnread() async {
    final data = await _send('GET', '/notifications/unread');
    if (data is! Map<String, dynamic>) return (0, null);
    final latest = data['latest'];
    return (
      _toInt(data['unread']),
      latest is Map<String, dynamic> ? NoticeItem.fromJson(latest) : null,
    );
  }

  Future<void> markRead(int id) => _send('PATCH', '/notifications/$id/read');

  Future<void> markAllRead() => _send('PATCH', '/notifications/read-all');

  Future<List<OpenShiftItem>> getOpenShifts() async {
    final data = await _send('GET', '/shifts');
    if (data is! List) return [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(OpenShiftItem.fromJson)
        .toList();
  }

  Future<List<MyShiftItem>> getMyShifts() async {
    final data = await _send('GET', '/students/my-shifts');
    if (data is! List) return [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(MyShiftItem.fromJson)
        .toList();
  }

  Future<void> claimShift(int shiftId) async {
    await _send('POST', '/shifts/$shiftId/claim', body: {});
  }

  Future<void> cancelShift(int claimId) =>
      _send('POST', '/shifts/$claimId/cancel');

  Future<CheckInResult> checkIn(
    int shiftClaimId,
    double latitude,
    double longitude,
  ) async {
    final data = await _send(
      'POST',
      '/shifts/$shiftClaimId/check-in',
      body: {'latitude': latitude, 'longitude': longitude},
    );
    return CheckInResult.fromJson(data as Map<String, dynamic>);
  }

  Future<CheckOutResult> checkOut(
    int shiftClaimId,
    double latitude,
    double longitude,
  ) async {
    final data = await _send(
      'POST',
      '/shifts/$shiftClaimId/check-out',
      body: {'latitude': latitude, 'longitude': longitude},
    );
    return CheckOutResult.fromJson(data as Map<String, dynamic>);
  }

  /// Gửi giải trình cho vi phạm, hoặc khiếu nại khi công bị từ chối.
  Future<void> explainShift(int claimId, String content) =>
      _send('POST', '/shifts/$claimId/explain', body: {'content': content});

  Future<void> rateShift(int claimId, int stars, String comment) =>
      _send('POST', '/shifts/$claimId/rating', body: {
        'stars': stars,
        if (comment.isNotEmpty) 'comment': comment,
      });

  /// [period] theo dạng 2027-01.
  Future<IncomeItem> getIncome(String period) async {
    final data = await _send('GET', '/students/income?period=$period');
    return data is Map<String, dynamic>
        ? IncomeItem.fromJson(data)
        : const IncomeItem();
  }

  Future<List<PayrollItem>> getPayroll() async {
    final data = await _send('GET', '/students/payroll');
    if (data is! List) return [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(PayrollItem.fromJson)
        .toList();
  }

  Future<void> reportJob(
    int jobId,
    String description, {
    String? evidenceUrl,
  }) async {
    final cleanedUrl = evidenceUrl?.trim() ?? '';
    await _send(
      'POST',
      '/students/reports',
      body: {
        'jobId': jobId,
        'description': description.trim(),
        if (cleanedUrl.isNotEmpty) 'evidenceUrl': cleanedUrl,
      },
    );
  }
}
