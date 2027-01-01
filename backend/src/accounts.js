const { randomInt, createHmac, randomUUID } = require('node:crypto');
const bcrypt = require('bcryptjs');
const { truyVan, trongGiaoDich } = require('./db');
const { environment } = require('./environment');
const { sendGoogleCode } = require('./google-mail');

const digest = (email, otp) => createHmac('sha256', process.env.JWT_SECRET)
  .update('reset:' + email + ':' + otp).digest('hex');

async function deliver(email, code) {
  if (environment() === 'demo' && process.env.HAKIJOB_LOCAL_DEMO === '1') {
    console.log('HakiJob local · Mã thử nghiệm trong 10 phút:', code);
    return;
  }
  if (process.env.APPS_SCRIPT_URL) return sendGoogleCode(email, code);
  const response = await fetch('https://api.resend.com/emails', {
    method: 'POST', redirect: 'error', signal: AbortSignal.timeout(10000),
    headers: { Authorization: 'Bearer ' + process.env.RESEND_API_KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify({ from: process.env.MAIL_FROM, to: [email], subject: 'HakiJob · Đặt lại mật khẩu',
      text: 'Mã của bạn là ' + code + '. Mã hết hạn sau 10 phút. Không chia sẻ mã với bất kỳ ai. Nếu bạn không yêu cầu, hãy bỏ qua thư này.' }),
  });
  if (!response.ok) throw Error('Mail delivery failed');
}

async function issueCode(email, send = deliver) {
  const code = String(randomInt(10000000, 100000000));
  const result = await truyVan(
    `INSERT INTO khoi_phuc (nguoi_dung_id, ma_bam, het_han)
     SELECT id, $2, NOW() + INTERVAL '10 minutes' FROM nguoi_dung
     WHERE email=$1 AND trang_thai='HOAT_DONG'
     ON CONFLICT (nguoi_dung_id) DO UPDATE SET ma_bam=EXCLUDED.ma_bam,
       het_han=EXCLUDED.het_han, so_lan=0
     WHERE khoi_phuc.het_han < NOW() + INTERVAL '9 minutes' RETURNING nguoi_dung_id`,
    [email, digest(email, code)]);
  if (result.rows.length) await send(email, code);
}

async function reset(email, code, password) {
  return trongGiaoDich(async client => {
    const { rows: [user] } = await client.query(
      `SELECT id FROM nguoi_dung WHERE email=$1 AND trang_thai='HOAT_DONG' FOR UPDATE`, [email]);
    if (!user) return false;
    const valid = await client.query(
      `UPDATE khoi_phuc SET so_lan=so_lan+1
       WHERE nguoi_dung_id=$1 AND so_lan<5 AND het_han>NOW()
       RETURNING ma_bam=$2 AS matches`, [user.id, digest(email, code)]);
    if (!valid.rows[0]?.matches) return false;
    await client.query('DELETE FROM khoi_phuc WHERE nguoi_dung_id=$1', [user.id]);
    await client.query('UPDATE nguoi_dung SET mat_khau_hash=$1, phien=phien+1 WHERE id=$2',
      [await bcrypt.hash(password, 12), user.id]);
    return true;
  });
}

/** Đổi mật khẩu khi đang đăng nhập. Mọi máy khác bị đăng xuất. Trả về số phiên mới, hoặc null khi sai mật khẩu. */
async function changePassword(id, current, next) {
  const { rows: [user] } = await truyVan('SELECT mat_khau_hash FROM nguoi_dung WHERE id=$1', [id]);
  if (!user || !await bcrypt.compare(current, user.mat_khau_hash)) return null;
  const { rows: [moi] } = await truyVan(
    'UPDATE nguoi_dung SET mat_khau_hash=$1, phien=phien+1 WHERE id=$2 AND mat_khau_hash=$3 RETURNING phien',
    [await bcrypt.hash(next, 12), id, user.mat_khau_hash]);
  return moi ? moi.phien : null;
}

// Retain anonymous attendance and payroll references so counterparties can reconcile hours.
async function remove(email, password) {
  const { rows: [account] } = await truyVan(
    `SELECT id, mat_khau_hash FROM nguoi_dung WHERE email=$1 AND da_xoa_luc IS NULL
       AND vai_tro IN ('SINH_VIEN','NHA_TUYEN_DUNG')`, [email]);
  if (!account || !await bcrypt.compare(password, account.mat_khau_hash)) return false;
  return trongGiaoDich(async client => {
    const result = await client.query(
      `UPDATE nguoi_dung SET email=$2, mat_khau_hash='deleted', ho_ten='Tài khoản đã xóa', sdt='',
         phien=phien+1, trang_thai='BI_KHOA', da_xoa_luc=NOW()
       WHERE id=$1 AND mat_khau_hash=$3 AND da_xoa_luc IS NULL RETURNING id`,
      [account.id, randomUUID() + '@deleted.invalid', account.mat_khau_hash]);
    if (!result.rows.length) return false;
    const run = sql => client.query(sql, [account.id]);
    await run('DELETE FROM khoi_phuc WHERE nguoi_dung_id=$1');
    await run('DELETE FROM bao_cao_lua_dao WHERE nguoi_bao_id=$1');
    const student = '(SELECT id FROM ho_so_sinh_vien WHERE nguoi_dung_id=$1)';
    const employer = '(SELECT id FROM nha_tuyen_dung WHERE nguoi_dung_id=$1)';
    // Xóa cả thông báo người này đã gửi, vì nội dung có tên của họ.
    await run('DELETE FROM thong_bao WHERE nguoi_nhan_id=$1 OR nguoi_gui_id=$1');
    await run('DELETE FROM binh_luan WHERE nguoi_dung_id=$1');
    await run('DELETE FROM danh_gia WHERE nguoi_gui_id=$1 OR nguoi_nhan_id=$1');
    await run('DELETE FROM tin_da_luu WHERE sinh_vien_id=' + student);
    await run('DELETE FROM chan_ntd WHERE sinh_vien_id=' + student + ' OR ntd_id=' + employer);
    await run('DELETE FROM khung_gio_ranh WHERE sinh_vien_id=' + student);
    await run('DELETE FROM ung_tuyen WHERE sinh_vien_id=' + student);
    await run(`UPDATE cham_cong SET vi_do_in=0, kinh_do_in=0, vi_do_out=NULL, kinh_do_out=NULL, giai_trinh=NULL
      WHERE nhan_ca_id IN (SELECT id FROM nhan_ca WHERE sinh_vien_id=${student})`);
    await run(`WITH cancelled AS (
      UPDATE nhan_ca n SET trang_thai='DA_HUY' WHERE n.sinh_vien_id=${student}
        AND n.trang_thai='DA_NHAN' AND NOT EXISTS (SELECT 1 FROM cham_cong c WHERE c.nhan_ca_id=n.id)
      RETURNING ca_id)
      UPDATE ca_lam_viec SET so_nguoi_da_nhan=GREATEST(so_nguoi_da_nhan-1,0)
        WHERE id IN (SELECT ca_id FROM cancelled)`);
    await run(`UPDATE ho_so_sinh_vien SET truong='', nganh='', nam_hoc=NULL, ky_nang='', gioi_thieu='',
      ngay_sinh=NULL, khu_vuc='', luong_mong_muon=NULL, nhom_viec_ids='{}',
      cach_nhan_tien=NULL, noi_nhan_tien='', so_tai_khoan='', chu_tai_khoan=''
      WHERE nguoi_dung_id=$1`);
    await run(`UPDATE tin_tuyen_dung SET trang_thai_duyet='DA_GO', ly_do_tu_choi='Doanh nghiệp đã xóa tài khoản',
      tieu_de='Tin đã gỡ', mo_ta='Đã xóa', dia_diem='', vi_do=0, kinh_do=0, ly_do_gan_co=NULL WHERE ntd_id=${employer}`);
    await run(`UPDATE nha_tuyen_dung SET ten_cong_ty='Doanh nghiệp đã xóa', ma_so_thue=NULL, dia_chi='',
      giay_phep_url='', da_xac_minh=false, trang_thai_duyet='BI_KHOA', ly_do_tu_choi=NULL WHERE nguoi_dung_id=$1`);
    return true;
  });
}

module.exports = { issueCode, reset, remove, changePassword };
