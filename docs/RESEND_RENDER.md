# HakiJob Online · Render và Resend

## 1. Chạy bản đồ án khi chưa có tên miền

Bạn có thể tạo dịch vụ trước, rồi bổ sung email sau. Chức năng đăng ký và đăng nhập hiện dùng mật khẩu. Resend chỉ gửi mã **quên mật khẩu**. Chưa cấu hình Resend thì đừng quên lưu mật khẩu riêng trong trình quản lý mật khẩu.

1. Nếu mật khẩu PostgreSQL hoặc JWT đã hiện trong ảnh hay nhật ký, [đặt lại mật khẩu chủ sở hữu Supabase](https://supabase.com/docs/guides/database/connecting-to-postgres) và cập nhật ngay các kết nối dùng tài khoản đó. Với dịch vụ cũ, thay chuỗi kết nối và khóa JWT cũ bằng giá trị mới, sau đó lưu và triển khai. Đổi JWT sẽ yêu cầu đăng nhập lại. Cập nhật cả tệp cấu hình chủ sở hữu dùng khi tạo Admin. Không sao chép các khóa này sang dịch vụ mới.
2. [Mở cấu hình triển khai HakiJob](https://render.com/deploy?repo=https://github.com/doubleD1302/nhomBaKhi/tree/hakijob-cloud). Đăng nhập đúng tài khoản Render, kiểm tra nhánh `hakijob-cloud`, dịch vụ `hakijob-online`, gói Free, vùng Singapore. Xem lại chi phí hiển thị trước khi xác nhận. Tránh chọn lại Blueprint nếu dịch vụ mới đã được tạo.
3. Trên máy Windows đã khởi tạo Supabase, chạy lệnh dưới đây ở gốc repo. Thay giá trị trong ngoặc nhọn bằng Project Ref từ Supabase. Dán kết quả từ clipboard thẳng vào **DATABASE_URL** của Render. Dùng máy riêng, tắt đồng bộ và lịch sử clipboard trước khi sao chép. Không dán vào chat.

```powershell
.\tools\HakiJob-Cloud.ps1 -Action CopyUrl -ProjectRef '<PROJECT_REF>'
# Dán vào Render, sau đó xóa clipboard.
Set-Clipboard -Value ' '
```

4. Tạo dịch vụ. [Blueprint](../render.yaml) đặt Node.js 24, thư mục `backend`, lệnh build `npm ci --omit=dev`, lệnh chạy `npm start`, Health Check `/ready`. Render tạo JWT riêng. APP_ENV và NODE_ENV đều là `production`, DATABASE_SCHEMA là `hakijob_live`, PASSWORD_RECOVERY là `auto`. Để trống CORS_ORIGIN nếu chỉ dùng Android. Không thêm `*`. Không chạy seed hoặc db:setup.
5. Chờ **Live**, sao chép URL công khai chính xác từ đầu trang dịch vụ. Mở đường dẫn `/ready`. Cần thấy `database: ok`, `environment: production`, `version: 1.2.0`. Trường `passwordRecovery` sẽ là `false` khi chưa cấu hình gửi thư.

## 2. Xác minh tên miền trên Resend

- Tạo tài khoản tại [Resend](https://resend.com/signup). Để gửi cho người dùng khác, bạn cần một tên miền mà bạn hoặc nhóm có quyền chỉnh DNS. Tên miền dùng cho email độc lập với URL ứng dụng trên Render. Bạn có thể dùng tên miền sẵn có của nhóm nếu được phép.
- Trong [Domains](https://resend.com/domains), chọn **Add Domain** và nhập tên miền con, ví dụ `mail.example.com`. Thay `example.com` bằng tên miền thật. Không nhập `https://`, địa chỉ Gmail hay tên miền dùng chung của Render.
- Trong mục **Records**, sao chép đúng tất cả bản ghi bắt buộc cho gửi thư mà Resend hiển thị. Thông thường có TXT cho DKIM và các bản ghi TXT/SPF, MX cho Return-Path. Tại nơi quản lý DNS, đối chiếu từng trường Type, Name, Value, Priority. Nếu nhà cung cấp tự thêm phần tên miền, tránh nhập lặp đuôi. Giữ nguyên bản ghi MX nhận thư hiện có. Không cần bật nhận thư trên Resend để gửi mã.
- Quay lại Resend, xác nhận đã thêm bản ghi và chờ **Verified**. Nếu còn Pending, kiểm tra lại tên bản ghi và quá trình cập nhật DNS theo [hướng dẫn chính thức](https://resend.com/docs/add-a-domain).
- Nếu chưa có tên miền, địa chỉ thử trên `resend.dev` chỉ gửi đến email sở hữu tài khoản Resend theo [giới hạn thử nghiệm](https://resend.com/docs/knowledge-base/403-error-resend-dev-domain). Để dịch vụ chung ở trạng thái tắt gửi thư cho tới lúc có tên miền xác minh.

## 3. Kết nối với HakiJob

Mở [API Keys](https://resend.com/api-keys), chọn **Create API Key**, đặt tên `hakijob-render`, chọn **Sending access** và giới hạn vào miền vừa xác minh. Lưu khóa trong trình quản lý mật khẩu. Không đưa khóa vào GitHub, APK, tài liệu, ảnh hoặc tin nhắn.

Trong Render, chọn đúng dịch vụ **hakijob-online → Environment → Edit**. Thêm **cùng lúc** ba biến dưới đây. Thay các giá trị ví dụ bằng thông tin thật, không thêm dấu nháy ngoài giá trị.

| Tên biến | Điền gì |
|---|---|
| `RESEND_API_KEY` | Khóa gửi thư mới tạo trên Resend |
| `MAIL_FROM` | Ví dụ `HakiJob <no-reply@mail.example.com>` với đúng đuôi miền đã xác minh |
| `SUPPORT_EMAIL` | Hộp thư nhóm thực sự đọc được. Có thể dùng Gmail của nhóm. Địa chỉ này hiện công khai trên trang chính sách |

Giữ `PASSWORD_RECOVERY=auto`. Chọn **Save and deploy**. Không thay lại JWT hoặc DATABASE_URL khi chỉ cập nhật email. Nếu mới chỉ có một phần cấu hình, hãy đợi đủ cả ba biến rồi lưu. Để tắt khi có lỗi, đặt `PASSWORD_RECOVERY=disabled` và triển khai lại. Xem [biến môi trường Render](https://render.com/docs/configure-environment-variables) và [quyền API key Resend](https://resend.com/docs/api-reference/api-keys/create-api-key).

## 4. Kiểm tra và đóng gói

Dùng URL thật của dịch vụ mới, bỏ dấu gạch chéo cuối. Trên máy Windows có sẵn Flutter, Java, Android SDK và Node.js 24, chạy ở gốc repo.

```powershell
$base = 'https://TEN-DICH-VU.onrender.com'
node backend/scripts/check-deployment.js $base
if ($LASTEXITCODE) { throw 'Kiểm tra lại máy chủ trước khi build' }
.\tools\Build-HakiJob.ps1 -Online -ApiUrl "$base/api"
```

- APK nằm ở `client-flutter/build/app/outputs/flutter-apk/app-release.apk`. Mã gói `com.nhombakhi.studentjobs.online` dùng khóa nội bộ riêng. Bản đồ án đọc trạng thái email lúc build. Nếu APK được tạo khi email còn tắt, cần build và cài đè bản Online sau khi bật để thấy nút **Quên mật khẩu**.
- Kiểm tra `/ready` có `passwordRecovery: true`. Trạng thái này chỉ xác nhận đã cấu hình. Đăng ký một tài khoản kiểm thử bằng hộp thư do bạn kiểm soát, đăng xuất, chọn **Quên mật khẩu**, yêu cầu mã, kiểm tra [Resend Emails](https://resend.com/emails) và hộp thư. Mã gồm 8 chữ số, dùng một lần trong 10 phút. Đổi mật khẩu, đăng nhập bằng mật khẩu mới và xác minh phiên cũ đã hết hiệu lực.
- Nếu API trả 202 nhưng không có thư, hãy kiểm tra địa chỉ đã đăng ký, chờ ít nhất một phút giữa hai yêu cầu, xem trạng thái gửi và thư rác. 503 ở bước xin mã thường báo chức năng đang tắt. Lỗi 403 từ Resend cần kiểm tra miền gửi, quyền khóa và giới hạn địa chỉ thử. Không gửi mã OTP cho người khác.
- APK Cloud USB cũ vẫn phụ thuộc cáp. Bản Online dùng API HTTPS. Khi phát hành công khai, xem thêm [các bước ký chính thức và vận hành](PHAT_HANH_1.2.md).
