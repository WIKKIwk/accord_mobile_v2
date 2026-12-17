import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/lists/app_segment_surface_card.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../logic/preparation_cutting.dart'
    show preparationApparatusWidthsMm, preparationVariantLimit;
import 'preparation_navigation.dart';

class PreparationApparatusWorkersScreen extends StatefulWidget {
  const PreparationApparatusWorkersScreen({super.key});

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
  List<_WidthRule> _rules = [_WidthRule()];
  bool _workerRequired = false;
  bool _rezkaDiameterEnabled = false;
  bool _rezkaApparatusEnabled = false;
  bool _cppApparatusEnabled = false;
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
    final settings = await MobileApi.instance.preparationApparatusSettings();
    if (!mounted || !_current || settings == null) return;
    final (minimum: min, maximum: max) = preparationApparatusWidthsMm(settings);
    final rules = settings['width_rules'] as List?;
    setState(() {
      _workerRequired = settings['worker_required'] == true;
      _rezkaDiameterEnabled = settings['rezka_diameter_enabled'] == true;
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
    if (!_current ||
        _saving ||
        _savingRezkaApparatus ||
        !_form.currentState!.validate()) {
      return;
    }
    final sorted = [..._rules]
      ..sort((a, b) => _number(a.from)!.compareTo(_number(b.from)!));
    for (var i = 1; i < sorted.length; i++) {
      if (_number(sorted[i].from)! <= _number(sorted[i - 1].to)!) {
        _notify('Mikron oraliqlari bir-birini qoplamasligi kerak');
        return;
      }
    }
    final rezka = _rezkaApparatusEnabled &&
            (_largeRezka.differsFrom(_rezkaSetup?['large'] as Map?) ||
                _smallRezka.differsFrom(_rezkaSetup?['small'] as Map?))
        ? {'large': _largeRezka.toJson(), 'small': _smallRezka.toJson()}
        : null;

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await MobileApi.instance.savePreparationApparatusSettings({
        'mouth_width_min_m': _number(_mouthWidthMin)! / 1000,
        'mouth_width_max_m': _number(_mouthWidthMax)! / 1000,
        if (_variantLimit case final value?) 'variant_limit_m': _number(value)!,
        'width_rules': [
          for (final rule in _rules)
            {
              'from_micron': _number(rule.from)!,
              'to_micron': _number(rule.to)!,
              'extra_mm': _number(rule.extra)!,
            },
        ],
      });
      if (!mounted || !_current) return;
      if (rezka != null) {
        await MobileApi.instance.savePreparationRezkaSetup(rezka);
        if (!mounted || !_current) return;
        setState(() => _rezkaSetup = rezka);
      }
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

  Future<void> _setWorkerRequirement(bool required) async {
    if (!_current || _savingWorkerRequirement) return;
    setState(() => _savingWorkerRequirement = true);
    try {
      await MobileApi.instance.savePreparationWorkerRequirement(required);
      if (mounted && _current) {
        setState(() => _workerRequired = required);
        PreparationWorkersNavigation.update(context, required);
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

  Future<void> _setRezkaApparatus(bool enabled, {bool diameter = false}) async {
    if (!_current || _saving || _savingRezkaApparatus) return;
    setState(() => _savingRezkaApparatus = true);
    try {
      if (diameter) {
        await MobileApi.instance.savePreparationRezkaDiameter(enabled);
        if (mounted && _current) setState(() => _rezkaDiameterEnabled = enabled);
      } else {
        await MobileApi.instance.savePreparationRezkaApparatus(enabled);
        if (mounted && _current) setState(() => _rezkaApparatusEnabled = enabled);
      }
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
      await MobileApi.instance.savePreparationCppApparatus(enabled);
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
    required String label,
    required String unit,
    String? helperText,
    Color? fillColor,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      suffixText: unit,
      helperText: helperText,
      filled: true,
      fillColor: fillColor ?? scheme.surfaceContainerLow,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      errorMaxLines: 2,
    );
  }

  Widget _sectionCard(
    BuildContext context, {
    required List<Widget> children,
    EdgeInsetsGeometry padding = const EdgeInsets.all(12),
  }) {
    final scheme = Theme.of(context).colorScheme;
    return AppSegmentSurfaceCard(
      backgroundColor: scheme.surfaceContainerLowest,
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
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
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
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
    required String label,
    required String unit,
    required String value,
    required ValueChanged<String> onChanged,
    bool allowZero = false,
    String? helperText,
    Color? fillColor,
    String? Function(double)? validate,
  }) {
    return TextFormField(
      initialValue: value,
      enabled: !_saving,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: _fieldDecoration(
        context,
        label: label,
        unit: unit,
        helperText: helperText,
        fillColor: fillColor,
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

  Widget _buildRezkaFields() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, input) in [_largeRezka, _smallRezka].indexed) ...[
            if (index > 0) const SizedBox(height: 8),
            TextFormField(
              initialValue: input.width,
              enabled: !_saving,
              keyboardType: TextInputType.number,
              decoration: _fieldDecoration(
                context,
                label: '${input.label} maksimal kirish eni',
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
                    width <= (int.tryParse(_smallRezka.width.trim()) ?? 0)) {
                  return 'Kichik Rezka enidan katta bo‘lsin';
                }
                return null;
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _ruleFields(_WidthRule rule, int index) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: ObjectKey(rule),
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                '${index + 1}-oraliq',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontSize: 13,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Oraliqni olib tashlash',
                visualDensity: VisualDensity.compact,
                color: scheme.error,
                onPressed: _saving
                    ? null
                    : () => setState(() => _rules.remove(rule)),
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _numberField(
                        label: 'Dan',
                        unit: 'µm',
                        value: rule.from,
                        fillColor: scheme.surfaceContainerLowest,
                        onChanged: (value) => rule.from = value,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _numberField(
                        label: 'Gacha',
                        unit: 'µm',
                        value: rule.to,
                        fillColor: scheme.surfaceContainerLowest,
                        onChanged: (value) => rule.to = value,
                        validate: (value) => value < (_number(rule.from) ?? 0)
                            ? 'Boshlanishidan kichik'
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _numberField(
                  label: 'Qo‘shimcha en',
                  unit: 'mm',
                  value: rule.extra,
                  allowZero: true,
                  fillColor: scheme.surfaceContainerLowest,
                  onChanged: (value) => rule.extra = value,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      title: 'Apparat va ishchilar',
      subtitle: '',
      nativeTopBar: true,
      contentPadding: EdgeInsets.zero,
      drawer: PreparationDrawer(
        selectedRouteName: AppRoutes.preparationApparatusWorkers,
        workersEnabled: _workerRequired,
      ),
      bottom: const PreparationDock(),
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
                    onPressed: () =>
                        setState(() => _settingsLoad = _loadSettings()),
                    child: const Text('Sozlamalarni qayta yuklash'),
                  ),
                );
              }
              return _buildForm(context);
            },
          );
        },
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final divider = Divider(
      height: 1,
      indent: 14,
      endIndent: 14,
      color: scheme.outlineVariant.withValues(alpha: 0.6),
    );
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        8,
        6,
        8,
        MediaQuery.viewPaddingOf(context).bottom + 80,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionCard(
                  context,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  children: [
                    _sectionHeader(context, 'Apparat og‘zi eni'),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _numberField(
                            label: 'Eng kichik en',
                            unit: 'mm',
                            value: _mouthWidthMin,
                            onChanged: (value) => _mouthWidthMin = value,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _numberField(
                            label: 'Eng katta en',
                            unit: 'mm',
                            value: _mouthWidthMax,
                            onChanged: (value) => _mouthWidthMax = value,
                            validate: (value) =>
                                value < (_number(_mouthWidthMin) ?? 0)
                                    ? 'Eng kichik endan kam'
                                    : null,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _sectionCard(
                  context,
                  padding: EdgeInsets.zero,
                  children: [
                    _switchTile(
                      title: 'Rezka aparat',
                      value: _rezkaApparatusEnabled,
                      onChanged: _saving || _savingRezkaApparatus
                          ? null
                          : _setRezkaApparatus,
                    ),
                    if (_rezkaApparatusEnabled) ...[
                      divider,
                      _buildRezkaFields(),
                      divider,
                      _switchTile(
                        title: 'Rulon diametri (mm)',
                        subtitle:
                            'Katta va Kichik Rezkada har bir rulon uchun so‘raladi',
                        value: _rezkaDiameterEnabled,
                        onChanged: _saving || _savingRezkaApparatus
                            ? null
                            : (value) =>
                                _setRezkaApparatus(value, diameter: true),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                _sectionCard(
                  context,
                  padding: const EdgeInsets.only(bottom: 10),
                  children: [
                    _switchTile(
                      title: 'CPP apparat',
                      subtitle: 'Barchasi tabida birga bichish',
                      value: _cppApparatusEnabled,
                      onChanged: _savingCppApparatus ? null : _setCppApparatus,
                    ),
                    divider,
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                      child: _numberField(
                        label: 'Variant uchun maksimal metraj',
                        unit: 'm',
                        value: _variantLimit ?? '0',
                        allowZero: true,
                        helperText: 'Bitta reja uchun. 0 m da variant o‘chiq.',
                        onChanged: (value) => _variantLimit = value,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _sectionCard(
                  context,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                  children: [
                    _sectionHeader(context, 'Mikron bo‘yicha qo‘shimcha en'),
                    for (final (index, rule) in _rules.indexed)
                      _ruleFields(rule, index),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        onPressed: _saving
                            ? null
                            : () => setState(() => _rules.add(_WidthRule())),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Oraliq qo‘shish'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _sectionCard(
                  context,
                  padding: EdgeInsets.zero,
                  children: [
                    _switchTile(
                      title: 'Ishchi talab qilinadi',
                      value: _workerRequired,
                      onChanged: _savingWorkerRequirement
                          ? null
                          : _setWorkerRequirement,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed:
                      _saving || _savingRezkaApparatus ? null : _saveSettings,
                  child: const Text('Saqlash'),
                ),
              ],
            ),
          ),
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

  bool differsFrom(Map? saved) =>
      int.parse(width.trim()) != saved?['max_width_mm'];

  Map<String, Object?> toJson() => {
        'max_width_mm': int.parse(width.trim()),
      };
}

class _WidthRule {
  _WidthRule({this.from = '', this.to = '', this.extra = ''});

  String from;
  String to;
  String extra;
}
