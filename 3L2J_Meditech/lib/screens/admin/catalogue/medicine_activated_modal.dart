import 'package:flutter/material.dart';

import '../../../widgets/dialogs/success_modal.dart';

/// Success modal after a catalogue medicine is approved or reactivated.
Future<void> showMedicineActivatedModal(
  BuildContext context, {
  required String brandName,
  required bool firstApproval,
  VoidCallback? onContinue,
}) {
  return showSuccessModal(
    context,
    title: firstApproval ? 'Medicine approved' : 'Medicine reactivated',
    message: firstApproval
        ? '$brandName is now active in the MediTech catalogue. '
            'Pharmacies have been notified and can add it to inventory; customers can search for it.'
        : '$brandName is active again in search and the pharmacy catalogue picker. '
            'Pharmacies have been notified.',
    onContinue: onContinue,
  );
}