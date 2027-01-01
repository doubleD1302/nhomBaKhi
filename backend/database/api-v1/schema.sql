-- Schema for the current /api contract. Install only into an empty public schema.
-- The older backend/schema.sql describes a different model under viec_lam.
BEGIN;
CREATE TABLE public.nguoi_dung (
  id serial PRIMARY KEY,
  email varchar(254) NOT NULL UNIQUE CHECK (email = lower(btrim(email))),
  mat_khau_hash varchar(100) NOT NULL,
  ho_ten varchar(150) NOT NULL CHECK (btrim(ho_ten) <> ''),
  sdt text NOT NULL DEFAULT '',
  vai_tro text NOT NULL CHECK (vai_tro IN ('SINH_VIEN','NHA_TUYEN_DUNG','QUAN_TRI')),
  trang_thai text NOT NULL DEFAULT 'HOAT_DONG' CHECK (trang_thai IN ('HOAT_DONG','BI_KHOA')),
  tao_luc timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.ho_so_sinh_vien (
  id serial PRIMARY KEY,
  nguoi_dung_id integer NOT NULL UNIQUE REFERENCES public.nguoi_dung(id),
  truong text NOT NULL DEFAULT '', nganh text NOT NULL DEFAULT '',
  nam_hoc integer CHECK (nam_hoc BETWEEN 1 AND 10),
  ky_nang text NOT NULL DEFAULT '', gioi_thieu text NOT NULL DEFAULT '',
  ngay_sinh date, khu_vuc text NOT NULL DEFAULT '',
  luong_mong_muon integer CHECK (luong_mong_muon > 0), nhom_viec_ids integer[] NOT NULL DEFAULT '{}',
  cach_nhan_tien text CHECK (cach_nhan_tien IN ('TIEN_MAT','NGAN_HANG','VI_DIEN_TU')),
  noi_nhan_tien text NOT NULL DEFAULT '', so_tai_khoan text NOT NULL DEFAULT '',
  chu_tai_khoan text NOT NULL DEFAULT ''
);
CREATE TABLE public.nha_tuyen_dung (
  id serial PRIMARY KEY,
  nguoi_dung_id integer NOT NULL UNIQUE REFERENCES public.nguoi_dung(id),
  ten_cong_ty text NOT NULL DEFAULT '', ma_so_thue text UNIQUE,
  dia_chi text NOT NULL DEFAULT '', giay_phep_url text NOT NULL DEFAULT '',
  trang_thai_duyet text NOT NULL DEFAULT 'CHO_DUYET'
    CHECK (trang_thai_duyet IN ('CHO_DUYET','DA_DUYET','TU_CHOI','BI_KHOA')),
  da_xac_minh boolean NOT NULL DEFAULT false,
  ly_do_tu_choi text,
  CHECK (NOT da_xac_minh OR trang_thai_duyet = 'DA_DUYET')
);
CREATE TABLE public.nhom_viec (
  id serial PRIMARY KEY, ten varchar(100) NOT NULL UNIQUE CHECK (btrim(ten) <> '')
);
CREATE TABLE public.khung_gio_ranh (
  id serial PRIMARY KEY,
  sinh_vien_id integer NOT NULL REFERENCES public.ho_so_sinh_vien(id),
  thu_trong_tuan integer NOT NULL CHECK (thu_trong_tuan BETWEEN 1 AND 7),
  gio_bat_dau time NOT NULL, gio_ket_thuc time NOT NULL,
  CHECK (gio_bat_dau < gio_ket_thuc),
  UNIQUE (sinh_vien_id,thu_trong_tuan,gio_bat_dau,gio_ket_thuc)
);
CREATE TABLE public.tin_tuyen_dung (
  id serial PRIMARY KEY,
  ntd_id integer NOT NULL REFERENCES public.nha_tuyen_dung(id),
  nhom_id integer NOT NULL REFERENCES public.nhom_viec(id),
  tieu_de text NOT NULL CHECK (btrim(tieu_de) <> ''),
  mo_ta text NOT NULL CHECK (btrim(mo_ta) <> ''), dia_diem text NOT NULL,
  vi_do double precision NOT NULL CHECK (vi_do BETWEEN -90 AND 90),
  kinh_do double precision NOT NULL CHECK (kinh_do BETWEEN -180 AND 180),
  luong_theo_gio integer NOT NULL CHECK (luong_theo_gio > 0),
  so_luong integer NOT NULL CHECK (so_luong > 0),
  trang_thai_duyet text NOT NULL DEFAULT 'CHO_DUYET'
    CHECK (trang_thai_duyet IN ('CHO_DUYET','DA_DUYET','TU_CHOI','DA_GO')),
  ly_do_tu_choi text, tao_luc timestamptz NOT NULL DEFAULT now(),
  CHECK (trang_thai_duyet NOT IN ('TU_CHOI','DA_GO') OR nullif(btrim(ly_do_tu_choi),'') IS NOT NULL)
);
CREATE TABLE public.ung_tuyen (
  id serial PRIMARY KEY,
  tin_id integer NOT NULL REFERENCES public.tin_tuyen_dung(id),
  sinh_vien_id integer NOT NULL REFERENCES public.ho_so_sinh_vien(id),
  trang_thai text NOT NULL DEFAULT 'CHO_DUYET' CHECK (trang_thai IN ('CHO_DUYET','DA_DUYET','TU_CHOI')),
  ung_tuyen_luc timestamptz NOT NULL DEFAULT now(), UNIQUE (tin_id,sinh_vien_id)
);
CREATE TABLE public.ca_lam_viec (
  id serial PRIMARY KEY, tin_id integer NOT NULL REFERENCES public.tin_tuyen_dung(id),
  ngay date NOT NULL, gio_bat_dau time NOT NULL, gio_ket_thuc time NOT NULL,
  so_nguoi_can integer NOT NULL CHECK (so_nguoi_can > 0),
  so_nguoi_da_nhan integer NOT NULL DEFAULT 0 CHECK (so_nguoi_da_nhan >= 0 AND so_nguoi_da_nhan <= so_nguoi_can),
  CHECK (gio_bat_dau < gio_ket_thuc)
);
CREATE TABLE public.nhan_ca (
  id serial PRIMARY KEY, ca_id integer NOT NULL REFERENCES public.ca_lam_viec(id),
  sinh_vien_id integer NOT NULL REFERENCES public.ho_so_sinh_vien(id),
  trang_thai text NOT NULL DEFAULT 'DA_NHAN' CHECK (trang_thai IN ('DA_NHAN','DA_HUY')),
  UNIQUE (ca_id,sinh_vien_id)
);
CREATE TABLE public.cham_cong (
  id serial PRIMARY KEY, nhan_ca_id integer NOT NULL UNIQUE REFERENCES public.nhan_ca(id),
  check_in_luc timestamptz NOT NULL, check_out_luc timestamptz,
  vi_do_in double precision NOT NULL, kinh_do_in double precision NOT NULL,
  vi_do_out double precision, kinh_do_out double precision,
  so_gio numeric(10,2) CHECK (so_gio >= 0),
  trang_thai_duyet text NOT NULL DEFAULT 'CHO_DUYET'
    CHECK (trang_thai_duyet IN ('CHO_DUYET','CAN_DUYET_THU_CONG','DA_DUYET','TU_CHOI')),
  CHECK (check_out_luc IS NULL OR check_out_luc >= check_in_luc)
);
CREATE TABLE public.bang_luong (
  id serial PRIMARY KEY, sinh_vien_id integer NOT NULL REFERENCES public.ho_so_sinh_vien(id),
  ntd_id integer NOT NULL REFERENCES public.nha_tuyen_dung(id),
  ky text NOT NULL CHECK (ky ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'),
  tong_gio numeric(12,2) NOT NULL CHECK (tong_gio >= 0),
  tong_tien bigint NOT NULL CHECK (tong_tien >= 0),
  trang_thai text NOT NULL DEFAULT 'CHO_DUYET' CHECK (trang_thai IN ('CHO_DUYET','DA_DUYET')),
  da_tra_luc timestamptz, cach_tra text, nhan_luc timestamptz,
  UNIQUE (sinh_vien_id,ntd_id,ky)
);
CREATE TABLE public.bao_cao_lua_dao (
  id serial PRIMARY KEY, tin_id integer NOT NULL REFERENCES public.tin_tuyen_dung(id),
  nguoi_bao_id integer NOT NULL REFERENCES public.nguoi_dung(id),
  noi_dung text NOT NULL, bang_chung_url text,
  trang_thai text NOT NULL DEFAULT 'CHO_XU_LY' CHECK (trang_thai IN ('CHO_XU_LY','CONFIRMED','DISMISSED')),
  ket_luan text, tao_luc timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON public.tin_tuyen_dung(ntd_id,trang_thai_duyet);
CREATE INDEX ON public.ca_lam_viec(tin_id,ngay);
ALTER TABLE public.nguoi_dung ADD COLUMN IF NOT EXISTS phien integer NOT NULL DEFAULT 0;
ALTER TABLE public.nguoi_dung ADD COLUMN IF NOT EXISTS da_xoa_luc timestamptz;
ALTER TABLE public.tin_tuyen_dung ADD COLUMN IF NOT EXISTS ly_do_gan_co text;
ALTER TABLE public.tin_tuyen_dung ADD COLUMN IF NOT EXISTS dong_y_luc timestamptz;
ALTER TABLE public.cham_cong ADD COLUMN IF NOT EXISTS canh_bao text;
ALTER TABLE public.ca_lam_viec ADD COLUMN IF NOT EXISTS dong_nhan boolean NOT NULL DEFAULT false;
CREATE TABLE IF NOT EXISTS public.chan_ntd (
  sinh_vien_id integer NOT NULL REFERENCES public.ho_so_sinh_vien(id) ON DELETE CASCADE,
  ntd_id integer NOT NULL REFERENCES public.nha_tuyen_dung(id) ON DELETE CASCADE,
  PRIMARY KEY (sinh_vien_id, ntd_id)
);
CREATE TABLE IF NOT EXISTS public.khoi_phuc (
  nguoi_dung_id integer PRIMARY KEY REFERENCES public.nguoi_dung(id) ON DELETE CASCADE,
  ma_bam text NOT NULL, het_han timestamptz NOT NULL, so_lan integer NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS public.moi_truong (
  id boolean PRIMARY KEY DEFAULT true CHECK (id),
  ten text NOT NULL CHECK (ten IN ('demo', 'production'))
);
CREATE INDEX IF NOT EXISTS ca_lam_ngay ON public.ca_lam_viec(ngay, gio_bat_dau);
CREATE INDEX IF NOT EXISTS nhan_ca_sv ON public.nhan_ca(sinh_vien_id, trang_thai);
-- Existing approvals without an end time must go back for review.
UPDATE public.cham_cong SET trang_thai_duyet = 'CAN_DUYET_THU_CONG',
  canh_bao = 'Thiếu giờ ra khi chuyển phiên bản'
  WHERE trang_thai_duyet = 'DA_DUYET' AND (check_out_luc IS NULL OR so_gio IS NULL);
-- Phần 1.3, giống hệt upgrade-1.3.sql.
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
CREATE INDEX IF NOT EXISTS danh_gia_nguoi_nhan ON public.danh_gia(nguoi_nhan_id);
CREATE INDEX IF NOT EXISTS thong_bao_hop_thu ON public.thong_bao(nguoi_nhan_id, da_doc, id DESC);
CREATE INDEX IF NOT EXISTS binh_luan_theo_tin ON public.binh_luan(tin_id, id);
COMMIT;
