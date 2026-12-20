// HakiJob · Dán toàn bộ tệp vào Code.gs. Đặt APPS_SCRIPT_SECRET trong Script Properties.
// Chỉ chạy kiemTraCauHinh từ trình soạn thảo. Hàm này không gửi thư.
function kiemTraCauHinh() {
  const key = PropertiesService.getScriptProperties().getProperty('APPS_SCRIPT_SECRET');
  if (!/^[a-f0-9]{64}$/.test(key || '')) throw Error('Kiểm tra APPS_SCRIPT_SECRET trong Script Properties.');
  console.log('Đã đọc khóa. Số lượt người nhận còn lại hôm nay: ' + MailApp.getRemainingDailyQuota());
}

function reply_(ok) {
  return ContentService.createTextOutput(JSON.stringify({ ok: ok }))
    .setMimeType(ContentService.MimeType.JSON);
}

function doPost(e) {
  try {
    const data = e && e.postData && e.postData.contents;
    if (!data || data.length > 2048) return reply_(false);
    const req = JSON.parse(data);
    const now = Date.now();
    if (typeof req.email !== 'string' || req.email.length > 254 ||
        !/^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,63}$/.test(req.email) ||
        typeof req.code !== 'string' || !/^[0-9]{8}$/.test(req.code) ||
        !Number.isSafeInteger(req.time) || Math.abs(now - req.time) > 90000 ||
        typeof req.id !== 'string' || !/^[0-9a-f-]{36}$/.test(req.id) ||
        typeof req.signature !== 'string' || !/^[a-f0-9]{64}$/.test(req.signature)) {
      return reply_(false);
    }
    const props = PropertiesService.getScriptProperties();
    const secret = props.getProperty('APPS_SCRIPT_SECRET');
    if (!/^[a-f0-9]{64}$/.test(secret || '')) return reply_(false);
    const content = ['hakijob-reset-v1', req.time, req.id, req.email, req.code].join('\n');
    const bytes = Utilities.computeHmacSha256Signature(content, secret, Utilities.Charset.UTF_8);
    const expected = bytes.map(b => ('0' + ((b + 256) % 256).toString(16)).slice(-2)).join('');
    let mismatch = 0;
    for (let i = 0; i < expected.length; i++) mismatch |= expected.charCodeAt(i) ^ req.signature.charCodeAt(i);
    if (mismatch !== 0) return reply_(false);

    // Chỉ lưu mã yêu cầu ngẫu nhiên trong thời hạn chữ ký, không lưu địa chỉ hoặc OTP.
    const lock = LockService.getScriptLock();
    if (!lock.tryLock(3000)) return reply_(false);
    try {
      const seen = JSON.parse(props.getProperty('RECENT_RESET_IDS') || '{}');
      for (const id of Object.keys(seen)) if (seen[id] < now) delete seen[id];
      if (seen[req.id] || Object.keys(seen).length >= 120) return reply_(false);
      seen[req.id] = req.time + 90000;
      props.setProperty('RECENT_RESET_IDS', JSON.stringify(seen));
    } finally { lock.releaseLock(); }
    if (MailApp.getRemainingDailyQuota() < 1) return reply_(false);
    MailApp.sendEmail({
      to: req.email,
      name: 'HakiJob',
      subject: 'HakiJob · Mã đặt lại mật khẩu',
      body: 'Mã đặt lại mật khẩu của bạn là ' + req.code +
        '. Mã có hiệu lực trong 10 phút kể từ khi yêu cầu. Không chia sẻ mã với bất kỳ ai. Nếu bạn không yêu cầu, hãy bỏ qua thư này.'
    });
    return reply_(true);
  } catch (_) {
    return reply_(false);
  }
}
