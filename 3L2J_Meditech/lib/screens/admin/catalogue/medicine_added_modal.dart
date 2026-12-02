import 'package:flutter/material.dart';

import '../../../widgets/dialogs/success_modal.dart';

/// Success modal after a new catalogue entry is saved (still pending review until activated).
Future<void> showMedicineAddedModal(
  BuildContext context, {
  required String label,
  required String displayId,
  VoidCallback? onContinue,
}) {
  return showSuccessModal(
    context,
    title: 'Medicine added',
    message:
        '$label ($displayId) is in the catalogue as Pending review.\n\n'
        'Record a "Matched and valid" FDA check, then approve and activate it so '
        'pharmacies can add it to inventory.',
    onContinue: onContinue,
  );
}