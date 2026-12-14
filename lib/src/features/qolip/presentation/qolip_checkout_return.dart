import 'package:material_ui/material_ui.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../shared/models/app_models.dart';
import 'widgets/qolip_cell_picker_sheet.dart';

class QolipReturnTarget {
  const QolipReturnTarget({required this.checkout, required this.cellLabel});

  final QolipCheckoutEntry checkout;
  final String cellLabel;

  Future<void> submit() async {
    await MobileApi.instance.qolipReturnCheckout(
      checkout.id,
      rowLetter: cellLabel.substring(0, 1),
      columnNumber: int.parse(cellLabel.substring(1)),
    );
  }
}

String? knownQolipReturnCell(QolipCheckoutEntry checkout) {
  final row = checkout.rowLetter.trim();
  final column = checkout.columnNumber;
  if (row.isNotEmpty && column != null) {
    final cell = normalizeQolipCellLabel('$row$column');
    if (cell != null) return cell;
  }
  return normalizeQolipCellLabel(checkout.locationLabel);
}

Future<QolipReturnTarget?> resolveQolipReturnTarget(
  BuildContext context,
  QolipCheckoutEntry checkout,
) async {
  final cell = knownQolipReturnCell(checkout) ??
      await showQolipCellPickerSheet(
        context,
        title: context.l10n.qolipText(
          'checkouts.return_to_mold',
          values: {'qolip': checkout.qolipCode},
        ),
      );
  if (!context.mounted || cell == null) return null;
  final normalized = normalizeQolipCellLabel(cell);
  return normalized == null
      ? null
      : QolipReturnTarget(checkout: checkout, cellLabel: normalized);
}
