import 'package:material_ui/material_ui.dart';

import 'app_input_decoration.dart';

class OrderPickerField extends StatelessWidget {
  const OrderPickerField({
    super.key,
    required this.labelText,
    required this.valueText,
    required this.emptyText,
    required this.selectText,
    required this.hasOptions,
    required this.onPick,
    this.disabled = false,
  });

  final String labelText;
  final String valueText;
  final String emptyText;
  final String selectText;
  final bool hasOptions;
  final bool disabled;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final empty = valueText.trim().isEmpty;
    return InkWell(
      onTap: disabled || !hasOptions ? null : onPick,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: appSurfaceInputDecoration(
          context,
          labelText: labelText,
        ).copyWith(
          suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
          // Bo'sh holatda label field ichiga tushib, selectText bilan
          // ustma-ust chiqmasligi uchun label har doim tepada turadi.
          floatingLabelBehavior: FloatingLabelBehavior.always,
        ),
        isEmpty: empty,
        child: Text(
          empty ? (hasOptions ? selectText : emptyText) : valueText,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    );
  }
}
