# HakiJob 1.2.0 · 30 tình huống kiểm thử

Các trường hợp được chọn từ bộ kiểm thử tự động với dữ liệu cục bộ. Kết quả kiểm thử chạy trên Node.js 24, PGlite và Flutter. Tình huống kiểm thử nghiệp vụ chạy ở máy chủ, không đại diện cho GPS thực địa.

## Tài khoản và phân quyền

| Mã | Tình huống | Kết quả đã kiểm tra |
|---|---|---|
| TC01 | Đăng ký sinh viên | Tài khoản và hồ sơ được tạo cùng giao dịch. |
| TC02 | Đăng ký doanh nghiệp | Có hồ sơ chờ xác minh. |
| TC03 | Tạo tài khoản với vai trò quản trị | Máy chủ từ chối đăng ký công khai. |
| TC04 | Đăng ký trùng email | Trả 409 và không tạo hồ sơ phụ. |
| TC05 | Mật khẩu vượt 72 byte | Từ chối dữ liệu không hợp lệ. |
| TC06 | Đăng nhập sai mật khẩu | Trả 401. |
| TC07 | Sinh viên gọi API quản trị | Trả 403. |
| TC08 | Khóa nhà tuyển dụng | Phiên đã cấp cho doanh nghiệp mất hiệu lực. |
| TC09 | Đặt lại mật khẩu bằng mã hợp lệ | Mã không thể dùng lại. Phiên cũ hết hiệu lực. |
| TC10 | Yêu cầu xóa thiếu xác nhận | Không xóa. Khi đủ thông tin, xóa hồ sơ và kết thúc phiên. |

Nguồn kiểm thử chính · backend/test/auth-jobs.integration.test.js

## Kiểm duyệt và tuyển dụng

| Mã | Tình huống | Kết quả đã kiểm tra |
|---|---|---|
| TC11 | Doanh nghiệp chưa xác minh đăng tin | Máy chủ trả 403. |
| TC12 | Chưa đồng ý điều khoản | Máy chủ từ chối tin. |
| TC13 | Tin mới của doanh nghiệp hợp lệ | Chờ duyệt, chưa hiển thị công khai. |
| TC14 | Từ chối tin thiếu lý do | Yêu cầu lý do. |
| TC15 | Duyệt tin | Sinh viên xem được chi tiết và lọc theo mức lương. |
| TC16 | Gắn cờ rồi bỏ cờ | Lưu lý do và xóa cờ theo yêu cầu quản trị. |
| TC17 | Chặn nhà tuyển dụng | Tin và chi tiết bị ẩn với sinh viên đã chặn. |
| TC18 | Bỏ chặn | Tin đủ điều kiện xuất hiện lại. |
| TC19 | Gửi trùng đơn ứng tuyển | Trả 409. |
| TC20 | Báo cáo quá ngắn | Yêu cầu ít nhất 10 ký tự. |

Nguồn kiểm thử · auth-jobs.integration.test.js và full-workflow.integration.test.js

## Ca làm và tiền công

| Mã | Tình huống | Kết quả đã kiểm tra |
|---|---|---|
| TC21 | Tạo ca có giờ kết thúc trước giờ vào | Từ chối tạo ca. |
| TC22 | Tạm dừng nhận ca | Ca biến mất khỏi danh sách nhận mới. |
| TC23 | Nhận ca chưa được duyệt hồ sơ | Máy chủ từ chối. |
| TC24 | Nhận ca trùng lịch | Trả 409. |
| TC25 | Nhận chỗ cuối khi ca đã đủ người | Trả 409. |
| TC26 | Vào ca của ngày mai | Từ chối ghi nhận. |
| TC27 | Vào ca ngoài bán kính | Ghi nhận và chuyển sang duyệt tay. |
| TC28 | Duyệt khi chưa có giờ ra | Trả 409 và không cộng lương. |
| TC29 | Ra ca muộn qua tháng mới | Giới hạn giờ trong lịch ca và yêu cầu kiểm tra. |
| TC30 | Ca đủ 4 giờ với đơn giá 40.000 đồng | Duyệt công, tính 160.000 đồng và đọc lại kết quả từ tài khoản sinh viên. |

Nguồn kiểm thử · full-workflow.integration.test.js và attendance.test.js
