import '../models/app_models.dart';

String profileImageCacheKey(SessionProfile profile) =>
    '${profile.role.name}_${_safePart(profile.ref)}';

String _safePart(String value) {
  final buffer = StringBuffer();
  for (final codeUnit in value.trim().codeUnits) {
    final isDigit = codeUnit >= 48 && codeUnit <= 57;
    final isUpper = codeUnit >= 65 && codeUnit <= 90;
    final isLower = codeUnit >= 97 && codeUnit <= 122;
    if (isDigit || isUpper || isLower || codeUnit == 45 || codeUnit == 95) {
      buffer.writeCharCode(isUpper ? codeUnit + 32 : codeUnit);
    } else if (buffer.isNotEmpty && !buffer.toString().endsWith('_')) {
      buffer.write('_');
    }
  }
  final safe = buffer.toString().replaceAll(RegExp(r'^_+|_+$'), '');
  return safe.isEmpty ? 'profile' : safe;
}
