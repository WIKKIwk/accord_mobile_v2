import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('role codes, display names and enum order stay compatible', () {
    const contract = [
      (UserRole.supplier, 'supplier', "Ta'minotchi"),
      (UserRole.werka, 'werka', 'Werka'),
      (UserRole.customer, 'customer', 'Haridor'),
      (UserRole.aparatchi, 'aparatchi', 'Aparatchi'),
      (UserRole.qolipchi, 'qolipchi', 'Qolipchi'),
      (UserRole.boyoqchi, 'boyoqchi', 'Bo‘yoqchi'),
      (UserRole.tayyorlovMasteri, 'tayyorlov_masteri', 'Tayyorlov masteri'),
      (UserRole.tayyorlovIshchisi, 'tayyorlov_ishchisi', 'Tayyorlov ishchisi'),
      (
        UserRole.materialTaminotchi,
        'material_taminotchi',
        "Material ta'minotchisi"
      ),
      (UserRole.admin, 'admin', 'Admin'),
      (UserRole.homashyoRezkachi, 'homashyo_rezkachi', 'Homashyo rezkachisi'),
      (UserRole.salesManager, 'sales_manager', 'Sotuv manageri'),
      (UserRole.brigader, 'brigader', 'Brigader'),
      (UserRole.rezkaMaster, 'rezka_master', 'Rezka master'),
      (UserRole.metalayzer, 'metalayzer', 'Metalayzer'),
      (
        UserRole.chiqindiQabulchi,
        'chiqindi_qabulchi',
        'Chiqindi qabul qiluvchi'
      ),
    ];
    expect(UserRole.values, contract.map((row) => row.$1));
    for (final (role, code, label) in contract) {
      expect(userRoleToJson(role), code);
      expect(userRoleFromJson(' ${code.toUpperCase()} '), role);
      expect(userRoleLabel(role), label);
    }
  });

  test('legacy warehouse alias is read only and unknown codes are rejected',
      () {
    expect(userRoleToJson(userRoleFromJson(' OMBORCHI ')), 'werka');
    for (final raw in [null, '', 'unrecognized', 'salesManager']) {
      expect(() => userRoleFromJson(raw), throwsFormatException);
    }
  });
}
