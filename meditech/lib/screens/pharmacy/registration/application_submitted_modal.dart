import 'package:flutter/material.dart';

import '../../../widgets/dialogs/success_modal.dart';

/// Success modal after pharmacy application submit or resubmit (customer sign-up style).
Future<void> showPharmacyApplicationSubmittedModal(
  BuildContext context, {
  required String applicationId,
  required String email,
  required bool resubmitted,
  required VoidCallback onContinue,
}) {
  return showSuccessModal(
    context,
    title: resubmitted ? 'Application resubmitted' : 'Application submitted',
    message: resubmitted
        ? 'Application ID: $applicationId\n\n'
            "We've received your updated application. "
            "We'll notify you once it's reviewed."
        : 'Application ID: $applicationId\n\n'
            "We've received your pharmacy application. "
            "We'll email $email once it's reviewed.",
    buttonLabel: resubmitted ? 'Back to status' : 'Back to sign in',
    onContinue: onContinue,
  );
}