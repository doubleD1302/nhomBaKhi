import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets/app_ui.dart';
import '../widgets/task_bar.dart';

/// Màn hình giới thiệu thông tin ứng dụng và nhóm thực hiện (dùng named route).
class AboutPage extends StatelessWidget {
  const AboutPage({super.key, required this.apiClient});

  static const String routeName = '/about';

  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: StudentTabs.forRoute(context),
      appBar: AppBar(title: const Text('Giới thiệu ứng dụng')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const CareerBanner(
                title: 'HakiJob',
                subtitle:
                    'Nhóm Bá Khí · Đề tài 25\nINT4211 · Lập trình di động'),
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 18, horizontal: 4),
                child: Text(
                    'Tìm việc bán thời gian phù hợp với lịch học, ứng tuyển, theo dõi hồ sơ, nhận ca và chấm công bằng GPS. Bạn có thể báo cáo tin vi phạm ngay trên trang chi tiết công việc.',
                    style: TextStyle(height: 1.6))),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  const ListTile(
                    leading: Icon(Icons.person_outline_rounded),
                    title: Text('Thành viên phụ trách Flutter (TV03)'),
                    subtitle: Text('Hà Gia Bảo · MSSV: 231A010014'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.dns_outlined),
                    title: const Text('Máy chủ API đang kết nối'),
                    subtitle: Text(apiClient.effectiveBaseUrl),
                  ),
                  const Divider(height: 1),
                  const ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('Phiên bản ứng dụng'),
                    subtitle: Text('1.4.0+11'),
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
