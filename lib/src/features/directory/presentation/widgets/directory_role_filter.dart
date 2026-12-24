import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/filters/expandable_filter_chip.dart';
import '../../../shared/models/app_models.dart';

const List<AdminUserKind> _directoryTabKinds = [
  AdminUserKind.werka,
  AdminUserKind.customer,
  AdminUserKind.supplier,
  AdminUserKind.materialTaminotchi,
  AdminUserKind.worker,
  AdminUserKind.qolipchi,
  AdminUserKind.boyoqchi,
  AdminUserKind.tayyorlovMasteri,
  AdminUserKind.homashyoRezkachi,
  AdminUserKind.salesManager,
  AdminUserKind.brigader,
  AdminUserKind.rezkaMaster,
  AdminUserKind.metalayzer,
  AdminUserKind.hr,
  AdminUserKind.director,
  AdminUserKind.chiqindiQabulchi,
];

String _directoryKindLabel(AppLocalizations l10n, AdminUserKind kind) {
  return switch (kind) {
    AdminUserKind.werka => l10n.adminText('users.kind.werka'),
    AdminUserKind.customer => l10n.adminText('users.kind.customer'),
    AdminUserKind.supplier => l10n.adminText('users.kind.supplier'),
    AdminUserKind.materialTaminotchi =>
      l10n.adminText('users.kind.material_supplier'),
    AdminUserKind.worker => l10n.adminText('users.kind.worker'),
    AdminUserKind.qolipchi => l10n.adminText('users.kind.mold_maker'),
    AdminUserKind.boyoqchi => l10n.adminText('users.kind.painter'),
    AdminUserKind.tayyorlovMasteri => 'Tayyorlov masteri',
    AdminUserKind.homashyoRezkachi => 'Homashyo rezkachisi',
    AdminUserKind.brigader => 'Brigader',
    AdminUserKind.rezkaMaster => 'Rezka master',
    AdminUserKind.metalayzer => 'Metalayzer',
    AdminUserKind.hr => 'HR',
    AdminUserKind.director => 'Director',
    AdminUserKind.chiqindiQabulchi => 'Chiqindi qabul qiluvchi',
    AdminUserKind.salesManager => 'Sotuv manageri',
  };
}

class DirectoryRoleFilter extends StatelessWidget {
  const DirectoryRoleFilter({
    super.key,
    this.staffOnly = false,
    required this.includeDirector,
    required this.selectedKind,
    required this.expanded,
    required this.onToggle,
    required this.onSelect,
  });

  final bool staffOnly;
  final bool includeDirector;
  final AdminUserKind? selectedKind;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<AdminUserKind> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final selectedLabel =
        selectedKind == null ? null : _directoryKindLabel(l10n, selectedKind!);
    return ExpandableFilterChip<AdminUserKind>(
      chipKey: const ValueKey('admin-users-role-filter-chip'),
      label: l10n.adminText('users.role'),
      emptyLabel: selectedLabel ?? l10n.adminText('users.none_selected'),
      icon: Icons.person_outline_rounded,
      selectedValue: selectedKind,
      expanded: expanded,
      onToggle: onToggle,
      onSelect: onSelect,
      optionKeyPrefix: 'admin-users-role-option-chip',
      options: [
        for (final kind in _directoryTabKinds)
          if ((kind == AdminUserKind.hr || kind == AdminUserKind.director) ? includeDirector : !staffOnly || !const {
            AdminUserKind.customer, AdminUserKind.supplier, AdminUserKind.werka,
            AdminUserKind.materialTaminotchi,
          }.contains(kind))
          FilterChipOption(
            value: kind,
            label: _directoryKindLabel(l10n, kind),
            key: ValueKey('admin-users-role-option-chip-${kind.name}'),
          ),
      ],
    );
  }
}
