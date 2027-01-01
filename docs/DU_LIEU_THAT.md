# HakiJob · Dữ liệu thật trên Supabase

Cả phần Flutter và phần Android Java gọi chung Express qua REST. Express dùng thư viện `pg` để đọc và ghi PostgreSQL. Mật khẩu cơ sở dữ liệu chỉ nằm ở phía máy chủ. JWT xác thực phiên ứng dụng, bcrypt băm mật khẩu người dùng.

| Cách chạy | API | Dữ liệu |
|---|---|---|
| HakiJob Demo | Máy tính qua USB, cổng 3000 | PGlite và tài khoản mẫu |
| HakiJob Cloud USB | Máy tính qua USB, cổng 3310 | Supabase, schema `hakijob_live` |
| HakiJob phát hành | Web Service HTTPS trên Render sau khi triển khai | Cùng schema `hakijob_live` |

Cloud USB phục vụ nhóm phát triển trên máy và điện thoại tin cậy. Ứng dụng yêu cầu máy tính có Internet, bật gỡ lỗi USB và giữ kết nối. Bản này lưu dữ liệu thật, chưa hỗ trợ gửi mã email. Kết nối HTTP chỉ dùng địa chỉ loopback qua ADB. Tắt gỡ lỗi USB khi dùng xong. Bản phát hành yêu cầu HTTPS.

## Xem và kiểm tra dữ liệu

1. Đăng nhập [Supabase Dashboard](https://supabase.com/dashboard/projects) bằng tài khoản có quyền quản lý dự án. Trong **Table Editor**, chọn schema **hakijob_live**. Schema **public** của nhóm chứa cả dữ liệu bài tập.
2. Dùng **SQL Editor** chạy [status.sql](../backend/database/supabase/status.sql) để lấy số lượng, tránh chụp thông tin cá nhân hoặc cột mật khẩu khi báo cáo. Khi mới cài, có 15 bảng bật RLS, 6 nhóm việc, chưa có tài khoản hoặc tin.
3. Trên máy đã khởi tạo, mở PowerShell ở gốc repo rồi chạy hai dòng sau. Thay chuỗi trong ngoặc nhọn bằng Project Ref từ trang dự án.

```powershell
$ref = '<PROJECT_REF>'
.\tools\HakiJob-Cloud.ps1 -Action Check -ProjectRef $ref
```

Công cụ kiểm tra kết nối bằng vai trò API, khởi động tạm Express trên loopback, gọi năm API rồi dừng. Kết quả cần có `rls=15`, `readable_old_tables=0` và `direct_access=false`. Bốn API công khai trả 200. Yêu cầu thiếu token tới trang quản trị trả 401.

## Đưa tin tuyển dụng đầu tiên lên ứng dụng

1. Chủ dự án tạo tài khoản quản trị bằng lệnh dưới đây với tệp cấu hình chủ sở hữu. Nhập email của người chịu trách nhiệm và mật khẩu riêng ít nhất 12 ký tự, tối đa 72 byte UTF-8. Công cụ ẩn mật khẩu. Không truyền trực tiếp trên dòng lệnh.
2. Nhà tuyển dụng tự đăng ký, điền tên công ty, mã số thuế, địa chỉ, người liên hệ và URL HTTPS của giấy phép. Chỉ chia sẻ với người kiểm duyệt có quyền xem. Không đặt giấy tờ nhạy cảm ở đường dẫn công khai.
3. Quản trị viên đối chiếu doanh nghiệp và người đại diện trước khi duyệt. Hệ thống chỉ kiểm tra các trường bắt buộc, chưa tự đối chiếu với cơ quan đăng ký kinh doanh.
4. Doanh nghiệp đã xác minh đăng tin, ghi đúng địa điểm, lương và số người. Quản trị viên kiểm tra, duyệt tin. Sinh viên đăng ký bằng email của mình rồi xem danh sách. Khi chưa có tin đủ điều kiện, danh sách trống là đúng.
5. Dữ liệu mẫu tối thiểu cho bảo vệ gồm 25 nhà tuyển dụng, 80 tin, 200 sinh viên, 300 ca và 500 bản ghi chấm công. Chỉ nạp bộ này vào môi trường demo. Không gắn nhãn xác minh cho tin sao chép hoặc nhập lại email, hồ sơ, mật khẩu cũ.

```powershell
$owner = 'D:\Duong-dan-rieng\owner.env'
.\tools\HakiJob-Cloud.ps1 -Action Admin -ProjectRef $ref -OwnerEnv $owner
.\tools\Start-CloudUsb.ps1 -ProjectRef $ref -InstallApk 'F:\HakiJob_Cloud\HakiJob-1.2.0-cloud-usb.apk'
# Các lần sau
.\tools\Start-CloudUsb.ps1 -ProjectRef $ref
```

Để tự build, dùng Flutter và Android SDK của dự án với `.\tools\Build-HakiJob.ps1 -CloudUsb`. Hai APK mang mã gói `com.nhombakhi.studentjobs.cloudusb` và `com.nhombakhi.hakijob.admin.cloudusb`. Khóa ký thử nội bộ được tạo riêng trong hồ sơ Windows.

## Khởi tạo một lần trên dự án Supabase khác

Bỏ qua mục này nếu máy đã chạy được Check. Trên Windows, cài Node.js 24 rồi chạy `npm ci` trong `backend`. Mở **Connect → Session pooler** trên Supabase. Lấy host thật từ dashboard, chế độ Session cổng 5432, database `postgres`. Lưu riêng một tệp ngoài Git và thư mục đồng bộ, chỉ có dòng `DATABASE_URL=postgresql://postgres.<PROJECT_REF>:<MAT_KHAU_DA_MA_HOA_URL>@<HOST_POOLER>:5432/postgres`. Không đưa tệp vào APK, GitHub hay cửa sổ chat.

```powershell
$owner = 'D:\Duong-dan-rieng\owner.env'
$ref = '<PROJECT_REF>'
.\tools\HakiJob-Cloud.ps1 -Action Init -ProjectRef $ref -OwnerEnv $owner
.\tools\HakiJob-Cloud.ps1 -Action Check -ProjectRef $ref
```

- Init chạy trong một giao dịch. Nếu đã có schema hoặc vai trò, giao dịch dừng. Công cụ giữ nguyên public và không chạy seed. Tránh chạy trực tiếp các tệp SQL cũ, db:setup hoặc db:upgrade lên dự án dùng chung.
- API kết nối bằng `hakijob_api`, chỉ tìm bảng trong `hakijob_live`. Cấp quyền theo nghiệp vụ và bật RLS trên từng bảng. Vai trò ứng dụng không thể thêm quản trị viên, đổi cột vai trò hoặc sửa nhãn môi trường. Express kiểm tra quyền từng người dùng. Các vai trò Supabase `anon` và `authenticated` không được cấp quyền vào schema.
- Hai schema vẫn chung máy chủ, chủ sở hữu và hạn mức. Người có quyền postgres có thể truy cập cả hai. Trước khi mở cho công chúng, rà lại người có quyền, các máy chủ còn dùng tài khoản chủ, luân chuyển bí mật có phối hợp và kiểm tra bản sao lưu bằng cách khôi phục trên môi trường riêng. Nên dùng dự án độc lập khi tách vận hành khỏi lớp học.
- Windows DPAPI bảo vệ thông tin kết nối API và khóa JWT cục bộ tại `%LOCALAPPDATA%\HakiJob\cloud\<PROJECT_REF>.dpapi`. Tệp gắn với tài khoản Windows và máy hiện tại. Khi đổi máy, dùng kho bí mật của nhóm hoặc cấp lại thông tin truy cập có kiểm soát. Tệp owner cũ do nhóm quản lý riêng.
- TLS kiểm tra tên miền và chuỗi chứng chỉ. CA công khai [Supabase Root 2021](https://supabase-downloads.s3-ap-southeast-1.amazonaws.com/prod/ssl/prod-ca-2021.crt) nằm tại `backend/database/supabase/prod-ca-2021.crt`. Khi nhà cung cấp thay CA, tải lại từ Database Settings, xác minh và cập nhật kiểm thử. Không tắt kiểm tra TLS.

## Đưa API lên Render để dùng không cần cáp

Dùng [hướng dẫn Render và Resend](RESEND_RENDER.md). Tạo dịch vụ riêng trên nhánh `hakijob-cloud`. Dùng [render.yaml](../render.yaml) hoặc cấu hình thủ công như sau.

| Mục | Giá trị |
|---|---|
| Root Directory | `backend` |
| Build / Start | `npm ci --omit=dev` / `npm start` |
| Health Check | `/ready` |
| NODE_VERSION | `24` |
| APP_ENV và NODE_ENV | `production` |
| DATABASE_SCHEMA | `hakijob_live` |
| DATABASE_URL | Session pooler của `hakijob_api`. Dùng lệnh CopyUrl bên dưới rồi dán riêng vào Render |
| JWT_SECRET | Render tạo ngẫu nhiên hoặc dùng bí mật mới ít nhất 32 ký tự |
| PASSWORD_RECOVERY | `auto` trên Render. Chưa có cấu hình gửi thư thì tính năng tắt |
| SUPPORT_EMAIL | Hộp thư hỗ trợ thật của nhóm khi bật email |
| MAIL_FROM và RESEND_API_KEY | Khi bật email, thêm đồng thời hai biến này cùng SUPPORT_EMAIL |

```powershell
.\tools\HakiJob-Cloud.ps1 -ProjectRef $ref -Action CopyUrl
# Sau khi dán vào Render, xóa nội dung và lịch sử clipboard.
Set-Clipboard -Value ' '
node backend/scripts/check-deployment.js https://TEN-DICH-VU.onrender.com
```

Chỉ chạy CopyUrl trên máy riêng, tắt đồng bộ clipboard và tránh ghi hình. Không dùng chuỗi của postgres. JWT dùng riêng cho Render nên cần đăng nhập lại khi chuyển bản. Không cần Supabase service key trong ứng dụng. Đợi cả năm phép kiểm tra đạt và thử gửi thư khôi phục trước khi ký APK chính thức theo [hướng dẫn phát hành](PHAT_HANH_1.2.md). Render Free phục vụ đồ án, có thể ngủ sau 15 phút. API chạy trên máy tính chưa đáp ứng mục giảng viên truy cập từ bên ngoài.

## Căn cứ kỹ thuật

- Học phần INT4211, tài liệu 25 đề tài, trang 2–3 quy định kiến trúc và Session pooler. Trang 5 nêu yêu cầu backend. Trang 52–54 mô tả đề tài 25 và dữ liệu mẫu. Trang 55–58 hướng dẫn deploy, Retrofit, Flutter HTTP và kiểm tra từ máy khác. Slide giới thiệu trang 15 hướng dẫn đọc phụ lục.
- Giáo trình nêu Node.js 20. Dự án chọn Node.js 24 LTS cho triển khai vì [Node.js 20 đã hết hỗ trợ](https://nodejs.org/en/about/previous-releases). Báo giảng viên về khác biệt này khi nộp.
- Supabase hướng dẫn [chọn pooler cho Express](https://supabase.com/docs/guides/database/connecting-to-postgres), [xác minh TLS](https://supabase.com/docs/guides/database/psql) và [giới hạn quyền Data API](https://supabase.com/docs/guides/database/hardening-data-api).
- Đối chiếu [cấu hình Render](https://render.com/docs/blueprint-spec), [hạn chế gói Free](https://render.com/docs/free) và [xác minh miền gửi email Resend](https://resend.com/docs/dashboard/domains/introduction).
