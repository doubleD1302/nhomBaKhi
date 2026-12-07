import 'package:flutter/material.dart';

import '../api.dart';

/// Màn hình giới thiệu thông tin ứng dụng và nhóm thực hiện (dùng named route).
class AboutPage extends StatelessWidget {
  const AboutPage({super.key, required this.apiClient});

  static const String routeName = '/about';

  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Giới thiệu ứng dụng')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.asset(
                            'assets/images/brand_logo.png',
                            width: 56,
                            height: 56,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Nhóm Bá Khí · Đề tài 25',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'INT4211 – Lập trình trên các thiết bị di động',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    const Text(
                      'Ứng dụng Sinh viên hỗ trợ tìm việc làm bán thời gian phù hợp lịch rảnh, '
                      'ứng tuyển trực tuyến, theo dõi hồ sơ, nhận ca, chấm công GPS và báo cáo tin vi phạm.',
                      style: TextStyle(height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  const ListTile(
                    title: Text('Thành viên phụ trách Flutter (TV03)'),
                    subtitle: Text('Hà Gia Bảo · MSSV: 231A010014'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: const Text('Máy chủ API đang kết nối'),
                    subtitle: Text(apiClient.effectiveBaseUrl),
                  ),
                  const Divider(height: 1),
                  const ListTile(
                    title: Text('Phiên bản ứng dụng'),
                    subtitle: Text('1.0.0+1'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
