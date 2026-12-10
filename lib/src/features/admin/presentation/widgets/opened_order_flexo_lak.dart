import 'package:flutter/material.dart';

import '../../../../core/api/mobile_api.dart';

/// A changed roll selection always requires a new operator decision.
Future<OpenedOrderFlexoLak?> setOpenedOrderFlexoLak(
  BuildContext context, {
  required bool enabled,
  required Future<OpenedOrderFlexoLak> Function(String? token) save,
  OpenedOrderFlexoLak? preview,
}) async {
  var status = preview?.confirmationToken != null ? preview! : await save(null);
  var changed = false;
  while (status.enabled != enabled && context.mounted) {
    final count = status.partialCount;
    final token = status.confirmationToken;
    if (count == null ||
        count < (enabled ? 1 : 0) ||
        token == null ||
        token.isEmpty) {
      throw const FormatException('Flexo lak uchun rulonlar tasdiqlanmadi');
    }
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Flexo lak'),
        content: Text(
          enabled
              ? '${changed ? 'Rulonlar ro‘yxati o‘zgardi.' : 'Keyingi bosqich boshlangan.'} '
                  'Hali keyingi bosqichga olinmagan $count ta rulon Flexo lakka yuborilsinmi? '
                  'Keyin bosmadan chiqadigan rulonlar avvalgi yo‘nalishda davom etadi.'
              : '${changed ? 'Rulonlar holati o‘zgardi. ' : ''}'
                  '${status.historyRetained ? 'Ishga olingan rulonlar va Flexo lak bosqichi mapda saqlanadi.' : 'Flexo lak bosqichi mapdan olinadi.'} '
                  '${count > 0 ? 'Kutayotgan $count ta rulon avvalgi yo‘nalishga qaytadi. ' : ''}'
                  'Keyin bosmadan chiqadigan rulonlar lakni chetlab o‘tadi. Flexo lak o‘chirilsinmi?',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Bekor qilish')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(enabled ? 'Yuborish' : 'O‘chirish')),
        ],
      ),
    );
    if (accepted != true || !context.mounted) return null;
    status = await save(token);
    changed = true;
  }
  return status.enabled == enabled ? status : null;
}
