part of 'raw_material_settings_screen.dart';

extension _RawMaterialSettingsActions
    on _RawMaterialSettingsScreenState {
  Future<_RawMaterialRulesData> _load() async {
    final results = await Future.wait<Object>([
      MobileApi.instance.adminApparatus(limit: 300),
      MobileApi.instance.adminRawMaterialRules(),
      MobileApi.instance.adminItemGroupTree(),
    ]);
    final apparatus = results[0] as List<AdminApparatus>;
    final rules = results[1] as List<AdminRawMaterialRule>;
    final itemGroups = results[2] as List<ItemGroupTreeEntry>;
    final rawMaterialGroups = _rawMaterialGroupsFrom(itemGroups);
    _apparatus = apparatus;
    final apparatusById = {
      for (final item in apparatus) item.id.trim(): item,
    };
    _rules = [
      for (final rule in rules)
        if (apparatusById[rule.apparatusId] case final matched?)
          rule.copyWith(apparatus: matched.name.trim())
        else
          throw FormatException(
            'Raw-material projection references unknown apparatus_id: '
            '${rule.apparatusId}',
          ),
    ];
    if (_selectedApparatusId.isEmpty && apparatus.isNotEmpty) {
      _selectedApparatusId = apparatus.first.id.trim();
      _fillGroupsFor(_selectedApparatusId);
    }
    return _RawMaterialRulesData(
      apparatus: apparatus,
      rules: _rules,
      rawMaterialGroups: rawMaterialGroups,
    );
  }

  void _openDrawerRoute(String routeName) {
    final current = ModalRoute.of(context)?.settings.name;
    if (current == routeName) {
      return;
    }
    DrawerNavigation.openRoute(context, routeName);
  }

  void _fillGroupsFor(String apparatusId) {
    final rule = _ruleFor(apparatusId);
    if (rule != null) {
      _selectedRequirementGroups = _effectiveRequirementGroupsFor(rule);
      _groupsController.text = _requirementGroupsSummary(
        _selectedRequirementGroups,
      );
      _selectedStartPolicy = rule.startPolicy;
      return;
    }
    _groupsController.clear();
    _selectedRequirementGroups = const [];
    _selectedStartPolicy = AdminRawMaterialStartPolicy.stateAll;
  }

  AdminRawMaterialRule? _ruleFor(String apparatusId) {
    final normalized = apparatusId.trim();
    for (final rule in _rules) {
      if (rule.apparatusId == normalized) {
        return rule;
      }
    }
    return null;
  }

  void _replaceRule(AdminRawMaterialRule saved) {
    _rules = [
      for (final rule in _rules)
        if (rule.apparatusId != saved.apparatusId) rule,
      saved,
    ];
  }

  Future<void> _pickGroups(List<String> options) async {
    if (options.isEmpty || _saving) {
      showTopNotice(
        context,
        context.l10n.adminText('raw_material.groups_not_found'),
        tone: TopNoticeTone.error,
      );
      return;
    }
    final selected = await showDialog<List<AdminRawMaterialRequirementGroup>>(
      context: context,
      builder: (context) {
        return _RawMaterialGroupPickerDialog(
          options: options,
          initialRequirementGroups: _selectedRequirementGroups,
        );
      },
    );
    if (!mounted || selected == null) {
      return;
    }
    _applyStateChange(() {
      _selectedRequirementGroups = selected;
      _groupsController.text = _requirementGroupsSummary(selected);
    });
  }

  Future<void> _save() async {
    final apparatusId = _selectedApparatusId.trim();
    AdminApparatus? apparatus;
    for (final item in _apparatus) {
      if (item.id == apparatusId) {
        apparatus = item;
        break;
      }
    }
    final currentRule = _ruleFor(apparatusId);
    final requirementGroups = _selectedRequirementGroups;
    final groups = _itemGroupsFromRequirementGroups(requirementGroups);
    if (apparatus == null || currentRule == null || groups.isEmpty || _saving) {
      showTopNotice(
        context,
        context.l10n.adminText('raw_material.apparatus_group_required'),
        tone: TopNoticeTone.error,
      );
      return;
    }
    _applyStateChange(() => _saving = true);
    try {
      final saved = await MobileApi.instance.adminSaveRawMaterialRule(
        apparatus: apparatus,
        currentRule: currentRule,
        requiresMaterial: currentRule.requiresMaterial,
        startPolicy: _selectedStartPolicy,
        itemGroups: groups,
        requirementGroups: requirementGroups,
      );
      if (!mounted) {
        return;
      }
      _applyStateChange(() {
        _replaceRule(saved);
        _selectedRequirementGroups = _effectiveRequirementGroupsFor(saved);
        _groupsController.text = _requirementGroupsSummary(
          _selectedRequirementGroups,
        );
        _selectedStartPolicy = saved.startPolicy;
      });
      showTopNotice(
        context,
        context.l10n.adminText('raw_material.rule_saved'),
        tone: TopNoticeTone.success,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      showTopNotice(
        context,
        error is MobileApiException
            ? error.message
            : context.l10n.adminText('raw_material.rule_save_failed'),
        tone: TopNoticeTone.error,
      );
    } finally {
      if (mounted) {
        _applyStateChange(() => _saving = false);
      }
    }
  }

  Future<void> _setRequiresMaterial(
    AdminApparatus apparatus,
    bool requiresMaterial,
  ) async {
    final rule = _ruleFor(apparatus.id);
    if (rule == null || rule.itemGroups.isEmpty || _saving) {
      showTopNotice(
        context,
        context.l10n.adminText('raw_material.save_rule_first'),
        tone: TopNoticeTone.error,
      );
      return;
    }
    _applyStateChange(() => _saving = true);
    try {
      final saved = await MobileApi.instance.adminSaveRawMaterialRule(
        apparatus: apparatus,
        currentRule: rule,
        requiresMaterial: requiresMaterial,
        startPolicy: rule.startPolicy,
        itemGroups: rule.itemGroups,
        requirementGroups: rule.requirementGroups,
      );
      if (!mounted) {
        return;
      }
      if (saved.requiresMaterial != requiresMaterial) {
        showTopNotice(
          context,
          context.l10n.adminText('raw_material.requirement_save_failed'),
          icon: Icons.error_rounded,
          tone: TopNoticeTone.error,
        );
        return;
      }
      _applyStateChange(() {
        _replaceRule(saved);
      });
      showTopNotice(
        context,
        context.l10n.adminText('raw_material.requirement_saved'),
        tone: TopNoticeTone.success,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      showTopNotice(
        context,
        error is MobileApiException
            ? error.message
            : context.l10n.adminText(
                'raw_material.requirement_save_failed_short',
              ),
        tone: TopNoticeTone.error,
      );
    } finally {
      if (mounted) {
        _applyStateChange(() => _saving = false);
      }
    }
  }
}
