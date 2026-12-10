import 'dart:async';

import 'package:flutter/material.dart';

import '../../admin/presentation/raw_material_scan_dialog.dart';
import '../../../app/app_router.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../logic/preparation_cutting.dart'
    show preparationApparatusWidthsMm, preparationVariantLimit;
import 'preparation_navigation.dart';
import 'preparation_rezka_layout_dialog.dart';

typedef _RezkaMachine = ({String id, String name, int? maxWidth});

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
  bool _rezkaApparatusEnabled = false;
  bool _saving = false;
  bool _savingWorkerRequirement = false;
  bool _savingRezkaApparatus = false;
  Map<String, dynamic>? _rezkaSetup;
  List<_RezkaMachine>? _rezkaMachines;
  bool _loadingRezkaMachines = false;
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
      _rezkaApparatusEnabled = settings['rezka_apparatus_enabled'] == true;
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
    if (_rezkaApparatusEnabled) unawaited(_loadRezkaMachines());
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
        (_rezkaApparatusEnabled && _rezkaMachines == null) ||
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

  Future<void> _setRezkaApparatus(bool enabled) async {
    if (!_current || _saving || _savingRezkaApparatus) return;
    setState(() => _savingRezkaApparatus = true);
    try {
      await MobileApi.instance.savePreparationRezkaApparatus(enabled);
      if (mounted && _current) {
        setState(() => _rezkaApparatusEnabled = enabled);
        if (enabled) unawaited(_loadRezkaMachines());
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

  Future<void> _loadRezkaMachines() async {
    if (!_current || _loadingRezkaMachines || _rezkaMachines != null) return;
    setState(() => _loadingRezkaMachines = true);
    try {
      final machines = await MobileApi.instance.preparationRezkaMachines();
      if (mounted && _current) setState(() => _rezkaMachines = machines);
    } catch (error) {
      if (mounted && _current) {
        _notify(error is MobileApiException
            ? error.message
            : 'Rezka apparatlarini yuklab bo‘lmadi');
      }
    } finally {
      if (mounted) setState(() => _loadingRezkaMachines = false);
    }
  }

  Future<void> _confirmLegacyLayout() async {
    if (!_current || _saving || _savingRezkaApparatus) return;
    setState(() => _savingRezkaApparatus = true);
    try {
      final scanned = await showRawMaterialScanDialog(context);
      if (scanned == null || !mounted || !_current) return;
      final barcode = rawMaterialBarcodeFromQr(scanned);
      if (barcode.isEmpty) return;
      final api = MobileApi.instance;
      final layout = await api.preparationLegacyRezkaLayout(barcode);
      if (!mounted || !_current) return;
      final lanes = await pickPreparationRezkaLaneOrder(context, [
        for (final order in layout.orders)
          for (var i = 0; i < order.lanes; i++)
            (orderId: order.id, label: order.label, width: order.width),
      ]);
      if (lanes == null || !mounted || !_current) return;
      await api.confirmPreparationLegacyRezkaLayout(
        barcode: barcode,
        revision: layout.revision,
        lanes: lanes,
      );
      if (mounted && _current) _notify('Rulonning Rezka sxemasi saqlandi');
    } catch (error) {
      if (mounted && _current) {
        _notify(error is MobileApiException
            ? error.message
            : 'Rulon sxemasini tasdiqlab bo‘lmadi');
      }
    } finally {
      if (mounted) setState(() => _savingRezkaApparatus = false);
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

  Widget _numberField({
    required String label,
    required String unit,
    required String value,
    required ValueChanged<String> onChanged,
    bool allowZero = false,
    String? helperText,
    String? Function(double)? validate,
  }) {
    return TextFormField(
      initialValue: value,
      enabled: !_saving,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        suffixText: unit,
        helperText: helperText,
        border: const OutlineInputBorder(),
        errorMaxLines: 2,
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
    final machines = _rezkaMachines;
    if (machines == null) {
      return _loadingRezkaMachines
          ? const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: AppLoadingIndicator()),
            )
          : TextButton(
              onPressed: _loadRezkaMachines,
              child: const Text('Rezka apparatlarini qayta yuklash'),
            );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final input in [_largeRezka, _smallRezka]) ...[
          DropdownButtonFormField<String>(
            initialValue: machines.any((m) => m.id == input.apparatusId)
                ? input.apparatusId
                : null,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: input.label,
              border: const OutlineInputBorder(),
            ),
            items: [
              for (final machine in machines)
                DropdownMenuItem(value: machine.id, child: Text(machine.name)),
            ],
            onChanged: _saving ? null : (id) => input.apparatusId = id,
            validator: (id) => id == null
                ? 'Apparatni tanlang'
                : _largeRezka.apparatusId == _smallRezka.apparatusId
                    ? 'Apparatlar har xil bo‘lishi kerak'
                    : null,
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: input.width,
            enabled: !_saving,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: '${input.label} maksimal kirish eni',
              suffixText: 'mm',
              border: const OutlineInputBorder(),
              errorMaxLines: 2,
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
              final limit = machines
                  .where((machine) => machine.id == input.apparatusId)
                  .firstOrNull
                  ?.maxWidth;
              if (limit != null && width > limit) {
                return 'Apparat limiti $limit mm';
              }
              if (input == _largeRezka &&
                  width <= (int.tryParse(_smallRezka.width.trim()) ?? 0)) {
                return 'Kichik Rezka enidan katta bo‘lsin';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _ruleFields(_WidthRule rule) {
    return Card(
      key: ObjectKey(rule),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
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
                    onChanged: (value) => rule.from = value,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _numberField(
                    label: 'Gacha',
                    unit: 'µm',
                    value: rule.to,
                    onChanged: (value) => rule.to = value,
                    validate: (value) => value < (_number(rule.from) ?? 0)
                        ? 'Boshlanishidan kichik'
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _numberField(
                    label: 'Qo‘shimcha en',
                    unit: 'mm',
                    value: rule.extra,
                    allowZero: true,
                    onChanged: (value) => rule.extra = value,
                  ),
                ),
                IconButton(
                  tooltip: 'Oraliqni olib tashlash',
                  onPressed: _saving
                      ? null
                      : () => setState(() => _rules.remove(rule)),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ],
        ),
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
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.viewPaddingOf(context).bottom + 80,
      ),
      child: Center(
        child: SizedBox(
          width: 520,
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Apparat og‘zi eni',
                    style: Theme.of(context).textTheme.titleMedium),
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
                    const SizedBox(width: 8),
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
                Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Rezka aparat'),
                    value: _rezkaApparatusEnabled,
                    onChanged: _saving || _savingRezkaApparatus
                        ? null
                        : _setRezkaApparatus,
                  ),
                ),
                if (_rezkaApparatusEnabled) _buildRezkaFields(),
                const SizedBox(height: 16),
                _numberField(
                  label: 'Variant uchun maksimal metraj',
                  unit: 'm',
                  value: _variantLimit ?? '0',
                  allowZero: true,
                  helperText: 'Bitta reja uchun. 0 m da variant o‘chiq.',
                  onChanged: (value) => _variantLimit = value,
                ),
                const SizedBox(height: 16),
                Text('Mikron bo‘yicha qo‘shimcha en',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                for (final rule in _rules) _ruleFields(rule),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _saving
                        ? null
                        : () => setState(() => _rules.add(_WidthRule())),
                    icon: const Icon(Icons.add),
                    label: const Text('Oraliq qo‘shish'),
                  ),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ishchi talab qilinadi'),
                    value: _workerRequired,
                    onChanged:
                        _savingWorkerRequirement ? null : _setWorkerRequirement,
                  ),
                ),
                if (_rezkaApparatusEnabled && _rezkaSetup != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed:
                          _savingRezkaApparatus ? null : _confirmLegacyLayout,
                      child: const Text(
                          'Eski rulonning Rezka sxemasini tasdiqlash'),
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saving ||
                          _savingRezkaApparatus ||
                          (_rezkaApparatusEnabled && _rezkaMachines == null)
                      ? null
                      : _saveSettings,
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
  String? apparatusId;
  String width;

  void load(Map? saved) {
    apparatusId = saved?['apparatus_id'] as String?;
    width = saved?['max_width_mm']?.toString() ?? defaultWidth;
  }

  bool differsFrom(Map? saved) =>
      apparatusId != saved?['apparatus_id'] ||
      int.parse(width.trim()) != saved?['max_width_mm'];

  Map<String, Object?> toJson() => {
        'apparatus_id': apparatusId,
        'max_width_mm': int.parse(width.trim()),
      };
}

class _WidthRule {
  _WidthRule({this.from = '', this.to = '', this.extra = ''});

  String from;
  String to;
  String extra;
}
