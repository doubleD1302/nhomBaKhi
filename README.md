# Nhóm Bá Khí — Quản lý việc làm sinh viên

Đồ án môn **INT4211 – Lập trình trên các thiết bị di động**, học kỳ **261**, đề tài **25**.

Dự án xây dựng ứng dụng tìm việc bán thời gian cho sinh viên. Sinh viên có thể tìm việc theo lịch rảnh, gửi hồ sơ ứng tuyển và theo dõi ca làm. Nhà tuyển dụng đăng tin, chọn ứng viên và quản lý công việc. Quản trị viên kiểm tra thông tin tuyển dụng, xử lý báo cáo vi phạm và duyệt các trường hợp cần xem xét.

**[Theo dõi tiến độ và phân công công việc dành cho giảng viên](https://doubled1302.github.io/nhomBaKhi/lecturer.html)**

Trang tiến độ cho phép xem công việc của cả nhóm và từng thành viên, không cần đăng nhập.

## 1. Vì sao nhóm chọn đề tài này?

Khi tìm việc làm thêm, sinh viên thường phải xem tin ở nhiều nơi, tự hỏi lại giờ làm, mức lương và địa điểm. Có việc phù hợp nhưng lại trùng lịch học. Một số tin thiếu thông tin về nơi tuyển dụng hoặc yêu cầu đóng phí trước, khiến người tìm việc khó đánh giá mức độ tin cậy.

Về phía nhà tuyển dụng, việc nhận hồ sơ, chọn người và sắp xếp ca làm cũng dễ bị rời rạc nếu chỉ trao đổi qua tin nhắn. Khi cần đối chiếu giờ làm và tiền công, cả hai bên có thể thiếu thông tin để kiểm tra.

Từ những vấn đề đó, nhóm xây dựng một nơi để tìm việc, ứng tuyển và theo dõi quá trình làm việc. Thông tin nhà tuyển dụng và tin đăng được kiểm duyệt trước khi hiển thị cho sinh viên.

## 2. Mục tiêu của dự án

- Giúp sinh viên tìm việc theo khu vực, loại công việc, mức lương và thời gian có thể đi làm.
- Giúp nhà tuyển dụng quản lý tin đăng, hồ sơ ứng tuyển và ca làm trong cùng một ứng dụng.
- Ghi nhận giờ làm để sinh viên có thể xem lại và đối chiếu tiền công theo kỳ.
- Có nơi tiếp nhận, kiểm tra và xử lý các tin tuyển dụng bị báo cáo.

## 3. Ai sử dụng hệ thống?

| Người dùng | Nhu cầu chính | Công việc trên ứng dụng |
| --- | --- | --- |
| Sinh viên | Tìm việc phù hợp với lịch học và theo dõi việc đã nhận | Cập nhật hồ sơ, khai báo lịch rảnh, tìm việc, ứng tuyển, nhận ca, chấm công và xem bảng lương |
| Nhà tuyển dụng | Tìm người làm và quản lý hoạt động tuyển dụng | Gửi hồ sơ xác minh, đăng tin, xem ứng viên, tạo ca làm và theo dõi thông tin làm việc |
| Quản trị viên | Kiểm tra thông tin và xử lý các vấn đề phát sinh | Duyệt nhà tuyển dụng, duyệt tin, xử lý báo cáo, xem xét chấm công, tính và duyệt bảng lương, xem thống kê |

Mỗi bên có phần việc riêng. Nhà tuyển dụng quản lý thông tin của mình; sinh viên theo dõi hồ sơ và công việc cá nhân; quản trị viên phụ trách kiểm duyệt và xử lý vi phạm.

## 4. Các nhóm chức năng chính

| Nhóm chức năng | Nội dung |
| --- | --- |
| Hồ sơ và lịch rảnh | Lưu thông tin sinh viên, kỹ năng và thời gian có thể đi làm; lưu hồ sơ doanh nghiệp để kiểm tra trước khi tuyển dụng |
| Tin tuyển dụng | Thể hiện công việc, địa điểm, mức lương và thời gian làm; hỗ trợ tìm kiếm, lọc và kiểm duyệt tin |
| Ứng tuyển | Sinh viên gửi hồ sơ; nhà tuyển dụng xem xét; sinh viên theo dõi kết quả trên ứng dụng |
| Ca làm và chấm công | Nhà tuyển dụng tạo ca; sinh viên nhận ca và ghi nhận giờ vào, giờ ra kèm vị trí |
| Bảng lương | Tổng hợp giờ làm đã được duyệt và tiền công theo kỳ để đối chiếu |
| Báo cáo và kiểm duyệt | Tiếp nhận tin bị phản ánh, lưu lý do xử lý, gỡ tin hoặc khóa nhà tuyển dụng vi phạm |

## 5. Hệ thống hoạt động như thế nào?

### Từ đăng tuyển đến ứng tuyển

1. Nhà tuyển dụng tạo tài khoản và bổ sung hồ sơ doanh nghiệp để gửi xét duyệt.
2. Quản trị viên kiểm tra hồ sơ. Nếu hồ sơ bị từ chối, nhà tuyển dụng được biết lý do để bổ sung hoặc chỉnh sửa.
3. Sau khi được duyệt, nhà tuyển dụng đăng tin với mô tả công việc, mức lương, địa điểm và thời gian làm.
4. Tin được kiểm duyệt trước khi xuất hiện trong danh sách tìm việc của sinh viên.
5. Sinh viên xem tin, chọn công việc phù hợp và gửi hồ sơ ứng tuyển.
6. Nhà tuyển dụng xem xét hồ sơ. Sinh viên theo dõi kết quả ứng tuyển ngay trên ứng dụng.

### Từ lịch rảnh đến ca làm

Sinh viên khai báo các khung giờ có thể đi làm trong tuần. Khi chọn lọc theo lịch rảnh, hệ thống đối chiếu lịch này với các ca còn chỗ để hiển thị công việc phù hợp.

Sau khi hồ sơ ứng tuyển được chấp nhận, sinh viên chọn ca làm. Hệ thống kiểm tra số chỗ còn lại và lịch đã nhận để tránh đăng ký ca đã đủ người hoặc trùng giờ với ca khác.

Ví dụ, một sinh viên chỉ rảnh chiều thứ Ba có thể dùng bộ lọc để tìm các ca nằm trong khoảng thời gian đó, rồi xem thêm địa điểm và mức lương trước khi ứng tuyển.

### Từ chấm công đến bảng lương

Khi đến và kết thúc ca làm, sinh viên chấm công trên ứng dụng. Hệ thống ghi nhận thời gian và kiểm tra vị trí so với nơi làm việc.

Nếu vị trí nằm ngoài phạm vi cho phép, bản ghi được chuyển sang trạng thái cần duyệt thủ công để quản trị viên xem xét. Các giờ làm đã được duyệt là căn cứ tổng hợp bảng lương theo kỳ. Sinh viên có thể xem tổng giờ và tiền công để đối chiếu.

Bảng lương phục vụ ghi nhận và đối soát; việc chuyển tiền qua ngân hàng hoặc ví điện tử nằm ngoài phạm vi đồ án.

### Khi có tin tuyển dụng đáng ngờ

Sinh viên có thể báo cáo tin kèm lý do và bằng chứng. Quản trị viên kiểm tra nội dung, ghi nhận kết quả và xử lý tùy trường hợp. Tin vi phạm có thể bị gỡ; nhà tuyển dụng vi phạm có thể bị khóa.

Việc kiểm duyệt giúp giảm rủi ro từ tin thiếu minh bạch. Sinh viên vẫn cần đọc kỹ điều kiện làm việc trước khi nhận việc.

## 6. Cách tổ chức hệ thống

Dự án gồm hai ứng dụng di động dùng chung dữ liệu:

- **Ứng dụng sinh viên:** tập trung vào tìm việc, ứng tuyển và theo dõi quá trình làm việc.
- **Ứng dụng nhà tuyển dụng và quản trị:** phục vụ đăng tuyển, quản lý ứng viên và kiểm duyệt theo từng vai trò.

Phần xử lý chung tiếp nhận các thao tác từ hai ứng dụng, kiểm tra điều kiện và lưu thông tin. Nhờ vậy, kết quả xét duyệt hồ sơ, trạng thái ứng tuyển hay ca làm được cập nhật để bên liên quan có thể theo dõi.

Website tiến độ được dùng riêng cho việc theo dõi đồ án: phân công nhiệm vụ, thời hạn và tình hình thực hiện của nhóm.

## 7. Thành viên và phân công

| Thành viên | MSSV | Phần việc phụ trách |
| --- | --- | --- |
| Nguyễn Đức Đạt | 231A290126 | Xử lý nghiệp vụ chung, kết nối dữ liệu và triển khai hệ thống |
| Nguyễn Đỗ Hoàng Anh | 231A0290111 | Ứng dụng Android dành cho nhà tuyển dụng và quản trị viên |
| Hà Gia Bảo | 231A010014 | Ứng dụng dành cho sinh viên |
| Võ Trần Kim Tuyến | 241A310165 | Thiết kế dữ liệu, nghiệp vụ ca làm, chấm công, bảng lương và kiểm thử |

README trình bày mục tiêu, chức năng và cách hoạt động của dự án. Tình hình thực hiện từng công việc được cập nhật tại trang tiến độ ở đầu tài liệu.
