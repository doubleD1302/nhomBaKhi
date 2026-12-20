BEGIN;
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
COMMIT;
