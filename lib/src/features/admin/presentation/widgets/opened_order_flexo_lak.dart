import 'package:flutter/material.dart';

import '../../../../core/api/mobile_api.dart';

/// A PUT either enables the entire untouched route or returns a read-only
/// preview. A changed selection always requires a new operator decision.
Future<OpenedOrderFlexoLak?> enableOpenedOrderFlexoLak(
  BuildContext context, {
  required Future<OpenedOrderFlexoLak> Function(String? token) enable,
  OpenedOrderFlexoLak? preview,
}) async {
  var status =
      preview?.confirmationToken != null ? preview! : await enable(null);
  var changed = false;
  while (!status.enabled && context.mounted) {
    final count = status.partialCount;
    final token = status.confirmationToken;
    if (count == null || count < 1 || token == null || token.isEmpty) {
      throw const FormatException('Flexo lak uchun rulonlar tasdiqlanmadi');
    }
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Flexo lak'),
        content: Text(
          '${changed ? 'Rulonlar ro‘yxati o‘zgardi.' : 'Keyingi bosqich boshlangan.'} '
          'Hali keyingi bosqichga olinmagan $count ta rulon Flexo lakka yuborilsinmi? '
          'Keyin bosmadan chiqadigan rulonlar avvalgi yo‘nalishda davom etadi.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Bekor qilish')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Yuborish')),
        ],
      ),
    );
    if (accepted != true || !context.mounted) return null;
    status = await enable(token);
    changed = true;
  }
  return status.enabled ? status : null;
}
