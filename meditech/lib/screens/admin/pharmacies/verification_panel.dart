import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/application_details.dart';
import '../../../providers/admin_pharmacy_providers.dart';
import '../../../services/admin_pharmacy_service.dart';
import '../../../widgets/dialogs/confirm_dialog.dart';
import '../../../widgets/dialogs/reason_dialog.dart';
import '../../../widgets/tablet/tablet_controls.dart';
import '../../../widgets/theme/app_colors.dart';
import '../../../widgets/theme/app_spacing.dart';
import '../../../widgets/common/info_tooltip.dart';
import 'lto_fda_check_section.dart';
import 'pharmacy_approved_modal.dart';

// Manual LTO FDA check, history, and approve / reject for pending applications
class VerificationPanel extends ConsumerStatefulWidget {
  const VerificationPanel({super.key, required this.details});

  final ApplicationDetails details;

  @override
  ConsumerState<VerificationPanel> createState() => _VerificationPanelState();
}

class _VerificationPanelState extends ConsumerState<VerificationPanel> {
  bool _busy = false;

  ApplicationDetails get d => widget.details;
  AdminPharmacyService get _service => ref.read(adminPharmacyServiceProvider);

  void _tell(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  void _refresh() {
    ref.invalidate(branchChecksProvider(d.id));
    ref.invalidate(branchHasMatchProvider(d.id));
    ref.invalidate(applicationDetailsProvider(d.id));
    ref.invalidate(pharmacyListProvider);
  }

  Future<void> _approve() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Approve ${d.pharmacyName}?',
      titleTrailing: const InfoTooltip(
        message: 'Unlocks the owner account, records the approval in the audit log, and lets the branch go live once inventory is added.',
      ),
      subject: '${d.branchName} · ${d.displayId}',
      actionLabel: 'Approve pharmacy',
    );
    if (!ok) return;

    setState(() => _busy = true);
    try {
      await _service.approve(d.id);
      _refresh();
      if (!mounted) return;
      await showPharmacyApprovedModal(
        context,
        pharmacyName: d.pharmacyName,
        branchName: d.branchName,
        displayId: d.displayId,
      );
    } catch (e) {
      _tell(AdminPharmacyService.friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject() async {
    final reason = await showReasonDialog(
      context,
      title: 'Reject application',
      description:
          'The owner sees this reason and can fix the details and resubmit.',
      actionLabel: 'Reject application',
      hint:
          "e.g. The address on your LTO doesn't match the address you entered.",
    );
    if (reason == null) return;

    setState(() => _busy = true);
    try {
      await _service.reject(d.id, reason);
      _refresh();
      _tell('Application rejected.');
    } catch (e) {
      _tell(AdminPharmacyService.friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canApprove = ref.watch(branchHasMatchProvider(d.id)).value ?? false;
    final pending = d.status == 'pending_approval';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LtoFdaCheckSection(
          branchId: d.id,
          ltoNumber: d.ltoNumber,
          enableRecording: pending,
        ),
        if (pending) ...[
          const SizedBox(height: AppSpacing.xl),
          const _LtoSectionHeader(
            Icons.toggle_on_outlined,
            'Application status',
          ),
          if (!canApprove)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                'Approve unlocks after a "Matched and valid" FDA check on the current LTO details.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busy || !canApprove ? null : _approve,
              style: TabletControls.actionFilled(),
              child: const Text('Approve pharmacy'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _busy ? null : _reject,
              style: TabletControls.dangerOutlined(),
              child: const Text('Reject application'),
            ),
          ),
        ],
      ],
    );
  }
}

// Reuse section header style from [LtoFdaCheckSection]
class _LtoSectionHeader extends StatelessWidget {
  const _LtoSectionHeader(this.icon, this.title);

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: AppSpacing.sm),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.text,
          ),
        ),
      ],
    ),
  );
}
