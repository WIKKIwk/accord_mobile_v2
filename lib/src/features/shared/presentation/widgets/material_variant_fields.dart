import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/forms/app_input_decoration.dart';

typedef MaterialVariantInputs = ({
  TextEditingController micron,
  TextEditingController value,
});

/// The parent owns the controllers and the rules for each measurement.
class MaterialVariantFields extends StatelessWidget {
  const MaterialVariantFields({
    super.key,
    required this.inputs,
    required this.micronLabel,
    required this.valueLabel,
    required this.validateMicron,
    required this.validateValue,
    required this.onRemove,
    this.valueFormatters,
    this.borderRadius = 12,
  });

  final List<MaterialVariantInputs> inputs;
  final String micronLabel;
  final String valueLabel;
  final String? Function(String? micron, String measurement) validateMicron;
  final FormFieldValidator<String> validateValue;
  final ValueChanged<int> onRemove;
  final List<TextInputFormatter>? valueFormatters;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (index, input) in inputs.indexed) ...[
          if (index > 0) const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: input.micron,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: appSurfaceInputDecoration(
                    context,
                    labelText: micronLabel,
                    borderRadius: borderRadius,
                  ),
                  validator: (value) => validateMicron(value, input.value.text),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: input.value,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: valueFormatters,
                  decoration: appSurfaceInputDecoration(
                    context,
                    labelText: valueLabel,
                    borderRadius: borderRadius,
                  ),
                  validator: validateValue,
                ),
              ),
              if (inputs.length > 1)
                IconButton(
                  onPressed: () => onRemove(index),
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
