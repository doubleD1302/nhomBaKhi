# HakiJob · Mã quên mật khẩu qua Gmail

Dùng Gmail của nhóm để gửi OTP qua Google Apps Script. Không cần mua tên miền. Phạm vi hiện tại là **quên mật khẩu** của tài khoản HakiJob đã đăng ký. Người dùng chưa phải nhập mã khi đăng ký. Gói Gmail cá nhân thường giới hạn 100 lượt người nhận mỗi ngày qua MailApp, tính chung các script dùng tài khoản đó. Xem [hạn mức Google](https://developers.google.com/apps-script/guides/services/quotas).

## 1. Tạo dự án Google

1. Đăng nhập bằng Gmail mà nhóm sẽ dùng để gửi thư. Mở [Google Apps Script](https://script.google.com/home) rồi chọn **New project / Dự án mới**. Đặt tên **HakiJob OTP**.
2. Chọn tệp **Code.gs**, xóa hàm mẫu rồi dán toàn bộ nội dung [Code.gs của HakiJob](../tools/google-apps-script/Code.gs). Trên máy đã chuẩn bị có bản văn bản `F:\HakiJob_Cloud\Code.gs.txt`. Nhấn Ctrl+S.
3. Bấm bánh răng **Project Settings / Cài đặt dự án**. Trong **Script Properties / Thuộc tính tập lệnh**, bấm **Add script property**. Ô Property điền `APPS_SCRIPT_SECRET`.
4. Trên máy cá nhân, tắt đồng bộ và lịch sử clipboard. Chạy `F:\HakiJob_Cloud\7-Lay-khoa-Gmail.cmd`, dán vào ô **Value**, bấm **Save script properties**. Quay lại cửa sổ lệnh và nhấn Enter. Chạy lại tệp này trên cùng máy và tài khoản Windows để sao chép lại đúng khóa. Không dán khóa vào Code.gs, ảnh chụp hay chat.
5. Trở về **Editor**. Chọn hàm **kiemTraCauHinh** trên thanh công cụ rồi bấm **Run**. Cấp quyền gửi email cho dự án mà bạn vừa tạo sau khi đọc các quyền. Nhật ký sẽ hiện số lượt người nhận còn lại. Hàm kiểm tra này không gửi thư. Hàm **doPost** chờ yêu cầu của máy chủ, không chạy bằng nút Run.

Nếu dùng máy khác, chạy `pwsh -File .\tools\Copy-GoogleMailSecret.ps1` từ thư mục repo với PowerShell 7.4 trở lên trên Windows. Công cụ lưu một khóa ngẫu nhiên riêng bằng Windows DPAPI trong hồ sơ người dùng. Đổi máy sẽ tạo khóa khác. Khi đó phải thay ở cả Google và Render. Chỉ chủ dự án và người quản trị tin cậy được quyền chỉnh sửa Apps Script.

## 2. Xuất bản dưới dạng Web app

Trong Apps Script chọn **Deploy → New deployment → Select type → Web app**. Điền mô tả HakiJob OTP và chọn các mục sau.

| Mục | Giá trị |
|---|---|
| Execute as | Me, chính tài khoản Gmail gửi thư |
| Who has access | Anyone, cho phép máy chủ gọi mà không đăng nhập Google |

Bấm **Deploy**. Chỉ cấp quyền nếu đúng tài khoản, đúng dự án của bạn. Lưu **Web app URL** dạng `https://script.google.com/macros/s/…/exec`. Không dùng URL chỉnh sửa, mã Deployment ID hoặc liên kết thử kết thúc bằng `/dev`. Nếu tài khoản trường không cho phép Anyone, dùng Gmail cá nhân của nhóm nếu phù hợp với quy định của trường. Không công khai quyền chỉnh sửa script.

Địa chỉ Web app có thể được gọi từ Internet. Giữ nguyên phần xác minh chữ ký, thời gian và mã yêu cầu. Script chỉ gửi mẫu thư cố định khi yêu cầu hợp lệ. URL tự nó không đủ để gửi thư. Nếu sửa Code.gs sau khi đã xuất bản, chọn **Deploy → Manage deployments → Edit → New version → Deploy** để cập nhật bản đang chạy. Xem [hướng dẫn Web apps](https://developers.google.com/apps-script/guides/web) và [Script Properties](https://developers.google.com/apps-script/guides/properties).

## 3. Chuẩn bị HakiJob Online trên Render

Dịch vụ cần dùng nhánh `hakijob-cloud` có tệp `backend/src/google-mail.js`. Bản cũ chỉ hiểu Resend. Nếu chưa có dịch vụ, xem [cách tạo Render](RESEND_RENDER.md) mục 1. Chỉ dùng DATABASE_URL của tài khoản `hakijob_api` cho dịch vụ mới. Đừng chỉnh dịch vụ cũ `nhombakhi-backend`.

Trong [Render](https://dashboard.render.com/) mở **hakijob-online → Environment → Edit**. Giữ các biến cơ sở dữ liệu và JWT đang dùng. Thêm đồng thời các biến sau.

| Biến | Giá trị |
|---|---|
| `APPS_SCRIPT_URL` | Toàn bộ URL Web app có đuôi /exec |
| `APPS_SCRIPT_SECRET` | Chạy lại tệp 7 để lấy chính khóa đã dán vào Google |
| `SUPPORT_EMAIL` | Gmail hỗ trợ của nhóm, ví dụ địa chỉ đã dùng tạo script. Địa chỉ này hiển thị trên trang chính sách. |
| `PASSWORD_RECOVERY` | Giữ `auto` theo mẫu Render |

Xóa giá trị Resend nếu đã thiết lập `RESEND_API_KEY` và `MAIL_FROM` trên dịch vụ mới. Chỉ dùng một nhà cung cấp. Không nhập mật khẩu Gmail hoặc khóa JWT vào Script Properties.

Nếu mã Gmail đã có trên nhánh nhưng dịch vụ đang chạy bản cũ, chọn **Save only** rồi **Manual Deploy → Deploy latest commit**. Nếu đã chạy đúng phiên bản, chọn **Save and deploy**. Xem [tài liệu Render](https://render.com/docs/configure-environment-variables).

## 4. Nhận thử mã

1. Chờ Render báo Live, mở URL công khai của dịch vụ kèm `/ready`. Kiểm tra `environment` bằng `production`, `database` bằng `ok` và `passwordRecovery` bằng `true`. Đây là trạng thái cấu hình, chưa chứng minh đã giao thư.
2. Chạy `F:\HakiJob_Cloud\6-Tao-APK-Online.cmd`, dán URL HTTPS công khai của dịch vụ. Cài HakiJob Online từ APK mới tạo. Nếu đã build trước khi bật email, cần build và cài đè lại để hiện nút **Quên mật khẩu**.
3. Dùng tài khoản HakiJob đã đăng ký với hộp thư bạn có quyền kiểm tra. Đăng xuất, chọn **Quên mật khẩu**, nhập email và yêu cầu mã. Kiểm tra cả thư rác. Nhập mã 8 chữ số trong 10 phút rồi đặt mật khẩu mới.
4. Đăng nhập lại bằng mật khẩu mới. Mã chỉ dùng một lần. Đợi ít nhất 60 giây trước khi xin mã khác.

Nếu chưa thấy thư, kiểm tra mục **Executions** trong Apps Script và **Logs** trên Render. Kiểm tra bản đã triển khai, quyền Anyone, URL /exec, khóa hai bên và hạn mức. Để tránh tiết lộ tài khoản tồn tại, API cũng trả 202 cho email chưa đăng ký. Không chia sẻ OTP, ảnh chứa khóa hay thông tin cá nhân. Khi cần tạm dừng gửi, đặt `PASSWORD_RECOVERY=disabled` trên Render và triển khai lại.
