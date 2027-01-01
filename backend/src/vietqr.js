// Tạo nội dung mã QR chuyển khoản theo chuẩn VietQR (khung EMVCo của NAPAS).
// Chỉ ghép chuỗi, không gọi dịch vụ ngoài, nên số tài khoản không rời khỏi hệ thống.
const { environment } = require('./environment');

// Ngân hàng nhận được chuyển khoản qua VietQR: mã BIN và tên. Nguồn: api.vietqr.io/v2/banks.
const NGAN_HANG = [
  ['970436', 'Vietcombank'], ['970415', 'VietinBank'], ['970418', 'BIDV'], ['970405', 'Agribank'],
  ['970422', 'MB Bank'], ['970407', 'Techcombank'], ['970416', 'ACB'], ['970432', 'VPBank'],
  ['970423', 'TPBank'], ['970403', 'Sacombank'], ['970437', 'HDBank'], ['970441', 'VIB'],
  ['970443', 'SHB'], ['970448', 'OCB'], ['970426', 'MSB'], ['970440', 'SeABank'],
  ['970431', 'Eximbank'], ['970449', 'LPBank'], ['546034', 'CAKE'], ['963388', 'Timo'],
  ['546035', 'Ubank'], ['970454', 'BVBank'], ['970429', 'SCB'], ['970414', 'MBV'],
  ['970412', 'PVcomBank'], ['970409', 'BacABank'], ['970428', 'NamABank'], ['970419', 'NCB'],
  ['970425', 'ABBANK'], ['970427', 'VietABank'], ['970430', 'PGBank'], ['970433', 'VietBank'],
  ['970438', 'BaoVietBank'], ['970452', 'KienLongBank'], ['970400', 'SaigonBank'], ['970446', 'Co-opBank'],
  ['970424', 'Shinhan Bank'], ['970434', 'Indovina Bank'], ['970457', 'Woori Bank'], ['422589', 'CIMB'],
];
// Chỉ có ở bản thử nghiệm. Mã BIN này không tồn tại nên quét mã mẫu không thể chuyển nhầm tiền thật.
const NGAN_HANG_MAU = ['000000', 'Ngân hàng Mẫu'];

const dsNganHang = () => (environment() === 'demo' ? [...NGAN_HANG, NGAN_HANG_MAU] : NGAN_HANG);
const timNganHang = (ten) => dsNganHang().find(([, t]) => t.toLowerCase() === String(ten).trim().toLowerCase());

/** Mỗi trường gồm mã, độ dài hai chữ số rồi tới giá trị. */
const truong = (ma, giaTri) => `${ma}${String(giaTri.length).padStart(2, '0')}${giaTri}`;

/** CRC-16/CCITT-FALSE, đa thức 0x1021, giá trị đầu 0xFFFF. */
function crc16(chuoi) {
  let crc = 0xffff;
  for (const byte of Buffer.from(chuoi, 'ascii')) {
    crc ^= byte << 8;
    for (let i = 0; i < 8; i += 1) crc = (crc & 0x8000 ? (crc << 1) ^ 0x1021 : crc << 1) & 0xffff;
  }
  return crc.toString(16).toUpperCase().padStart(4, '0');
}

/** Nội dung chuyển khoản: không dấu, không ký tự lạ, tối đa 25 ký tự. */
const noiDungSach = (chu) => chu.normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd').replace(/Đ/g, 'D')
  .replace(/[^A-Za-z0-9 ]/g, ' ').replace(/ +/g, ' ').trim().slice(0, 25);

function maVietQr({ bin, account, amount, note = '' }) {
  const noiNhan = truong('00', 'A000000727')
    + truong('01', truong('00', bin) + truong('01', account)) + truong('02', 'QRIBFTTA');
  const noiDung = noiDungSach(note);
  const than = truong('00', '01') + truong('01', amount ? '12' : '11') + truong('38', noiNhan) + truong('53', '704')
    + (amount ? truong('54', String(amount)) : '') + truong('58', 'VN')
    + (noiDung ? truong('62', truong('08', noiDung)) : '') + '6304';
  return than + crc16(than);
}

module.exports = { dsNganHang, timNganHang, maVietQr };
