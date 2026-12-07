import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Quản lý trạng thái dùng chung của ứng dụng sinh viên theo mô hình ChangeNotifier.
class StudentStore extends ChangeNotifier {
  StudentStore({ThemeMode initialThemeMode = ThemeMode.light})
      : _themeMode = initialThemeMode;

  static const String _themeModeKey = 'theme_mode';

  ThemeMode _themeMode;
  int _applicationsRevision = 0;
  int _jobsRevision = 0;
  int _shiftsRevision = 0;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  int get applicationsRevision => _applicationsRevision;
  int get jobsRevision => _jobsRevision;
  int get shiftsRevision => _shiftsRevision;

  Future<void> loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final isDark = prefs.getBool(_themeModeKey) ?? false;
    final nextMode = isDark ? ThemeMode.dark : ThemeMode.light;
    if (nextMode != _themeMode) {
      _themeMode = nextMode;
      notifyListeners();
    }
  }

  Future<void> toggleThemeMode() async {
    _themeMode =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_themeModeKey, _themeMode == ThemeMode.dark);
  }

  void notifyApplicationSubmitted() {
    _applicationsRevision++;
    notifyListeners();
  }

  void notifyAvailabilityChanged() {
    _jobsRevision++;
    notifyListeners();
  }

  void notifyShiftUpdated() {
    _shiftsRevision++;
    notifyListeners();
  }

  void resetSessionRevisions() {
    _applicationsRevision = 0;
    _jobsRevision = 0;
    _shiftsRevision = 0;
    notifyListeners();
  }
}
