-- Read-only. Run in Supabase SQL Editor. No email, phone, password or GPS values.
BEGIN READ ONLY;
SELECT schemaname AS schema_name, count(*) AS tables, count(*) FILTER (WHERE rowsecurity) AS rls
FROM pg_tables WHERE schemaname IN ('public','hakijob_live') GROUP BY 1 ORDER BY 1;

SELECT ten AS environment,
  (SELECT count(*) FROM hakijob_live.nguoi_dung) AS accounts,
  (SELECT count(*) FROM hakijob_live.nha_tuyen_dung) AS employers,
  (SELECT count(*) FROM hakijob_live.ho_so_sinh_vien) AS students,
  (SELECT count(*) FROM hakijob_live.nhom_viec) AS categories,
  (SELECT count(*) FROM hakijob_live.tin_tuyen_dung) AS jobs,
  (SELECT count(*) FROM hakijob_live.ca_lam_viec) AS shifts,
  (SELECT count(*) FROM hakijob_live.cham_cong) AS attendance
FROM hakijob_live.moi_truong;

SELECT count(*) AS visible_jobs
FROM hakijob_live.tin_tuyen_dung j
JOIN hakijob_live.nha_tuyen_dung e ON j.ntd_id=e.id
JOIN hakijob_live.nguoi_dung u ON e.nguoi_dung_id=u.id
WHERE e.da_xac_minh AND e.trang_thai_duyet='DA_DUYET'
  AND j.trang_thai_duyet='DA_DUYET' AND u.trang_thai='HOAT_DONG';
ROLLBACK;
