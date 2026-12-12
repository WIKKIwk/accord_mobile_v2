import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/forms/forms.dart';
import '../../../shared/models/app_models.dart';

const double _itemCreateCardRadius = 18;
const double _itemCreateFieldRadius = 18;

class ItemCreationForm extends StatelessWidget {
  const ItemCreationForm({
    super.key,
    required this.code,
    required this.name,
    required this.itemGroup,
    required this.uom,
    required this.selectedCustomer,
    required this.itemGroupsFuture,
    required this.itemUomsFuture,
    required this.saving,
    required this.requiresCustomer,
    required this.onSyncItemGroup,
    required this.onSyncUom,
    required this.onOpenItemGroupPicker,
    required this.onOpenCustomerPicker,
    required this.onOpenUomPicker,
    required this.onClearCustomer,
    required this.onSave,
    required this.onClose,
  });

  final TextEditingController code;
  final TextEditingController name;
  final TextEditingController itemGroup;
  final TextEditingController uom;
  final CustomerDirectoryEntry? selectedCustomer;
  final Future<List<String>> itemGroupsFuture;
  final Future<List<String>> itemUomsFuture;
  final bool saving;
  final bool Function(String group) requiresCustomer;
  final ValueChanged<List<String>> onSyncItemGroup;
  final ValueChanged<List<String>> onSyncUom;
  final ValueChanged<List<String>> onOpenItemGroupPicker;
  final VoidCallback onOpenCustomerPicker;
  final ValueChanged<List<String>> onOpenUomPicker;
  final VoidCallback onClearCustomer;
  final VoidCallback? onSave;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fieldSurface = theme.brightness == Brightness.light
        ? scheme.surfaceBright
        : scheme.surface;
    return Material(
      color: scheme.surfaceContainerLowest,
      elevation: 6,
      shadowColor: scheme.shadow.withValues(alpha: 0.18),
      surfaceTintColor: Colors.transparent,
      borderRadius: BorderRadius.circular(_itemCreateCardRadius),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 48, 12, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FutureBuilder<List<String>>(
                    future: itemGroupsFuture,
                    builder: (context, snapshot) {
                      final groups = snapshot.data ?? const <String>[];
                      if (snapshot.connectionState == ConnectionState.done &&
                          !snapshot.hasError) {
                        onSyncItemGroup(groups);
                      }
                      final selectedGroup = itemGroup.text.trim().isEmpty
                          ? null
                          : itemGroup.text.trim();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.l10n.adminText('item.group_label'),
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _TapBox(
                            key: const ValueKey(
                              'admin-item-create-group-picker',
                            ),
                            onTap: snapshot.connectionState ==
                                        ConnectionState.done &&
                                    !snapshot.hasError &&
                                    !saving
                                ? () => onOpenItemGroupPicker(groups)
                                : null,
                            borderRadius: _itemCreateFieldRadius,
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 58),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: fieldSurface,
                                borderRadius: BorderRadius.circular(
                                  _itemCreateFieldRadius,
                                ),
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      selectedGroup ??
                                          context.l10n.adminText(
                                            'item.group_required',
                                          ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.bodyLarge?.copyWith(
                                        color: selectedGroup == null
                                            ? scheme.onSurfaceVariant
                                            : scheme.onSurface,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Icon(
                                    Icons.expand_more_rounded,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      );
                    },
                  ),
                  TextField(
                    key: const ValueKey('admin-item-create-name'),
                    controller: name,
                    decoration: appSoftInputDecoration(
                      context,
                      labelText: context.l10n.adminText('item.name'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FutureBuilder<List<String>>(
                    future: itemUomsFuture,
                    builder: (context, snapshot) {
                      final values = snapshot.data ?? const <String>[];
                      if (snapshot.connectionState == ConnectionState.done &&
                          !snapshot.hasError &&
                          values.isNotEmpty) {
                        onSyncUom(values);
                      }
                      final selectedUom = uom.text.trim();
                      final enabled =
                          snapshot.connectionState == ConnectionState.done &&
                              !snapshot.hasError &&
                              values.isNotEmpty &&
                              !saving;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.l10n.adminText('item.uom_label'),
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _TapBox(
                            key: const ValueKey(
                              'admin-item-create-uom-picker',
                            ),
                            onTap:
                                enabled ? () => onOpenUomPicker(values) : null,
                            borderRadius: _itemCreateFieldRadius,
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 58),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: fieldSurface,
                                borderRadius: BorderRadius.circular(
                                  _itemCreateFieldRadius,
                                ),
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      snapshot.hasError
                                          ? context.l10n.adminText(
                                              'item.uom_load_failed',
                                            )
                                          : selectedUom.isEmpty
                                              ? context.l10n.adminText(
                                                  'item.uom_required',
                                                )
                                              : selectedUom,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.bodyLarge?.copyWith(
                                        color: selectedUom.isEmpty
                                            ? scheme.onSurfaceVariant
                                            : scheme.onSurface,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Icon(
                                    Icons.expand_more_rounded,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: itemGroup,
                    builder: (context, value, _) {
                      if (requiresCustomer(value.text)) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              context.l10n.adminText('item.customer_label'),
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            _TapBox(
                              key: const ValueKey(
                                'admin-item-create-customer-picker',
                              ),
                              onTap: saving ? null : onOpenCustomerPicker,
                              borderRadius: _itemCreateFieldRadius,
                              child: Container(
                                constraints:
                                    const BoxConstraints(minHeight: 58),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: fieldSurface,
                                  borderRadius: BorderRadius.circular(
                                    _itemCreateFieldRadius,
                                  ),
                                  border: Border.all(
                                    color: scheme.outlineVariant,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        selectedCustomer == null
                                            ? context.l10n.adminText(
                                                'item.customer_required_short',
                                              )
                                            : selectedCustomer!.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            theme.textTheme.bodyLarge?.copyWith(
                                          color: selectedCustomer == null
                                              ? scheme.onSurfaceVariant
                                              : scheme.onSurface,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (selectedCustomer != null) ...[
                                      const SizedBox(width: 10),
                                      IconButton(
                                        tooltip: context.l10n.adminText(
                                          'action.clear',
                                        ),
                                        onPressed:
                                            saving ? null : onClearCustomer,
                                        icon: const Icon(Icons.close_rounded),
                                      ),
                                    ] else ...[
                                      const SizedBox(width: 10),
                                      Icon(
                                        Icons.expand_more_rounded,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          TextField(
                            key: const ValueKey('admin-item-create-code'),
                            controller: code,
                            decoration: appSoftInputDecoration(
                              context,
                              labelText: context.l10n.adminText('item.code'),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const ValueKey('admin-item-create-submit'),
                      onPressed: onSave,
                      child: Text(
                        saving
                            ? context.l10n.adminText('item.creating')
                            : context.l10n.adminText('item.add_title'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            PositionedDirectional(
              top: 4,
              end: 4,
              child: IconButton(
                onPressed: saving ? null : onClose,
                icon: const Icon(Icons.close_rounded),
                tooltip: context.l10n.adminText('item.close'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TapBox extends StatelessWidget {
  const _TapBox({
    super.key,
    required this.child,
    required this.onTap,
    required this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: child,
      ),
    );
  }
}
