# Cơ sở dữ liệu HakiJob

**Supabase dùng thật** · Theo [hướng dẫn riêng](../../../docs/DU_LIEU_THAT.md). Công cụ khởi tạo đưa các bảng vào `hakijob_live`, giới hạn quyền và bỏ qua dữ liệu mẫu. Các bước sau chỉ dùng cho môi trường thử riêng.

Tệp `schema.sql` trong thư mục này tạo 15 bảng trong schema `public` theo các truy vấn của backend `/api`. Cả ba vai trò trong HakiJob đều sử dụng API này.

## Chạy thử trên máy phát triển

Trong thư mục `backend`, chạy `npm ci` rồi `npm test`. Các bài kiểm thử tích hợp tự tạo cơ sở dữ liệu PostgreSQL PGlite trong bộ nhớ và nạp schema này.

Để thử trên máy ảo Android, chạy `npm run dev:local` trên máy phát triển và mở phần cấu hình API trong màn hình đăng nhập HakiJob. Nhập `http://10.0.2.2:3000/api` nếu dùng cổng mặc định. Tài khoản mẫu được in trong cửa sổ chạy backend. Dữ liệu thử được lưu ở `backend/.pglite-data`.

Máy chủ phát triển có chức năng đặt lại dữ liệu và tài khoản mẫu. Chỉ chạy trên mạng thử nghiệm riêng.

## Khởi tạo PostgreSQL

Lệnh `npm run db:setup` đọc tệp này để tạo bảng trên cơ sở dữ liệu mới. Lệnh sẽ dừng nếu đã có bảng ứng dụng trong `public` hoặc `viec_lam`. Dữ liệu mẫu được nạp riêng.

Các tệp `backend/schema.sql` và `backend/seed.sql` thuộc mô hình cũ dùng schema `viec_lam`. Tránh chạy chung với tệp này. Việc chuyển đổi cơ sở dữ liệu đã có dữ liệu cần một kế hoạch migration riêng.

## Phiên bản 1.2.0

Với cơ sở dữ liệu trống dành riêng cho lớp học, có thể nạp `schema.sql` rồi `seed.sql` cùng thư mục. Dữ liệu tĩnh dùng ngày xuất tệp. Để có lịch ca gần ngày trình diễn, đặt APP_ENV=demo, chạy `npm run db:setup` rồi `npm run db:seed` trên database mới thay cho bộ SQL. Chọn một cách duy nhất. Lệnh `npm run db:export-demo -- <tệp-mới.sql>` tạo bộ SQL và thử nạp lại bằng PGlite.

Hệ thống chính thức dùng database riêng, APP_ENV=production, NODE_ENV=production và `npm run db:setup`. Không nạp dữ liệu mẫu. Với API v1 đã có dữ liệu, sao lưu và thử trên bản sao trước khi dùng `npm run db:upgrade`. Script thêm bảng và cột, chuyển bản ghi đã duyệt thiếu giờ ra về duyệt tay, từ chối gắn nhãn production cho bộ mẫu. Kiểm tra lại lịch ca và công trước ngày chuyển đổi.
