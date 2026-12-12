part of 'raw_material_settings_screen.dart';

class _RawMaterialRulesData {
  const _RawMaterialRulesData({
    required this.apparatus,
    required this.rules,
    required this.rawMaterialGroups,
  });

  const _RawMaterialRulesData.empty()
      : apparatus = const [],
        rules = const [],
        rawMaterialGroups = const [];

  final List<AdminApparatus> apparatus;
  final List<AdminRawMaterialRule> rules;
  final List<String> rawMaterialGroups;
}

List<String> _rawMaterialGroupsFrom(List<ItemGroupTreeEntry> entries) {
  final groups = <String>{};
  for (final entry in entries) {
    if (entry.parentItemGroup.trim().toLowerCase() != 'homashyo') {
      continue;
    }
    final name = entry.itemGroupName.trim().isNotEmpty
        ? entry.itemGroupName.trim()
        : entry.name.trim();
    if (name.isNotEmpty) {
      groups.add(name);
    }
  }
  final sorted = groups.toList(growable: false);
  sorted
      .sort((left, right) => left.toLowerCase().compareTo(right.toLowerCase()));
  return sorted;
}

List<AdminRawMaterialRequirementGroup> _effectiveRequirementGroupsFor(
  AdminRawMaterialRule rule,
) {
  if (rule.requirementGroups.isNotEmpty) {
    return [
      for (final group in rule.requirementGroups)
        if (group.name.trim().isNotEmpty)
          AdminRawMaterialRequirementGroup(
            name: group.name.trim(),
            itemGroups: _normalizedUnique([
              group.name,
              ...group.itemGroups,
            ]),
            minRequiredCount: group.minRequiredCount,
          ),
    ];
  }
  return [
    for (final group in rule.itemGroups)
      if (group.trim().isNotEmpty)
        AdminRawMaterialRequirementGroup(
          name: group.trim(),
          itemGroups: [group.trim()],
        ),
  ];
}

List<String> _normalizedUnique(Iterable<String> values) {
  final seen = <String>{};
  final normalized = <String>[];
  for (final value in values) {
    final item = value.trim();
    final key = item.toLowerCase();
    if (item.isEmpty || seen.contains(key)) {
      continue;
    }
    seen.add(key);
    normalized.add(item);
  }
  return normalized;
}

List<String> _itemGroupsFromRequirementGroups(
  List<AdminRawMaterialRequirementGroup> groups,
) {
  return _normalizedUnique([
    for (final group in groups) ...[
      group.name,
      ...group.itemGroups,
    ],
  ]);
}

String _requirementGroupsSummary(
  List<AdminRawMaterialRequirementGroup> groups,
) {
  return groups.map(_requirementGroupSummary).join(', ');
}

String _requirementGroupSummary(AdminRawMaterialRequirementGroup group) {
  final options = _normalizedUnique([group.name, ...group.itemGroups]);
  if (options.length <= 1) {
    return group.name.trim();
  }
  return '${group.name.trim()} (${options.join(' yoki ')})';
}

class _RuleEditor extends StatelessWidget {
  const _RuleEditor({
    required this.apparatus,
    required this.selectedApparatusId,
    required this.rawMaterialGroups,
    required this.groupsController,
    required this.selectedStartPolicy,
    required this.saving,
    required this.onApparatusChanged,
    required this.onPickGroups,
    required this.onStartPolicyChanged,
    required this.onSave,
  });

  final List<AdminApparatus> apparatus;
  final String selectedApparatusId;
  final List<String> rawMaterialGroups;
  final TextEditingController groupsController;
  final AdminRawMaterialStartPolicy selectedStartPolicy;
  final bool saving;
  final ValueChanged<String> onApparatusChanged;
  final VoidCallback onPickGroups;
  final ValueChanged<AdminRawMaterialStartPolicy> onStartPolicyChanged;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      elevation: 4,
      shadowColor: scheme.shadow.withValues(alpha: 0.24),
      surfaceTintColor: Colors.transparent,
      borderRadius: BorderRadius.circular(M3SegmentedListGeometry.cornerLarge),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey(selectedApparatusId),
              initialValue:
                  selectedApparatusId.isEmpty ? null : selectedApparatusId,
              decoration: appSurfaceInputDecoration(
                context,
                labelText: context.l10n.adminText('worker.apparatus_label'),
              ),
              items: [
                for (final item in apparatus)
                  DropdownMenuItem(
                    value: item.id,
                    child: Text(item.name.trim()),
                  ),
              ],
              onChanged: saving || apparatus.isEmpty
                  ? null
                  : (value) {
                      if (value != null) {
                        onApparatusChanged(value);
                      }
                    },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<AdminRawMaterialStartPolicy>(
              key: ValueKey(selectedStartPolicy),
              initialValue: selectedStartPolicy,
              decoration: appSurfaceInputDecoration(
                context,
                labelText: context.l10n.adminText('raw_material.start_rule'),
              ),
              items: [
                DropdownMenuItem(
                  value: AdminRawMaterialStartPolicy.stateAll,
                  child: Text(
                    context.l10n.adminText('raw_material.state_all'),
                  ),
                ),
                DropdownMenuItem(
                  value: AdminRawMaterialStartPolicy.requirementGroups,
                  child: Text(
                    context.l10n.adminText('raw_material.each_group_min'),
                  ),
                ),
              ],
              onChanged: saving
                  ? null
                  : (value) {
                      if (value != null) onStartPolicyChanged(value);
                    },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: groupsController,
              readOnly: true,
              onTap: saving ? null : onPickGroups,
              minLines: 1,
              maxLines: 3,
              decoration: appSurfaceInputDecoration(
                context,
                labelText: context.l10n.adminText(
                  'raw_material.groups_label',
                ),
                hintText: context.l10n.adminText('raw_material.select'),
                suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: saving ? null : onSave,
              icon: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(context.l10n.adminText('action.save')),
            ),
          ],
        ),
      ),
    );
  }
}

class _RawMaterialGroupPickerDialog extends StatefulWidget {
  const _RawMaterialGroupPickerDialog({
    required this.options,
    required this.initialRequirementGroups,
  });

  final List<String> options;
  final List<AdminRawMaterialRequirementGroup> initialRequirementGroups;

  @override
  State<_RawMaterialGroupPickerDialog> createState() =>
      _RawMaterialGroupPickerDialogState();
}

class _RawMaterialGroupPickerDialogState
    extends State<_RawMaterialGroupPickerDialog> {
  late final Map<String, Set<String>> _selectedOptionsByGroup;
  String? _expandedOption;

  @override
  void initState() {
    super.initState();
    final optionKeys = {
      for (final option in widget.options) option.trim().toLowerCase(): option,
    };
    _selectedOptionsByGroup = {};
    for (final group in widget.initialRequirementGroups) {
      final name = group.name.trim();
      final option = optionKeys[name.toLowerCase()];
      if (option == null) {
        continue;
      }
      _selectedOptionsByGroup[option] = {
        option,
        for (final item in group.itemGroups)
          if (optionKeys[item.trim().toLowerCase()] != null)
            optionKeys[item.trim().toLowerCase()]!,
      };
    }
  }

  void _toggle(String option, bool value) {
    setState(() {
      if (value) {
        _selectedOptionsByGroup[option] = {option};
      } else {
        _selectedOptionsByGroup.remove(option);
        if (_expandedOption == option) {
          _expandedOption = null;
        }
      }
    });
  }

  void _toggleExpanded(String option) {
    setState(() {
      if (_expandedOption == option) {
        _expandedOption = null;
      } else {
        _expandedOption = option;
      }
    });
  }

  void _toggleAlternative(String group, String option, bool value) {
    setState(() {
      final selected =
          _selectedOptionsByGroup.putIfAbsent(group, () => {group});
      if (value) {
        selected.add(option);
      } else {
        selected.remove(option);
      }
    });
  }

  List<AdminRawMaterialRequirementGroup> _selectedGroups() {
    return [
      for (final option in widget.options)
        if (_selectedOptionsByGroup.containsKey(option))
          AdminRawMaterialRequirementGroup(
            name: option,
            itemGroups: [
              option,
              for (final alternative in widget.options)
                if (alternative != option &&
                    (_selectedOptionsByGroup[option]?.contains(alternative) ??
                        false))
                  alternative,
            ],
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
      title: Text(
        context.l10n.adminText('raw_material.groups_select_title'),
      ),
      contentPadding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
      content: SizedBox(
        width: 520,
        height: 430,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  M3SegmentSpacedColumn(
                    padding: EdgeInsets.zero,
                    children: [
                      for (var index = 0;
                          index < widget.options.length;
                          index++)
                        _RawMaterialGroupOptionCard(
                          slot: M3SegmentedListGeometry
                              .standaloneListSlotForIndex(
                            index,
                            widget.options.length,
                          ),
                          option: widget.options[index],
                          alternatives: [
                            for (final alternative in widget.options)
                              if (alternative != widget.options[index])
                                alternative,
                          ],
                          selected: _selectedOptionsByGroup
                              .containsKey(widget.options[index]),
                          expanded: _expandedOption == widget.options[index],
                          selectedAlternatives:
                              _selectedOptionsByGroup[widget.options[index]] ??
                                  const <String>{},
                          onSelectedChanged: (value) =>
                              _toggle(widget.options[index], value),
                          onExpandedChanged: () =>
                              _toggleExpanded(widget.options[index]),
                          onAlternativeChanged: (alternative, value) =>
                              _toggleAlternative(
                            widget.options[index],
                            alternative,
                            value,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: AppDialogActionRow(
                cancelLabel: context.l10n.adminText('action.cancel'),
                confirmLabel: context.l10n.adminText('action.select'),
                onCancel: () => Navigator.of(context).pop(),
                onConfirm: () => Navigator.of(context).pop(_selectedGroups()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
