const express = require('express');
const limit = require('express-rate-limit');
const { asyncHandler } = require('../utils');
const accounts = require('../accounts');
const { recoveryEnabled } = require('../config');

const router = express.Router();
const layout = (heading, body) => {
  const support = (process.env.SUPPORT_EMAIL || '').replace(/[^a-z0-9@._+-]/gi, '');
  return `<!doctype html><html lang="vi"><meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1"><title>${heading} · HakiJob</title>
  <style>body{background:#f5f5fc;color:#251e42;font:17px/1.6 system-ui;margin:0}
  main{max-width:680px;margin:4vh auto;padding:clamp(18px,5vw,42px);background:white;border-radius:24px}
  a,b{color:#5231ae}h1,h2{line-height:1.24}h1{font-size:1.8em}h2{font-size:1.16em;margin-top:1.6em}
  label{display:block;margin-bottom:18px}input:not([type=checkbox]),button{font:inherit;box-sizing:border-box;
  width:100%;border:1px solid #998cb0;padding:.6em;border-radius:12px}button{background:#a71c3d;color:white;cursor:pointer}
  footer{margin-top:32px;border-top:1px solid #ddd;padding-top:16px;font-size:.9em}</style>
  <main><b>HakiJob · Nhóm Bá Khí</b><h1>${heading}</h1>${body}
  <footer><a href="/privacy">Quyền riêng tư</a> · <a href="/terms">Điều khoản</a> · <a href="/delete-account">Xóa tài khoản</a>
  <p>${support ? 'Hỗ trợ và yêu cầu về dữ liệu · <a href="mailto:' + support + '">' + support + '</a>' : 'Liên hệ trực tiếp nhóm vận hành HakiJob để được hỗ trợ.'}</p></footer></main></html>`;
};

const deletion = `<p>Thao tác này không thể hoàn tác. Hãy ra ca và đối chiếu tiền công trước khi xóa.</p>
<p>HakiJob xóa thông tin đăng nhập, hồ sơ, lịch rảnh, hồ sơ ứng tuyển của sinh viên, nội dung tin của doanh nghiệp và tọa độ cá nhân khỏi hệ thống đang chạy. Mọi phiên đăng nhập hết hiệu lực. Để đối chiếu công và lương, hệ thống giữ mã đối soát, thời gian ca, giờ công, đơn giá và số tiền đã tách khỏi thông tin liên hệ. Hãy liên hệ nhóm vận hành nếu cần xử lý thêm.</p>`;

router.get('/privacy', (req, res) => res.send(layout('Chính sách quyền riêng tư', `
<p>HakiJob kết nối sinh viên với nhà tuyển dụng. Bạn có thể đọc chính sách này mà không cần đăng nhập.</p>
<h2>Tài khoản và hồ sơ</h2>
<p>Chúng tôi dùng tên, email, số điện thoại và mật khẩu đã băm để quản lý tài khoản. Hồ sơ học tập, kỹ năng và lịch rảnh giúp tìm ca phù hợp. Khi ứng tuyển, nhà tuyển dụng nhận tên, email, trường, ngành và kỹ năng của bạn. Ngày sinh, khu vực, mức lương và nhóm việc mong muốn là tùy chọn, chỉ dùng để gợi ý việc cho chính bạn. Quản trị viên xem hồ sơ doanh nghiệp, giấy phép, thông tin liên hệ và báo cáo để kiểm duyệt. Tin được duyệt hiển thị công khai.</p>
<h2>Bình luận và thông báo</h2>
<p>Bình luận dưới tin hiển thị kèm tên của bạn cho sinh viên đã đăng nhập, người đăng tin và quản trị viên. Bạn có thể xóa bình luận của mình. Bình luận bị gắn cờ được quản trị viên xem xét. Thông báo trong ứng dụng chỉ gửi đến đúng người nhận. Khi bạn xóa tài khoản, bình luận, tin đã lưu và thông báo liên quan cũng bị xóa.</p>
<h2>Vị trí và lương</h2>
<p>Khi bạn nhấn vào hoặc ra ca, ứng dụng xin quyền lấy vị trí và gửi tọa độ tới máy chủ để đối chiếu nơi làm việc. HakiJob không theo dõi liên tục. Nếu từ chối, bạn vẫn có thể tìm việc nhưng không thể chấm công GPS. Nhà tuyển dụng thấy giờ vào, giờ ra, khoảng cách tới nơi làm và giải trình của bạn trong ca của họ, không thấy tọa độ. Điểm đánh giá trung bình của bạn hiển thị cho nhà tuyển dụng khi bạn ứng tuyển. Chỉ người có vai trò liên quan được xem dữ liệu công và lương. Cách nhận lương và số tài khoản bạn nhập chỉ hiện cho nhà tuyển dụng có bảng lương đã chốt mà chưa trả xong cho bạn. HakiJob không giữ tiền và không chuyển tiền thay hai bên.</p>
<h2>Dịch vụ và thời hạn</h2>
<p>Máy chủ API và PostgreSQL lưu dữ liệu để cung cấp dịch vụ trong thời gian bạn dùng tài khoản. ${recoveryEnabled() ? (process.env.APPS_SCRIPT_URL ? 'Google Apps Script' : 'Resend') + ' nhận email và mã để gửi thư khi bạn yêu cầu đặt lại mật khẩu trên hệ thống chính thức. Mã hết hiệu lực sau 10 phút.' : 'Phiên bản này chưa có chức năng khôi phục mật khẩu qua email.'} Chúng tôi không bán dữ liệu cá nhân. Dữ liệu mẫu chỉ dùng để thử nghiệm.</p>
<h2>Quyền của bạn</h2><p>Bạn có thể sửa hồ sơ trong ứng dụng và <a href="/delete-account">xóa tài khoản tại đây</a>.</p>${deletion}`)));

router.get('/terms', (req, res) => res.send(layout('Điều khoản sử dụng', `
<p>Dùng thông tin chính xác, chỉ đăng công việc hợp pháp, công khai địa điểm, ca làm và đơn giá. Không thu phí tuyển dụng, đòi đặt cọc, giữ giấy tờ, mạo danh, quấy rối hoặc đăng nội dung lừa đảo, bạo lực, phân biệt đối xử hay thông tin riêng tư của người khác.</p>
<p>Sinh viên có thể báo cáo tin và người đăng hoặc chặn doanh nghiệp ở trang chi tiết. HakiJob có thể gắn cờ, gỡ tin và khóa tài khoản vi phạm. Liên hệ nhóm vận hành để yêu cầu xem xét.</p>
<p>Giờ được tính trong lịch ca. Có thể vào sớm 15 phút. Vị trí ngoài phạm vi hoặc ra ca muộn hơn 30 phút cần quản trị viên kiểm tra. Bảng lương trên ứng dụng dùng để đối soát.</p>`)));

router.get('/delete-account', (req, res) => res.send(layout('Xóa tài khoản HakiJob', `
<p>Dành cho sinh viên và nhà tuyển dụng. Nếu quên mật khẩu, đặt lại trong màn hình đăng nhập hoặc liên hệ hỗ trợ.</p>${deletion}
<form method="post" action="/delete-account">
<label>Email đăng nhập<input type="email" name="email" maxlength="254" autocomplete="username" required></label>
<label>Mật khẩu hiện tại<input type="password" name="password" autocomplete="current-password" required></label>
<label><input name="confirm" type="checkbox" value="yes" required> Tôi đồng ý xóa vĩnh viễn tài khoản của mình.</label>
<button type="submit">Xóa tài khoản và dữ liệu</button></form>`)));

router.post('/delete-account', limit({windowMs: 900000,limit: 10}),
  express.urlencoded({extended:false,limit:'4kb'}), asyncHandler(async (req,res) => {
    res.set('Cache-Control','no-store');
    const {email,password,confirm} = req.body;
    if (req.get('Sec-Fetch-Site') === 'cross-site' || confirm !== 'yes' || typeof email !== 'string' ||
        typeof password !== 'string' || !password || Buffer.byteLength(password)>72 ||
        !await accounts.remove(email.trim().toLowerCase(), password)) {
      return res.status(400).send(layout('Chưa xóa tài khoản', '<p>Kiểm tra email, mật khẩu và ô xác nhận. <a href="/delete-account">Thử lại</a></p>'));
    }
    res.send(layout('Đã xóa tài khoản', '<p>Phiên đăng nhập của bạn đã kết thúc.</p>'));
  }));
module.exports = router;
