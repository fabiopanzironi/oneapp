import 'package:flutter/material.dart';
import 'account_settings_dialog.dart';

/// Legacy entry point. Registration is always optional and never an unlock.
Future<bool> showRegistrationUnlockDialog(
  BuildContext context, {
  bool milestone = false,
  bool asPage = false,
}) =>
    showAccountSettingsPage(context);

Future<void> showThreeMonthMilestoneDialog(BuildContext context) async {}
