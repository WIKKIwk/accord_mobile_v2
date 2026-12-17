import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../localization/app_localizations.dart';
import 'app_input_decoration.dart';

class WorkerRezkaFrameControllers {
  final meter = TextEditingController();
  final meterFocusNode = FocusNode();
  final kg = TextEditingController();
  final kgFocusNode = FocusNode();
  final bobina = TextEditingController();
  final bobinaFocusNode = FocusNode();
  final diameter = TextEditingController();
  final diameterFocusNode = FocusNode();
  final issueNote = TextEditingController();

  void dispose() {
    issueNote.dispose();
    meter.dispose();
    meterFocusNode.dispose();
    kg.dispose();
    kgFocusNode.dispose();
    bobina.dispose();
    bobinaFocusNode.dispose();
    diameter.dispose();
    diameterFocusNode.dispose();
  }
}

Widget workerQuantityField(
  BuildContext context, {
  String? helper,
  required TextEditingController controller,
  required String label,
  required String error,
  Key? key,
  String suffix = '',
  required bool requiredField,
  bool positive = false,
  bool allowZero = false,
  bool enabled = true,
  FocusNode? focusNode,
  ValueChanged<String>? onChanged,
  String? Function(String?)? additionalValidator,
}) {
  return TextFormField(
    key: key,
    enabled: enabled,
    focusNode: focusNode,
    controller: controller,
    onChanged: onChanged,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: <TextInputFormatter>[
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
    ],
    decoration: appSurfaceInputDecoration(
      context,
      labelText: label,
      suffixText: suffix.isEmpty ? null : suffix,
    ).copyWith(
      helperMaxLines: 3,
      helperText: helper,
    ),
    validator: (value) {
      final trimmed = (value ?? '').trim();

      if (trimmed.isEmpty) {
        return requiredField ? error : null;
      }
      final qty = double.tryParse(trimmed.replaceAll(',', '.'));
      if (qty == null || !qty.isFinite || qty < 0) {
        return context.l10n.productionText(
          'worker.progress.qty.invalid_number',
        );
      }
      if (!allowZero && positive && qty == 0) {
        return context.l10n.productionText(
          'worker.progress.qty.positive_number',
        );
      }
      return additionalValidator?.call(value);
    },
  );
}

List<Widget> workerRezkaFrameFields(
  BuildContext context, {
  required int index,
  required WorkerRezkaFrameControllers frame,
  required bool fieldsEnabled,
  required bool requiredField,
  required bool showBobina,
  required bool netIncludesBobina,
  bool showDiameter = true,
  bool allowZeroBobina = false,
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onWeightChanged,
  String? Function(String?)? validateBobina,
}) {
  String requiredError(String label) => context.l10n.productionText(
        'worker.daily.required_field',
        values: {'label': label},
      );
  return [
    workerQuantityField(
      context,
      key: ValueKey<String>('rezka-frame-$index-meter'),
      enabled: fieldsEnabled,
      onChanged: onChanged,
      controller: frame.meter,
      focusNode: frame.meterFocusNode,
      label: context.l10n.productionText(
        'worker.daily.field.length',
      ),
      error: requiredError(
        context.l10n.productionText('worker.daily.field.length'),
      ),
      suffix: context.l10n.productionText(
        'worker.progress.qty.unit.meter',
      ),
      requiredField: requiredField,
      positive: true,
    ),
    const SizedBox(height: 10),
    workerQuantityField(
      context,
      key: ValueKey<String>('rezka-frame-$index-kg'),
      enabled: fieldsEnabled,
      controller: frame.kg,
      focusNode: frame.kgFocusNode,
      onChanged: onWeightChanged ?? onChanged,
      label: context.l10n.productionText(netIncludesBobina
          ? 'worker.daily.field.total_roll_weight'
          : 'worker.daily.field.weight'),
      error: requiredError(
        context.l10n.productionText(netIncludesBobina
            ? 'worker.daily.field.total_roll_weight'
            : 'worker.daily.field.weight'),
      ),
      suffix: context.l10n.productionText('worker.progress.qty.unit.kg'),
      requiredField: requiredField,
      positive: true,
    ),
    if (showBobina) ...[
      const SizedBox(height: 10),
      workerQuantityField(
        context,
        key: ValueKey<String>('rezka-frame-$index-bobina'),
        enabled: fieldsEnabled,
        onChanged: onChanged,
        controller: frame.bobina,
        focusNode: frame.bobinaFocusNode,
        allowZero: allowZeroBobina,
        additionalValidator: validateBobina,
        label: context.l10n.productionText('worker.daily.field.roll'),
        error: context.l10n.productionText(
          'worker.progress.qty.roll_required',
        ),
        suffix: context.l10n.productionText('worker.progress.qty.unit.kg'),
        requiredField: requiredField,
        positive: true,
      ),
    ],
    if (showDiameter) ...[
      const SizedBox(height: 10),
      workerQuantityField(
        context,
        key: ValueKey<String>('rezka-frame-$index-diameter'),
        enabled: fieldsEnabled,
        onChanged: onChanged,
        controller: frame.diameter,
        focusNode: frame.diameterFocusNode,
        label: context.l10n.productionText(
          'worker.daily.field.diameter',
        ),
        error: requiredError(
          context.l10n.productionText('worker.daily.field.diameter'),
        ),
        suffix: context.l10n.productionText('worker.progress.qty.unit.mm'),
        requiredField: requiredField,
        positive: true,
      ),
    ]
  ];
}
