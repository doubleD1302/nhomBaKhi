# HakiJob — Quản lý việc làm sinh viên

[Triển khai HakiJob Online trên Render](https://render.com/deploy?repo=https://github.com/doubleD1302/nhomBaKhi/tree/hakijob-cloud) · [Gửi mã qua Gmail không cần tên miền](docs/GMAIL_OTP.md) · [Cấu hình Resend](docs/RESEND_RENDER.md)

**Dữ liệu thật** · [Thiết lập Supabase, chạy Cloud USB và triển khai Render](docs/DU_LIEU_THAT.md). Dùng schema riêng `hakijob_live` và tài khoản máy chủ `hakijob_api`. Bản Demo tiếp tục dùng PGlite trên máy.

Nhóm Bá Khí · Đồ án môn **INT4211 – Lập trình trên các thiết bị di động**, học kỳ **261**, đề tài **25**.

Dự án xây dựng ứng dụng tìm việc bán thời gian cho sinh viên. Sinh viên có thể tìm việc theo lịch rảnh, gửi hồ sơ ứng tuyển và theo dõi ca làm. Nhà tuyển dụng đăng tin, chọn ứng viên và quản lý công việc. Quản trị viên kiểm tra thông tin tuyển dụng, xử lý báo cáo vi phạm và duyệt các trường hợp cần xem xét.

## Giao diện theo vai trò

| Sinh viên | Nhà tuyển dụng | Quản trị viên |
| --- | --- | --- |
| ![Tìm việc làm trên HakiJob](docs/HakiJob/sinh-vien.png) | ![Trang doanh nghiệp](docs/HakiJob/nha-tuyen-dung.png) | ![Tổng quan hệ thống](docs/HakiJob/quan-tri.png) |
| Tìm việc theo lịch học, ứng tuyển và theo dõi ca làm. | Quản lý tin đăng, hồ sơ ứng viên và lịch tuyển dụng. | Kiểm duyệt hồ sơ, tin đăng, báo cáo và bảng lương. |

**Hai ứng dụng, một hệ thống.** Cả hai gọi chung API và cơ sở dữ liệu.

| Ứng dụng | Thư mục | Công nghệ | Người dùng |
| --- | --- | --- | --- |
| **HakiJob Admin** | [`admin-android`](admin-android) | Android, Java + XML | Quản trị viên, nhà tuyển dụng |
| **HakiJob** | [`client-flutter`](client-flutter) | Flutter, Dart | Sinh viên |

Nhà tuyển dụng tự đăng ký trên HakiJob Admin. Quản trị viên dùng tài khoản được cấp riêng. Sinh viên đăng ký trên HakiJob. Đăng nhập nhầm ứng dụng sẽ có lời nhắn chỉ sang ứng dụng còn lại.

| Đăng nhập HakiJob Admin | Đăng ký nhà tuyển dụng |
| --- | --- |
| ![Đăng nhập HakiJob Admin](docs/HakiJob/dang-nhap-admin.png) | ![Đăng ký nhà tuyển dụng](docs/HakiJob/dang-ky-ntd.png) |

Ảnh chụp trên Android 14 với dữ liệu mẫu. Xem [hướng dẫn chạy và tạo APK](HUONG_DAN_CHAY_PROJECT.txt).

**[Tải hai APK bản 1.4.0](https://github.com/doubleD1302/nhomBaKhi/releases/tag/v1.4.0)** · Bản này tách HakiJob Admin thành ứng dụng Android riêng. [Hướng dẫn chạy, ký và nâng cấp](docs/PHAT_HANH_1.2.md) · [Báo cáo đồ án](docs/Bao-cao-1.2.html) · [Tài liệu API](backend/api.md).

Máy chủ demo trên máy tính dùng `http://127.0.0.1:3000/api` qua USB. Chạy `tools/Start-Demo.ps1` với Node.js 24 và Android Platform Tools. Máy chủ hiển thị tài khoản mẫu cho cả ba vai trò trong cửa sổ chạy. Không dùng các tài khoản này ở máy chủ chính thức.

Quản trị viên mở **Báo cáo** để xử lý vi phạm và **Thống kê** để xem số tin, mức lương theo nhóm việc. Nhà tuyển dụng nhập lịch làm ngay khi đăng tin, sinh viên chọn ca phù hợp lúc ứng tuyển. Sinh viên có thể chặn nhà tuyển dụng trên trang chi tiết và bỏ chặn trong Tùy chọn. Màn hình đăng nhập có chức năng đặt lại mật khẩu. Trang quyền riêng tư, điều khoản và xóa tài khoản do cùng máy chủ cung cấp.

**[Theo dõi tiến độ và phân công công việc dành cho giảng viên](https://doubled1302.github.io/nhomBaKhi/lecturer.html)**

Trang tiến độ cho phép xem công việc của cả nhóm và từng thành viên, không cần đăng nhập.

Nhấn vào tên từng mục để mở hoặc thu gọn nội dung. Các sơ đồ và từng luồng hoạt động cũng có thể mở riêng.

<details>
<summary><strong>1. Vì sao nhóm chọn đề tài này?</strong></summary>


Khi tìm việc làm thêm, sinh viên thường phải xem tin ở nhiều nơi, tự hỏi lại giờ làm, mức lương và địa điểm. Có việc phù hợp nhưng lại trùng lịch học. Một số tin thiếu thông tin về nơi tuyển dụng hoặc yêu cầu đóng phí trước, khiến người tìm việc khó đánh giá mức độ tin cậy.

Về phía nhà tuyển dụng, việc nhận hồ sơ, chọn người và sắp xếp ca làm cũng dễ bị rời rạc nếu chỉ trao đổi qua tin nhắn. Khi cần đối chiếu giờ làm và tiền công, cả hai bên có thể thiếu thông tin để kiểm tra.

Từ những vấn đề đó, nhóm xây dựng một nơi để tìm việc, ứng tuyển và theo dõi quá trình làm việc. Thông tin nhà tuyển dụng và tin đăng được kiểm duyệt trước khi hiển thị cho sinh viên.


</details>

<details>
<summary><strong>2. Mục tiêu của dự án</strong></summary>


- Giúp sinh viên tìm việc theo khu vực, loại công việc, mức lương và thời gian có thể đi làm.
- Giúp nhà tuyển dụng quản lý tin đăng, hồ sơ ứng tuyển và ca làm trong cùng một nơi.
- Ghi nhận giờ làm để sinh viên có thể xem lại và đối chiếu tiền công theo kỳ.
- Có nơi tiếp nhận, kiểm tra và xử lý các tin tuyển dụng bị báo cáo.


</details>

<details>
<summary><strong>3. Ai sử dụng hệ thống?</strong></summary>


| Người dùng | Nhu cầu chính | Công việc trên ứng dụng |
| --- | --- | --- |
| Sinh viên | Tìm việc phù hợp với lịch học và theo dõi việc đã nhận | Cập nhật hồ sơ, khai báo lịch rảnh, tìm việc, ứng tuyển, nhận ca, chấm công và xem bảng lương |
| Nhà tuyển dụng | Tìm người làm và quản lý hoạt động tuyển dụng | Gửi hồ sơ xác minh, đăng tin, xem ứng viên, tạo ca làm và theo dõi thông tin làm việc |
| Quản trị viên | Kiểm tra thông tin và xử lý các vấn đề phát sinh | Duyệt nhà tuyển dụng, duyệt tin, xử lý báo cáo, xem xét chấm công, tính và duyệt bảng lương, xem thống kê |

Mỗi bên có phần việc riêng. Nhà tuyển dụng quản lý thông tin của mình; sinh viên theo dõi hồ sơ và công việc cá nhân; quản trị viên phụ trách kiểm duyệt và xử lý vi phạm.


</details>

<details>
<summary><strong>4. Các nhóm chức năng chính</strong></summary>


| Nhóm chức năng | Nội dung |
| --- | --- |
| Hồ sơ và lịch rảnh | Lưu thông tin sinh viên, kỹ năng và thời gian có thể đi làm; lưu hồ sơ doanh nghiệp để kiểm tra trước khi tuyển dụng |
| Tin tuyển dụng | Thể hiện công việc, địa điểm, mức lương và thời gian làm; hỗ trợ tìm kiếm, lọc và kiểm duyệt tin |
| Ứng tuyển | Sinh viên gửi hồ sơ; nhà tuyển dụng xem xét; sinh viên theo dõi kết quả trên ứng dụng |
| Ca làm và chấm công | Nhà tuyển dụng tạo ca; sinh viên nhận ca và ghi nhận giờ vào, giờ ra kèm vị trí |
| Bảng lương | Tổng hợp giờ làm đã được duyệt và tiền công theo kỳ để đối chiếu |
| Báo cáo và kiểm duyệt | Tiếp nhận tin bị phản ánh, lưu lý do xử lý, gỡ tin hoặc khóa nhà tuyển dụng vi phạm |


</details>

<details>
<summary><strong>5. Use Case — Mỗi người dùng được làm gì?</strong></summary>


Các sơ đồ dưới đây chia chức năng theo ba nhóm người dùng. Mỗi đường nối thể hiện chức năng mà người đó có thể sử dụng. Các thao tác liên quan đến hồ sơ cá nhân, ứng tuyển và quản lý đều cần đăng nhập đúng vai trò.

<details>
<summary><strong>5.1. Sinh viên</strong></summary>


```mermaid
flowchart LR
    SV["Sinh viên"]
    subgraph APP_SV["Giao diện dành cho sinh viên"]
        SV1([Đăng ký và đăng nhập])
        SV2([Cập nhật hồ sơ và lịch rảnh])
        SV3([Tìm kiếm và xem tin tuyển dụng])
        SV4([Ứng tuyển và theo dõi kết quả])
        SV5([Nhận ca và xem ca đã nhận])
        SV6([Chấm công vào và ra ca])
        SV7([Xem bảng lương])
        SV8([Báo cáo tin vi phạm])
    end
    SV --- SV1
    SV --- SV2
    SV --- SV3
    SV --- SV4
    SV --- SV5
    SV --- SV6
    SV --- SV7
    SV --- SV8
```


</details>

<details>
<summary><strong>5.2. Nhà tuyển dụng</strong></summary>


```mermaid
flowchart LR
    NTD["Nhà tuyển dụng"]
    subgraph APP_NTD["Chức năng dành cho nhà tuyển dụng"]
        NTD1([Đăng ký và đăng nhập])
        NTD2([Cập nhật hồ sơ và gửi xác minh])
        NTD3([Đăng tin và xem kết quả kiểm duyệt])
        NTD4([Xem và xét duyệt ứng viên])
        NTD5([Tạo ca và theo dõi số người nhận])
    end
    NTD --- NTD1
    NTD --- NTD2
    NTD --- NTD3
    NTD --- NTD4
    NTD --- NTD5
```


</details>

<details>
<summary><strong>5.3. Quản trị viên</strong></summary>


```mermaid
flowchart LR
    QT["Quản trị viên"]
    subgraph APP_QT["Chức năng dành cho quản trị viên"]
        QT1([Đăng nhập])
        QT2([Duyệt hồ sơ nhà tuyển dụng])
        QT3([Duyệt hoặc gỡ tin tuyển dụng])
        QT4([Xử lý báo cáo và khóa nhà tuyển dụng])
        QT5([Xem xét và duyệt chấm công])
        QT6([Tính và duyệt bảng lương])
        QT7([Quản lý nhóm việc và xem thống kê])
    end
    QT --- QT1
    QT --- QT2
    QT --- QT3
    QT --- QT4
    QT --- QT5
    QT --- QT6
    QT --- QT7
```

Sinh viên tự đăng ký tài khoản để tìm việc. Nhà tuyển dụng cần được xác minh trước khi đăng tin. Tài khoản quản trị được cấp riêng, phụ trách kiểm duyệt và xử lý các trường hợp phát sinh.


</details>


</details>

<details>
<summary><strong>6. ERD — Thông tin trong hệ thống liên quan với nhau ra sao?</strong></summary>


Sơ đồ được chia thành ba phần để dễ theo dõi, dùng tên tiếng Việt gần với nghiệp vụ và lược bớt các cột dữ liệu. Một số nhóm dữ liệu xuất hiện ở nhiều hình để thấy chúng nối với nhau như thế nào.

Cách đọc: phía có một vạch đôi là **một**; phía có nhánh là **nhiều**; vòng tròn cho biết **có thể chưa có dữ liệu**. Chẳng hạn, một nhà tuyển dụng có thể chưa đăng tin hoặc có nhiều tin tuyển dụng.

<details>
<summary><strong>6.1. Hồ sơ và lịch rảnh</strong></summary>


```mermaid
erDiagram
    "Tài khoản" ||--o| "Hồ sơ sinh viên" : "có theo vai trò"
    "Tài khoản" ||--o| "Nhà tuyển dụng" : "có theo vai trò"
    "Hồ sơ sinh viên" ||--o{ "Lịch rảnh" : "khai báo"
```

Tài khoản lưu thông tin đăng nhập và vai trò sử dụng. Tài khoản sinh viên gắn với một hồ sơ học tập, kỹ năng và các khung giờ rảnh. Tài khoản nhà tuyển dụng gắn với hồ sơ doanh nghiệp cùng tình trạng xét duyệt. Quản trị viên sử dụng tài khoản có quyền quản trị.


</details>

<details>
<summary><strong>6.2. Tuyển dụng, ứng tuyển và báo cáo</strong></summary>


```mermaid
erDiagram
    "Nhà tuyển dụng" ||--o{ "Tin tuyển dụng" : "đăng"
    "Nhóm việc" ||--o{ "Tin tuyển dụng" : "phân loại"
    "Tin tuyển dụng" ||--o{ "Ứng tuyển" : "nhận"
    "Hồ sơ sinh viên" ||--o{ "Ứng tuyển" : "gửi"
    "Tin tuyển dụng" ||--o{ "Báo cáo vi phạm" : "được phản ánh qua"
    "Tài khoản" ||--o{ "Báo cáo vi phạm" : "gửi"
```

Một tin thuộc một nhà tuyển dụng và một nhóm việc. Một sinh viên có thể ứng tuyển nhiều tin; một tin cũng có thể nhận nhiều hồ sơ. Mỗi lần ứng tuyển lưu riêng sinh viên, tin đã chọn và kết quả xét duyệt.

Báo cáo vi phạm ghi nhận tin bị phản ánh, người gửi, nội dung, bằng chứng nếu có và kết luận xử lý. Người gửi báo cáo trong luồng sử dụng là sinh viên.


</details>

<details>
<summary><strong>6.3. Ca làm, chấm công và bảng lương</strong></summary>


```mermaid
erDiagram
    "Tin tuyển dụng" ||--o{ "Ca làm" : "có"
    "Ca làm" ||--o{ "Nhận ca" : "có người đăng ký qua"
    "Hồ sơ sinh viên" ||--o{ "Nhận ca" : "nhận"
    "Nhận ca" ||--o| "Chấm công" : "ghi nhận"
    "Hồ sơ sinh viên" ||--o{ "Bảng lương" : "có"
    "Nhà tuyển dụng" ||--o{ "Bảng lương" : "được tổng hợp theo"
```

Một tin có thể mở nhiều ca vào các ngày hoặc khung giờ khác nhau. Bản ghi nhận ca cho biết sinh viên nào đã chọn ca nào. Khi sinh viên chấm công, thời gian vào và ra được lưu theo lần nhận ca đó.

Bảng lương tổng hợp các giờ chấm công đã duyệt, theo từng sinh viên, nhà tuyển dụng và kỳ lương. Mối liên hệ từ bảng lương đến giờ làm được đối chiếu qua ca đã nhận và tin tuyển dụng.


</details>

<details>
<summary><strong>6.4. Các thông tin cần lưu</strong></summary>


| Nhóm thông tin | Những nội dung cần lưu |
| --- | --- |
| Tài khoản, hồ sơ sinh viên, nhà tuyển dụng | Thông tin liên hệ, vai trò, trường và ngành học, kỹ năng, thông tin doanh nghiệp, tình trạng xác minh |
| Lịch rảnh | Sinh viên, ngày trong tuần, giờ bắt đầu và kết thúc |
| Nhóm việc, tin tuyển dụng | Loại công việc, người đăng, mô tả, địa điểm, mức lương, số người cần và kết quả kiểm duyệt |
| Ứng tuyển | Sinh viên, tin đã ứng tuyển, thời điểm gửi và kết quả xét duyệt |
| Ca làm, nhận ca | Tin tuyển dụng, ngày và giờ làm, số chỗ, sinh viên đã nhận và trạng thái nhận ca |
| Chấm công | Ca đã nhận, thời gian vào và ra, vị trí, số giờ và kết quả duyệt |
| Bảng lương | Sinh viên, nhà tuyển dụng, kỳ lương, tổng giờ, tổng tiền và trạng thái duyệt |
| Báo cáo vi phạm | Tin bị báo cáo, người gửi, lý do, bằng chứng và kết luận |


</details>


</details>

<details>
<summary><strong>7. Phân tích các luồng hoạt động</strong></summary>


<details>
<summary><strong>7.1. Luồng tổng quát</strong></summary>


Luồng chính của một công việc đi từ xác minh nhà tuyển dụng đến đối chiếu tiền công:

```mermaid
flowchart TD
    A["Xác minh nhà tuyển dụng"] --> B["Đăng tin và kiểm duyệt"]
    B --> C["Sinh viên tìm việc và ứng tuyển"]
    C --> D["Nhà tuyển dụng xét hồ sơ"]
    D --> E["Sinh viên nhận ca còn chỗ"]
    E --> F["Chấm công vào và ra ca"]
    F --> G["Quản trị viên duyệt giờ làm"]
    G --> H["Tổng hợp và duyệt bảng lương"]
```


</details>

<details>
<summary><strong>7.2. Đăng ký, đăng nhập và cập nhật hồ sơ</strong></summary>


**Người thực hiện:** Sinh viên, nhà tuyển dụng; quản trị viên đăng nhập bằng tài khoản được cấp.

1. Người dùng chọn loại tài khoản, nhập họ tên, email và mật khẩu để đăng ký.
2. Hệ thống kiểm tra thông tin và tạo hồ sơ tương ứng với vai trò đã chọn.
3. Người dùng đăng nhập. Ứng dụng hiển thị các chức năng dành cho vai trò đó.
4. Sinh viên bổ sung trường, ngành học, kỹ năng và lịch rảnh. Nhà tuyển dụng bổ sung hồ sơ doanh nghiệp để gửi xác minh.

**Kết quả:** Mỗi người có tài khoản và hồ sơ riêng. Email đã được dùng hoặc thông tin không hợp lệ cần được chỉnh lại; tài khoản bị khóa không thể tiếp tục đăng nhập để sử dụng.


</details>

<details>
<summary><strong>7.3. Xác minh nhà tuyển dụng</strong></summary>


**Người thực hiện:** Nhà tuyển dụng và quản trị viên.

1. Nhà tuyển dụng nhập tên doanh nghiệp, mã số thuế, địa chỉ, người liên hệ và giấy phép kinh doanh.
2. Hồ sơ được gửi vào danh sách chờ duyệt.
3. Quản trị viên kiểm tra thông tin và quyết định chấp nhận hoặc từ chối.
4. Nhà tuyển dụng xem kết quả; nếu bị từ chối thì xem lý do, bổ sung hồ sơ và gửi lại.

**Kết quả:** Hồ sơ được chấp nhận sẽ có trạng thái đã xác minh và được phép đăng tin. Khi nhà tuyển dụng sửa và gửi lại hồ sơ, hồ sơ quay về trạng thái chờ duyệt. Trường hợp vi phạm có thể bị khóa kèm lý do.


</details>

<details>
<summary><strong>7.4. Đăng tin và kiểm duyệt tin tuyển dụng</strong></summary>


**Người thực hiện:** Nhà tuyển dụng đã được xác minh và quản trị viên.

1. Nhà tuyển dụng nhập công việc, mô tả, nhóm việc, địa điểm, mức lương theo giờ và số người cần.
2. Hệ thống lưu tin ở trạng thái chờ duyệt.
3. Quản trị viên xem nội dung và quyết định duyệt hoặc từ chối.
4. Tin đã duyệt của nhà tuyển dụng đủ điều kiện được đưa vào danh sách tìm việc.

**Kết quả:** Sinh viên xem được tin hợp lệ; nhà tuyển dụng theo dõi được trạng thái và lý do từ chối. Tin phát hiện vi phạm sau khi duyệt có thể bị gỡ và lưu lý do xử lý.


</details>

<details>
<summary><strong>7.5. Khai báo lịch rảnh và tìm việc</strong></summary>


**Người thực hiện:** Sinh viên.

1. Sinh viên nhập các ngày và khung giờ có thể đi làm trong tuần.
2. Khi tìm việc, sinh viên chọn khu vực, nhóm việc hoặc mức lương tối thiểu.
3. Nếu bật lọc theo lịch rảnh, hệ thống tìm các tin có ca sắp tới còn chỗ và có thời gian giao với lịch đã khai báo.
4. Sinh viên mở chi tiết để xem đầy đủ giờ làm, địa điểm và yêu cầu trước khi ứng tuyển.

**Kết quả:** Danh sách việc được thu hẹp theo lựa chọn. Nếu chưa có lịch rảnh hoặc chưa tìm thấy ca phù hợp, sinh viên có thể cập nhật lịch hoặc thay đổi bộ lọc.

Ví dụ, sinh viên rảnh từ 14 giờ đến 17 giờ thứ Ba sẽ tìm được ca 14 giờ đến 16 giờ. Bộ lọc hiện cũng có thể hiển thị ca 16 giờ đến 19 giờ vì có phần thời gian giao nhau; sinh viên cần xem hết giờ ca trước khi chọn.


</details>

<details>
<summary><strong>7.6. Ứng tuyển và xét hồ sơ</strong></summary>


**Người thực hiện:** Sinh viên và nhà tuyển dụng sở hữu tin đăng.

1. Sinh viên chọn tin đã được duyệt và gửi hồ sơ ứng tuyển.
2. Hồ sơ xuất hiện trong danh sách ứng viên của nhà tuyển dụng đó.
3. Nhà tuyển dụng xem thông tin sinh viên và chọn chấp nhận hoặc từ chối.
4. Sinh viên xem kết quả trong danh sách đã ứng tuyển.

**Kết quả:** Hồ sơ có trạng thái chờ duyệt, được chấp nhận hoặc bị từ chối. Mỗi sinh viên có một hồ sơ ứng tuyển cho mỗi tin. Được chấp nhận ứng tuyển là điều kiện để nhận ca thuộc tin đó; sinh viên vẫn cần chọn ca cụ thể ở bước sau.


</details>

<details>
<summary><strong>7.7. Tạo ca và nhận ca làm việc</strong></summary>


**Người thực hiện:** Nhà tuyển dụng và sinh viên đã được chấp nhận ứng tuyển.

1. Nhà tuyển dụng chọn tin đã duyệt của mình, tạo ca với ngày làm, giờ bắt đầu, giờ kết thúc và số người cần.
2. Sinh viên xem các ca còn chỗ và chọn ca muốn nhận.
3. Hệ thống kiểm tra hồ sơ ứng tuyển đã được chấp nhận, ca chưa qua ngày làm, còn chỗ và không trùng giờ với ca sinh viên đã nhận.
4. Nếu đủ điều kiện, hệ thống ghi nhận sinh viên vào ca và cập nhật số người đã nhận.

**Kết quả:** Ca xuất hiện trong danh sách công việc đã nhận của sinh viên. Ca đủ người, trùng lịch hoặc hồ sơ chưa được chấp nhận sẽ không được đăng ký. Việc kiểm tra chỗ và ghi nhận ca được xử lý cùng nhau để tránh vượt số người cần.


</details>

<details>
<summary><strong>7.8. Chấm công và duyệt giờ làm</strong></summary>


**Người thực hiện:** Sinh viên đã nhận ca và quản trị viên.

1. Khi đến nơi làm việc, sinh viên chấm công vào ca; ứng dụng gửi vị trí cùng thao tác chấm công.
2. Hệ thống lưu giờ vào và đối chiếu vị trí với địa điểm làm việc. Trong phạm vi cho phép, bản ghi ở trạng thái chờ duyệt; ngoài phạm vi thì được đánh dấu cần duyệt thủ công.
3. Khi kết thúc công việc, sinh viên chấm công ra ca. Máy chủ tính phần thời gian thực làm trong lịch ca theo giờ Việt Nam. Cho phép vào sớm 15 phút. Ra muộn hơn 30 phút hoặc GPS ngoài bán kính ở một trong hai lần làm phát sinh cảnh báo duyệt tay.
4. Quản trị viên xem bản ghi và quyết định duyệt hoặc từ chối.

**Kết quả:** Giờ làm đã được duyệt và có đủ giờ ra được dùng để tính lương. Sinh viên cần có vị trí hợp lệ để gửi chấm công; chưa chấm công vào thì chưa thể chấm công ra. Việc ở đúng vị trí vẫn cần qua bước duyệt giờ làm.


</details>

<details>
<summary><strong>7.9. Tính, duyệt và xem bảng lương</strong></summary>


**Người thực hiện:** Quản trị viên và sinh viên.

1. Quản trị viên chọn kỳ lương theo tháng.
2. Hệ thống lấy các bản chấm công đã duyệt và đã có giờ ra, theo tháng của ngày làm việc.
3. Giờ làm được cộng theo từng sinh viên và nhà tuyển dụng. Tiền công được tính bằng số giờ của từng ca nhân với mức lương theo giờ của tin tương ứng, sau đó cộng lại.
4. Quản trị viên kiểm tra và duyệt bảng lương. Sinh viên xem kỳ lương, tổng giờ, tổng tiền và trạng thái duyệt.

**Kết quả:** Có bảng lương để đối chiếu. Bản ghi chấm công chưa duyệt hoặc chưa có giờ ra chưa được đưa vào phép tính. Bảng lương còn chờ duyệt có thể được tính lại khi dữ liệu giờ làm thay đổi; bảng đã duyệt được giữ lại.

Ví dụ, sinh viên có hai ca đã duyệt, mỗi ca 4 giờ, mức lương 25.000 đồng/giờ thì tổng là 8 giờ và 200.000 đồng. Hệ thống ghi nhận bảng lương; việc chuyển tiền qua ngân hàng hoặc ví điện tử nằm ngoài phạm vi đồ án.


</details>

<details>
<summary><strong>7.10. Báo cáo tin vi phạm và xử lý</strong></summary>


**Người thực hiện:** Sinh viên và quản trị viên.

1. Sinh viên chọn tin có dấu hiệu đáng ngờ, nêu lý do và gửi kèm bằng chứng nếu có.
2. Hệ thống lưu báo cáo ở trạng thái chờ xử lý.
3. Quản trị viên đọc nội dung, kiểm tra thông tin liên quan và ghi kết luận xác nhận hoặc bác bỏ báo cáo.
4. Nếu cần xử lý tin hoặc nhà tuyển dụng, quản trị viên thực hiện thêm thao tác gỡ tin hoặc khóa tài khoản nhà tuyển dụng, kèm lý do.

**Kết quả:** Báo cáo có kết luận để theo dõi. Việc kết luận báo cáo và việc gỡ tin, khóa tài khoản là các bước xử lý riêng; báo cáo được xác nhận chưa tự động gỡ tin. Cách tổ chức này giúp quản trị viên lựa chọn cách xử lý theo từng trường hợp.


</details>

<details>
<summary><strong>7.11. Xem thống kê và theo dõi hoạt động</strong></summary>


**Người thực hiện:** Quản trị viên.

1. Quản trị viên mở trang tổng quan để xem số hồ sơ nhà tuyển dụng chờ duyệt, tin chờ duyệt, báo cáo chưa xử lý và tin đã duyệt.
2. Tại phần thống kê, quản trị viên xem số tin, mức lương trung bình và số tin bị từ chối hoặc gỡ theo nhóm việc.
3. Từ đó, quản trị viên xác định phần cần kiểm tra và chuyển sang danh sách tương ứng để xử lý.

**Kết quả:** Có cái nhìn chung về tình hình tuyển dụng và các công việc kiểm duyệt còn tồn đọng. Số liệu thay đổi theo dữ liệu đã được ghi nhận trong hệ thống.


</details>


</details>

<details>
<summary><strong>8. Cách tổ chức hệ thống</strong></summary>


Hệ thống có hai ứng dụng Android độc lập: HakiJob Admin (Java + XML) và HakiJob cho sinh viên (Flutter). Cả hai dùng chung API và cơ sở dữ liệu. Mỗi ứng dụng tự giữ phiên đăng nhập và xác nhận lại qua `/api/auth/me` khi mở lại. Máy chủ kiểm tra quyền trên từng yêu cầu.

<details>
<summary><strong>8.1. Mỗi thành phần phụ trách việc gì?</strong></summary>


| Thành phần | Vai trò trong hệ thống |
| --- | --- |
| Giao diện sinh viên | Là nơi sinh viên cập nhật hồ sơ, tìm việc, ứng tuyển, nhận ca, chấm công và xem bảng lương |
| Giao diện nhà tuyển dụng | Quản lý hồ sơ doanh nghiệp, tin đăng, ca làm và ứng viên |
| Giao diện quản trị | Duyệt hồ sơ, gắn cờ tin đăng, quản lý ca, chấm công, lương và báo cáo |
| Phần xử lý chung | Tiếp nhận thao tác từ HakiJob, kiểm tra người thực hiện và điều kiện nghiệp vụ, đọc hoặc lưu dữ liệu rồi trả kết quả |
| Kho dữ liệu chung | Lưu tài khoản, hồ sơ, tin tuyển dụng, ứng tuyển, ca làm, chấm công, bảng lương và báo cáo vi phạm để các bên tra cứu khi cần |

Ví dụ, kết quả duyệt hồ sơ do nhà tuyển dụng thực hiện được lưu tại phần dữ liệu chung. Khi sinh viên mở danh sách đã ứng tuyển và tải dữ liệu, ứng dụng lấy kết quả đó để hiển thị.


</details>

<details>
<summary><strong>8.2. HakiJob trao đổi với hệ thống ra sao?</strong></summary>


```mermaid
flowchart TD
    SV["Sinh viên"] --> CL["HakiJob (Flutter)"]
    NTD["Nhà tuyển dụng"] --> AD["HakiJob Admin (Java)"]
    QT["Quản trị viên"] --> AD
    CL <-->|"Gửi thao tác và nhận kết quả"| XL["Phần xử lý chung"]
    AD <-->|"Gửi thao tác và nhận kết quả"| XL
    XL <-->|"Đọc và lưu thông tin"| DL[("Kho dữ liệu chung")]
```

Khi một vai trò cập nhật dữ liệu, các vai trò liên quan thấy kết quả sau khi tải lại. Ví dụ, sinh viên có thể xem kết quả duyệt hồ sơ trong danh sách ứng tuyển.


</details>

<details>
<summary><strong>8.3. Ví dụ: một lần sinh viên nhận ca</strong></summary>


1. Sinh viên chọn ca làm và nhấn nhận ca trên ứng dụng.
2. Ứng dụng gửi ca đã chọn cùng thông tin đăng nhập đến phần xử lý chung.
3. Phần xử lý kiểm tra sinh viên đã được chấp nhận ứng tuyển chưa, ca còn chỗ không và có trùng với ca đã nhận không.
4. Nếu đủ điều kiện, hệ thống lưu lần nhận ca và cập nhật số người của ca đó. Nếu chưa đủ điều kiện, hệ thống trả về lý do để ứng dụng thông báo.
5. Sinh viên xem ca trong danh sách đã nhận. Khi nhà tuyển dụng tải lại danh sách ca, số người đã nhận cũng được cập nhật từ dữ liệu chung.

Cùng một cách trao đổi này được dùng cho các thao tác khác như gửi hồ sơ, duyệt tin, chấm công và xem bảng lương.


</details>

<details>
<summary><strong>8.4. Quyền sử dụng được kiểm tra ở đâu?</strong></summary>


Ứng dụng hiển thị các chức năng theo vai trò để người dùng dễ thao tác. Khi nhận yêu cầu, phần xử lý chung tiếp tục kiểm tra tài khoản, quyền sử dụng và dữ liệu mà người đó được phép tác động.

- **Sinh viên:** cập nhật hồ sơ của mình, theo dõi các lần ứng tuyển, ca đã nhận và bảng lương cá nhân.
- **Nhà tuyển dụng:** quản lý hồ sơ doanh nghiệp, tin đăng, ứng viên và ca làm thuộc mình.
- **Quản trị viên:** sử dụng các chức năng kiểm duyệt, xử lý báo cáo, duyệt giờ làm, tính và duyệt bảng lương.

Chẳng hạn, một nhà tuyển dụng có thể xét hồ sơ ứng tuyển vào tin của mình, nhưng không có quyền xét hồ sơ thuộc tin của nhà tuyển dụng khác.


</details>

<details>
<summary><strong>8.5. Mã nguồn và trang tiến độ được sắp xếp thế nào?</strong></summary>


| Thư mục | Nội dung |
| --- | --- |
| `admin-android` | HakiJob Admin, ứng dụng Java/XML cho quản trị viên và nhà tuyển dụng |
| `client-flutter` | HakiJob, ứng dụng Flutter cho sinh viên |
| `backend` | Phần xử lý chung và các thao tác làm việc với dữ liệu |
| `docs` | Tài liệu thiết kế và hồ sơ của đồ án |
| `web-dashboard` | Website theo dõi công việc, phân công và tiến độ của nhóm |

Website tiến độ phục vụ việc theo dõi đồ án. Giảng viên dùng trang này để xem nhiệm vụ, thời hạn và tình hình thực hiện của từng thành viên. Thao tác cập nhật tiến độ của nhóm không làm thay đổi hồ sơ ứng tuyển, ca làm hay bảng lương trong HakiJob.


</details>


</details>

<details>
<summary><strong>9. Thành viên và phân công</strong></summary>


| Thành viên | MSSV | Phần việc phụ trách |
| --- | --- | --- |
| Nguyễn Đức Đạt | 231A290126 | Xử lý nghiệp vụ chung, kết nối dữ liệu và triển khai hệ thống |
| Nguyễn Đỗ Hoàng Anh | 231A0290111 | Giao diện Android dành cho nhà tuyển dụng và quản trị viên |
| Hà Gia Bảo | 231A010014 | Giao diện dành cho sinh viên |
| Võ Trần Kim Tuyến | 241A310165 | Thiết kế dữ liệu, nghiệp vụ ca làm, chấm công, bảng lương và kiểm thử |

README trình bày mục tiêu, chức năng và cách hoạt động của dự án. Tình hình thực hiện từng công việc được cập nhật tại trang tiến độ ở đầu tài liệu.

</details>
