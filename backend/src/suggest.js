// Chấm điểm một tin cho một sinh viên. Mỗi điểm cộng đều kèm lý do để hiện thẳng trên app.

/** Trả về { score, reasons }, hoặc null khi tin không có ca nào sinh viên nhận được. */
function chamDiem(tin, mongMuon) {
  const conNhan = tin.shifts.filter((ca) => ca.claimedWorkers < ca.neededWorkers && !ca.conflicts && !ca.mine);
  if (conNhan.length === 0 || tin.flagged || tin.applicationStatus) return null;
  const reasons = [];
  let score = 0;
  const cong = (diem, lyDo) => { score += diem; reasons.push(lyDo); };

  const hopLich = conNhan.filter((ca) => ca.matches).length;
  if (hopLich > 0) cong(3 + Math.min(hopLich, 3), `${hopLich} ca hợp lịch rảnh`);
  if (mongMuon.categoryIds.includes(tin.categoryId)) cong(3, `Nhóm ${tin.category}`);
  if (mongMuon.area && oKhuVuc(tin.location, mongMuon.area)) cong(2, `Ở ${mongMuon.area}`);
  if (mongMuon.desiredWage && tin.hourlyWage >= mongMuon.desiredWage) cong(1, 'Đạt mức lương bạn muốn');
  if (tin.companyRating >= 4) cong(1, 'Công ty được đánh giá tốt');
  return { score, reasons };
}

const boDau = (chu) => chu.normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/gi, 'd').toLowerCase();

/** Khớp trọn cụm từ, nên "Quận 1" không dính "Quận 10" hay "Quận 12". */
function oKhuVuc(diaDiem, khuVuc) {
  const cum = boDau(khuVuc).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  return new RegExp(`(?<![a-z0-9])${cum}(?![a-z0-9])`).test(boDau(diaDiem));
}

/** Các tin hợp nhất, điểm cao đứng trước. Dưới 3 điểm thì coi như không hợp. */
function goiY(dsTin, mongMuon, toiDa = 5) {
  return dsTin.map((tin) => ({ tin, diem: chamDiem(tin, mongMuon) }))
    .filter(({ diem }) => diem && diem.score >= 3)
    .sort((a, b) => b.diem.score - a.diem.score)
    .slice(0, toiDa)
    .map(({ tin, diem }) => ({ ...tin, reasons: diem.reasons }));
}

module.exports = { chamDiem, goiY };
