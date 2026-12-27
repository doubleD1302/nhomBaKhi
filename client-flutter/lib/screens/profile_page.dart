import '../widgets/loading_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';
import '../widgets/profile_photo.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.apiClient,
    this.store,
  });

  final ApiClient apiClient;
  final StudentStore? store;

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
  bool _editing = false;
  bool _savingAvailability = false;
  bool _hasUnsavedChanges = false;
  bool _hydratingForm = false;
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
    if (_hasUnsavedChanges || _savingProfile) return;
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
      _hydratingForm = true;
      _fullNameController.text = profile.fullName;
      _phoneController.text = profile.phone;
      _schoolController.text = profile.school;
      _majorController.text = profile.major;
      _studyYearController.text = (profile.studyYear ?? 1).toString();
      _skillsController.text = profile.skills;
      _bioController.text = profile.bio;
      _hydratingForm = false;
      setState(() {
        _availability = slots;
        _hasUnsavedChanges = false;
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
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() {
        _hasUnsavedChanges = false;
        _editing = false;
      });
      showAppSnackBar(context, 'Đã lưu hồ sơ sinh viên.');
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message);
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
              scrollable: true,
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
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error),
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
                    if (_availability.length >= 70 ||
                        _availability.any((s) =>
                            s.dayOfWeek == selectedDay &&
                            s.startTime.compareTo(endStr) < 0 &&
                            s.endTime.compareTo(startStr) > 0)) {
                      setDialogState(() {
                        dialogError = _availability.length >= 70
                            ? 'Tối đa 70 khung giờ'
                            : 'Bị trùng với giờ rảnh đã có';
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

  Future<bool> _confirmDeleteSlot(AvailabilitySlot slot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xác nhận xóa khung giờ'),
        content: Text(
          'Xóa khung giờ ${dayOfWeekLabel(slot.dayOfWeek)} '
          '(${slot.startTime} - ${slot.endTime})?',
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
    return confirmed ?? false;
  }

  Future<void> _deleteAvailabilitySlot(
    int index, {
    bool alreadyConfirmed = false,
  }) async {
    final removed = _availability[index];
    if (!alreadyConfirmed) {
      final confirmed = await _confirmDeleteSlot(removed);
      if (!mounted || !confirmed) return;
    }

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
      widget.store?.notifyAvailabilityChanged();
      showAppSnackBar(
        context,
        'Đã xóa khung giờ ${dayOfWeekLabel(removed.dayOfWeek)} '
        '(${removed.startTime} - ${removed.endTime})',
        action: SnackBarAction(
          label: 'Hoàn tác',
          onPressed: () => _restoreSlot(index, removed),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _availability = previous;
        _savingAvailability = false;
      });
      showAppSnackBar(context, e.message);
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
      widget.store?.notifyAvailabilityChanged();
      showAppSnackBar(context, successMessage);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _availability = previousOnFailure;
        _savingAvailability = false;
      });
      showAppSnackBar(context, e.message);
    }
  }

  Future<void> _handlePopInvoked(bool didPop, Object? _) async {
    if (didPop) return;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bỏ thay đổi?'),
        content: const Text('Dữ liệu hồ sơ bạn vừa sửa chưa được lưu.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Ở lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Thoát'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() => _hasUnsavedChanges = false);
      Navigator.of(context).pop();
    }
  }

  Widget _buildProfileCard(ColorScheme scheme) {
    if (!_editing) {
      final name = _fullNameController.text.trim();
      final email = widget.apiClient.currentUser?.email;
      final userId = widget.apiClient.currentUser?.id ?? 0;
      return Card(
          child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      ProfilePhoto(
                          key: ValueKey(userId),
                          userId: userId,
                          initial: name
                                  .split(' ')
                                  .last
                                  .characters
                                  .firstOrNull
                                  ?.toUpperCase() ??
                              'SV'),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(name.isEmpty ? 'Thông tin sinh viên' : name,
                                style: Theme.of(context).textTheme.titleMedium),
                            if (email != null)
                              Text(email,
                                  style: Theme.of(context).textTheme.bodySmall),
                          ])),
                      IconButton(
                          tooltip: 'Sửa hồ sơ',
                          onPressed: () => setState(() => _editing = true),
                          icon:
                              Icon(Icons.edit_outlined, color: scheme.primary)),
                    ]),
                    if (_schoolController.text.isNotEmpty ||
                        _majorController.text.isNotEmpty)
                      const Divider(height: 28),
                    if (_schoolController.text.isNotEmpty)
                      InfoLine(Icons.school_outlined, _schoolController.text),
                    if (_majorController.text.isNotEmpty)
                      Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: InfoLine(Icons.auto_stories_outlined,
                              _majorController.text)),
                  ])));
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          onChanged: () {
            if (!_hydratingForm && !_hasUnsavedChanges) {
              setState(() => _hasUnsavedChanges = true);
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.edit_outlined, color: scheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Thông tin sinh viên',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _hasUnsavedChanges
                              ? 'Có thay đổi chưa lưu'
                              : widget.apiClient.currentUser?.email ??
                                  'Nhà tuyển dụng sẽ xem thông tin này.',
                          style: TextStyle(
                            fontSize: 12,
                            color: _hasUnsavedChanges
                                ? scheme.secondary
                                : scheme.onSurfaceVariant,
                            fontWeight: _hasUnsavedChanges
                                ? FontWeight.w700
                                : FontWeight.normal,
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
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Họ và tên',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (v) {
                  final name = (v ?? '').trim();
                  if (name.isEmpty) return 'Vui lòng nhập họ tên';
                  return name.length > 150 ? 'Tối đa 150 ký tự' : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                validator: validatePhone,
                decoration: const InputDecoration(
                  labelText: 'Số điện thoại',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _schoolController,
                decoration: const InputDecoration(
                    labelText: 'Trường học',
                    prefixIcon: Icon(Icons.school_outlined)),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _majorController,
                      decoration: const InputDecoration(labelText: 'Ngành học'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _studyYearController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(2),
                      ],
                      decoration: const InputDecoration(labelText: 'Năm'),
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
                decoration: const InputDecoration(
                    labelText: 'Kỹ năng',
                    prefixIcon: Icon(Icons.lightbulb_outline_rounded)),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _bioController,
                maxLines: 2,
                decoration: const InputDecoration(
                    labelText: 'Giới thiệu',
                    prefixIcon: Icon(Icons.notes_rounded)),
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
                    : const Icon(Icons.check_rounded),
                label: const Text('Lưu hồ sơ'),
              ),
              TextButton(
                  onPressed: _savingProfile
                      ? null
                      : () async {
                          if (_hasUnsavedChanges) {
                            final discard = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                        title: const Text('Bỏ thay đổi?'),
                                        actions: [
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx, false),
                                              child:
                                                  const Text('Tiếp tục sửa')),
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx, true),
                                              child: const Text('Bỏ thay đổi')),
                                        ]));
                            if (!mounted || discard != true) return;
                            setState(() {
                              _editing = false;
                              _hasUnsavedChanges = false;
                            });
                            await _loadData();
                          } else {
                            setState(() => _editing = false);
                          }
                        },
                  child: const Text('Hủy')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvailabilityCard(ColorScheme scheme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.event_available_outlined, color: scheme.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Lịch rảnh',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton.filledTonal(
                    tooltip: 'Thêm giờ rảnh',
                    onPressed:
                        _savingAvailability ? null : _addAvailabilitySlot,
                    icon: const Icon(Icons.add_rounded)),
              ],
            ),
            const SizedBox(height: 10),
            if (_availability.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Chưa có giờ rảnh.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              )
            else
              ...List.generate(_availability.length, (index) {
                final slot = _availability[index];
                final slotKey = ValueKey(
                  '${slot.dayOfWeek}_${slot.startTime}_${slot.endTime}_${identityHashCode(slot)}',
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Dismissible(
                    key: slotKey,
                    direction: _savingAvailability
                        ? DismissDirection.none
                        : DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDC2626),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child:
                          const Icon(Icons.delete_outline, color: Colors.white),
                    ),
                    confirmDismiss: (_) => _confirmDeleteSlot(slot),
                    onDismissed: (_) =>
                        _deleteAvailabilitySlot(index, alreadyConfirmed: true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today_outlined,
                              size: 20, color: scheme.primary),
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
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurfaceVariant,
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
                            icon: Icon(Icons.delete_outline_rounded,
                                color: scheme.error),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const HakiLoading(label: 'Đang tải hồ sơ', compact: true);
    }
    if (_error != null) {
      return AppStateView(
        icon: Icons.cloud_off_outlined,
        title: 'Không tải được hồ sơ',
        subtitle: _error!,
        actionLabel: 'Thử lại',
        onAction: _loadData,
      );
    }

    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: _handlePopInvoked,
      child: RefreshIndicator(
        onRefresh: _loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 700) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: _buildProfileCard(scheme)),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: _buildAvailabilityCard(scheme)),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildProfileCard(scheme),
                  const SizedBox(height: 16),
                  _buildAvailabilityCard(scheme),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
