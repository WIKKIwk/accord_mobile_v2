import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/session/session.dart';
import '../../admin/presentation/admin_queue_policy_screen.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/buttons/app_pill_button.dart';
import '../../../core/widgets/feedback/worker_action_sheet.dart';
import '../../../core/widgets/lists/catalog_list_row.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../models/preparation_models.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../logic/preparation_cutting.dart'
    show preparationApparatusWidthsMm, preparationVariantLimit;
import 'preparation_navigation.dart';

enum _SettingsPage {
  main('Asosiy tayyorlov'),
  rezka('Rezka apparatlarini sozlash');

  const _SettingsPage(this.title);
  final String title;
}

class PreparationApparatusWorkersScreen extends StatefulWidget {
  const PreparationApparatusWorkersScreen({super.key, this.additional = false, this.target})
      : _detail = null;

  const PreparationApparatusWorkersScreen._page(this._detail, this.target)
      : additional = false;
  final _SettingsPage? _detail;

  final bool additional;
  final DirectorSettingsTarget? target;

  @override
  State<PreparationApparatusWorkersScreen> createState() =>
      _PreparationApparatusWorkersScreenState();
}

class _PreparationApparatusWorkersScreenState
    extends State<PreparationApparatusWorkersScreen> {
  final _form = GlobalKey<FormState>();
  final _session = AppSession.instance;
  final _scope = currentSessionReadScope();
  late Future<void> _settingsLoad;
  String _mouthWidthMin = '';
  String _mouthWidthMax = '';
  String? _variantLimit;
  List<_WidthRule> _rules = [];
  List<Map<String, dynamic>> _rollLimits = [];
  bool _limitsChanged = false;
  bool _workerRequired = false;
  List<PreparationRezkaMachine> _machines = const [];
  final _savingPolicies = <String>{};
  Map<String, dynamic> _policies = const {};
  List<PreparationRezkaMachine> _metal = const [];
  bool _rezkaApparatusEnabled = false;
  bool _cppApparatusEnabled = false;
  bool _locked = false;
  bool _saving = false;
  bool _savingWorkerRequirement = false;
  bool _savingRezkaApparatus = false;
  bool _savingCppApparatus = false;
  Map<String, dynamic>? _rezkaSetup;
  final _largeRezka = _RezkaFields('Katta Rezka', '');
  final _smallRezka = _RezkaFields('Kichik Rezka', '1600');

  bool get _current =>
      _session.isLoggedIn && _scope == currentSessionReadScope();

  @override
  void initState() {
    super.initState();
    _settingsLoad = _loadSettings();
  }

  Future<void> _loadSettings() async {
    final settings = await MobileApi.instance.preparationApparatusSettings(target: widget.target);
    if (!mounted || !_current || settings == null) return;
    final (minimum: min, maximum: max) = preparationApparatusWidthsMm(settings);
    final rules = settings['width_rules'] as List?;
    setState(() {
      _locked = settings['director_locked'] == true;
      _workerRequired = settings['worker_required'] == true;
      _machines = PreparationRezkaMachine.parse(settings['rezka_machines']);
      _metal = PreparationRezkaMachine.parse(settings['metalayzer_machines']);
      _policies =
          settings['queue_policies'] as Map<String, dynamic>? ?? const {};
      _rezkaApparatusEnabled = settings['rezka_apparatus_enabled'] == true;
      _cppApparatusEnabled = settings['cpp_apparatus_enabled'] == true;
      _rezkaSetup = settings['rezka_setup'] as Map<String, dynamic>?;
      _largeRezka.load(_rezkaSetup?['large'] as Map?);
      _smallRezka.load(_rezkaSetup?['small'] as Map?);
      _mouthWidthMin = _widthFieldText(min);
      _mouthWidthMax = _widthFieldText(max);
      _variantLimit = settings.containsKey('variant_limit_m')
          ? _fieldText(preparationVariantLimit(settings))
          : null;
      _rollLimits = (settings['roll_limits'] as List? ?? const [])
          .cast<Map<String, dynamic>>();
      if (rules != null) {
        _rules = rules.map((rule) {
          return _WidthRule(
            from: _fieldText(rule['from_micron'] as num),
            to: _fieldText(rule['to_micron'] as num),
            extra: _fieldText(rule['extra_mm'] as num),
          );
        }).toList();
      }
    });
  }

  String _fieldText(num value) =>
      value.toString().replaceFirst(RegExp(r'\.0$'), '');

  String _widthFieldText(double? value) => value == null
      ? ''
      : formatQuantity(value, decimalPlaces: 6, trimTrailingZeros: true);

  Future<void> _saveSettings() async {
    if (!_current || _locked ||
        _saving ||
        _savingRezkaApparatus ||
        !_form.currentState!.validate()) {
      return;
    }
    if (widget._detail == _SettingsPage.main) {
      final sorted = [..._rules]
        ..sort((a, b) => _number(a.from)!.compareTo(_number(b.from)!));
      for (var i = 1; i < sorted.length; i++) {
        if (_number(sorted[i].from)! <= _number(sorted[i - 1].to)!) {
          _notify('Mikron oraliqlari bir-birini qoplamasligi kerak');
          return;
        }
      }
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      if (widget._detail == _SettingsPage.rezka) {
        await MobileApi.instance.savePreparationRezkaSetup({
          'large': _largeRezka.toJson(),
          'small': _smallRezka.toJson(),
        }, target: widget.target);
        if (!mounted || !_current) return;
        Navigator.of(context).pop(true);
        return;
      }
      await MobileApi.instance.savePreparationApparatusSettings({
        'mouth_width_min_m': _number(_mouthWidthMin)! / 1000,
        'mouth_width_max_m': _number(_mouthWidthMax)! / 1000,
        if (_variantLimit case final value?) 'variant_limit_m': _number(value)!,
        if (_limitsChanged) 'roll_limits': _rollLimits,
        'width_rules': [
          for (final rule in _rules)
            {
              'from_micron': _number(rule.from)!,
              'to_micron': _number(rule.to)!,
              'extra_mm': _number(rule.extra)!,
            },
        ],
      }, target: widget.target);
      if (!mounted || !_current) return;
      _limitsChanged = false;
      _notify('Sozlamalar serverda saqlandi');
    } catch (error) {
      if (mounted && _current) {
        _notify(error is MobileApiException
            ? error.message
            : 'Sozlamalarni saqlab bo‘lmadi');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  ApparatusQueuePolicy _policy(String id) => ApparatusQueuePolicy.fromRaw(
        _policies[id] ??
            (id == PreparationWorkerApparatus.preparation.name
                ? ApparatusQueuePolicy.strictSequence.apiValue
                : ApparatusQueuePolicy.freePick.apiValue),
      );

  Future<void> _setPolicy(String id, ApparatusQueuePolicy next) async {
    final current = _policy(id);
    if (!_current || current == next || _savingPolicies.contains(id)) return;
    setState(() => _savingPolicies.add(id));
    try {
      await MobileApi.instance.savePreparationQueuePolicy(id, current, next, target: widget.target);
      if (mounted && _current) {
        setState(() => _policies = {..._policies, id: next.apiValue});
      }
    } catch (error) {
      if (mounted && _current) {
        _notify(error is MobileApiException
            ? error.message
            : 'Navbat sozlamasini saqlab bo‘lmadi');
      }
    } finally {
      if (mounted) setState(() => _savingPolicies.remove(id));
    }
  }

  Widget _queuePolicy(String id, String name) => StatefulBuilder(
        builder: (context, update) => ApparatusQueuePolicyTile(
          key: ValueKey('queue-policy-$id'),
          slot: M3SegmentedListGeometry.standaloneListSlotForIndex(0, 1),
          title: 'Ketma-ketlikka rioya qilish',
          policy: AdminApparatusQueuePolicy(
            apparatusId: id,
            apparatus: name,
            policy: _policy(id),
          ),
          saving: _savingPolicies.contains(id),
          onChanged: (next) async {
            final saving = _setPolicy(id, next);
            update(() {});
            await saving;
            if (context.mounted) update(() {});
          },
        ),
      );

  Future<void> _setWorkerRequirement(bool required) async {
    if (!_current || _savingWorkerRequirement) return;
    setState(() => _savingWorkerRequirement = true);
    try {
      await MobileApi.instance.savePreparationWorkerRequirement(required, target: widget.target);
      if (mounted && _current) {
        setState(() => _workerRequired = required);
        if (widget.target == null) PreparationWorkersNavigation.update(context, required);
      }
    } catch (error) {
      if (mounted && _current) {
        _notify(error is MobileApiException
            ? error.message
            : 'Ishchi sozlamasini saqlab bo‘lmadi');
      }
    } finally {
      if (mounted) setState(() => _savingWorkerRequirement = false);
    }
  }

  Future<void> _setRezkaApparatus(bool enabled) async {
    if (!_current || _saving || _savingRezkaApparatus) return;
    setState(() => _savingRezkaApparatus = true);
    try {
      await MobileApi.instance.savePreparationRezkaApparatus(enabled, target: widget.target);
      if (mounted && _current) setState(() => _rezkaApparatusEnabled = enabled);
    } catch (error) {
      if (mounted && _current) {
        _notify(error is MobileApiException
            ? error.message
            : 'Rezka aparat sozlamasini saqlab bo‘lmadi');
      }
    } finally {
      if (mounted) setState(() => _savingRezkaApparatus = false);
    }
  }

  Future<void> _setCppApparatus(bool enabled) async {
    if (!_current || _savingCppApparatus) return;
    setState(() => _savingCppApparatus = true);
    try {
      await MobileApi.instance.savePreparationCppApparatus(enabled, target: widget.target);
      if (_current && mounted) setState(() => _cppApparatusEnabled = enabled);
    } catch (error) {
      if (_current && mounted) {
        _notify(error is MobileApiException
            ? error.message
            : 'CPP apparat sozlamasini saqlab bo‘lmadi');
      }
    } finally {
      if (mounted) setState(() => _savingCppApparatus = false);
    }
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  double? _number(String value) {
    final parsed = double.tryParse(value.trim().replaceAll(',', '.'));
    return parsed != null && parsed.isFinite ? parsed : null;
  }

  InputDecoration _fieldDecoration(
    BuildContext context, {
    String? label,
    required String unit,
    String? helperText,
    EdgeInsetsGeometry contentPadding =
        const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
  }) {
    final scheme = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      suffixText: unit,
      helperText: helperText,
      filled: true,
      fillColor: scheme.surfaceContainerLowest,
      isDense: true,
      contentPadding: contentPadding,
      errorMaxLines: 2,
    );
  }

  Widget _sectionHeader(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Text(
      title,
      style: theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: theme.colorScheme.primary,
      ),
    );
  }

  Widget _sectionDivider(BuildContext context, {double height = 22}) {
    return Divider(
      height: height,
      thickness: 1,
      color:
          Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.5),
    );
  }

  Widget _switchTile({
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    final theme = Theme.of(context);
    return Material(
      type: MaterialType.transparency,
      child: SwitchListTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        contentPadding: EdgeInsets.zero,
        title: Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
        value: value,
        onChanged: onChanged,
      ),
    );
  }

  Widget _numberField({
    Key? key,
    String? label,
    required String unit,
    required String value,
    required ValueChanged<String> onChanged,
    bool allowZero = false,
    String? helperText,
    EdgeInsetsGeometry contentPadding =
        const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    String? Function(double)? validate,
  }) {
    return TextFormField(
      key: key,
      initialValue: value,
      enabled: !_saving,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: _fieldDecoration(
        context,
        label: label,
        unit: unit,
        helperText: helperText,
        contentPadding: contentPadding,
      ),
      onChanged: onChanged,
      validator: (value) {
        final number = _number(value ?? '');
        if (number == null || number < 0 || (!allowZero && number == 0)) {
          return allowZero ? '0 yoki musbat son' : 'Musbat son kiriting';
        }
        return validate?.call(number);
      },
    );
  }

  Future<void> _reloadMachines() async {
    final settings = await MobileApi.instance.preparationApparatusSettings(target: widget.target);
    if (!mounted || !_current || settings == null) return;
    setState(() {
      _rezkaSetup = settings['rezka_setup'] as Map<String, dynamic>?;
      _machines = PreparationRezkaMachine.parse(settings['rezka_machines']);
      _metal = PreparationRezkaMachine.parse(settings['metalayzer_machines']);
      _policies =
          settings['queue_policies'] as Map<String, dynamic>? ?? const {};
      _largeRezka.load(_rezkaSetup?['large'] as Map?);
      _smallRezka.load(_rezkaSetup?['small'] as Map?);
    });
  }

  InputDecoration _sheetFieldDecoration(
    BuildContext context, {
    required String label,
    String? hint,
    String? unit,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixText: unit,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      filled: false,
      isDense: true,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      focusedErrorBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      labelStyle: theme.textTheme.labelMedium?.copyWith(
        color: scheme.onSurfaceVariant,
        fontWeight: FontWeight.w500,
      ),
      floatingLabelStyle: theme.textTheme.labelMedium?.copyWith(
        color: scheme.primary,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: theme.textTheme.bodyLarge?.copyWith(
        color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
      ),
      suffixStyle: theme.textTheme.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
        fontWeight: FontWeight.w500,
      ),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      errorMaxLines: 2,
    );
  }

  Widget _sheetSwitchSegment(
    BuildContext context, {
    required M3SegmentVerticalSlot slot,
    required String title,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return M3SegmentFilledSurface(
      slot: slot,
      cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
      backgroundColor: scheme.surfaceContainerLowest,
      child: SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        title: Text(
          title,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
        value: value,
        onChanged: onChanged,
      ),
    );
  }

  void _refreshSettings() {
    final load = _loadSettings();
    setState(() {
      _settingsLoad = load;
    });
  }

  Future<void> _openPage(_SettingsPage page) async {
    if (!_current) return;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => PreparationApparatusWorkersScreen._page(page, widget.target),
    ));
    if (saved == true && mounted && _current) {
      _refreshSettings();
    }
  }

  List<({
    Key? key,
    IconData icon,
    String title,
    String subtitle,
    Color? iconTint,
    VoidCallback? onTap,
  })> _machineEntries(ColorScheme scheme) {
    final entries = <({
      Key? key,
      IconData icon,
      String title,
      String subtitle,
      Color? iconTint,
      VoidCallback? onTap,
    })>[
      (
        key: null,
        icon: Icons.tune_rounded,
        title: _SettingsPage.main.title,
        subtitle: '',
        iconTint: null,
        onTap: () => _openPage(_SettingsPage.main),
      ),
    ];

    void addMachine(PreparationRezkaMachine machine) {
      final isMetal = machine.stage == PreparationWorkerApparatus.metalayzer;
      entries.add((
        key: ValueKey(machine.id),
        icon: isMetal
            ? Icons.qr_code_scanner_rounded
            : Icons.precision_manufacturing_outlined,
        title: machine.name,
        subtitle: [
          machine.stage.label,
          if (!isMetal) '${machine.width} mm',
          if (machine.diameter) 'Diametr',
          if (!machine.active) 'Nofaol',
        ].join(' • '),
        iconTint: machine.active ? null : scheme.onSurfaceVariant,
        onTap: _saving || _locked ? null : () => _editMachine(machine),
      ));
    }

    if (_rezkaApparatusEnabled) {
      if (_machines.isEmpty) {
        entries.add((
          key: null,
          icon: Icons.precision_manufacturing_outlined,
          title: _SettingsPage.rezka.title,
          subtitle: 'Katta va kichik rezkaning kirish eni',
          iconTint: null,
          onTap: () => _openPage(_SettingsPage.rezka),
        ));
      } else {
        for (final stage in [
          PreparationWorkerApparatus.large,
          PreparationWorkerApparatus.small,
        ]) {
          for (final machine in _machines.where((m) => m.stage == stage)) {
            addMachine(machine);
          }
        }
      }
    }
    for (final machine in _metal) {
      addMachine(machine);
    }
    return entries;
  }

  Widget _buildMachineDirectory(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entries = _machineEntries(scheme);
    return AppRefreshIndicator(
      onRefresh: _loadSettings,
      allowRefreshOnShortContent: true,
      child: ListView(
        physics: const TopRefreshScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          4,
          4,
          4,
          MediaQuery.viewPaddingOf(context).bottom + 116,
        ),
        children: [
          for (var i = 0; i < entries.length; i++)
            CatalogListRow(
              key: entries[i].key,
              slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
                i,
                entries.length,
              ),
              icon: entries[i].icon,
              iconTint: entries[i].iconTint,
              title: entries[i].title,
              subtitle: entries[i].subtitle,
              onTap: entries[i].onTap,
            ),
          const SizedBox(height: 12),
          AppPillButton(
            onPressed: _saving || _locked ? null : () => _editMachine(null),
            icon: Icons.add_rounded,
            label: 'Apparat qo‘shish',
          ),
        ],
      ),
    );
  }

  Future<void> _editRollLimits() async {
    final form = GlobalKey<FormState>();
    final rows = [
      for (final row in _rollLimits)
        _RollRule(_fieldText(row['micron'] as num),
            _fieldText(row['max_metres'] as num)),
    ];
    final result = await Navigator.of(context).push<List<Map<String, dynamic>>>(
      MaterialPageRoute(
          builder: (page) => StatefulBuilder(builder: (context, update) {
                void apply() {
                  if (!_current || !form.currentState!.validate()) return;
                  final table = [
                    for (final row in rows)
                      <String, dynamic>{
                        'micron': int.parse(row.micron.trim()),
                        'max_metres': _number(row.metres)!,
                      },
                  ]..sort((a, b) =>
                      (a['micron'] as int).compareTo(b['micron'] as int));
                  Navigator.of(page).pop(table);
                }

                return AppShell(
                  title: 'Maksimal rulon metraji',
                  subtitle: 'Asosiy tayyorlov',
                  nativeTopBar: true,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Form(
                          key: form,
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                    'Har bir qalinlik uchun bitta keng rulonning maksimal uzunligini kiriting. Jadvalda yo‘q mikronlarga cheklov qo‘yilmaydi.'),
                                for (final row in rows)
                                  Padding(
                                    key: ObjectKey(row),
                                    padding: const EdgeInsets.only(top: 14),
                                    child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                              child: _numberField(
                                            label: 'Qalinlik',
                                            unit: 'µm',
                                            value: row.micron,
                                            onChanged: (text) =>
                                                row.micron = text,
                                            validate: (n) {
                                              final micron = int.tryParse(
                                                  row.micron.trim());
                                              if (micron == null ||
                                                  micron > 4294967295) {
                                                return 'Butun mikron kiriting';
                                              }
                                              if (rows.any((other) =>
                                                  other != row &&
                                                  int.tryParse(other.micron
                                                          .trim()) ==
                                                      micron)) {
                                                return 'Mikron takrorlangan';
                                              }
                                              return null;
                                            },
                                          )),
                                          const SizedBox(width: 10),
                                          Expanded(
                                              flex: 2,
                                              child: _numberField(
                                                label: 'Maksimal metraj',
                                                unit: 'm',
                                                value: row.metres,
                                                onChanged: (text) =>
                                                    row.metres = text,
                                                validate: (n) => n < 0.000001
                                                    ? 'Kamida 0,000001 m'
                                                    : null,
                                              )),
                                          IconButton(
                                            tooltip: 'Qatorni o‘chirish',
                                            onPressed: () =>
                                                update(() => rows.remove(row)),
                                            icon: const Icon(
                                                Icons.delete_outline_rounded),
                                          ),
                                        ]),
                                  ),
                                TextButton.icon(
                                  onPressed: () =>
                                      update(() => rows.add(_RollRule('', ''))),
                                  icon: const Icon(Icons.add_rounded),
                                  label: const Text('Mikron qo‘shish'),
                                ),
                                FilledButton(
                                    onPressed: apply,
                                    child: const Text('Qo‘llash')),
                              ]),
                        ),
                      ),
                    ),
                  ),
                );
              })),
    );
    if (result == null || !mounted || !_current) return;
    setState(() {
      _rollLimits = result;
      _limitsChanged = true;
    });
  }

  Widget _sheetStageSelector(
    BuildContext context, {
    required PreparationWorkerApparatus selected,
    required bool enabled,
    required ValueChanged<PreparationWorkerApparatus> onSelected,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final type in [
              PreparationWorkerApparatus.large,
              PreparationWorkerApparatus.small,
              PreparationWorkerApparatus.metalayzer,
            ])
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: !enabled || type == selected
                        ? null
                        : () => onSelected(type),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: type == selected
                            ? scheme.surfaceContainerLowest
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (type == selected) ...[
                            Icon(
                              Icons.check_rounded,
                              size: 15,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              type.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontSize: 13,
                                fontWeight: type == selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: type == selected
                                    ? scheme.onSurface
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _editMachine(PreparationRezkaMachine? machine) async {
    if (!_current || _saving) return;
    final form = GlobalKey<FormState>();
    final canAddRezka = _rezkaApparatusEnabled && _machines.isNotEmpty;
    var stage = machine?.stage ??
        (canAddRezka
            ? PreparationWorkerApparatus.small
            : PreparationWorkerApparatus.metalayzer);
    String suggestedName() {
      if (stage == PreparationWorkerApparatus.metalayzer) {
        var number = _metal.length + 1;
        while (_metal.any((m) => m.name == 'Metalayzer №$number')) {
          number++;
        }
        return 'Metalayzer №$number';
      }
      final prefix =
          stage == PreparationWorkerApparatus.small ? 'Kichik' : 'Katta';
      var number = _machines.where((m) => m.stage == stage).length + 1;
      while (_machines.any((m) => m.name == '$prefix rezka №$number')) {
        number++;
      }
      return '$prefix rezka №$number';
    }

    var name = machine?.name ?? suggestedName();
    var width = machine?.width.toString() ?? '';
    var diameter = machine?.diameter ?? false;
    var active = machine?.active ?? true;
    var busy = false;
    String? errorText;
    final saved = await showWorkerActionSheet<bool>(
      context: context,
      builder: (sheet) => StatefulBuilder(builder: (context, update) {
        final metal = stage == PreparationWorkerApparatus.metalayzer;
        final theme = Theme.of(sheet);
        final scheme = theme.colorScheme;
        Future<void> save() async {
          if (busy || !_current || !form.currentState!.validate()) return;
          update(() => busy = true);
          try {
            await MobileApi.instance.savePreparationMachine({
              if (machine != null) 'apparatus_id': machine.id,
              'stage': stage.name,
              'name': name.trim(),
              if (!metal) 'max_width_mm': int.parse(width.trim()),
              if (!metal) 'diameter_enabled': diameter,
              'active': active,
            }, target: widget.target);
            if (sheet.mounted) Navigator.of(sheet).pop(true);
          } catch (error) {
            if (!context.mounted) return;
            update(() {
              busy = false;
              errorText = error is MobileApiException
                  ? error.message
                  : 'Apparatni saqlab bo‘lmadi';
            });
          }
        }

        return PopScope(
          canPop: !busy,
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                16 + MediaQuery.viewInsetsOf(sheet).bottom,
              ),
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                machine == null
                                    ? 'Apparat qo‘shish'
                                    : 'Apparatni tahrirlash',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w400,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              if (machine != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    stage.label,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Material(
                          color: scheme.surfaceContainerHigh,
                          shape: const CircleBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap:
                                busy ? null : () => Navigator.of(sheet).pop(),
                            child: SizedBox.square(
                              dimension: 36,
                              child: Icon(
                                Icons.close_rounded,
                                size: 20,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (machine == null && canAddRezka) ...[
                      _sheetStageSelector(
                        sheet,
                        selected: stage,
                        enabled: !busy,
                        onSelected: (next) => update(() {
                          final suggested = name == suggestedName();
                          stage = next;
                          if (suggested) name = suggestedName();
                        }),
                      ),
                      const SizedBox(height: 14),
                    ],
                    M3SegmentSpacedColumn(
                      children: [
                        M3SegmentFilledSurface(
                          slot: M3SegmentVerticalSlot.top,
                          cornerRadius: M3SegmentedListGeometry.cornerLarge,
                          backgroundColor: scheme.surfaceContainerLowest,
                          child: TextFormField(
                            key: ValueKey(stage),
                            initialValue: name,
                            enabled: !busy,
                            textInputAction: TextInputAction.next,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: _sheetFieldDecoration(
                              sheet,
                              label: 'Apparat nomi',
                            ),
                            onChanged: (value) => name = value,
                            validator: (value) => (value ?? '').trim().isEmpty
                                ? 'Nom kiriting'
                                : null,
                          ),
                        ),
                        if (!metal) ...[
                          M3SegmentFilledSurface(
                            slot: M3SegmentVerticalSlot.middle,
                            cornerRadius: M3SegmentedListGeometry.cornerMiddle,
                            backgroundColor: scheme.surfaceContainerLowest,
                            child: TextFormField(
                              initialValue: width,
                              enabled: !busy,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => save(),
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                              decoration: _sheetFieldDecoration(
                                sheet,
                                label: 'Maksimal kirish eni',
                                hint: stage == PreparationWorkerApparatus.small
                                    ? '1600'
                                    : '2500',
                                unit: 'mm',
                              ),
                              onChanged: (value) => width = value,
                              validator: (value) {
                                final parsed = _number(value ?? '');
                                if (parsed == null ||
                                    parsed <= 0 ||
                                    int.tryParse((value ?? '').trim()) ==
                                        null ||
                                    parsed > 4294967295) {
                                  return 'Musbat butun en kiriting';
                                }
                                if (stage == PreparationWorkerApparatus.small &&
                                    parsed > 1600) {
                                  return 'Kichik Rezka limiti 1600 mm';
                                }
                                return null;
                              },
                            ),
                          ),
                          _sheetSwitchSegment(
                            sheet,
                            slot: M3SegmentVerticalSlot.middle,
                            title: 'Rulon diametri (mm)',
                            value: diameter,
                            onChanged: busy
                                ? null
                                : (value) => update(() => diameter = value),
                          ),
                        ],
                        _sheetSwitchSegment(
                          sheet,
                          slot: M3SegmentVerticalSlot.bottom,
                          title: 'Faol',
                          value: active,
                          onChanged: busy
                              ? null
                              : (value) => update(() => active = value),
                        ),
                      ],
                    ),
                    if (machine != null && machine.active && active) ...[
                      const SizedBox(height: 16),
                      _queuePolicy(machine.id, machine.name),
                    ],
                    if (errorText != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errorText!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    AppPillButton(
                      minimumHeight: 50,
                      onPressed: busy ? null : save,
                      label: 'Saqlash',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
    if (saved != true || !mounted || !_current) return;
    try {
      await _reloadMachines();
    } catch (_) {
      if (mounted && _current) {
        _notify('Apparat saqlandi. Ro‘yxatni qayta yuklang');
      }
    }
  }

  Widget _buildRezkaFields() {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Maksimal kirish eni',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, input)
                  in [_largeRezka, _smallRezka].indexed) ...[
                if (index > 0) const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    initialValue: input.width,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    decoration: _fieldDecoration(
                      context,
                      label: input.label,
                      unit: 'mm',
                    ),
                    onChanged: (value) => input.width = value,
                    validator: (value) {
                      final width = int.tryParse(value?.trim() ?? '');
                      if (width == null || width < 1 || width > 4294967295) {
                        return 'Musbat butun en kiriting';
                      }
                      if (input == _smallRezka && width > 1600) {
                        return 'Kichik Rezka limiti 1600 mm';
                      }
                      if (input == _largeRezka &&
                          width <=
                              (int.tryParse(_smallRezka.width.trim()) ?? 0)) {
                        return 'Kichik Rezka enidan katta bo‘lsin';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _ruleFields(_WidthRule rule) {
    final scheme = Theme.of(context).colorScheme;
    const compactPadding = EdgeInsets.symmetric(horizontal: 10, vertical: 11);
    return Padding(
      key: ObjectKey(rule),
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _numberField(
              label: 'Dan',
              unit: 'µm',
              value: rule.from,
              contentPadding: compactPadding,
              onChanged: (value) => rule.from = value,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _numberField(
              label: 'Gacha',
              unit: 'µm',
              value: rule.to,
              contentPadding: compactPadding,
              onChanged: (value) => rule.to = value,
              validate: (value) => value < (_number(rule.from) ?? 0)
                  ? 'Boshlanishidan kichik'
                  : null,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _numberField(
              label: '+En',
              unit: 'mm',
              value: rule.extra,
              allowZero: true,
              contentPadding: compactPadding,
              onChanged: (value) => rule.extra = value,
            ),
          ),
          const SizedBox(width: 2),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: IconButton(
              tooltip: 'Oraliqni olib tashlash',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
              color: scheme.error,
              onPressed:
                  _saving ? null : () => setState(() => _rules.remove(rule)),
              icon: const Icon(Icons.delete_outline_rounded, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = widget._detail;
    return PopScope(
        canPop: !_saving,
        child: AppShell(
          title: page?.title ??
              (widget.additional
                  ? 'Qo‘shimcha sozlamalar'
                  : 'Apparat sozlamalari'),
          subtitle: '',
          nativeTopBar: true,
          contentPadding: EdgeInsets.zero,
          drawer: page != null || widget.target != null
              ? null
              : PreparationDrawer(
                  selectedRouteName: widget.additional
                      ? AppRoutes.preparationAdditionalSettings
                      : AppRoutes.preparationApparatusWorkers,
                  workersEnabled: _workerRequired,
                ),
          bottom: page != null || widget.target != null ? null : const PreparationDock(),
          child: ListenableBuilder(
            listenable: _session.revision,
            builder: (context, _) {
              if (!_current) {
                return const Center(child: Text('Sahifani qayta oching'));
              }
              return FutureBuilder<void>(
                future: _settingsLoad,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: AppLoadingIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: TextButton(
                        onPressed: _refreshSettings,
                        child: const Text('Sozlamalarni qayta yuklash'),
                      ),
                    );
                  }
                  return Material(
                    type: MaterialType.transparency,
                    child: Column(children: [
                      if (_locked)
                        const ListTile(
                          leading: Icon(Icons.lock_outline_rounded),
                          title: Text('Sozlamalarni direktor boshqaradi'),
                          subtitle: Text('Faqat ko‘rish mumkin'),
                        ),
                      Expanded(child: !widget.additional && widget._detail == null
                          ? _buildMachineDirectory(context)
                          : _buildForm(context)),
                    ]),
                  );
                },
              );
            },
          ),
        ));
  }

  Widget _buildForm(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        MediaQuery.viewPaddingOf(context).bottom + 80,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ExcludeFocus(excluding: _locked, child: IgnorePointer(ignoring: _locked, child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: widget.additional
                  ? [
                      _switchTile(
                        title: 'Ishchi talab qilinadi',
                        value: _workerRequired,
                        onChanged: _savingWorkerRequirement
                            ? null
                            : _setWorkerRequirement,
                      ),
                      _sectionDivider(context),
                      _switchTile(
                        title: 'Rezka apparatlari mavjud',
                        value: _rezkaApparatusEnabled,
                        onChanged:
                            _savingRezkaApparatus ? null : _setRezkaApparatus,
                      ),
                      _sectionDivider(context),
                      _switchTile(
                        title: 'CPP apparati mavjud',
                        subtitle: 'Barchasi tabida birga bichish',
                        value: _cppApparatusEnabled,
                        onChanged:
                            _savingCppApparatus ? null : _setCppApparatus,
                      ),
                    ]
                  : [
                          if (widget._detail == _SettingsPage.rezka)
                            _buildRezkaFields()
                          else ...[
                            _sectionHeader(context, 'Apparat og‘zi eni'),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _numberField(
                                    label: 'Eng kichik en',
                                    unit: 'mm',
                                    value: _mouthWidthMin,
                                    onChanged: (value) =>
                                        _mouthWidthMin = value,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _numberField(
                                    label: 'Eng katta en',
                                    unit: 'mm',
                                    value: _mouthWidthMax,
                                    onChanged: (value) =>
                                        _mouthWidthMax = value,
                                    validate: (value) =>
                                        value < (_number(_mouthWidthMin) ?? 0)
                                            ? 'Eng kichik endan kam'
                                            : null,
                                  ),
                                ),
                              ],
                            ),
                            _sectionDivider(context),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                  'Mikron bo‘yicha maksimal rulon metraji'),
                              subtitle: Text(_limitsChanged
                                  ? 'O‘zgarishlarni saqlang'
                                  : '${_rollLimits.length} ta mikron'),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: _saving ? null : _editRollLimits,
                            ),
                            _sectionDivider(context),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Variant uchun maksimal metraj',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                                fontWeight: FontWeight.w500),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Bitta reja uchun. 0 m da variant o‘chiq.',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                SizedBox(
                                  width: 124,
                                  child: _numberField(
                                    key: const ValueKey(
                                        'preparation-variant-limit-field'),
                                    unit: 'm',
                                    value: _variantLimit ?? '0',
                                    allowZero: true,
                                    onChanged: (value) => _variantLimit = value,
                                  ),
                                ),
                              ],
                            ),
                            _sectionDivider(context),
                            _sectionHeader(
                                context, 'Mikron bo‘yicha qo‘shimcha en'),
                            for (final rule in _rules) _ruleFields(rule),
                            const SizedBox(height: 4),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton.icon(
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 6),
                                ),
                                onPressed: _saving
                                    ? null
                                    : () => setState(
                                        () => _rules.add(_WidthRule())),
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Oraliq qo‘shish'),
                              ),
                            ),
                            _sectionDivider(context),
                            _queuePolicy(
                                PreparationWorkerApparatus.preparation.name,
                                _SettingsPage.main.title),
                          ],
                          const SizedBox(height: 14),
                          FilledButton(
                            onPressed: _saving || _savingRezkaApparatus
                                ? null
                                : _saveSettings,
                            child: const Text('Saqlash'),
                          ),
                        ],
            ),
          ))),
        ),
      ),
    );
  }
}

class _RezkaFields {
  _RezkaFields(this.label, this.defaultWidth) : width = defaultWidth;

  final String label;
  final String defaultWidth;
  String width;

  void load(Map? saved) {
    width = saved?['max_width_mm']?.toString() ?? defaultWidth;
  }

  Map<String, Object?> toJson() => {
        'max_width_mm': int.parse(width.trim()),
      };
}

class _RollRule {
  _RollRule(this.micron, this.metres);
  String micron;
  String metres;
}

class _WidthRule {
  _WidthRule({this.from = '', this.to = '', this.extra = ''});

  String from;
  String to;
  String extra;
}
