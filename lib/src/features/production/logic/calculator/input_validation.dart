enum CalculatorInputError { required, invalid }

String _decimalText(String? value) => value?.trim().replaceAll(',', '.') ?? '';

double parseCalculatorNumber(String value) => double.parse(_decimalText(value));

double? parseOptionalCalculatorNumber(String value) {
  final text = _decimalText(value);
  return text.isEmpty ? null : double.parse(text);
}

CalculatorInputError? validateCalculatorText(String? value) {
  return value == null || value.trim().isEmpty
      ? CalculatorInputError.required
      : null;
}

CalculatorInputError? validateCalculatorNumber(
  String? value, {
  bool required = true,
  bool allowZero = false,
  bool finiteOnly = false,
}) {
  final text = _decimalText(value);
  if (text.isEmpty) {
    return required ? CalculatorInputError.required : null;
  }
  final number = double.tryParse(text);
  if (number == null ||
      (allowZero ? number < 0 : number <= 0) ||
      (finiteOnly && !number.isFinite)) {
    return CalculatorInputError.invalid;
  }
  return null;
}

CalculatorInputError? validateRollCount(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return null;
  final count = int.tryParse(text);
  return count == null || count <= 0 ? CalculatorInputError.invalid : null;
}

CalculatorInputError? validateEdgeAllowance(String? value) =>
    validateCalculatorNumber(value, allowZero: true, finiteOnly: true);

CalculatorInputError? validatePrintValSize(String? value) =>
    validateCalculatorNumber(value, finiteOnly: true);

bool validTemplateInputs({
  required ({String name, String frameSize, String frameCount})? singleProduct,
  required String? edgeAllowance,
  required String? printValSize,
  required String wastePercent,
  required Iterable<({String material, String micron})> layers,
  required String rollCount,
}) {
  if (singleProduct != null &&
      (validateCalculatorText(singleProduct.name) != null ||
          validateCalculatorNumber(singleProduct.frameSize) != null ||
          validateCalculatorNumber(singleProduct.frameCount) != null)) {
    return false;
  }
  if (edgeAllowance != null && validateEdgeAllowance(edgeAllowance) != null) {
    return false;
  }
  if (printValSize != null && validatePrintValSize(printValSize) != null) {
    return false;
  }
  return validateCalculatorNumber(wastePercent, allowZero: true) == null &&
      validateRollCount(rollCount) == null &&
      layers.every((layer) =>
          validateCalculatorText(layer.material) == null &&
          validateCalculatorNumber(layer.micron) == null);
}
