# HakiJob 1.4.0 · Chạy thử và phát hành

Bản dùng thử sử dụng dữ liệu giả trên máy tính và mã gói Android riêng. Phiên bản chính thức cần URL HTTPS, email và khóa sản xuất. Không tải AAB demo lên Google Play.

## Dùng bản demo với điện thoại hoặc máy ảo

1. Cài Node.js 24 LTS, Android Platform Tools và trình điều khiển USB phù hợp. Cho phép gỡ lỗi USB trên điện thoại thử nghiệm. Kiểm tra đúng thiết bị bằng `adb devices`.
2. Trong PowerShell tại thư mục dự án hoặc gói bàn giao, chạy `.\tools\Start-Demo.ps1`. Nếu có nhiều thiết bị, thêm `-Serial MA_THIET_BI`. Script kết nối cổng 3000, cài thư viện khi còn thiếu, tạo cơ sở dữ liệu mẫu riêng và hiển thị ba tài khoản ở cửa sổ máy chủ. Giữ cửa sổ mở.
3. Cài cả hai ứng dụng. **HakiJob Admin Demo** nhận tài khoản quản trị hoặc nhà tuyển dụng. **HakiJob Demo** nhận tài khoản sinh viên. Không cần gỡ phiên bản trước.
4. Mở `http://127.0.0.1:3000/ready` trên máy tính. Cần thấy demo, 1.3.0 và database ok. Nếu máy chủ đang chạy và vừa cắm lại USB, chỉ cần chạy `adb reverse tcp:3000 tcp:3000`. Khi kết thúc, nhấn Ctrl+C trong cửa sổ chạy máy chủ và dùng `adb reverse --remove tcp:3000` trên đúng thiết bị.
5. Quên mật khẩu trên bản cục bộ dùng mã hiện tại cửa sổ máy chủ. Không dùng địa chỉ cá nhân thật. Nút xóa tài khoản mở trang xác nhận, yêu cầu lại mật khẩu. Để thử xóa, hãy đăng ký tài khoản giả dùng riêng.

## Build lại trên Windows

Tại thư mục dự án đặt JAVA_HOME trỏ tới JDK tương thích với Android Gradle Plugin. Cài Flutter và Android SDK rồi chạy trong PowerShell.

```powershell
.\tools\Build-HakiJob.ps1 -Online       # hai APK dùng máy chủ thật, để nộp
.\tools\Build-HakiJob.ps1               # hai APK demo
.\tools\Build-HakiJob.ps1 -App admin    # chỉ HakiJob Admin
.\tools\Build-HakiJob.ps1 -App client   # chỉ HakiJob cho sinh viên
```

Kết quả nằm trong thư mục `release`, tên dạng `HakiJob-Admin-1.4.0-online.apk` và `HakiJob-Client-1.4.0-online.apk`, kèm mã SHA-256 in ra màn hình. Mã phiên bản là 11. Máy chủ vẫn là API 1.3.0, không cần triển khai lại.

| Bản | Mã gói Admin | Mã gói Client |
| --- | --- | --- |
| online | `com.nhombakhi.hakijob.admin` | `com.nhombakhi.studentjobs.online` |
| demo | `com.nhombakhi.hakijob.admin.demo` | `com.nhombakhi.studentjobs.demo` |
| cloudusb | `com.nhombakhi.hakijob.admin.cloudusb` | `com.nhombakhi.studentjobs.cloudusb` |

Bản Client online cài đè lên HakiJob Online 1.3.0. Nhà tuyển dụng và quản trị viên đang dùng bản gộp cần cài thêm HakiJob Admin rồi đăng nhập lại, dữ liệu trên máy chủ giữ nguyên. Logo công ty đã chọn ở bản cũ chỉ lưu trên máy nên phải chọn lại.

Kiểm thử app Admin bằng `.\gradlew.bat testDemoDebugUnitTest` trong `admin-android`, app Client bằng `flutter test` trong `client-flutter`.

Khóa ký demo ở `%LOCALAPPDATA%\HakiJob\signing`. Mật khẩu được Windows DPAPI bảo vệ theo tài khoản người dùng. Giữ khóa ngoài Git. Không dùng khóa demo để ký production. Nếu chuyển máy, tệp DPAPI riêng lẻ không đủ để khôi phục.

## Chuẩn bị máy chủ chính thức

1. Theo [hướng dẫn Supabase và Render](DU_LIEU_THAT.md). Mẫu `render.yaml` dùng gói Free cho đồ án. Trước khi vận hành công khai, đánh giá dung lượng, sao lưu và chọn gói phù hợp.
2. Đặt APP_ENV và NODE_ENV bằng production. Điền DATABASE_URL, JWT_SECRET ngẫu nhiên riêng, SUPPORT_EMAIL, RESEND_API_KEY và MAIL_FROM của miền đã xác minh trên Resend. Dùng DATABASE_CA khi đầu cuối PostgreSQL yêu cầu CA riêng. Để trống CORS_ORIGIN nếu không cần truy cập chéo nguồn từ web.
3. Dùng Node.js 24 và `npm ci` trong backend. Trên Supabase, dùng công cụ `HakiJob-Cloud.ps1` một lần cho schema mới. Đặt `DATABASE_SCHEMA=hakijob_live` và cấp URL của vai trò `hakijob_api` cho Render. Các lệnh db:setup và db:upgrade dành cho mô hình public tách riêng. Khi nâng cấp, sao lưu và thử khôi phục trước. Từ 1.2.4 lên 1.3.0, chạy `HakiJob-Cloud.ps1 -Action Upgrade` trước khi triển khai máy chủ mới. Không nạp mẫu vào dữ liệu thật.
4. Chạy `npm start`, kiểm tra /ready và /health. Xem xét cảnh báo lỗi đăng nhập, chấm công, tính lương và gửi thư. Thử khôi phục tài khoản với hộp thư thật do nhóm kiểm soát. Thử từ chối kết nối CSDL khi chứng thư sai.
5. Trước khi phát hành, xác nhận quy định vào sớm 15 phút, ra muộn 30 phút và cách xử lý giờ ngoài lịch với đơn vị sử dụng. Cấu hình bán kính GPS bằng CHECK_IN_RADIUS_METERS, mặc định 200 m.
6. Dùng biến môi trường HAKI_KEY_FILE, HAKI_KEY_PASSWORD và HAKI_KEY_ALIAS cho khóa ký riêng hoặc khóa tải lên Play. Có thể đặt HAKI_ALIAS_PASSWORD nếu khác mật khẩu kho. Cấu hình biến trong kho bí mật của môi trường build. Lệnh `.\tools\Build-HakiJob.ps1 -Production -ApiUrl https://TEN-MIEN/api -Bundle` kiểm tra môi trường trước khi build. Bỏ `-Bundle` nếu cần APK. Kiểm tra chữ ký thật bằng apksigner và keytool. Giữ cùng khóa ký ứng dụng khi cập nhật.
7. Nếu cần quay lại phiên bản cũ, dừng nhận ghi, đối chiếu dữ liệu phát sinh sau mốc sao lưu, khôi phục bản sao trên môi trường riêng rồi chuyển lưu lượng sau khi kiểm tra. Không ghi đè database khi chưa đối soát công và lương.

## Google Play

- Chốt nội dung trang `/privacy`, `/terms` và `/delete-account`. Công bố URL trên miền HTTPS, thử bằng trình duyệt ngoài ứng dụng và khai báo liên kết trong Play Console. Đối chiếu thời hạn lưu bản sao, dữ liệu giờ công và nơi xử lý email thực tế.
- Khai báo Data safety cho dữ liệu hồ sơ, tài khoản, vị trí, báo cáo và lương theo hoạt động thực tế. Chuẩn bị tài khoản xét duyệt cô lập theo vai trò, hướng dẫn thao tác cần GPS, email hỗ trợ, ảnh chụp và phân loại nội dung.
- Thử bản được Play phân phối, nâng cấp cùng chữ ký, khả năng dùng trên thiết bị trang bộ nhớ 16 KB. Kiểm tra yêu cầu thử nghiệm kín của tài khoản cá nhân. Đọc [hướng dẫn kiểm thử](https://support.google.com/googleplay/android-developer/answer/14151465) và [yêu cầu về tài khoản](https://support.google.com/googleplay/android-developer/answer/13327111).
- Tên đề xuất là **HakiJob**. Mô tả ngắn đề xuất là “Tìm việc theo lịch học, nhận ca và đối chiếu giờ làm ngay trên điện thoại.”
