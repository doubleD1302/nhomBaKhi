import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets/app_ui.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.apiClient});

  final ApiClient apiClient;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _schoolController = TextEditingController();
  final _majorController = TextEditingController();
  final _studyYearController = TextEditingController();
  final _skillsController = TextEditingController();
  final _bioController = TextEditingController();

  List<AvailabilitySlot> _availability = [];
  bool _loading = true;
  bool _savingProfile = false;
  bool _savingAvailability = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _schoolController.dispose();
    _majorController.dispose();
    _studyYearController.dispose();
    _skillsController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.apiClient.getProfile(),
        widget.apiClient.getAvailability(),
      ]);
      if (!mounted) return;
      final profile = results[0] as StudentProfile;
      final slots = results[1] as List<AvailabilitySlot>;
      _fullNameController.text = profile.fullName;
      _phoneController.text = profile.phone;
      _schoolController.text = profile.school;
      _majorController.text = profile.major;
      _studyYearController.text = (profile.studyYear ?? 1).toString();
      _skillsController.text = profile.skills;
      _bioController.text = profile.bio;
      setState(() {
        _availability = slots;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải hồ sơ sinh viên.';
        _loading = false;
      });
    }
  }

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _savingProfile = true);
    try {
      await widget.apiClient.updateProfile(
        fullName: _fullNameController.text.trim(),
        phone: _phoneController.text.trim(),
        school: _schoolController.text.trim(),
        major: _majorController.text.trim(),
        studyYear: int.parse(_studyYearController.text.trim()),
        skills: _skillsController.text.trim(),
        bio: _bioController.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã lưu hồ sơ sinh viên.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  String _formatTimeOfDay(TimeOfDay time) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  Future<void> _addAvailabilitySlot() async {
    var selectedDay = 1;
    var startTime = const TimeOfDay(hour: 8, minute: 0);
    var endTime = const TimeOfDay(hour: 12, minute: 0);
    String? dialogError;

    final newSlot = await showDialog<AvailabilitySlot>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Thêm khung giờ rảnh'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: selectedDay,
                    decoration:
                        const InputDecoration(labelText: 'Thứ trong tuần'),
                    items: List.generate(
                      7,
                      (idx) => DropdownMenuItem(
                        value: idx + 1,
                        child: Text(dayOfWeekLabel(idx + 1)),
                      ),
                    ),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => selectedDay = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Giờ bắt đầu'),
                    trailing: Text(
                      _formatTimeOfDay(startTime),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: startTime,
                      );
                      if (picked != null) {
                        setDialogState(() {
                          startTime = picked;
                          dialogError = null;
                        });
                      }
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Giờ kết thúc'),
                    trailing: Text(
                      _formatTimeOfDay(endTime),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: endTime,
                      );
                      if (picked != null) {
                        setDialogState(() {
                          endTime = picked;
                          dialogError = null;
                        });
                      }
                    },
                  ),
                  if (dialogError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        dialogError!,
                        style: const TextStyle(color: Color(0xFFB42318)),
                      ),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: () {
                    final startStr = _formatTimeOfDay(startTime);
                    final endStr = _formatTimeOfDay(endTime);
                    if (startStr.compareTo(endStr) >= 0) {
                      setDialogState(() {
                        dialogError = 'Giờ kết thúc phải sau giờ bắt đầu';
                      });
                      return;
                    }
                    Navigator.of(dialogContext).pop(
                      AvailabilitySlot(
                        dayOfWeek: selectedDay,
                        startTime: startStr,
                        endTime: endStr,
                      ),
                    );
                  },
                  child: const Text('Thêm'),
                ),
              ],
            );
          },
        );
      },
    );

    if (!mounted || newSlot == null) return;
    final previous = List<AvailabilitySlot>.from(_availability);
    final updated = List<AvailabilitySlot>.from(_availability)..add(newSlot);
    await _persistAvailability(
      updated,
      previousOnFailure: previous,
      successMessage: 'Đã thêm khung giờ rảnh.',
    );
  }

  Future<void> _deleteAvailabilitySlot(int index) async {
    final removed = _availability[index];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xác nhận xóa khung giờ'),
        content: Text(
          'Xóa khung giờ ${dayOfWeekLabel(removed.dayOfWeek)} '
          '(${removed.startTime} - ${removed.endTime})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    final previous = List<AvailabilitySlot>.from(_availability);
    final updated = List<AvailabilitySlot>.from(_availability)..removeAt(index);

    setState(() => _savingAvailability = true);
    try {
      await widget.apiClient.saveAvailability(updated);
      if (!mounted) return;
      setState(() {
        _availability = updated;
        _savingAvailability = false;
      });
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Đã xóa khung giờ ${dayOfWeekLabel(removed.dayOfWeek)} '
            '(${removed.startTime} - ${removed.endTime})',
          ),
          action: SnackBarAction(
            label: 'Hoàn tác',
            onPressed: () => _restoreSlot(index, removed),
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _availability = previous;
        _savingAvailability = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _restoreSlot(int index, AvailabilitySlot removed) async {
    final previous = List<AvailabilitySlot>.from(_availability);
    final restored = List<AvailabilitySlot>.from(_availability);
    final insertAt = index <= restored.length ? index : restored.length;
    restored.insert(insertAt, removed);

    await _persistAvailability(
      restored,
      previousOnFailure: previous,
      successMessage: 'Đã hoàn tác khung giờ rảnh.',
    );
  }

  Future<void> _persistAvailability(
    List<AvailabilitySlot> nextSlots, {
    required List<AvailabilitySlot> previousOnFailure,
    required String successMessage,
  }) async {
    setState(() => _savingAvailability = true);
    try {
      await widget.apiClient.saveAvailability(nextSlots);
      if (!mounted) return;
      setState(() {
        _availability = nextSlots;
        _savingAvailability = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successMessage)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _availability = previousOnFailure;
        _savingAvailability = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return AppStateView(
        imageAsset: 'assets/images/offline_state.png',
        title: 'Không tải được hồ sơ',
        subtitle: _error!,
        actionLabel: 'Thử lại',
        onAction: _loadData,
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          ClipOval(
                            child: Image.asset(
                              'assets/images/student_avatar.png',
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Thông tin sinh viên',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Cập nhật để nhà tuyển dụng xét hồ sơ nhanh hơn',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF52615F),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _fullNameController,
                        decoration: const InputDecoration(
                          labelText: 'Họ và tên',
                          prefixIcon: Padding(
                            padding: EdgeInsets.all(12),
                            child: AppIcon('ic_person', size: 18),
                          ),
                        ),
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'Vui lòng nhập họ tên'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Số điện thoại',
                          prefixIcon: Padding(
                            padding: EdgeInsets.all(12),
                            child: AppIcon('ic_phone', size: 18),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _schoolController,
                        decoration:
                            const InputDecoration(labelText: 'Trường học'),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: _majorController,
                              decoration:
                                  const InputDecoration(labelText: 'Ngành học'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _studyYearController,
                              keyboardType: TextInputType.number,
                              decoration:
                                  const InputDecoration(labelText: 'Năm học'),
                              validator: (v) {
                                final n = int.tryParse((v ?? '').trim());
                                if (n == null || n < 1 || n > 10) {
                                  return 'Từ 1–10';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _skillsController,
                        decoration: const InputDecoration(labelText: 'Kỹ năng'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _bioController,
                        maxLines: 2,
                        decoration:
                            const InputDecoration(labelText: 'Giới thiệu'),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _savingProfile ? null : _saveProfile,
                        icon: _savingProfile
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const AppButtonBadgeIcon('ic_save'),
                        label: const Text('Lưu hồ sơ'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const AppIcon('ic_schedule', size: 22),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Lịch rảnh hằng tuần',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: _savingAvailability
                              ? null
                              : _addAvailabilitySlot,
                          icon: const AppIcon('ic_add', size: 18),
                          label: const Text('Thêm'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (_availability.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Chưa có khung giờ rảnh nào. Hãy thêm lịch để lọc việc phù hợp.',
                          style: TextStyle(color: Color(0xFF52615F)),
                        ),
                      )
                    else
                      ...List.generate(_availability.length, (index) {
                        final slot = _availability[index];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF4F8F7),
                            borderRadius: BorderRadius.circular(14),
                            border:
                                Border.all(color: const Color(0xFFDCE7E4)),
                          ),
                          child: Row(
                            children: [
                              const AppIcon('ic_calendar', size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      dayOfWeekLabel(slot.dayOfWeek),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      '${slot.startTime} – ${slot.endTime}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF52615F),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Xóa khung giờ',
                                onPressed: _savingAvailability
                                    ? null
                                    : () => _deleteAvailabilitySlot(index),
                                icon: const AppIcon(
                                  'ic_delete',
                                  size: 20,
                                  color: Color(0xFFB42318),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
