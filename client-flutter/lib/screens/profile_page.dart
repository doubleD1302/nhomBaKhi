import '../widgets/loading_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../state/student_store.dart';
import '../widgets/app_ui.dart';
import '../widgets/payout_sheet.dart';
import '../widgets/sheets.dart';
import '../widgets/week_calendar.dart' show dayKey, vietnamToday;
import '../widgets/profile_photo.dart';
import 'account_tools.dart';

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

  /// Bản đã lưu trên máy chủ. Biểu mẫu chỉ ghi vào đây khi lưu xong.
  StudentProfile _profile = StudentProfile.fromJson(const {});
  PayoutMethod _payout = const PayoutMethod();
  List<JobCategory> _categories = [];
  String? _birthDate;
  int _revision = 0;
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
    _revision = widget.store?.shiftsRevision ?? 0;
    widget.store?.addListener(_onStoreChanged);
    _loadData();
  }

  /// Cách nhận lương cũng sửa được ở tab Lương, nên đọc lại khi có thay đổi.
  Future<void> _onStoreChanged() async {
    final revision = widget.store!.shiftsRevision;
    if (revision == _revision) return;
    _revision = revision;
    try {
      final payout = await widget.apiClient.getPayout();
      if (mounted) setState(() => _payout = payout);
    } on ApiException {
      // Giữ giá trị đang hiện.
    }
  }

  @override
  void dispose() {
    widget.store?.removeListener(_onStoreChanged);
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
        widget.apiClient.getPayout(),
        widget.apiClient.getCategories(),
      ]);
      if (!mounted) return;
      final profile = results[0] as StudentProfile;
      final slots = results[1] as List<AvailabilitySlot>;
      _profile = profile;
      _payout = results[2] as PayoutMethod;
      _categories = results[3] as List<JobCategory>;
      _hydratingForm = true;
      _birthDate = profile.birthDate;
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
      final updated = _profile.copyWith(
        fullName: _fullNameController.text.trim(),
        phone: _phoneController.text.trim(),
        school: _schoolController.text.trim(),
        major: _majorController.text.trim(),
        studyYear: int.parse(_studyYearController.text.trim()),
        skills: _skillsController.text.trim(),
        bio: _bioController.text.trim(),
        birthDate: () => _birthDate,
      );
      await widget.apiClient.updateProfile(updated);
      if (!mounted) return;
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() {
        _profile = updated;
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

  Future<void> _pickBirthDate() async {
    final today = vietnamToday();
    final latest = DateTime(today.year - 15, today.month, today.day);
    final picked = await showDatePicker(
        context: context,
        initialDate: DateTime.tryParse(_birthDate ?? '') ??
            DateTime(today.year - 20, today.month, 1),
        firstDate: DateTime(1940),
        lastDate: latest,
        helpText: 'Ngày sinh');
    if (picked == null || !mounted) return;
    setState(() {
      _birthDate = dayKey(DateTime.utc(picked.year, picked.month, picked.day));
      _hasUnsavedChanges = true;
    });
  }

  String get _wishSummary {
    final names = [
      for (final category in _categories)
        if (_profile.categoryIds.contains(category.id)) category.name
    ];
    final parts = [
      if (names.isNotEmpty) names.join(', '),
      if (_profile.area.isNotEmpty) _profile.area,
      if (_profile.desiredWage != null)
        'từ ${formatVnd(_profile.desiredWage!)}/giờ',
    ];
    return parts.isEmpty
        ? 'Điền để được gợi ý việc hợp hơn'
        : parts.join(' · ');
  }

  Future<void> _editWishes() async {
    final chosen = {..._profile.categoryIds};
    var area = _profile.area;
    var wage = _profile.desiredWage?.toString() ?? '';
    var busy = false;
    String? error;
    final saved = await showSheet<StudentProfile>(context,
        title: 'Việc mong muốn',
        note: 'Chỉ dùng để gợi ý việc cho bạn.', children: (ctx, update) {
      Future<void> save() async {
        final updated = _profile.copyWith(
            area: area.trim(),
            desiredWage: () => int.tryParse(wage),
            categoryIds: chosen.toList());
        update(() {
          busy = true;
          error = null;
        });
        try {
          await widget.apiClient.updateProfile(updated);
          if (ctx.mounted) Navigator.pop(ctx, updated);
        } on ApiException catch (e) {
          if (ctx.mounted) {
            update(() {
              busy = false;
              error = e.message;
            });
          }
        }
      }

      return [
        if (_categories.isNotEmpty) ...[
          Wrap(spacing: 8, runSpacing: 2, children: [
            for (final category in _categories)
              ChoiceChip(
                  label: Text(category.name),
                  selected: chosen.contains(category.id),
                  onSelected: (on) => update(() => on
                      ? chosen.add(category.id)
                      : chosen.remove(category.id))),
          ]),
          const SizedBox(height: 12),
        ],
        TextFormField(
            initialValue: area,
            onChanged: (value) => area = value,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
                labelText: 'Khu vực',
                hintText: 'Quận 1',
                prefixIcon: Icon(Icons.place_outlined))),
        const SizedBox(height: 10),
        TextFormField(
            initialValue: wage,
            onChanged: (value) => wage = value,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(8)
            ],
            decoration: const InputDecoration(
                labelText: 'Lương mong muốn',
                suffixText: 'đ/giờ',
                prefixIcon: Icon(Icons.payments_outlined))),
        if (error != null) ...[
          const SizedBox(height: 8),
          Text(error!,
              style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
        ],
        const SizedBox(height: 16),
        FilledButton(
            onPressed: busy ? null : save,
            child: Text(busy ? 'Đang lưu…' : 'Lưu')),
      ];
    });
    if (saved == null || !mounted) return;
    setState(() => _profile = saved);
    widget.store?.notifyAvailabilityChanged();
    showAppSnackBar(context, 'Đã lưu việc mong muốn.');
  }

  Future<void> _editPayout() async {
    final saved = await editPayout(context, widget.apiClient, _payout);
    if (saved == null || !mounted) return;
    setState(() => _payout = saved);
    widget.store?.notifyShiftUpdated();
    showAppSnackBar(context, 'Đã lưu cách nhận lương.');
  }

  Future<void> _changePassword() async {
    final done = await changePassword(context, widget.apiClient);
    if (done && mounted) showAppSnackBar(context, 'Đã đổi mật khẩu.');
  }

  Widget _buildSettingsCard() => Card(
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          SettingRow(
              icon: Icons.auto_awesome_outlined,
              label: 'Việc mong muốn',
              value: _wishSummary,
              onTap: _editWishes),
          const Divider(height: 1, indent: 49),
          SettingRow(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Nhận lương qua',
              value: _payout.summary,
              onTap: _editPayout),
          const Divider(height: 1, indent: 49),
          SettingRow(
              icon: Icons.lock_outline_rounded,
              label: 'Đổi mật khẩu',
              onTap: _changePassword),
        ]),
      );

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

    final newSlot = await showSheet<AvailabilitySlot>(context,
        title: 'Thêm giờ rảnh', children: (ctx, update) {
      Widget timeField(
              String label, TimeOfDay value, ValueChanged<TimeOfDay> onPick) =>
          Expanded(
              child: OutlinedButton(
                  onPressed: () async {
                    final picked = await showTimePicker(
                        context: ctx, initialTime: value, helpText: label);
                    if (picked == null) return;
                    update(() {
                      onPick(picked);
                      dialogError = null;
                    });
                  },
                  child: Text('$label ${_formatTimeOfDay(value)}')));
      return [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (var day = 1; day <= 7; day++)
            ChoiceChip(
                label: Text(day == 7 ? 'CN' : 'T${day + 1}',
                    semanticsLabel: dayOfWeekLabel(day)),
                selected: selectedDay == day,
                onSelected: (_) => update(() => selectedDay = day)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          timeField('Từ', startTime, (time) => startTime = time),
          const SizedBox(width: 10),
          timeField('Đến', endTime, (time) => endTime = time),
        ]),
        if (dialogError != null) ...[
          const SizedBox(height: 8),
          Text(dialogError!,
              style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
        ],
        const SizedBox(height: 16),
        FilledButton(
            onPressed: () {
              final start = _formatTimeOfDay(startTime);
              final end = _formatTimeOfDay(endTime);
              final problem = start.compareTo(end) >= 0
                  ? 'Giờ kết thúc phải sau giờ bắt đầu'
                  : _availability.length >= 70
                      ? 'Tối đa 70 khung giờ'
                      : _availability.any((s) =>
                              s.dayOfWeek == selectedDay &&
                              s.startTime.compareTo(end) < 0 &&
                              s.endTime.compareTo(start) > 0)
                          ? 'Bị trùng với giờ rảnh đã có'
                          : null;
              if (problem != null) return update(() => dialogError = problem);
              Navigator.pop(
                  ctx,
                  AvailabilitySlot(
                      dayOfWeek: selectedDay, startTime: start, endTime: end));
            },
            child: const Text('Thêm')),
      ];
    });

    if (!mounted || newSlot == null) return;
    final previous = List<AvailabilitySlot>.from(_availability);
    final updated = List<AvailabilitySlot>.from(_availability)..add(newSlot);
    await _persistAvailability(
      updated,
      previousOnFailure: previous,
      successMessage: 'Đã thêm khung giờ rảnh.',
    );
  }

  Future<bool> _confirmDeleteSlot(AvailabilitySlot slot) => confirmSheet(
      context,
      title: 'Xóa khung giờ này?',
      note:
          '${dayOfWeekLabel(slot.dayOfWeek)}, ${slot.startTime} – ${slot.endTime}',
      action: 'Xóa',
      danger: true);

  Future<bool> _confirmDiscard() => confirmSheet(context,
      title: 'Bỏ thay đổi?',
      note: 'Hồ sơ bạn vừa sửa chưa được lưu.',
      action: 'Bỏ thay đổi',
      danger: true);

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
    final discard = await _confirmDiscard();
    if (discard && mounted) {
      setState(() => _hasUnsavedChanges = false);
      Navigator.of(context).pop();
    }
  }

  /// Những gì đã điền. Mục trống thì không hiện.
  List<(IconData, String)> get _facts => [
        if (_profile.school.isNotEmpty)
          (Icons.school_outlined, _profile.school),
        if (_profile.major.isNotEmpty)
          (
            Icons.auto_stories_outlined,
            [
              _profile.major,
              if (_profile.studyYear != null) 'năm ${_profile.studyYear}'
            ].join(', ')
          ),
        if (_profile.phone.isNotEmpty) (Icons.phone_outlined, _profile.phone),
        if (_profile.birthDate case final day?)
          (Icons.cake_outlined, formatDateLabel(day)),
        if (_profile.skills.isNotEmpty)
          (Icons.lightbulb_outline_rounded, _profile.skills),
        if (_profile.bio.isNotEmpty) (Icons.notes_rounded, _profile.bio),
      ];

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
                    if (_facts.isNotEmpty) const Divider(height: 24),
                    for (final (icon, text) in _facts)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: InfoLine(icon, text)),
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
                            fontSize: 15.5,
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
                maxLines: null,
                textInputAction: TextInputAction.next,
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
              InkWell(
                borderRadius: BorderRadius.circular(13),
                onTap: _pickBirthDate,
                child: InputDecorator(
                  isEmpty: _birthDate == null,
                  decoration: InputDecoration(
                      labelText: 'Ngày sinh',
                      prefixIcon: const Icon(Icons.cake_outlined),
                      suffixIcon: _birthDate == null
                          ? null
                          : IconButton(
                              tooltip: 'Xóa ngày sinh',
                              icon: const Icon(Icons.close_rounded, size: 19),
                              onPressed: () => setState(() {
                                    _birthDate = null;
                                    _hasUnsavedChanges = true;
                                  }))),
                  child: Text(formatDateLabel(_birthDate ?? '')),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _schoolController,
                maxLines: null,
                textInputAction: TextInputAction.next,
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
                      maxLines: null,
                      textInputAction: TextInputAction.next,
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
                maxLines: null,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                    labelText: 'Kỹ năng',
                    prefixIcon: Icon(Icons.lightbulb_outline_rounded)),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _bioController,
                minLines: 2,
                maxLines: null,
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
                            final discard = await _confirmDiscard();
                            if (!mounted || !discard) return;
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
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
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
                        vertical: 2,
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
          padding: const EdgeInsets.all(14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 700) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                        flex: 3,
                        child: Column(children: [
                          _buildProfileCard(scheme),
                          const SizedBox(height: 10),
                          _buildSettingsCard(),
                        ])),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: _buildAvailabilityCard(scheme)),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildProfileCard(scheme),
                  const SizedBox(height: 10),
                  _buildSettingsCard(),
                  const SizedBox(height: 10),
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
