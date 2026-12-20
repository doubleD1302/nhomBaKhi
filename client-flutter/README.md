# HakiJob cho Android

Chạy các lệnh sau từ thư mục `client-flutter`. Flutter tự biên dịch cả phần Java/XML trong `android/management`.

```powershell
flutter pub get
flutter run
flutter analyze
flutter test
flutter build apk --debug
```

Cài tệp `build/app/outputs/flutter-apk/app-debug.apk` cho cả ba vai trò. Mã ứng dụng Android vẫn là `com.nhombakhi.studentjobs` để hỗ trợ cập nhật từ phiên bản sinh viên được ký cùng khóa.

## Tài khoản và điều hướng

- Chọn **Sinh viên** hoặc **Nhà tuyển dụng** khi đăng ký. Quản trị viên đăng nhập bằng tài khoản được cấp.
- `AuthGate` lấy vai trò từ phản hồi đăng nhập hoặc từ `GET /auth/me` khi khôi phục phiên.
- Sinh viên dùng các màn hình Flutter. Hai vai trò quản lý mở các Activity nội bộ qua kênh `hakijob/workspace`. Các Activity này chỉ nhận phiên trong bộ nhớ. Flutter quản lý việc lưu token và đăng xuất.
- Máy chủ kiểm tra quyền cho từng yêu cầu. Khi nhận HTTP 401, ứng dụng đóng các màn hình đang mở và yêu cầu đăng nhập lại.

## API thử nghiệm

Để dùng máy chủ cục bộ, chạy `npm run dev:local` ở thư mục `backend` sau khi đã cài phụ thuộc. Trong HakiJob, mở cài đặt ở màn hình đăng nhập và nhập `http://10.0.2.2:3000/api` trên Android Emulator. Có thể đặt địa chỉ lúc chạy bằng `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api`. Địa chỉ lưu trong cài đặt được ưu tiên. Khi thay đổi máy chủ, ứng dụng yêu cầu đăng nhập lại.
