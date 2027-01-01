-- Quyền cho năm bảng của bản 1.3. Dùng khi cài mới và khi nâng cấp, chạy lại vẫn an toàn.
GRANT SELECT, INSERT, DELETE ON ung_tuyen_ca, thong_bao, binh_luan, tin_da_luu, danh_gia TO hakijob_api;
GRANT UPDATE ON thong_bao, binh_luan, tin_da_luu TO hakijob_api;
GRANT DELETE ON ca_lam_viec TO hakijob_api;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA hakijob_live TO hakijob_api;
DO $access$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['ung_tuyen_ca','thong_bao','binh_luan','tin_da_luu','danh_gia'] LOOP
    EXECUTE format('REVOKE ALL ON hakijob_live.%I FROM PUBLIC, anon, authenticated, service_role', t);
    EXECUTE format('ALTER TABLE hakijob_live.%I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format('DROP POLICY IF EXISTS api_only ON hakijob_live.%I', t);
    EXECUTE format('CREATE POLICY api_only ON hakijob_live.%I TO hakijob_api USING (true) WITH CHECK (true)', t);
  END LOOP;
END
$access$;
