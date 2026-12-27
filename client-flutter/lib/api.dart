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
    );
  }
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
  });

  final String fullName;
  final String phone;
  final String school;
  final String major;
  final int? studyYear;
  final String skills;
  final String bio;

  StudentProfile copyWith({
    String? fullName,
    String? phone,
    String? school,
    String? major,
    int? studyYear,
    String? skills,
    String? bio,
  }) {
    return StudentProfile(
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      school: school ?? this.school,
      major: major ?? this.major,
      studyYear: studyYear ?? this.studyYear,
      skills: skills ?? this.skills,
      bio: bio ?? this.bio,
    );
  }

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
  });

  final int id;
  final int jobId;
  final String title;
  final String status;
  final String appliedAt;

  factory ApplicationItem.fromJson(Map<String, dynamic> json) {
    return ApplicationItem(
      id: _toInt(json['id']),
      jobId: _toInt(json['jobId']),
      title: (json['title'] ?? '').toString(),
      status: (json['status'] ?? 'CHO_DUYET').toString(),
      appliedAt: (json['appliedAt'] ?? '').toString(),
    );
  }
}

abstract interface class ShiftSlot {
 int get id;
 String get workDate;
 String get startTime;
 String get endTime;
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
  });

  final int id;
  final String period;
  final double totalHours;
  final int totalAmount;
  final String status;
  final String company;

  factory PayrollItem.fromJson(Map<String, dynamic> json) {
    return PayrollItem(
      id: _toInt(json['id']),
      period: (json['period'] ?? '').toString(),
      totalHours: _toDouble(json['totalHours']),
      totalAmount: _toInt(json['totalAmount']),
      status: (json['status'] ?? 'CHO_DUYET').toString(),
      company: (json['company'] ?? '').toString(),
    );
  }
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
  }) async {
    final query = <String, String>{};
    if (area != null && area.trim().isNotEmpty) query['area'] = area.trim();
    if (categoryId != null) query['category'] = categoryId.toString();
    if (minWage != null && minWage > 0) query['minWage'] = minWage.toString();
    if (scheduleOnly) query['schedule'] = 'true';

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

  Future<JobItem> getJobDetail(int jobId) async {
    final data = await _send('GET', '/jobs/$jobId');
    return JobItem.fromJson(data as Map<String, dynamic>);
  }

  Future<StudentProfile> getProfile() async {
    final data = await _send('GET', '/students/profile');
    return StudentProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<void> updateProfile({
    required String fullName,
    required String phone,
    required String school,
    required String major,
    required int studyYear,
    required String skills,
    required String bio,
  }) async {
    await _send(
      'PATCH',
      '/students/profile',
      body: {
        'fullName': fullName.trim(),
        'phone': phone.trim(),
        'school': school.trim(),
        'major': major.trim(),
        'studyYear': studyYear,
        'skills': skills.trim(),
        'bio': bio.trim(),
      },
    );
    if (_user != null) {
      final updated = UserInfo(
        id: _user!.id,
        email: _user!.email,
        fullName: fullName.trim(),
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

  Future<ApplicationItem> applyJob(int jobId) async {
    final data = await _send(
      'POST',
      '/students/applications',
      body: {'jobId': jobId},
    );
    return ApplicationItem.fromJson(data as Map<String, dynamic>);
  }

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
