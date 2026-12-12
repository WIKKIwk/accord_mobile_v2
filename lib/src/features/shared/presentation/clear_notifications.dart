import 'package:flutter/widgets.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/notifications/store/notification_history.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/widgets/feedback/m3_confirm_dialog.dart';

/// Resolve the current list after confirmation, only for the original account.
Future<bool> confirmAndClearNotifications(
  BuildContext context, {
  required Iterable<String> Function() currentIds,
}) async {
  final profile = AppSession.instance.profile;
  if (profile == null) return false;
  final scope = currentSessionReadScope();
  final l10n = context.l10n;
  final confirmed = await showM3ConfirmDialog(
    context: context,
    title: l10n.clearTitle,
    message: l10n.clearAllNotificationsPrompt,
    cancelLabel: l10n.no,
    confirmLabel: l10n.yes,
  );
  if (confirmed != true ||
      !context.mounted ||
      scope != currentSessionReadScope()) {
    return false;
  }
  await hideNotifications(profile: profile, ids: currentIds());
  return scope == currentSessionReadScope();
}
