import 'package:flutter/material.dart';

import '../../../../core/widgets/cards/switch_settings_card.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/session/session.dart';
import '../../../../core/session/session_read_scope.dart';

class AdminLaminationSettingsCard extends StatefulWidget {
  const AdminLaminationSettingsCard({super.key});

  @override
  State<AdminLaminationSettingsCard> createState() =>
      _AdminLaminationSettingsCardState();
}

class _AdminLaminationSettingsCardState
    extends State<AdminLaminationSettingsCard> {
  AdminLaminationLabelSettings? _settings;
  bool _busy = true;
  bool _loadFailed = false;

  bool get _isAdmin => AppSession.instance.profile?.isAdminOrBrigader == true;
  String _text(String key) =>
      context.l10n.productionText('lamination.settings.$key');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_isAdmin) return;
    final scope = currentSessionReadScope();
    setState(() {
      _busy = true;
      _loadFailed = false;
    });
    try {
      final saved = await MobileApi.instance.laminationLabelSettings();
      if (!mounted || scope != currentSessionReadScope()) return;
      setState(() => _settings = saved);
    } catch (_) {
      if (!mounted || scope != currentSessionReadScope()) return;
      setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save({bool? wip, bool? film}) async {
    if (_busy || !_isAdmin) return;
    final scope = currentSessionReadScope();
    setState(() => _busy = true);
    try {
      final saved = await MobileApi.instance.setLaminationLabelSettings(
          printWipRemainderLabels: wip, printFilmRemainderLabels: film);
      if (!mounted || scope != currentSessionReadScope()) return;
      setState(() => _settings = saved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.settingsSaved)),
      );
    } catch (_) {
      if (!mounted || scope != currentSessionReadScope()) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_text('save_failed'))),
      );
      await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAdmin) return const SizedBox.shrink();
    return SwitchSettingsCard(
      busy: _busy,
      error: _loadFailed ? _text('load_failed') : null,
      onRetry: _load,
      settings: [
        SwitchSetting(
          key: const ValueKey('lamination-wip-label-switch'),
          title: _text('wip_label'),
          subtitle: _text('label_description'),
          value: _settings?.printWipRemainderLabels,
          initialValue: true,
          onChanged: (value) => _save(wip: value),
        ),
        SwitchSetting(
          key: const ValueKey('lamination-film-label-switch'),
          title: _text('film_label'),
          subtitle: _text('label_description'),
          value: _settings?.printFilmRemainderLabels,
          initialValue: true,
          onChanged: (value) => _save(film: value),
        ),
      ],
    );
  }
}
