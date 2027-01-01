const bcrypt = require('bcryptjs');

async function seedDatabase(queryFn) {
  const existingAdmin = await queryFn(
    'SELECT id FROM nguoi_dung WHERE email = $1',
    ['admin@nhombakhi.edu.vn'],
  );
  if (existingAdmin.rows.length > 0) {
    return { alreadySeeded: true };
  }

  const [adminHash, employerHash, studentHash] = await Promise.all([
    bcrypt.hash('Admin@123456', 10),
    bcrypt.hash('Employer@123', 10),
    bcrypt.hash('Student@123', 10),
  ]);

  // 1. Tai khoan Quan tri vien
  await queryFn(
    `INSERT INTO nguoi_dung (email, mat_khau_hash, ho_ten, sdt, vai_tro)
     VALUES ($1, $2, $3, $4, 'QUAN_TRI')
     ON CONFLICT (email) DO NOTHING`,
    ['admin@nhombakhi.edu.vn', adminHash, 'Quản trị viên Hệ thống', '0901000001'],
  );

  // 2. Nhom viec (6 nhom)
  const categoryNames = ['Phục vụ', 'Gia sư', 'Bán hàng', 'Giao hàng', 'Sự kiện', 'Văn phòng'];
  const categoryIds = [];
  for (const name of categoryNames) {
    const res = await queryFn(
      `INSERT INTO nhom_viec (ten) VALUES ($1)
       ON CONFLICT (ten) DO UPDATE SET ten = EXCLUDED.ten
       RETURNING id`,
      [name],
    );
    categoryIds.push(res.rows[0].id);
  }

  // 3. Nha tuyen dung (25 NTD: 21 DA_DUYET, 2 CHO_DUYET, 2 TU_CHOI)
  const districts = [
    { name: 'Quận 1, TP.HCM', lat: 10.7769, lon: 106.7009 },
    { name: 'Quận 3, TP.HCM', lat: 10.7843, lon: 106.6844 },
    { name: 'Quận 5, TP.HCM', lat: 10.7540, lon: 106.6634 },
    { name: 'Quận 7, TP.HCM', lat: 10.7340, lon: 106.7218 },
    { name: 'Bình Thạnh, TP.HCM', lat: 10.8106, lon: 106.7091 },
    { name: 'Thủ Đức, TP.HCM', lat: 10.8511, lon: 106.7720 },
  ];
  const companyBrands = [
    'Highlands Coffee Campus', 'Nhà sách Phương Nam', 'Trung tâm Anh ngữ Horizon',
    'Giao Hàng Nhanh Hub', 'Chuỗi Cửa hàng Bách Hóa Xanh', 'Công ty Sự kiện Ánh Dương',
    'Văn phòng Luật Minh Tâm', 'The Coffee House Hub', 'Phúc Long Heritage',
    'Siêu thị Mini Circle K', 'Trung tâm Gia sư Tri Thức', 'Kho vận Sài Gòn Express',
    'Studio Truyền thông Sáng Tạo', 'Nhà hàng Bếp Việt', 'Chuỗi Trà sữa Koi Thé',
    'Công ty Dịch vụ Sự kiện Sao Việt', 'Trung tâm Tin học Thực hành', 'Hiệu sách Cá Chép',
    'Cửa hàng Tiện lợi GS25', 'Văn phòng Tư vấn Du học EduGo', 'Tiệm Bánh Mì Sài Gòn',
    'Chuỗi Cà phê Cộng', 'Công ty Tổ chức Hội chợ Expo', 'Trung tâm Luyện thi Thủ Khoa',
    'Đơn vị Vận chuyển Tốc Độ',
  ];

  const approvedEmployerIds = [];
  let demoEmployerId = null;

  for (let i = 0; i < 25; i += 1) {
    const email = i === 0 ? 'ntd@nhombakhi.edu.vn' : `ntd${i + 1}@nhombakhi.edu.vn`;
    const contactName = i === 0 ? 'Nguyễn Minh Tuấn' : `Đại diện NTD ${i + 1}`;
    const phone = `091${String(1000000 + i).slice(0, 7)}`;
    const userRes = await queryFn(
      `INSERT INTO nguoi_dung (email, mat_khau_hash, ho_ten, sdt, vai_tro)
       VALUES ($1, $2, $3, $4, 'NHA_TUYEN_DUNG')
       RETURNING id`,
      [email, employerHash, contactName, phone],
    );
    const userId = userRes.rows[0].id;

    let status = 'DA_DUYET';
    let verified = true;
    let rejectionReason = null;
    if (i === 21 || i === 22) {
      status = 'CHO_DUYET';
      verified = false;
    } else if (i === 23 || i === 24) {
      status = 'TU_CHOI';
      verified = false;
      rejectionReason = 'Ảnh giấy phép kinh doanh chưa rõ mã số thuế';
    }

    const district = districts[i % districts.length];
    const empRes = await queryFn(
      `INSERT INTO nha_tuyen_dung
         (nguoi_dung_id, ten_cong_ty, ma_so_thue, dia_chi, giay_phep_url, trang_thai_duyet, da_xac_minh, ly_do_tu_choi)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       RETURNING id`,
      [
        userId,
        companyBrands[i],
        `031${String(1000000 + i)}`,
        `${12 + i} Nguyễn Văn Cừ, ${district.name}`,
        `https://storage.nhombakhi.edu.vn/licenses/ntd-${i + 1}.pdf`,
        status,
        verified,
        rejectionReason,
      ],
    );
    if (i === 0) demoEmployerId = empRes.rows[0].id;
    if (status === 'DA_DUYET') approvedEmployerIds.push(empRes.rows[0].id);
  }

  // 4. Tin tuyen dung (85 tin >= 80, gom DA_DUYET, CHO_DUYET, TU_CHOI, DA_GO)
  const jobTemplates = [
    { title: 'Nhân viên pha chế bán thời gian', desc: 'Pha chế đồ uống theo công thức chuẩn, giữ quầy gọn sạch, hỗ trợ xoay ca theo lịch học.', wage: 32000 },
    { title: 'Gia sư Toán - Lý cấp 2 buổi tối', desc: 'Kèm 1-1 hoặc nhóm nhỏ 3 học sinh, có giáo án sẵn, ưu tiên sinh viên sư phạm/bách khoa.', wage: 80000 },
    { title: 'Thu ngân cửa hàng tiện lợi ca linh hoạt', desc: 'Tính tiền POS, kiểm kê hàng hóa đầu/cuối ca, hướng dẫn khách hàng thân thiện.', wage: 29000 },
    { title: 'Cộng tác viên giao nhận đơn nội thành', desc: 'Giao bưu phẩm gọn nhẹ khu vực trung tâm trong bán kính 5km, có phụ cấp xăng xe.', wage: 38000 },
    { title: 'Nhân sự hỗ trợ sự kiện cuối tuần', desc: 'Đón khách check-in hội thảo, phát tài liệu và hỗ trợ điều phối khu vực sân khấu.', wage: 45000 },
    { title: 'Trợ lý nhập liệu văn phòng bán thời gian', desc: 'Tổng hợp chứng từ Excel, phân loại hồ sơ khách hàng theo quy trình hướng dẫn.', wage: 35000 },
  ];

  const approvedJobIds = [];
  let demoJobId = null;

  for (let i = 0; i < 85; i += 1) {
    const employerId = approvedEmployerIds[i % approvedEmployerIds.length];
    const catIdx = i % categoryIds.length;
    const tpl = jobTemplates[catIdx];
    const district = districts[i % districts.length];

    let status = 'DA_DUYET';
    let rejectionReason = null;
    if (i >= 65 && i < 75) {
      status = 'CHO_DUYET';
    } else if (i >= 75 && i < 81) {
      status = 'TU_CHOI';
      rejectionReason = 'Mức lương và mô tả ca làm chưa ghi rõ quyền lợi thử việc';
    } else if (i >= 81) {
      status = 'DA_GO';
      rejectionReason = 'Tin vi phạm quy định thu phí đồng phục trước khi nhận việc';
    }

    const latOffset = ((i % 7) - 3) * 0.0012;
    const lonOffset = ((i % 5) - 2) * 0.0012;
    const jobRes = await queryFn(
      `INSERT INTO tin_tuyen_dung
         (ntd_id, nhom_id, tieu_de, mo_ta, dia_diem, vi_do, kinh_do, luong_theo_gio, so_luong, trang_thai_duyet, ly_do_tu_choi)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
       RETURNING id`,
      [
        employerId,
        categoryIds[catIdx],
        `${tpl.title} #${i + 1}`,
        tpl.desc,
        district.name,
        Number((district.lat + latOffset).toFixed(6)),
        Number((district.lon + lonOffset).toFixed(6)),
        tpl.wage + (i % 4) * 2000,
        3 + (i % 4),
        status,
        rejectionReason,
      ],
    );
    if (status === 'DA_DUYET') {
      approvedJobIds.push({
        id: jobRes.rows[0].id,
        employerId,
        lat: Number((district.lat + latOffset).toFixed(6)),
        lon: Number((district.lon + lonOffset).toFixed(6)),
      });
      if (demoJobId === null) demoJobId = jobRes.rows[0].id;
    }
  }

  // 5. Sinh vien (200 sinh vien co khung gio ranh)
  const schools = [
    'ĐH Khoa học Tự nhiên TP.HCM',
    'ĐH Bách khoa TP.HCM',
    'ĐH Kinh tế TP.HCM',
    'ĐH Công nghệ Thông tin',
    'ĐH Sư phạm TP.HCM',
  ];
  const majors = ['Công nghệ thông tin', 'Quản trị kinh doanh', 'Kế toán', 'Ngôn ngữ Anh', 'Kỹ thuật phần mềm'];
  const studentProfileIds = [];

  for (let i = 0; i < 200; i += 1) {
    const email = i === 0 ? 'sinhvien@nhombakhi.edu.vn' : `sv${i + 1}@nhombakhi.edu.vn`;
    const fullName = i === 0 ? 'Hà Gia Bảo' : `Sinh viên Mẫu ${i + 1}`;
    const phone = `098${String(1000000 + i).slice(0, 7)}`;
    const uRes = await queryFn(
      `INSERT INTO nguoi_dung (email, mat_khau_hash, ho_ten, sdt, vai_tro)
       VALUES ($1, $2, $3, $4, 'SINH_VIEN')
       RETURNING id`,
      [email, studentHash, fullName, phone],
    );
    const pRes = await queryFn(
      `INSERT INTO ho_so_sinh_vien (nguoi_dung_id, truong, nganh, nam_hoc, ky_nang, gioi_thieu)
       VALUES ($1, $2, $3, $4, $5, $6)
       RETURNING id`,
      [
        uRes.rows[0].id,
        schools[i % schools.length],
        majors[i % majors.length],
        (i % 4) + 1,
        'Giao tiếp, Tin học văn phòng, Tiếng Anh cơ bản',
        'Sinh viên năng động, đúng giờ, tìm việc làm thêm phù hợp lịch học.',
      ],
    );
    const profileId = pRes.rows[0].id;
    studentProfileIds.push(profileId);

    if (i === 0) {
      // Sinh vien demo ranh tat ca cac ngay tu Thu 2 den Chu nhat (08:00-12:00 & 17:30-22:00)
      for (let day = 1; day <= 7; day += 1) {
        await queryFn(
          `INSERT INTO khung_gio_ranh (sinh_vien_id, thu_trong_tuan, gio_bat_dau, gio_ket_thuc)
           VALUES ($1, $2, '08:00', '12:00'), ($1, $2, '17:30', '22:00')`,
          [profileId, day],
        );
      }
    } else {
      const day1 = (i % 7) + 1;
      const day2 = ((i + 2) % 7) + 1;
      await queryFn(
        `INSERT INTO khung_gio_ranh (sinh_vien_id, thu_trong_tuan, gio_bat_dau, gio_ket_thuc)
         VALUES ($1, $2, '08:00', '12:00'), ($1, $3, '18:00', '22:00')
         ON CONFLICT DO NOTHING`,
        [profileId, day1, day2],
      );
    }
  }

  // 6. Ca lam viec (320 ca >= 300: 260 ca da thuc hien + 60 ca sap toi cho demo tim viec & nhan ca)
  const now = new Date();
  const formatDate = (date) => date.toISOString().slice(0, 10);
  const pastShifts = [];

  for (let i = 0; i < 260; i += 1) {
    const job = approvedJobIds[i % approvedJobIds.length];
    const daysAgo = (i % 20) + 1;
    const shiftDate = new Date(now.getTime() - daysAgo * 86400000);
    const isMorning = i % 2 === 0;
    const sRes = await queryFn(
      `INSERT INTO ca_lam_viec (tin_id, ngay, gio_bat_dau, gio_ket_thuc, so_nguoi_can, so_nguoi_da_nhan)
       VALUES ($1, $2, $3, $4, 3, 2)
       RETURNING id`,
      [job.id, formatDate(shiftDate), isMorning ? '08:00' : '18:00', isMorning ? '12:00' : '22:00'],
    );
    pastShifts.push({
      id: sRes.rows[0].id,
      jobId: job.id,
      lat: job.lat,
      lon: job.lon,
      startTime: isMorning ? '08:00' : '18:00',
      shiftDate,
    });
  }

  for (let i = 0; i < 60; i += 1) {
    const job = approvedJobIds[i % approvedJobIds.length];
    const daysAhead = (i % 12) + 1;
    const shiftDate = new Date(now.getTime() + daysAhead * 86400000);
    const isMorning = i % 2 === 0;
    await queryFn(
      `INSERT INTO ca_lam_viec (tin_id, ngay, gio_bat_dau, gio_ket_thuc, so_nguoi_can, so_nguoi_da_nhan)
       VALUES ($1, $2, $3, $4, 4, 0)`,
      [job.id, formatDate(shiftDate), isMorning ? '08:30' : '18:00', isMorning ? '11:30' : '21:30'],
    );
  }

  // Duyet truoc ung tuyen cho sinh vien demo o 2 tin dau tien de demo Nhan ca ngay
  for (let j = 0; j < 2 && j < approvedJobIds.length; j += 1) {
    await queryFn(
      `INSERT INTO ung_tuyen (tin_id, sinh_vien_id, trang_thai)
       VALUES ($1, $2, 'DA_DUYET')
       ON CONFLICT (tin_id, sinh_vien_id) DO NOTHING`,
      [approvedJobIds[j].id, studentProfileIds[0]],
    );
  }

  // 7. Ung tuyen, Nhan ca & Cham cong (520 ban ghi cham cong >= 500)
  const statuses = ['DA_DUYET', 'DA_DUYET', 'DA_DUYET', 'CHO_DUYET', 'CAN_DUYET_THU_CONG', 'TU_CHOI'];
  let attendanceIdx = 0;

  for (let i = 0; i < pastShifts.length; i += 1) {
    const shift = pastShifts[i];
    for (let slot = 0; slot < 2; slot += 1) {
      const studentProfileId = studentProfileIds[(i * 2 + slot) % studentProfileIds.length];
      await queryFn(
        `INSERT INTO ung_tuyen (tin_id, sinh_vien_id, trang_thai)
         VALUES ($1, $2, 'DA_DUYET')
         ON CONFLICT (tin_id, sinh_vien_id) DO NOTHING`,
        [shift.jobId, studentProfileId],
      );
      const claimRes = await queryFn(
        `INSERT INTO nhan_ca (ca_id, sinh_vien_id, trang_thai)
         VALUES ($1, $2, 'DA_NHAN')
         ON CONFLICT (ca_id, sinh_vien_id) DO NOTHING
         RETURNING id`,
        [shift.id, studentProfileId],
      );
      if (!claimRes.rows[0]) continue;

      const status = statuses[attendanceIdx % statuses.length];
      // Công đã duyệt thì đúng giờ. Các công khác có đủ kiểu: trễ, về sớm, quên ra ca, vắng mặt.
      const kind = status === 'DA_DUYET' ? 'ON_TIME' : ['LATE', 'EARLY', 'ON_TIME', 'NO_OUT'][attendanceIdx % 4];
      const starts = Date.parse(`${formatDate(shift.shiftDate)}T${shift.startTime}:00+07:00`);
      const checkIn = new Date(starts + (kind === 'LATE' ? 18 : -4) * 60000);
      const checkOut = kind === 'NO_OUT' ? null : new Date(starts + (kind === 'EARLY' ? 205 : 240) * 60000);
      const hours = checkOut && Math.round((checkOut - Math.max(checkIn, starts)) / 36000) / 100;
      const latIn = status === 'CAN_DUYET_THU_CONG' ? shift.lat + 0.003 : shift.lat;

      await queryFn(
        `INSERT INTO cham_cong
           (nhan_ca_id, check_in_luc, check_out_luc, vi_do_in, kinh_do_in, vi_do_out, kinh_do_out, so_gio, trang_thai_duyet, ly_do_tu_choi)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)`,
        [
          claimRes.rows[0].id, checkIn.toISOString(), checkOut && checkOut.toISOString(),
          latIn, shift.lon, checkOut && shift.lat, checkOut && shift.lon, hours, status,
          status === 'TU_CHOI' ? 'Rời ca trước giờ mà không báo' : null,
        ],
      );
      attendanceIdx += 1;
    }
  }

  // 8. Bao cao lua dao mau (3 bao cao)
  const reporterRes = await queryFn(
    "SELECT id FROM nguoi_dung WHERE email = 'sinhvien@nhombakhi.edu.vn'",
  );
  const reporterId = reporterRes.rows[0].id;
  await queryFn(
    `INSERT INTO bao_cao_lua_dao (tin_id, nguoi_bao_id, noi_dung, bang_chung_url, trang_thai, ket_luan)
     VALUES
       ($1, $2, 'Tin đăng yêu cầu đặt cọc 500.000đ tiền đồng phục trước khi phỏng vấn.', 'https://storage.nhombakhi.edu.vn/evidence/1.png', 'CHO_XU_LY', NULL),
       ($3, $2, 'Địa chỉ phỏng vấn không khớp với thông tin trên hồ sơ doanh nghiệp.', NULL, 'CONFIRMED', 'Đã xác minh vi phạm và gỡ tin tuyển dụng.'),
       ($4, $2, 'Nghi ngờ nhầm số điện thoại liên hệ tuyển dụng.', NULL, 'DISMISSED', 'Nhà tuyển dụng đã đính chính số liên hệ hợp lệ.')`,
    [approvedJobIds[0].id, reporterId, approvedJobIds[1].id, approvedJobIds[2].id],
  );

  // 9. Bang luong mau cho ky hien tai
  const currentPeriod = now.toISOString().slice(0, 7);
  await queryFn(
    `INSERT INTO bang_luong (sinh_vien_id, ntd_id, ky, tong_gio, tong_tien, trang_thai)
     VALUES
       ($1, $2, $3, 12.00, 384000, 'DA_DUYET'),
       ($4, $2, $3, 8.00, 256000, 'CHO_DUYET')
     ON CONFLICT (sinh_vien_id, ntd_id, ky) DO NOTHING`,
    [studentProfileIds[0], demoEmployerId, currentPeriod, studentProfileIds[1]],
  );

  await seedCommunity(queryFn, { extraShifts: true });
  return { alreadySeeded: false };
}

async function seedLightDemo(queryFn) {
  const existingAdmin = await queryFn(
    'SELECT id FROM nguoi_dung WHERE email = $1',
    ['admin@nhombakhi.edu.vn'],
  );
  if (existingAdmin.rows.length > 0) {
    return { alreadySeeded: true };
  }

  const [adminHash, employerHash, studentHash] = await Promise.all([
    bcrypt.hash('Admin@123456', 10),
    bcrypt.hash('Employer@123', 10),
    bcrypt.hash('Student@123', 10),
  ]);

  await queryFn(
    `INSERT INTO nguoi_dung (email, mat_khau_hash, ho_ten, sdt, vai_tro)
     VALUES ($1, $2, $3, $4, 'QUAN_TRI')`,
    ['admin@nhombakhi.edu.vn', adminHash, 'Quản trị viên Hệ thống', '0901000001'],
  );

  const categoryNames = ['Phục vụ', 'Gia sư', 'Bán hàng', 'Giao hàng', 'Sự kiện', 'Văn phòng'];
  const categoryIds = [];
  for (const name of categoryNames) {
    const res = await queryFn(
      `INSERT INTO nhom_viec (ten) VALUES ($1)
       ON CONFLICT (ten) DO UPDATE SET ten = EXCLUDED.ten
       RETURNING id`,
      [name],
    );
    categoryIds.push(res.rows[0].id);
  }

  const employerSeeds = [
    {
      email: 'ntd@nhombakhi.edu.vn',
      name: 'Nguyễn Minh Tuấn',
      phone: '0911000001',
      company: 'Highlands Coffee Campus',
      taxCode: '0311000001',
      address: '227 Nguyễn Văn Cừ, Quận 5, TP.HCM',
      licenseUrl: 'https://storage.nhombakhi.edu.vn/licenses/ntd-1.pdf',
      status: 'DA_DUYET',
      verified: true,
      reason: null,
    },
    {
      email: 'ntd2@nhombakhi.edu.vn',
      name: 'Lê Thảo Vy',
      phone: '0911000002',
      company: 'Nhà sách Phương Nam',
      taxCode: '0311000002',
      address: '12 Lê Lợi, Quận 1, TP.HCM',
      licenseUrl: 'https://storage.nhombakhi.edu.vn/licenses/ntd-2.pdf',
      status: 'CHO_DUYET',
      verified: false,
      reason: null,
    },
    {
      email: 'ntd3@nhombakhi.edu.vn',
      name: 'Phạm Quốc Bảo',
      phone: '0911000003',
      company: 'Tiệm Bánh Sài Gòn',
      taxCode: '0311000003',
      address: '88 Võ Văn Ngân, Thủ Đức, TP.HCM',
      licenseUrl: 'https://storage.nhombakhi.edu.vn/licenses/ntd-3.pdf',
      status: 'TU_CHOI',
      verified: false,
      reason: 'Ảnh giấy phép kinh doanh chưa rõ mã số thuế',
    },
  ];

  let demoEmployerId = null;
  for (let i = 0; i < employerSeeds.length; i += 1) {
    const e = employerSeeds[i];
    const uRes = await queryFn(
      `INSERT INTO nguoi_dung (email, mat_khau_hash, ho_ten, sdt, vai_tro)
       VALUES ($1, $2, $3, $4, 'NHA_TUYEN_DUNG') RETURNING id`,
      [e.email, employerHash, e.name, e.phone],
    );
    const eRes = await queryFn(
      `INSERT INTO nha_tuyen_dung
         (nguoi_dung_id, ten_cong_ty, ma_so_thue, dia_chi, giay_phep_url, trang_thai_duyet, da_xac_minh, ly_do_tu_choi)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING id`,
      [uRes.rows[0].id, e.company, e.taxCode, e.address, e.licenseUrl, e.status, e.verified, e.reason],
    );
    if (i === 0) demoEmployerId = eRes.rows[0].id;
  }

  const job1 = (await queryFn(
    `INSERT INTO tin_tuyen_dung
       (ntd_id, nhom_id, tieu_de, mo_ta, dia_diem, vi_do, kinh_do, luong_theo_gio, so_luong, trang_thai_duyet)
     VALUES ($1, $2, $3, $4, $5, 10.7769, 106.7009, 35000, 3, 'DA_DUYET') RETURNING id`,
    [
      demoEmployerId,
      categoryIds[0],
      'Nhân viên pha chế ca sáng',
      'Pha chế đồ uống theo công thức chuẩn, hỗ trợ xoay ca theo lịch học.',
      'Quận 1, TP.HCM',
    ],
  )).rows[0].id;

  const job2 = (await queryFn(
    `INSERT INTO tin_tuyen_dung
       (ntd_id, nhom_id, tieu_de, mo_ta, dia_diem, vi_do, kinh_do, luong_theo_gio, so_luong, trang_thai_duyet)
     VALUES ($1, $2, $3, $4, $5, 10.7843, 106.6844, 32000, 2, 'DA_DUYET') RETURNING id`,
    [
      demoEmployerId,
      categoryIds[2],
      'Thu ngân cửa hàng cuối tuần',
      'Tính tiền POS, sắp xếp quầy kệ và hỗ trợ khách hàng.',
      'Quận 3, TP.HCM',
    ],
  )).rows[0].id;

  await queryFn(
    `INSERT INTO tin_tuyen_dung
       (ntd_id, nhom_id, tieu_de, mo_ta, dia_diem, vi_do, kinh_do, luong_theo_gio, so_luong, trang_thai_duyet)
     VALUES ($1, $2, $3, $4, $5, 10.7540, 106.6634, 80000, 2, 'CHO_DUYET')`,
    [
      demoEmployerId,
      categoryIds[1],
      'Gia sư Toán cấp 2 buổi tối',
      'Kèm học sinh lớp 8 tại nhà, có tài liệu sẵn.',
      'Quận 5, TP.HCM',
    ],
  );

  await queryFn(
    `INSERT INTO tin_tuyen_dung
       (ntd_id, nhom_id, tieu_de, mo_ta, dia_diem, vi_do, kinh_do, luong_theo_gio, so_luong, trang_thai_duyet, ly_do_tu_choi)
     VALUES ($1, $2, $3, $4, $5, 10.7340, 106.7218, 45000, 4, 'TU_CHOI', $6)`,
    [
      demoEmployerId,
      categoryIds[4],
      'Cộng tác viên sự kiện',
      'Hỗ trợ check-in hội thảo sinh viên.',
      'Quận 7, TP.HCM',
      'Chưa nêu rõ quyền lợi và giờ nghỉ giữa ca',
    ],
  );

  const sv1UserId = (await queryFn(
    `INSERT INTO nguoi_dung (email, mat_khau_hash, ho_ten, sdt, vai_tro)
     VALUES ('sinhvien@nhombakhi.edu.vn', $1, 'Hà Gia Bảo', '0981000001', 'SINH_VIEN') RETURNING id`,
    [studentHash],
  )).rows[0].id;
  const sv1Id = (await queryFn(
    `INSERT INTO ho_so_sinh_vien (nguoi_dung_id, truong, nganh, nam_hoc, ky_nang, gioi_thieu)
     VALUES ($1, 'ĐH Khoa học Tự nhiên TP.HCM', 'Công nghệ thông tin', 3, 'Giao tiếp, Pha chế, Tin học', 'Sinh viên năm 3 tìm việc bán thời gian theo lịch rảnh.') RETURNING id`,
    [sv1UserId],
  )).rows[0].id;

  const sv2UserId = (await queryFn(
    `INSERT INTO nguoi_dung (email, mat_khau_hash, ho_ten, sdt, vai_tro)
     VALUES ('sv2@nhombakhi.edu.vn', $1, 'Trần Minh Khoa', '0981000002', 'SINH_VIEN') RETURNING id`,
    [studentHash],
  )).rows[0].id;
  const sv2Id = (await queryFn(
    `INSERT INTO ho_so_sinh_vien (nguoi_dung_id, truong, nganh, nam_hoc, ky_nang, gioi_thieu)
     VALUES ($1, 'ĐH Kinh tế TP.HCM', 'Quản trị kinh doanh', 2, 'Bán hàng, Thu ngân POS', 'Nhanh nhẹn, đúng giờ.') RETURNING id`,
    [sv2UserId],
  )).rows[0].id;

  const dates = (await queryFn(
    `SELECT
       (CURRENT_DATE + 1)::text AS tomorrow,
       (CURRENT_DATE + 2)::text AS day_after,
       (CURRENT_DATE - 1)::text AS yesterday,
       (CURRENT_DATE - 2)::text AS two_days_ago,
       EXTRACT(ISODOW FROM CURRENT_DATE + 1)::int AS dow1,
       EXTRACT(ISODOW FROM CURRENT_DATE + 2)::int AS dow2,
       TO_CHAR(CURRENT_TIMESTAMP, 'YYYY-MM') AS period`,
  )).rows[0];
  const dow3 = (dates.dow2 % 7) + 1;

  await queryFn(
    `INSERT INTO khung_gio_ranh (sinh_vien_id, thu_trong_tuan, gio_bat_dau, gio_ket_thuc)
     VALUES
       ($1, $2, '08:00', '12:00'),
       ($1, $3, '18:00', '21:00'),
       ($1, $4, '09:00', '11:00')`,
    [sv1Id, dates.dow1, dates.dow2, dow3],
  );
  await queryFn(
    `INSERT INTO khung_gio_ranh (sinh_vien_id, thu_trong_tuan, gio_bat_dau, gio_ket_thuc)
     VALUES ($1, $2, '18:00', '22:00')`,
    [sv2Id, dates.dow1],
  );

  // Ca tuong lai: Job 1 khop lich ranh sv1, Job 2 khong khop de de test loc schedule=true
  await queryFn(
    `INSERT INTO ca_lam_viec (tin_id, ngay, gio_bat_dau, gio_ket_thuc, so_nguoi_can, so_nguoi_da_nhan)
     VALUES
       ($1, $3, '08:00', '12:00', 3, 0),
       ($1, $4, '18:00', '21:00', 2, 0),
       ($2, $3, '18:00', '21:00', 2, 0)`,
    [job1, job2, dates.tomorrow, dates.day_after],
  );

  // Ca qua khu de co du lieu cham cong & tinh luong gon nhe
  const pastShift1 = (await queryFn(
    `INSERT INTO ca_lam_viec (tin_id, ngay, gio_bat_dau, gio_ket_thuc, so_nguoi_can, so_nguoi_da_nhan)
     VALUES ($1, $2, '08:00', '12:00', 3, 2) RETURNING id`,
    [job1, dates.yesterday],
  )).rows[0].id;
  const pastShift2 = (await queryFn(
    `INSERT INTO ca_lam_viec (tin_id, ngay, gio_bat_dau, gio_ket_thuc, so_nguoi_can, so_nguoi_da_nhan)
     VALUES ($1, $2, '18:00', '22:00', 2, 1) RETURNING id`,
    [job1, dates.two_days_ago],
  )).rows[0].id;

  await queryFn(
    `INSERT INTO ung_tuyen (tin_id, sinh_vien_id, trang_thai)
     VALUES
       ($1, $3, 'DA_DUYET'),
       ($1, $4, 'DA_DUYET'),
       ($2, $4, 'CHO_DUYET')`,
    [job1, job2, sv1Id, sv2Id],
  );

  const claim1 = (await queryFn(
    `INSERT INTO nhan_ca (ca_id, sinh_vien_id, trang_thai)
     VALUES ($1, $2, 'DA_NHAN') RETURNING id`,
    [pastShift1, sv1Id],
  )).rows[0].id;
  const claim2 = (await queryFn(
    `INSERT INTO nhan_ca (ca_id, sinh_vien_id, trang_thai)
     VALUES ($1, $2, 'DA_NHAN') RETURNING id`,
    [pastShift1, sv2Id],
  )).rows[0].id;
  const claim3 = (await queryFn(
    `INSERT INTO nhan_ca (ca_id, sinh_vien_id, trang_thai)
     VALUES ($1, $2, 'DA_NHAN') RETURNING id`,
    [pastShift2, sv1Id],
  )).rows[0].id;

  // Ba dòng công: đúng giờ, đi trễ và chấm công xa nơi làm, đã duyệt.
  await queryFn(
    `INSERT INTO cham_cong
       (nhan_ca_id, check_in_luc, check_out_luc, vi_do_in, kinh_do_in, vi_do_out, kinh_do_out, so_gio, trang_thai_duyet, canh_bao)
     VALUES
       ($1, ($4 || ' 07:56+07')::timestamptz, ($4 || ' 12:02+07')::timestamptz, 10.7769, 106.7009, 10.7769, 106.7009, 4.00, 'CHO_DUYET', NULL),
       ($2, ($4 || ' 08:22+07')::timestamptz, ($4 || ' 12:00+07')::timestamptz, 10.7799, 106.7009, 10.7769, 106.7009, 3.63, 'CAN_DUYET_THU_CONG', 'Vào ca cách nơi làm 334 m'),
       ($3, ($5 || ' 17:58+07')::timestamptz, ($5 || ' 22:01+07')::timestamptz, 10.7769, 106.7009, 10.7769, 106.7009, 4.00, 'DA_DUYET', NULL)`,
    [claim1, claim2, claim3, dates.yesterday, dates.two_days_ago],
  );

  await queryFn(
    `INSERT INTO bao_cao_lua_dao (tin_id, nguoi_bao_id, noi_dung, bang_chung_url, trang_thai)
     VALUES ($1, $2, 'Tin đăng có dấu hiệu yêu cầu đóng phí giữ chỗ 200.000đ.', 'https://storage.nhombakhi.edu.vn/evidence/1.png', 'CHO_XU_LY')`,
    [job2, sv1UserId],
  );

  await queryFn(
    `INSERT INTO bang_luong (sinh_vien_id, ntd_id, ky, tong_gio, tong_tien, trang_thai)
     VALUES ($1, $2, $3, 4.00, 140000, 'CHO_DUYET')`,
    [sv2Id, demoEmployerId, dates.period],
  );

  await seedCommunity(queryFn, { extraShifts: false });
  return { alreadySeeded: false };
}

/**
 * Dữ liệu cho bản 1.3: mọi tin đều có lịch, kèm bình luận, gắn cờ và thông báo.
 * Dùng chung cho bản mẫu đầy đủ và bản mẫu nhẹ.
 */
async function seedCommunity(queryFn, { extraShifts }) {
  // Tin chưa có ca sắp tới thì được thêm ca. extraShifts thêm vài ca cho các tin khác để lịch phong phú.
  await queryFn(
    `INSERT INTO ca_lam_viec (tin_id, ngay, gio_bat_dau, gio_ket_thuc, so_nguoi_can)
     SELECT j.id, CURRENT_DATE + 2 + k * 2 + (j.id % 4),
       (ARRAY['08:00', '18:00', '13:30'])[1 + (j.id + k) % 3]::time,
       (ARRAY['12:00', '21:30', '17:30'])[1 + (j.id + k) % 3]::time, 2 + (j.id + k) % 3
     FROM tin_tuyen_dung j CROSS JOIN generate_series(0, 2) k
     WHERE j.trang_thai_duyet <> 'DA_GO' AND ($1::boolean OR NOT EXISTS (
       SELECT 1 FROM ca_lam_viec s WHERE s.tin_id = j.id AND s.ngay > CURRENT_DATE))`, [extraShifts]);

  const userId = async (email) => (await queryFn('SELECT id FROM nguoi_dung WHERE email = $1', [email])).rows[0].id;
  const admin = await userId('admin@nhombakhi.edu.vn');
  const employer = await userId('ntd@nhombakhi.edu.vn');
  const student = await userId('sinhvien@nhombakhi.edu.vn');
  const classmate = await userId('sv2@nhombakhi.edu.vn');
  const jobs = (await queryFn(
    `SELECT j.id, j.tieu_de AS title FROM tin_tuyen_dung j JOIN nha_tuyen_dung e ON e.id = j.ntd_id
     WHERE e.nguoi_dung_id = $1 AND j.trang_thai_duyet = 'DA_DUYET' ORDER BY j.id LIMIT 2`, [employer])).rows;
  const [first, second] = jobs;

  const comment = async (jobId, author, text, minutesAgo, parentId = null, flag = null) => (await queryFn(
    `INSERT INTO binh_luan (tin_id, nguoi_dung_id, cha_id, noi_dung, ly_do_gan_co, nguoi_gan_co_id, tao_luc)
     VALUES ($1, $2, $3, $4, $5, $6, NOW() - make_interval(mins => $7::int)) RETURNING id`,
    [jobId, author, parentId, text, flag, flag ? student : null, minutesAgo])).rows[0].id;
  const q1 = await comment(first.id, classmate, 'Em chưa có kinh nghiệm pha chế thì có được nhận không ạ?', 300);
  await comment(first.id, employer, 'Được em nhé. Hai buổi đầu có người hướng dẫn và vẫn tính lương đủ.', 280, q1);
  const q2 = await comment(first.id, student, 'Tuần thi cuối kỳ em xin đổi ca được không ạ?', 120);
  await comment(first.id, employer, 'Em hủy trước ít nhất 12 tiếng trên ứng dụng là được.', 90, q2);
  await comment(second.id, classmate, 'Ai muốn nhận ca nhanh thì chuyển mình 200k giữ chỗ.', 45, null, 'Đòi tiền hoặc đặt cọc');

  await queryFn("UPDATE tin_tuyen_dung SET ly_do_gan_co = 'Cần xác minh địa điểm làm việc' WHERE id = $1", [second.id]);

  // Sinh viên thứ hai chờ duyệt ở tin thứ hai, đã chọn sẵn một ca: nhà tuyển dụng duyệt là xếp ca ngay.
  await queryFn(
    `INSERT INTO ung_tuyen (tin_id, sinh_vien_id)
     SELECT $1, p.id FROM ho_so_sinh_vien p WHERE p.nguoi_dung_id = $2 ON CONFLICT DO NOTHING`,
    [second.id, classmate]);
  await queryFn(
    `INSERT INTO ung_tuyen_ca (ung_tuyen_id, ca_id)
     SELECT a.id, (SELECT s.id FROM ca_lam_viec s WHERE s.tin_id = a.tin_id AND s.ngay > CURRENT_DATE
       ORDER BY s.ngay, s.gio_bat_dau LIMIT 1)
     FROM ung_tuyen a JOIN ho_so_sinh_vien p ON p.id = a.sinh_vien_id
     WHERE a.tin_id = $1 AND p.nguoi_dung_id = $2 AND a.trang_thai = 'CHO_DUYET' ON CONFLICT DO NOTHING`,
    [second.id, classmate]);

  const inbox = [
    [student, employer, 'UNG_TUYEN', 'Bạn đã được nhận', `${first.title}. Vào mục Ca làm để nhận ca.`, first.id, 200],
    [student, employer, 'BINH_LUAN', 'Nguyễn Minh Tuấn đã trả lời', `${first.title}: “Em hủy trước ít nhất 12 tiếng trên ứng dụng là được.”`, first.id, 90],
    [employer, classmate, 'UNG_TUYEN', 'Có đơn ứng tuyển mới', `${second.title}, chọn 1 ca`, second.id, 60],
    [employer, admin, 'GAN_CO', 'Tin của bạn bị gắn cờ', `${second.title}. Lý do: Cần xác minh địa điểm làm việc`, second.id, 30],
    [admin, student, 'GAN_CO', 'Bình luận bị gắn cờ', 'Đòi tiền hoặc đặt cọc: “Ai muốn nhận ca nhanh thì chuyển mình 200k giữ chỗ.”', second.id, 40],
  ];
  for (const [to, from, type, title, body, jobId, minutesAgo] of inbox) {
    await queryFn(
      `INSERT INTO thong_bao (nguoi_nhan_id, nguoi_gui_id, loai, tieu_de, noi_dung, tin_id, tao_luc)
       VALUES ($1, $2, $3, $4, $5, $6, NOW() - make_interval(mins => $7::int))`,
      [to, from, type, title, body, jobId, minutesAgo]);
  }
  await queryFn(
    `INSERT INTO tin_da_luu (sinh_vien_id, tin_id)
     SELECT id, $2 FROM ho_so_sinh_vien WHERE nguoi_dung_id = $1`, [student, first.id]);
  await seedTimesheet(queryFn);
}

/**
 * Hai ca để xem bảng công: một ca đang diễn ra hôm nay và một ca cũ có người quên ra ca, có người vắng.
 * Máy chủ thử nghiệm gọi lại mỗi lần khởi động, nên mở demo ngày nào cũng có ca đang làm. Phần đã có thì bỏ qua.
 */
async function seedTimesheet(queryFn) {
  const { rows: [who] } = await queryFn(
    `SELECT (SELECT id FROM nguoi_dung WHERE email = 'ntd@nhombakhi.edu.vn') AS employer,
       (SELECT id FROM nguoi_dung WHERE email = 'sinhvien@nhombakhi.edu.vn') AS student,
       (SELECT id FROM nguoi_dung WHERE email = 'sv2@nhombakhi.edu.vn') AS classmate`);
  const { employer, student, classmate } = who;
  const { rows: [first] } = await queryFn(
    `SELECT j.id,
       EXISTS (SELECT 1 FROM danh_gia WHERE nguoi_gui_id = $1) AS "hasHistory",
       EXISTS (SELECT 1 FROM ca_lam_viec s JOIN tin_tuyen_dung t ON t.id = s.tin_id WHERE t.ntd_id = j.ntd_id
         AND (NOW() AT TIME ZONE 'Asia/Ho_Chi_Minh') BETWEEN s.ngay + s.gio_bat_dau AND s.ngay + s.gio_ket_thuc) AS running
     FROM tin_tuyen_dung j JOIN nha_tuyen_dung e ON e.id = j.ntd_id
     WHERE e.nguoi_dung_id = $1 AND j.trang_thai_duyet = 'DA_DUYET' AND j.ly_do_gan_co IS NULL ORDER BY j.id LIMIT 1`, [employer]);
  if (!first || !student || !classmate) return;
  const jobId = first.id;
  const { rows: [job] } = await queryFn('SELECT vi_do AS lat, kinh_do AS lon FROM tin_tuyen_dung WHERE id = $1', [jobId]);
  const profile = async (userId) => (await queryFn('SELECT id FROM ho_so_sinh_vien WHERE nguoi_dung_id = $1', [userId])).rows[0].id;
  const people = [await profile(student), await profile(classmate)];
  const addShift = async (day, start, end) => {
    const { rows: [shift] } = await queryFn(
      `INSERT INTO ca_lam_viec (tin_id, ngay, gio_bat_dau, gio_ket_thuc, so_nguoi_can, so_nguoi_da_nhan)
       VALUES ($1, $2, $3, $4, 3, 2) RETURNING id`, [jobId, day, start, end]);
    const claims = [];
    for (const person of people) {
      await queryFn(`INSERT INTO ung_tuyen (tin_id, sinh_vien_id, trang_thai) VALUES ($1, $2, 'DA_DUYET')
        ON CONFLICT (tin_id, sinh_vien_id) DO UPDATE SET trang_thai = 'DA_DUYET'`, [jobId, person]);
      claims.push((await queryFn('INSERT INTO nhan_ca (ca_id, sinh_vien_id) VALUES ($1, $2) RETURNING id',
        [shift.id, person])).rows[0].id);
    }
    return claims;
  };
  const checkIn = (claimId, at) => queryFn(
    `INSERT INTO cham_cong (nhan_ca_id, check_in_luc, vi_do_in, kinh_do_in) VALUES ($1, $2, $3, $4)`,
    [claimId, at, job.lat, job.lon]);

  // Giờ Việt Nam. Ca hôm nay bắt đầu một tiếng trước và không vắt qua nửa đêm.
  const vn = new Date(Date.now() + 7 * 3600000);
  const dayBefore = (n) => new Date(vn - n * 86400000).toISOString().slice(0, 10);
  const hm = (minutes) => `${String(Math.floor(minutes / 60)).padStart(2, '0')}:${String(minutes % 60).padStart(2, '0')}`;
  const start = Math.min(Math.max(0, Math.floor((vn.getUTCHours() * 60 + vn.getUTCMinutes()) / 30) * 30 - 60), 21 * 60);
  if (!first.running) {
    const [working] = await addShift(dayBefore(0), hm(start), hm(Math.min(start + 240, 1439)));
    await checkIn(working, `${dayBefore(0)} ${hm(start)}:00+07`);
  }
  await queryFn(
    `UPDATE ho_so_sinh_vien SET khu_vuc = 'Quận 1', luong_mong_muon = 30000, ngay_sinh = '2005-09-12',
       nhom_viec_ids = ARRAY(SELECT j.nhom_id FROM tin_tuyen_dung j WHERE j.id = $2),
       cach_nhan_tien = 'NGAN_HANG', noi_nhan_tien = 'Ngân hàng Mẫu', so_tai_khoan = '0000000025', chu_tai_khoan = 'TAI KHOAN MAU'
     WHERE nguoi_dung_id = $1 AND cach_nhan_tien IS NULL`, [student, jobId]);
  if (first.hasHistory) return;

  const [forgot] = await addShift(dayBefore(3), '13:00', '17:00');
  await checkIn(forgot, `${dayBefore(3)} 13:12:00+07`);

  // Một ca đã xong và đã duyệt thì hai bên đánh giá nhau.
  await queryFn(
    `INSERT INTO danh_gia (nhan_ca_id, nguoi_gui_id, nguoi_nhan_id, sao, nhan_xet)
     SELECT n.id, v.gui, v.nhan, v.sao, v.loi
     FROM (SELECT n.id FROM nhan_ca n JOIN cham_cong c ON c.nhan_ca_id = n.id JOIN ca_lam_viec s ON s.id = n.ca_id
       JOIN tin_tuyen_dung j ON j.id = s.tin_id JOIN nha_tuyen_dung e ON e.id = j.ntd_id
       WHERE n.sinh_vien_id = $3 AND e.nguoi_dung_id = $1 AND c.trang_thai_duyet = 'DA_DUYET' ORDER BY n.id LIMIT 1) n
     CROSS JOIN (VALUES ($1::int, $2::int, 5, 'Đúng giờ, nhanh nhẹn.'), ($2::int, $1::int, 4, 'Quản lý thân thiện.')) v(gui, nhan, sao, loi)`,
    [employer, student, people[0]]);
}

async function runCli() {
  require('dotenv').config();
  const { pool } = require('../src/db');
  try {
    if (process.env.APP_ENV !== 'demo' || process.env.NODE_ENV === 'production') {
      throw Error('Use an isolated demo database and APP_ENV=demo.');
    }
    await require('../src/environment').checkDatabase(pool);
    const result = await seedDatabase((sql, params) => pool.query(sql, params));
    if (result.alreadySeeded) {
      console.log('Database already contains seed accounts; skipped.');
    } else {
      console.log('Seed API v1 completed successfully.');
    }
  } finally {
    await pool.end();
  }
}

if (require.main === module) {
  runCli().catch((error) => {
    console.error('Seed failed:', error);
    process.exitCode = 1;
  });
}

module.exports = { seedDatabase, seedLightDemo, seedTimesheet };
