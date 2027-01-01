# Tài liệu API

Đường dẫn gốc của API là `/api`. Các yêu cầu JSON cần có header
`Content-Type: application/json`. Những API yêu cầu đăng nhập cần header:
`Authorization: Bearer <token>`. Các vai trò gồm `SINH_VIEN`
(sinh viên), `NHA_TUYEN_DUNG` (nhà tuyển dụng) và `QUAN_TRI` (quản trị).

Lỗi được trả về theo dạng `{ "loi": "..." }`. Các mã trạng thái phổ biến:
400 (dữ liệu đầu vào không hợp lệ), 401 (thiếu token hoặc token hết hạn),
403 (không đủ quyền), 404 (không tìm thấy dữ liệu), 409 (trùng lặp hoặc
xung đột thao tác) và 500 (lỗi máy chủ/cơ sở dữ liệu).

## Thay đổi ở 1.3.0

**Tin phải có lịch trước.** `POST /api/jobs` bắt buộc có `shifts`, từ 1 đến 30 ca, mỗi ca gồm
`workDate` (YYYY-MM-DD), `startTime`, `endTime` (HH:mm) và `neededWorkers`. Danh sách và chi tiết tin
trả `shifts[]`. Sinh viên đăng nhập có thêm `matches` (hợp lịch rảnh), `conflicts` (trùng ca đã nhận).
Quản trị viên chỉ duyệt được tin còn ca sắp tới, nếu không API trả 409.

| Phương thức | Đường dẫn | Chức năng |
|---|---|---|
| POST | `/api/students/applications` | Nhận `{jobId, shiftIds}`. Cần ít nhất một ca khi tin còn ca nhận được |
| DELETE | `/api/students/applications/:id` | Rút đơn đang chờ duyệt |
| PATCH | `/api/employer/applications/:id` | Duyệt đơn và xếp luôn các ca đã chọn. Trả `assignedShifts`, `skippedShifts` |
| POST | `/api/shifts/:claimId/cancel` | Sinh viên hủy ca, chậm nhất 12 giờ trước giờ bắt đầu |
| POST / DELETE | `/api/jobs/:jobId/shifts`, `/api/jobs/:jobId/shifts/:shiftId` | Chủ tin thêm ca, hoặc xóa ca chưa ai nhận. Tin phải còn ít nhất một ca |
| PUT / DELETE | `/api/students/saved/:jobId` | Lưu hoặc bỏ lưu tin. Xem bằng `GET /api/jobs?saved=true` |
| GET / POST | `/api/jobs/:jobId/comments` | Xem hỏi đáp; gửi `{content, parentId?}`, tối đa 500 ký tự và 5 bình luận mỗi phút |
| DELETE | `/api/comments/:id` | Xóa bình luận của mình |
| POST | `/api/comments/:id/flag` | Gửi `{reason}` để gắn cờ bình luận |
| GET | `/api/notifications`, `/api/notifications/unread` | Danh sách thông báo; số chưa đọc và thông báo mới nhất |
| PATCH | `/api/notifications/:id/read`, `/api/notifications/read-all` | Đánh dấu đã đọc |
| PATCH | `/api/admin/jobs/:id/flag` | Nhận `{decision:"FLAG", reason}` hoặc `{decision:"UNFLAG"}`. Chủ tin nhận thông báo |
| GET | `/api/admin/jobs?status=FLAGGED` | Các tin đang bị gắn cờ |
| GET / PATCH | `/api/admin/comments`, `/api/admin/comments/:id/review` | Bình luận bị gắn cờ; gửi `{decision}` là `HIDE` hoặc `KEEP` |

**Chấm công, vi phạm và tiền công.** Máy chủ tự so giờ vào ra với lịch ca. Mỗi lượt làm có `state`
(`SAP_TOI`, `CHUA_VAO`, `VANG_MAT`, `DANG_LAM`, `THIEU_GIO_RA`, `DA_XONG`), `violations[]` gồm `type` và
`label`, `hours` và `pay`. Lệch quá 5 phút mới tính là đi trễ hoặc về sớm. Quá 30 phút sau giờ kết thúc mà
chưa ra ca là quên ra ca. API chỉ trả khoảng cách, không trả tọa độ của sinh viên.

| Phương thức | Đường dẫn | Chức năng |
|---|---|---|
| GET | `/api/employer/shifts/:id/attendance` | Ai đã vào, ra ca lúc nào, tiền công và vi phạm |
| POST | `/api/employer/shifts/:id/approve-clean` | Duyệt một lần mọi công không có vi phạm. Trả `approved` |
| PATCH | `/api/employer/attendance/:id/review` | Duyệt hoặc từ chối công: `{decision, reason}`. Từ chối phải có lý do |
| PATCH | `/api/employer/attendance/:id/check-out` | Bổ sung giờ ra khi sinh viên quên: `{time: "HH:MM"}` |
| GET | `/api/employer/payroll?period=YYYY-MM` | Bảng công tháng theo từng sinh viên |
| | | Kỳ đã chốt, chưa trả có `payroll.payout` và `payroll.qr` (chuỗi VietQR, chỉ với ngân hàng) |
| PATCH | `/api/employer/payroll/:id/paid` | Đánh dấu đã trả kỳ lương đã chốt. Ứng dụng không chuyển tiền |
| POST | `/api/shifts/:claimId/explain` | Sinh viên giải trình vi phạm, hoặc khiếu nại một lần khi công bị từ chối |
| POST | `/api/shifts/:claimId/rating` | Hai bên đánh giá nhau sau ca: `{stars, comment}`, mỗi bên một lần |
| GET | `/api/students/income?period=YYYY-MM` | Thu nhập tạm tính của tháng và các ca sắp tới |

## Thay đổi ở 1.2.4

- `GET /ready` trả về phiên bản trong `package.json` và mã commit khi chạy trên Render.
- Máy chủ kiểm tra lịch rảnh chồng nhau, tọa độ, số điện thoại và liên kết giấy phép.
- Khi đơn ứng tuyển đã được xử lý hoặc tin không còn đủ điều kiện tuyển dụng, API duyệt đơn trả về HTTP 409.

## Thay đổi ở 1.2.0

| Phương thức | Đường dẫn | Chức năng |
|---|---|---|
| GET | `/privacy`, `/terms`, `/delete-account` | Trang công khai về dữ liệu, điều khoản và xóa tài khoản |
| POST | `/delete-account` | Gửi biểu mẫu HTML với email, password và confirm=yes. Chỉ dành cho sinh viên và nhà tuyển dụng |
| POST | `/api/auth/forgot-password` | Trả 503 khi tắt khôi phục. Nhận email. Trả 202 cho yêu cầu có định dạng hợp lệ. Gửi mã dùng một lần có hiệu lực 10 phút |
| POST | `/api/auth/reset-password` | Trả 503 khi tắt khôi phục. Nhận email, code (chuỗi 8 chữ số), password mới. Mã giới hạn 5 lần thử. Thành công làm hết hiệu lực các phiên cũ |
| GET / POST | `/api/students/blocked` | Xem các doanh nghiệp đã chặn hoặc gửi jobId để chặn người đăng. Gửi JWT khi lấy danh sách và chi tiết tin để áp dụng chặn |
| DELETE | `/api/students/blocked/:id` | Bỏ chặn theo mã nhà tuyển dụng |
| PATCH | `/api/admin/jobs/:id/flag` | Gắn cờ hoặc bỏ cờ, xem mục 1.3.0. Muốn gỡ khỏi danh sách công khai phải dùng REMOVE riêng |
| GET / PATCH | `/api/admin/shifts`, `/api/admin/shifts/:id` | Xem tổng số người đã nhận. Gửi closed dạng boolean để dừng hoặc mở lại việc nhận ca |

## API công khai và xác thực

Hợp đồng này mô tả code `/api` hiện tại. Hợp đồng đề xuất `/api/v1` dùng snake_case trong bộ thiết kế là phương án khác, chưa được triển khai/migration. Schema ứng viên tương thích code: `database/api-v1/schema.sql`; xem README cùng thư mục trước khi khởi tạo CSDL.

| Phương thức | Đường dẫn | Chức năng |
|---|---|---|
| GET | `/health` | Kiểm tra trạng thái hoạt động công khai của máy chủ |
| GET | `/ready` | Kiểm tra bảng và môi trường. Trả environment, version, database, passwordRecovery khi sẵn sàng hoặc 503 |
| POST | `/api/auth/register` | Đăng ký sinh viên hoặc nhà tuyển dụng với các trường `email,password,fullName,phone,role` |
| POST | `/api/auth/login` | Đăng nhập bằng `email,password`; trả về JWT và thông tin người dùng |
| PATCH | `/api/auth/password` | Đổi mật khẩu: `{currentPassword, newPassword}`. Trả token mới, các máy khác bị đăng xuất |
| GET | `/api/auth/me` | Lấy thông tin tài khoản hiện đang đăng nhập |
| GET | `/api/jobs/categories` | Lấy danh sách nhóm việc |
| GET | `/api/jobs?area=&category=&minWage=&schedule=true` | Lấy danh sách việc đã được duyệt và xác minh; `schedule=true` yêu cầu sinh viên đăng nhập |
| GET | `/api/jobs/suggested` | Tối đa 5 việc hợp với sinh viên kèm `reasons`; `needsProfile` là chưa có gì để so |
| GET | `/api/jobs/:id` | Xem chi tiết tin tuyển dụng đã được duyệt |

`category` là ID nhóm việc; `minWage` là mức lương tối thiểu theo giờ.
Bộ lọc lịch rảnh so khớp ca làm sắp tới còn chỗ với khung giờ rảnh hằng tuần
của sinh viên.

## API dành cho sinh viên

Tất cả đường dẫn dành cho sinh viên yêu cầu token có vai trò `SINH_VIEN`.

| Phương thức | Đường dẫn | Chức năng |
|---|---|---|
| GET / PATCH | `/api/students/profile` | Xem/cập nhật họ tên, số điện thoại, trường, ngành, năm học, kỹ năng, giới thiệu, và phần tùy chọn `birthDate, area, desiredWage, categoryIds` |
| GET / PUT | `/api/students/availability` | Xem/thay thế khung giờ rảnh hằng tuần (`dayOfWeek`: Thứ Hai=1 đến Chủ nhật=7) |
| POST / GET | `/api/students/applications` | Ứng tuyển với `{ "jobId": 1, "shiftIds": [1] }` / xem trạng thái các hồ sơ ứng tuyển |
| GET | `/api/students/my-shifts` | Xem các ca đã nhận và thông tin chấm công của tài khoản hiện tại |
| POST | `/api/students/reports` | Báo cáo tin tuyển dụng với `{ "jobId": 1, "description": "..." }` |
| GET | `/api/students/payroll` | Xem bảng lương theo kỳ, kèm `paidAt` và `receivedAt` |
| POST | `/api/students/payroll/:id/received` | Trả lời đã nhận tiền chưa: `{received: true/false}`. `false` đưa kỳ lương về chờ trả và báo quản trị viên |
| GET | `/api/students/banks` | Tên các ngân hàng nhận được VietQR |
| GET / PUT | `/api/students/payout` | Cách nhận lương: `{method, provider, account, holder}`, `method` là `TIEN_MAT`, `NGAN_HANG` hoặc `VI_DIEN_TU` |
| GET | `/api/students/alerts` | Cảnh báo tính lại mỗi lần gọi: sắp vào ca, chưa vào, đến giờ ra, quên ra, công bị từ chối, tin bị gắn cờ, xác nhận lương |

## API dành cho nhà tuyển dụng

Tất cả đường dẫn nhà tuyển dụng yêu cầu token có vai trò `NHA_TUYEN_DUNG`.

| Phương thức | Đường dẫn | Chức năng |
|---|---|---|
| GET / PATCH | `/api/employer/profile` | Xem/cập nhật thông tin công ty, địa chỉ, URL giấy phép và người liên hệ |
| GET | `/api/employer/applications` | Xem hồ sơ ứng tuyển vào các tin của nhà tuyển dụng hiện tại |
| PATCH | `/api/employer/applications/:id` | Chấp nhận/từ chối hồ sơ với `decision: DA_DUYET` hoặc `TU_CHOI` |
| POST | `/api/jobs` | Tạo tin chờ duyệt, yêu cầu acceptTerms=true |
| GET | `/api/jobs/employer/mine` | Xem các tin của nhà tuyển dụng hiện tại và trạng thái duyệt |
| POST | `/api/jobs/:jobId/shifts` | Tạo ca làm với `workDate,startTime,endTime,neededWorkers` |
| GET | `/api/shifts` | Xem ca làm của nhà tuyển dụng hiện tại |

Nhà tuyển dụng phải được quản trị viên duyệt và xác minh trước khi đăng tin
hoặc tạo ca làm.

## Ca làm và chấm công của sinh viên

| Phương thức | Đường dẫn | Chức năng |
|---|---|---|
| GET | `/api/shifts` | Sinh viên đã đăng nhập xem các ca sắp tới còn chỗ |
| POST | `/api/shifts/:id/claim` | Nhận ca sau khi hồ sơ ứng tuyển tương ứng được duyệt |
| POST | `/api/shifts/:id/check-in` | Check-in với `{ "latitude": 10, "longitude": 106 }` |
| POST | `/api/shifts/:id/check-out` | Check-out với `{ "latitude": 10, "longitude": 106 }` |

Khi vào hoặc ra ca, :id là mã nhận ca (nhan_ca.id). Máy chủ dùng giờ Việt Nam và đo khoảng cách ở cả hai đầu. Cho phép vào từ 15 phút trước giờ bắt đầu đến trước giờ kết thúc, tối thiểu 1 phút thực làm trong ca. Ra muộn trên 30 phút phải duyệt tay. Giờ công chỉ tính phần nằm trong lịch ca. Kỳ lương dựa trên ngày của ca. Vị trí nằm ngoài
`CHECK_IN_RADIUS_METERS` (mặc định 200 m) sẽ được ghi nhận để quản trị viên
duyệt thủ công. Việc nhận ca được thực hiện trong transaction và sẽ từ chối
nếu ca đã đủ người hoặc trùng lịch.

## API dành cho quản trị viên

Tất cả đường dẫn quản trị yêu cầu token có vai trò `QUAN_TRI`.

| Phương thức | Đường dẫn | Chức năng |
|---|---|---|
| GET | `/api/admin/dashboard` | Xem số nhà tuyển dụng/tin đang chờ duyệt, báo cáo cần xử lý và tin đã duyệt |
| POST | `/api/admin/categories` | Thêm nhóm việc vào cơ sở dữ liệu ban đầu đang trống |
| GET / PATCH | `/api/admin/employers`, `/api/admin/employers/:id/review` | Xử lý nhà tuyển dụng: `APPROVE`, `REJECT` hoặc `BLOCK` |
| GET / PATCH | `/api/admin/jobs`, `/api/admin/jobs/:id/review` | Xử lý tin: `APPROVE`, `REJECT` hoặc `REMOVE` |
| GET / PATCH | `/api/admin/reports`, `/api/admin/reports/:id/review` | Xem/xử lý báo cáo lừa đảo và ghi kết luận |
| GET / PATCH | `/api/admin/time-records`, `/api/admin/time-records/:id/review` | Xem và duyệt chấm công |
| GET | `/api/admin/analytics` | Thống kê số tin và lương trung bình theo nhóm việc |
| GET | `/api/admin/payroll?period=YYYY-MM` | Xem bảng lương |
| POST | `/api/admin/payroll/calculate` | Tính lương từ chấm công đã duyệt với `{ "period": "YYYY-MM" }` |
| PATCH | `/api/admin/payroll/:id/approve` | Duyệt bảng lương đang chờ xử lý |

## Trạng thái cơ sở dữ liệu

`npm run db:setup` tạo schema ứng viên trong `public` cho CSDL mới còn trống và không tự seed. Lệnh từ chối khi đã có bảng ứng dụng trong `public` hoặc `viec_lam`. Schema/seed gốc dưới `backend/` thuộc mô hình khác và không được chạy tự động. Reset bị vô hiệu; đối chiếu với TV04 trước migration CSDL dùng chung.

## Luồng nghiệm thu T002 và T010

1. `POST /api/auth/register` với `email`, `password`, `fullName`, `role`; chỉ nhận SINH_VIEN hoặc NHA_TUYEN_DUNG. Mật khẩu từ 8 ký tự, tối đa 72 byte UTF-8; email được trim/lowercase, không trùng. Trả 201 `{ "user": { "id": 1, "email": "...", "fullName": "...", "role": "..." } }`.
2. `POST /api/auth/login` với email/password trả 200 `{ "token": "...", "user": {...} }`. Không trả hash. Token hết hạn/sai chữ ký hoặc tài khoản bị khóa trả 401 khi gọi route bảo vệ; mỗi request kiểm tra lại trạng thái và vai trò trong DB.
3. NTD `PATCH /api/employer/profile` với `companyName,taxCode,address,licenseUrl,contactName,phone`; URL giấy phép bắt đầu HTTPS. Hồ sơ trở về CHO_DUYET.
4. Quản trị `GET /api/admin/employers`, lấy id hồ sơ; `PATCH /api/admin/employers/:id/review` với `decision: APPROVE|REJECT|BLOCK`. REJECT/BLOCK cần `reason`; lý do lưu ở `nha_tuyen_dung.ly_do_tu_choi`. BLOCK đồng thời khóa tài khoản; JWT cũ bị từ chối.
5. Quản trị `POST /api/admin/categories` với `{ "name": "Phục vụ" }`; nhận id nhóm việc.
6. NTD đã được duyệt `POST /api/jobs` với `{ "categoryId": 1, "title": "Phục vụ", "description": "Mô tả công việc", "location": "TP HCM", "latitude": 10.77, "longitude": 106.69, "hourlyWage": 30000, "headcount": 2 }`. Trả 201 `{ "id": 1, "status": "CHO_DUYET" }`.
7. Quản trị `PATCH /api/admin/jobs/:id/review` với `decision: APPROVE|REJECT|REMOVE`; REJECT/REMOVE cần `reason`. `GET /api/jobs/employer/mine` trả tin của đúng chủ và `rejectionReason`. Tin chưa duyệt/bị từ chối/NTD bị khóa không công khai.

Collection chạy thủ công: `docs/TV01/TV01.postman_collection.json`. Test tích hợp thực thi HTTP + SQL trên PGlite tách biệt; không xác nhận CSDL Supabase hoặc Render đã hoạt động.
