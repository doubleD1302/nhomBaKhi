# HakiJob cho sinh viên

Ứng dụng Flutter để tìm việc, ứng tuyển, xem lịch làm và chấm công. Ứng dụng quản lý nằm ở [`admin-android`](../admin-android).

Chạy các lệnh sau từ thư mục `client-flutter`.

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=https://nhombakhi-backend.onrender.com/api
flutter analyze
flutter test
```

Tạo APK phát hành đã ký từ thư mục gốc của dự án:

```powershell
.\tools\Build-HakiJob.ps1 -App client -Online
```

Mã gói của bản online là `com.nhombakhi.studentjobs.online`, ký cùng khóa với bản 1.3.0 nên cài đè được.

## Tài khoản

- Đăng ký trên ứng dụng này luôn tạo tài khoản sinh viên.
- `AuthGate` khôi phục phiên bằng `GET /auth/me`. Tài khoản nhà tuyển dụng hoặc quản trị viên bị từ chối kèm lời nhắc dùng HakiJob Admin.
- Máy chủ kiểm tra quyền cho từng yêu cầu. Khi nhận HTTP 401, ứng dụng yêu cầu đăng nhập lại.

## Máy chủ trên máy tính

Chạy `tools/Start-Demo.ps1` rồi cài bản demo tạo bằng `.\tools\Build-HakiJob.ps1 -App client`. Trên Android Emulator có thể chạy `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api`.
