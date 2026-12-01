import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../models/branch_settings.dart';
import '../../../models/pharmacy_application.dart';
import '../../../providers/branch_settings_providers.dart';
import '../../../providers/session_providers.dart';
import '../../../utils/app_failure.dart';
import '../../../utils/friendly_error.dart';
import '../../../utils/pick_profile_image.dart';
import '../../../utils/validators.dart';
import '../../../widgets/common/async_view.dart';
import '../../../widgets/common/pharmacy_storefront_hero.dart';
import '../../../widgets/dialogs/confirm_dialog.dart';
import '../../../widgets/dialogs/success_modal.dart';
import '../../../widgets/pharmacy/lto_renewal_guidance.dart';
import '../../../widgets/pharmacy/pharmacy_user_profile_card.dart'
    show PharmacySettingsSectionCard;
import '../../../widgets/theme/app_colors.dart';
import '../../../widgets/theme/app_spacing.dart';
import '../registration/hours_editor.dart';
import '../registration/registration_draft.dart';

// Branch Settings screen (Ph-36)
// Branch-level details and FDA LTO (read-only). PRC licenses live under Profile.
class BranchSettingsScreen extends ConsumerStatefulWidget {
  const BranchSettingsScreen({super.key});

  @override
  ConsumerState<BranchSettingsScreen> createState() =>
      _BranchSettingsScreenState();
}

class _BranchSettingsScreenState extends ConsumerState<BranchSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _addressController = TextEditingController();
  final _contactController = TextEditingController();
  final _hoursController = TextEditingController();

  bool _isSaving = false;
  bool _storefrontUploading = false;
  bool _initialized = false;
  String? _savedAddress;
  String? _savedContactNumber;
  List<DayHours> _schedule = const [];
  List<DayHours> _savedSchedule = const [];

  @override
  void dispose() {
    _addressController.dispose();
    _contactController.dispose();
    _hoursController.dispose();
    super.dispose();
  }

  void _populate(BranchSettings settings) {
    if (_initialized) return;
    _addressController.text = settings.address;
    _contactController.text = settings.contactNumber;
    _hoursController.text = settings.operatingHours;
    _savedAddress = settings.address;
    _savedContactNumber = settings.contactNumber;
    _schedule = _completeSchedule(settings.hours);
    _savedSchedule = _copySchedule(_schedule);
    _initialized = true;
  }

  List<DayHours> _completeSchedule(Iterable<DayHours> entries) {
    final byWeekday = {for (final entry in entries) entry.weekday: entry};
    return [
      for (var weekday = 0; weekday < 7; weekday++)
        byWeekday[weekday] ?? DayHours(weekday: weekday, isClosed: true),
    ];
  }

  List<DayHours> _copySchedule(Iterable<DayHours> entries) => [
    for (final entry in entries)
      DayHours(
        weekday: entry.weekday,
        opensAt: entry.opensAt,
        closesAt: entry.closesAt,
        isClosed: entry.isClosed,
      ),
  ];

  bool _schedulesEqual(List<DayHours> first, List<DayHours> second) {
    if (first.length != second.length) return false;
    for (var i = 0; i < first.length; i++) {
      final a = first[i];
      final b = second[i];
      if (a.weekday != b.weekday ||
          a.opensAt != b.opensAt ||
          a.closesAt != b.closesAt ||
          a.isClosed != b.isClosed) {
        return false;
      }
    }
    return true;
  }

  void _updateUnsavedChanges() {
    final hasUnsavedChanges =
        _addressController.text.trim() != _savedAddress?.trim() ||
        _contactController.text.trim() != _savedContactNumber?.trim() ||
        !_schedulesEqual(_schedule, _savedSchedule);
    ref
        .read(branchSettingsHasUnsavedChangesProvider.notifier)
        .setHasUnsavedChanges(hasUnsavedChanges);
  }

  RegistrationDraft _createHoursDraft() {
    final draft = RegistrationDraft();
    for (final day in draft.days) {
      day.isOpen = false;
    }
    for (final entry in _schedule) {
      final day = draft.days[entry.weekday];
      day.isOpen = !entry.isClosed;
      if (entry.opensAt != null) day.opensAt = _parseTime(entry.opensAt!);
      if (entry.closesAt != null) day.closesAt = _parseTime(entry.closesAt!);
    }

    final openDays = draft.days.where((day) => day.isOpen).toList();
    draft.sameHours =
        openDays.isNotEmpty &&
        openDays.every(
          (day) =>
              day.opensAt.hour == openDays.first.opensAt.hour &&
              day.opensAt.minute == openDays.first.opensAt.minute &&
              day.closesAt.hour == openDays.first.closesAt.hour &&
              day.closesAt.minute == openDays.first.closesAt.minute,
        );
    return draft;
  }

  TimeOfDay _parseTime(String value) {
    final parts = value.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

  String _formatSchedule(List<DayHours> schedule) {
    const names = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    final openDays = schedule.where((day) => !day.isClosed).toList();
    if (openDays.isEmpty) return 'Closed until further notice';

    final dayLabel = openDays.length == 7
        ? 'Mon–Sun'
        : openDays.map((day) => names[day.weekday]).join(', ');
    final first = openDays.first;
    final hoursAreUniform = openDays.every(
      (day) => day.opensAt == first.opensAt && day.closesAt == first.closesAt,
    );
    if (!hoursAreUniform) return '$dayLabel · Hours vary';

    return '$dayLabel, ${_formatTimeLabel(first.opensAt)} – '
        '${_formatTimeLabel(first.closesAt)}';
  }

  String _formatTimeLabel(String? value) {
    if (value == null) return '—';
    return _parseTime(value).format(context);
  }

  Future<void> _editOperatingHours() async {
    final draft = _createHoursDraft();
    final formKey = GlobalKey<FormState>();
    final dialogHeight = (MediaQuery.sizeOf(context).height - 72)
        .clamp(320.0, 720.0)
        .toDouble();

    try {
      final apply = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SizedBox(
              width: 720,
              height: dialogHeight,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: [
                    const Text(
                      'Edit operating hours',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Form(
                          key: formKey,
                          child: HoursEditor(draft: draft),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(false),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: FilledButton(
                            onPressed: () {
                              if (formKey.currentState?.validate() ?? false) {
                                Navigator.of(dialogContext).pop(true);
                              }
                            },
                            child: const Text('Apply schedule'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      if (apply != true || !mounted) return;

      _schedule = _completeSchedule(draft.hours);
      _hoursController.text = _formatSchedule(_schedule);
      _updateUnsavedChanges();
    } finally {
      draft.dispose();
    }
  }

  Future<void> _discardChanges() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Discard changes?',
      message: 'Your unsaved branch settings will be lost.',
      actionLabel: 'Discard changes',
      cancelLabel: 'Keep editing',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    _addressController.text = _savedAddress ?? '';
    _contactController.text = _savedContactNumber ?? '';
    _schedule = _copySchedule(_savedSchedule);
    _hoursController.text = _formatSchedule(_schedule);
    ref
        .read(branchSettingsHasUnsavedChangesProvider.notifier)
        .setHasUnsavedChanges(false);
  }

  String _mimeFromFileName(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _uploadStorefront() async {
    final picked = await pickProfileImageBytes(context);
    if (picked == null || !mounted) return;

    setState(() => _storefrontUploading = true);
    try {
      await ref
          .read(branchStorefrontServiceProvider)
          .uploadStorefront(
            fileName: picked.fileName,
            bytes: picked.bytes,
            mimeType: _mimeFromFileName(picked.fileName),
          );
      ref.invalidate(branchSettingsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pharmacy picture updated. Customers will see it on maps and your branch page.',
          ),
        ),
      );
    } on AppFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _storefrontUploading = false);
    }
  }

  Future<void> _save(BranchSettings settings) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    try {
      final service = ref.read(branchSettingsServiceProvider);
      final isOwner = ref.read(sessionProvider)?.role == 'owner';
      await service.updateSettings(
        branchId: settings.branchId,
        address: _addressController.text.trim(),
        contactNumber: _contactController.text.trim(),
        hours: _schedule,
        updateBranchDetails: isOwner,
      );

      _savedAddress = _addressController.text.trim();
      _savedContactNumber = _contactController.text.trim();
      _savedSchedule = _copySchedule(_schedule);
      ref
          .read(branchSettingsHasUnsavedChangesProvider.notifier)
          .setHasUnsavedChanges(false);
      ref.invalidate(branchSettingsProvider);

      if (!mounted) return;
      await showSuccessModal(
        context,
        title: 'Branch settings saved',
        message: 'Your branch details have been updated successfully.',
      );
    } catch (e) {
      if (!mounted) return;
      await showFriendlyErrorDialog(context, e, action: 'save settings');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String _ltoSummary(BranchSettings settings) {
    final lto = settings.fdaLto;
    final expiry = settings.fdaLtoExpiry;
    final verified = 'verified by the Administrator';
    if (expiry == null) return 'FDA License to Operate: $lto · $verified';
    final expiryLabel =
        '${expiry.month.toString().padLeft(2, '0')}/'
        '${expiry.day.toString().padLeft(2, '0')}/'
        '${expiry.year}';
    return 'FDA License to Operate: $lto · expires $expiryLabel · $verified';
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool _ltoExpired(DateTime? expiry) {
    if (expiry == null) return false;
    return !_dateOnly(expiry).isAfter(_dateOnly(DateTime.now()));
  }

  static bool _ltoNeedsAttention(DateTime? expiry) {
    if (expiry == null) return false;
    final expDay = _dateOnly(expiry);
    final day = _dateOnly(DateTime.now());
    if (!expDay.isAfter(day)) return true;
    return expDay.difference(day).inDays <= 60;
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(branchSettingsProvider);
    final account = ref.watch(sessionProvider);
    final isOwner = account?.role == 'owner';
    final isPharmacist = account?.role == 'pharmacist';
    final canChangePharmacyPicture = isOwner || isPharmacist;
    final hasUnsavedChanges = ref.watch(
      branchSettingsHasUnsavedChangesProvider,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AsyncView<BranchSettings>(
        value: settingsAsync,
        onRetry: () {
          _initialized = false;
          ref.invalidate(branchSettingsProvider);
        },
        builder: (settings) {
          _populate(settings);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: SizedBox(
              width: double.infinity,
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header Title 
                    Text(
                      'Branch settings',
                      style: GoogleFonts.inter(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        fontStyle: FontStyle.normal,
                        color: const Color(0xFF1A2E22),
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Main Branch Details Card 
                    Form(
                      key: _formKey,
                      child: PharmacySettingsSectionCard(
                        children: [
                          _buildPharmacyPictureSection(
                            settings: settings,
                            canChange: canChangePharmacyPicture,
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: _buildReadOnlyField(
                                  label: 'Pharmacy name',
                                  value: settings.pharmacyName,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _buildReadOnlyField(
                                  label: 'Branch name',
                                  value: settings.branchName,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _buildEditableField(
                            label: 'Address',
                            controller: _addressController,
                            enabled: isOwner,
                            validator: Validators.address,
                            maxLength: 200,
                            onChanged: (_) => _updateUnsavedChanges(),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: _buildEditableField(
                                  label: 'Contact number',
                                  controller: _contactController,
                                  enabled: isOwner,
                                  validator: Validators.contactNumber,
                                  keyboardType: TextInputType.phone,
                                  maxLength: 11,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  onChanged: (_) => _updateUnsavedChanges(),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _buildEditableField(
                                  label: 'Operating hours',
                                  controller: _hoursController,
                                  enabled: isOwner,
                                  readOnly: true,
                                  onTap: isOwner ? _editOperatingHours : null,
                                  suffixIcon: Icon(
                                    isOwner
                                        ? Icons.edit_calendar_outlined
                                        : Icons.schedule,
                                    size: 18,
                                    color: isOwner
                                        ? AppColors.primary
                                        : AppColors.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // Map pin area matching wireframe
                          Container(
                            height: 140,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE9EFEA),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFD8E8DE),
                                width: 1.2,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 18,
                                  color: Color(0xFF4B5563),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Map pin used for patient directions (drag to adjust)',
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF4B5563),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // FDA LTO (branch permit — not individual PRC)
                          Text(
                            _ltoSummary(settings),
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFF6B7280),
                            ),
                          ),
                          if (isOwner &&
                              _ltoNeedsAttention(settings.fdaLtoExpiry)) ...[
                            const SizedBox(height: 12),
                            LtoRenewalPrepPanel.branchSettings(
                              ltoExpired: _ltoExpired(settings.fdaLtoExpiry),
                            ),
                          ],
                          if (isOwner) ...[
                            const SizedBox(height: 18),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (hasUnsavedChanges) ...[
                                    OutlinedButton(
                                      onPressed: _isSaving
                                          ? null
                                          : _discardChanges,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.text,
                                        side: const BorderSide(
                                          color: AppColors.border,
                                        ),
                                        minimumSize: const Size(0, 52),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 20,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      child: const Text('Discard changes'),
                                    ),
                                    const SizedBox(width: 12),
                                  ],
                                  SizedBox(
                                    height: 52,
                                    child: ElevatedButton(
                                      onPressed: _isSaving || !hasUnsavedChanges
                                          ? null
                                          : () => _save(settings),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(
                                          0xFF2E6B46,
                                        ),
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 24,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      child: _isSaving
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : Text(
                                              'Save changes',
                                              style: GoogleFonts.inter(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPharmacyPictureSection({
    required BranchSettings settings,
    required bool canChange,
  }) {
    final hasPhoto =
        settings.storefrontPath != null && settings.storefrontPath!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pharmacy picture',
          style: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1A2E22),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Storefront photo shown to patients on maps, search, and your branch page.',
          style: TextStyle(fontSize: 13, color: AppColors.textMuted),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 160,
                height: 120,
                child: hasPhoto
                    ? PharmacyStorefrontHero(
                        storefrontPath: settings.storefrontPath,
                        height: 120,
                      )
                    : Container(
                        color: const Color(0xFFE9EFEA),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.storefront_outlined,
                          size: 40,
                          color: AppColors.primary,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (canChange) ...[
                    SizedBox(
                      height: 44,
                      child: ElevatedButton.icon(
                        onPressed: _storefrontUploading
                            ? null
                            : _uploadStorefront,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2E6B46),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: _storefrontUploading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.photo_camera_outlined, size: 18),
                        label: Text(
                          hasPhoto
                              ? 'Change pharmacy picture'
                              : 'Upload pharmacy picture',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'JPEG, PNG, or WebP · up to 5 MB',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ] else
                    const Text(
                      'Only the branch owner or a licensed pharmacist on duty '
                      'can change the pharmacy picture.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReadOnlyField({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            fontStyle: FontStyle.normal,
            color: const Color(0xFF1A2E22),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFD8E8DE), width: 1.2),
          ),
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 14.5,
              color: const Color(0xFF1A2E22),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEditableField({
    required String label,
    required TextEditingController controller,
    required bool enabled,
    String? hintText,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int? maxLength,
    List<TextInputFormatter>? inputFormatters,
    bool readOnly = false,
    VoidCallback? onTap,
    Widget? suffixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            fontStyle: FontStyle.normal,
            color: const Color(0xFF1A2E22),
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          enabled: enabled,
          onChanged: onChanged,
          readOnly: readOnly,
          onTap: onTap,
          validator: validator,
          keyboardType: keyboardType,
          maxLength: maxLength,
          inputFormatters: inputFormatters,
          style: GoogleFonts.inter(
            fontSize: 14.5,
            color: const Color(0xFF1A2E22),
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: GoogleFonts.inter(
              fontSize: 14.5,
              color: const Color(0xFF9CA3AF),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14.5,
            ),
            counterText: maxLength == null ? null : '',
            suffixIcon: suffixIcon,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFFD8E8DE),
                width: 1.2,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFFD8E8DE),
                width: 1.2,
              ),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFFD8E8DE),
                width: 1.2,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFF2E6B46),
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
