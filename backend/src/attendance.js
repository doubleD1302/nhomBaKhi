const { haversineMeters } = require('./utils');

const minute = 60_000;
// Bán kính chấm công hợp lệ quanh nơi làm, tính bằng mét.
const radius = () => Number(process.env.CHECK_IN_RADIUS_METERS || 200);
function checkTime(row, at, entering, lat, lon) {
  const start = +new Date(row.starts);
  const end = +new Date(row.ends);
  const now = +at;
  const distance = haversineMeters(lat, lon, row.vi_do, row.kinh_do);
  const reasons = row.canh_bao ? [row.canh_bao] : [];
  if (!Number.isFinite(start + end + now) || start >= end) throw Error('Invalid shift schedule');
  if (entering && (now < start - 15 * minute || now >= end)) {
    return { error: 'Chỉ được vào ca từ 15 phút trước giờ bắt đầu đến trước giờ kết thúc.' };
  }
  if (distance > radius()) reasons.push((entering ? 'Vào' : 'Ra') + ' ca cách nơi làm ' + Math.round(distance) + ' m');
  let hours;
  if (!entering) {
    const checkedIn = +new Date(row.check_in_luc);
    const worked = Math.min(now, end) - Math.max(start, checkedIn);
    if (now <= checkedIn || worked < minute) return { error: 'Chưa có đủ một phút làm việc trong ca.' };
    if (now > end + 30 * minute) reasons.push('Ra muộn hơn 30 phút');
    if (checkedIn < start - 15 * minute) reasons.push('Giờ vào bất thường');
    hours = Math.round(worked / 36_000) / 100;
  }
  const manual = reasons.length > 0 || row.trang_thai_duyet === 'CAN_DUYET_THU_CONG';
  return { status: manual ? 'CAN_DUYET_THU_CONG' : 'CHO_DUYET',
    distanceMeters: Math.round(distance), hours, warning: reasons.join(' · ') || null };
}

module.exports = { checkTime, radius, now: () => new Date() };
