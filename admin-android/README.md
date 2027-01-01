# HakiJob Admin

Ứng dụng Android viết bằng Java và XML cho quản trị viên và nhà tuyển dụng. Ứng dụng dành cho sinh viên nằm ở [`client-flutter`](../client-flutter).

Mở thư mục `admin-android` bằng Android Studio, chọn Build Variant rồi bấm Run.

| Build Variant | Máy chủ | Mã gói |
| --- | --- | --- |
| `onlineDebug`, `onlineRelease` | Render, qua HTTPS | `com.nhombakhi.hakijob.admin` |
| `demoDebug`, `demoRelease` | `127.0.0.1:3000` qua `adb reverse` | `com.nhombakhi.hakijob.admin.demo` |
| `cloudusbDebug`, `cloudusbRelease` | `127.0.0.1:3310` qua `adb reverse` | `com.nhombakhi.hakijob.admin.cloudusb` |

```powershell
.\gradlew.bat testDemoDebugUnitTest      # kiểm thử
..\tools\Build-HakiJob.ps1 -App admin -Online   # APK phát hành đã ký
```

## Cấu trúc

- `LoginActivity`, `RegisterActivity`, `RecoveryActivity`: đăng nhập, đăng ký nhà tuyển dụng, đặt lại mật khẩu.
- `DashboardActivity` mở trang chủ theo vai trò. Quản trị viên có Công ty, Tin đăng, Báo cáo, Thống kê. Nhà tuyển dụng có Tin đăng, Ứng viên, Ca làm, Công ty.
- `ApiClient`, `ApiService`: Retrofit và OkHttp. Khi máy chủ trả HTTP 401, ứng dụng xóa phiên và quay về màn hình đăng nhập.
- `TokenStore`: mã hóa token bằng AES-GCM với khóa trong Android Keystore.

Tài khoản sinh viên không đăng nhập được ở đây. Quản trị viên dùng tài khoản được cấp, không tự đăng ký.
