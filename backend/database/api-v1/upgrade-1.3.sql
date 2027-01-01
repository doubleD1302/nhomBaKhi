-- HakiJob 1.3: lịch làm có trước, thông báo, bình luận, gắn cờ.
-- Chạy lại nhiều lần vẫn an toàn (IF NOT EXISTS), không xóa dữ liệu cũ.
BEGIN;
-- Ca mà sinh viên chọn khi ứng tuyển. Nhà tuyển dụng duyệt đơn thì các ca này được nhận luôn.
CREATE TABLE IF NOT EXISTS public.ung_tuyen_ca (
  ung_tuyen_id integer NOT NULL REFERENCES public.ung_tuyen(id) ON DELETE CASCADE,
  ca_id integer NOT NULL REFERENCES public.ca_lam_viec(id) ON DELETE CASCADE,
  PRIMARY KEY (ung_tuyen_id, ca_id)
);
-- Hộp thư thông báo. nguoi_gui_id cho biết ai tạo ra sự kiện, để dọn khi người đó xóa tài khoản.
CREATE TABLE IF NOT EXISTS public.thong_bao (
  id serial PRIMARY KEY,
  nguoi_nhan_id integer NOT NULL REFERENCES public.nguoi_dung(id) ON DELETE CASCADE,
  nguoi_gui_id integer REFERENCES public.nguoi_dung(id) ON DELETE CASCADE,
  loai text NOT NULL CHECK (loai IN
    ('UNG_TUYEN','CA_LAM','BINH_LUAN','GAN_CO','TIN_DANG','CONG_TY','BAO_CAO','LUONG')),
  tieu_de text NOT NULL, noi_dung text NOT NULL,
  tin_id integer REFERENCES public.tin_tuyen_dung(id) ON DELETE CASCADE,
  da_doc boolean NOT NULL DEFAULT false,
  tao_luc timestamptz NOT NULL DEFAULT now()
);
-- Hỏi đáp dưới tin. cha_id khác NULL là câu trả lời; chỉ có một cấp trả lời.
CREATE TABLE IF NOT EXISTS public.binh_luan (
  id serial PRIMARY KEY,
  tin_id integer NOT NULL REFERENCES public.tin_tuyen_dung(id) ON DELETE CASCADE,
  nguoi_dung_id integer NOT NULL REFERENCES public.nguoi_dung(id) ON DELETE CASCADE,
  cha_id integer REFERENCES public.binh_luan(id) ON DELETE CASCADE,
  noi_dung text NOT NULL CHECK (char_length(btrim(noi_dung)) BETWEEN 1 AND 500),
  da_an boolean NOT NULL DEFAULT false,
  ly_do_gan_co text, nguoi_gan_co_id integer REFERENCES public.nguoi_dung(id) ON DELETE SET NULL,
  tao_luc timestamptz NOT NULL DEFAULT now()
);
-- Tin sinh viên lưu lại để xem sau.
CREATE TABLE IF NOT EXISTS public.tin_da_luu (
  sinh_vien_id integer NOT NULL REFERENCES public.ho_so_sinh_vien(id) ON DELETE CASCADE,
  tin_id integer NOT NULL REFERENCES public.tin_tuyen_dung(id) ON DELETE CASCADE,
  PRIMARY KEY (sinh_vien_id, tin_id)
);
-- Đánh giá hai chiều sau ca làm. Mỗi người một lần cho mỗi ca.
CREATE TABLE IF NOT EXISTS public.danh_gia (
  id serial PRIMARY KEY,
  nhan_ca_id integer NOT NULL REFERENCES public.nhan_ca(id) ON DELETE CASCADE,
  nguoi_gui_id integer NOT NULL REFERENCES public.nguoi_dung(id) ON DELETE CASCADE,
  nguoi_nhan_id integer NOT NULL REFERENCES public.nguoi_dung(id) ON DELETE CASCADE,
  sao integer NOT NULL CHECK (sao BETWEEN 1 AND 5),
  nhan_xet text CHECK (char_length(nhan_xet) <= 300),
  tao_luc timestamptz NOT NULL DEFAULT now(),
  UNIQUE (nhan_ca_id, nguoi_gui_id)
);
-- Sinh viên giải trình giờ công. khieu_nai_luc có giá trị khi khiếu nại công đã bị từ chối.
ALTER TABLE public.cham_cong ADD COLUMN IF NOT EXISTS giai_trinh text;
ALTER TABLE public.cham_cong ADD COLUMN IF NOT EXISTS ly_do_tu_choi text;
ALTER TABLE public.cham_cong ADD COLUMN IF NOT EXISTS khieu_nai_luc timestamptz;
-- Mong muốn của sinh viên để gợi ý việc, và cách nhận lương. cach_nhan_tien trống nghĩa là chưa chọn.
ALTER TABLE public.ho_so_sinh_vien ADD COLUMN IF NOT EXISTS ngay_sinh date;
ALTER TABLE public.ho_so_sinh_vien ADD COLUMN IF NOT EXISTS khu_vuc text NOT NULL DEFAULT '';
ALTER TABLE public.ho_so_sinh_vien ADD COLUMN IF NOT EXISTS luong_mong_muon integer CHECK (luong_mong_muon > 0);
ALTER TABLE public.ho_so_sinh_vien ADD COLUMN IF NOT EXISTS nhom_viec_ids integer[] NOT NULL DEFAULT '{}';
ALTER TABLE public.ho_so_sinh_vien ADD COLUMN IF NOT EXISTS cach_nhan_tien text
  CHECK (cach_nhan_tien IN ('TIEN_MAT','NGAN_HANG','VI_DIEN_TU'));
ALTER TABLE public.ho_so_sinh_vien ADD COLUMN IF NOT EXISTS noi_nhan_tien text NOT NULL DEFAULT '';
ALTER TABLE public.ho_so_sinh_vien ADD COLUMN IF NOT EXISTS so_tai_khoan text NOT NULL DEFAULT '';
ALTER TABLE public.ho_so_sinh_vien ADD COLUMN IF NOT EXISTS chu_tai_khoan text NOT NULL DEFAULT '';
-- Nhà tuyển dụng đánh dấu đã trả, sinh viên xác nhận đã nhận.
ALTER TABLE public.bang_luong ADD COLUMN IF NOT EXISTS da_tra_luc timestamptz;
ALTER TABLE public.bang_luong ADD COLUMN IF NOT EXISTS cach_tra text;
ALTER TABLE public.bang_luong ADD COLUMN IF NOT EXISTS nhan_luc timestamptz;
CREATE INDEX IF NOT EXISTS danh_gia_nguoi_nhan ON public.danh_gia(nguoi_nhan_id);
CREATE INDEX IF NOT EXISTS thong_bao_hop_thu ON public.thong_bao(nguoi_nhan_id, da_doc, id DESC);
CREATE INDEX IF NOT EXISTS binh_luan_theo_tin ON public.binh_luan(tin_id, id);
COMMIT;
