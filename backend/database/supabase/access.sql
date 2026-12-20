-- Run after the API tables are installed, in the same transaction.
-- Only the backend may access this schema. Leave public and its grants alone.
REVOKE ALL ON SCHEMA hakijob_live FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON ALL TABLES IN SCHEMA hakijob_live FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA hakijob_live FROM PUBLIC, anon, authenticated, service_role;
GRANT USAGE ON SCHEMA hakijob_live TO hakijob_api;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA hakijob_live TO hakijob_api;

SET LOCAL search_path TO hakijob_live;
GRANT SELECT ON ALL TABLES IN SCHEMA hakijob_live TO hakijob_api;
GRANT INSERT ON nguoi_dung, ho_so_sinh_vien, nha_tuyen_dung, nhom_viec, khung_gio_ranh,
  tin_tuyen_dung, ung_tuyen, ca_lam_viec, nhan_ca, cham_cong, bang_luong,
  bao_cao_lua_dao, chan_ntd, khoi_phuc TO hakijob_api;
GRANT UPDATE ON ho_so_sinh_vien, nha_tuyen_dung, tin_tuyen_dung, ung_tuyen,
  ca_lam_viec, nhan_ca, cham_cong, bang_luong, bao_cao_lua_dao, khoi_phuc TO hakijob_api;
GRANT UPDATE (email, mat_khau_hash, ho_ten, sdt, trang_thai, phien, da_xoa_luc)
  ON nguoi_dung TO hakijob_api;
GRANT DELETE ON bao_cao_lua_dao, chan_ntd, khoi_phuc, khung_gio_ranh, ung_tuyen TO hakijob_api;

DO $access$
DECLARE t record;
BEGIN
  FOR t IN SELECT tablename FROM pg_tables WHERE schemaname = 'hakijob_live' LOOP
    EXECUTE format('ALTER TABLE hakijob_live.%I ENABLE ROW LEVEL SECURITY', t.tablename);
    IF t.tablename <> 'nguoi_dung' THEN
      EXECUTE format('CREATE POLICY api_only ON hakijob_live.%I TO hakijob_api USING (true) WITH CHECK (true)', t.tablename);
    END IF;
  END LOOP;
END
$access$;
CREATE POLICY api_read ON nguoi_dung FOR SELECT TO hakijob_api USING (true);
CREATE POLICY api_update ON nguoi_dung FOR UPDATE TO hakijob_api USING (true) WITH CHECK (true);
CREATE POLICY api_register ON nguoi_dung FOR INSERT TO hakijob_api
  WITH CHECK (vai_tro IN ('SINH_VIEN','NHA_TUYEN_DUNG'));

-- Reference data only. Accounts and job postings come from the application.
INSERT INTO nhom_viec (ten) VALUES
  ('Phục vụ'), ('Gia sư'), ('Bán hàng'), ('Giao hàng'), ('Sự kiện'), ('Văn phòng');
INSERT INTO moi_truong (ten) VALUES ('production');
