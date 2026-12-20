# Cơ sở dữ liệu cho hai ứng dụng di động

Tệp `schema.sql` trong thư mục này tạo 12 bảng trong schema `public` theo các truy vấn của backend `/api`. Cả ứng dụng Flutter và Android đều sử dụng API này.

## Chạy thử trên máy phát triển

Trong thư mục `backend`, chạy `npm ci` rồi `npm test`. Các bài kiểm thử tích hợp tự tạo cơ sở dữ liệu PostgreSQL PGlite trong bộ nhớ và nạp schema này.

Để thử trên máy ảo Android, chạy `npm run dev:local` trên máy phát triển và mở phần cấu hình API trong màn hình đăng nhập của từng app. Nhập `http://10.0.2.2:3000/api` nếu dùng cổng mặc định. Tài khoản mẫu được in trong cửa sổ chạy backend. Dữ liệu thử được lưu ở `backend/.pglite-data`.

Máy chủ phát triển có chức năng đặt lại dữ liệu và tài khoản mẫu. Chỉ chạy trên mạng thử nghiệm riêng.

## Khởi tạo PostgreSQL

Lệnh `npm run db:setup` đọc tệp này để tạo bảng trên cơ sở dữ liệu mới. Lệnh sẽ dừng nếu đã có bảng ứng dụng trong `public` hoặc `viec_lam`. Dữ liệu mẫu được nạp riêng.

Các tệp `backend/schema.sql` và `backend/seed.sql` thuộc mô hình cũ dùng schema `viec_lam`. Tránh chạy chung với tệp này. Việc chuyển đổi cơ sở dữ liệu đã có dữ liệu cần một kế hoạch migration riêng.
