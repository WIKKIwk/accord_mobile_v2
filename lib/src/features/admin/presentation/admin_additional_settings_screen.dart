import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import 'widgets/admin_app_update_settings_card.dart';
import 'widgets/admin_lamination_settings_card.dart';
import 'widgets/admin_qolip_start_settings_card.dart';
import '../../management/presentation/widgets/management_dock.dart';
import '../../management/presentation/widgets/management_shell.dart';
import '../../shared/models/app_models.dart';

class AdminAdditionalSettingsScreen extends StatefulWidget {
  const AdminAdditionalSettingsScreen({super.key});

  @override
  State<AdminAdditionalSettingsScreen> createState() =>
      _AdminAdditionalSettingsScreenState();
}

class _AdminAdditionalSettingsScreenState
    extends State<AdminAdditionalSettingsScreen> {
  Future<PaddonManagementSettings>? _future;
  bool _saving = false;
  bool get _rezkaMaster =>
      AppSession.instance.profile?.role == UserRole.rezkaMaster &&
      AppSession.instance.can('rezka.master.access');
  bool get _canManagePaddons =>
      AppSession.instance.workspaceProfile?.isAdminOrBrigader == true || _rezkaMaster;

  @override
  void initState() {
    super.initState();
    if (_canManagePaddons) _future = MobileApi.instance.paddonManagementSettings();
  }

  Future<void> _refresh() async {
    if (!_canManagePaddons || _saving) return;
    final future = MobileApi.instance.paddonManagementSettings();
    setState(() {
      _future = future;
    });
    try {
      await future;
    } catch (_) {/* The retry state displays failures. */}
  }

  Future<void> _setEnabled(bool enabled) async {
    if (_saving || !_canManagePaddons) return;
    final scope = currentSessionReadScope();
    if (enabled) {
      final confirmed = await showM3ConfirmDialog(
        context: context,
        title: context.l10n
            .productionText('paddon.management.free_movement.confirm'),
        message: context.l10n
            .productionText('paddon.management.free_movement.description'),
        cancelLabel: context.l10n.no,
        confirmLabel: context.l10n.yes,
        confirmButtonKey: const ValueKey('paddon-free-movement-confirm'),
        cancelButtonKey: const ValueKey('paddon-free-movement-cancel'),
      );
      if (confirmed != true ||
          !mounted ||
          !_canManagePaddons ||
          scope != currentSessionReadScope()) {
        return;
      }
    }
    await _saveSettings(freeMovementEnabled: enabled);
  }

  Future<void> _saveSettings({
    bool? freeMovementEnabled,
    bool? workerVisibilityEnabled,
  }) async {
    if (_saving || !_canManagePaddons) return;
    final scope = currentSessionReadScope();
    setState(() => _saving = true);
    try {
      final saved = await MobileApi.instance.updatePaddonManagementSettings(
        freeMovementEnabled: freeMovementEnabled,
        workerVisibilityEnabled: workerVisibilityEnabled,
      );
      if (!mounted || scope != currentSessionReadScope()) return;
      setState(() {
        _future = Future.value(saved);
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.settingsSaved)));
    } catch (_) {
      if (!mounted || scope != currentSessionReadScope()) return;
      final future = MobileApi.instance.paddonManagementSettings();
      setState(() {
        _future = future;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.l10n
              .productionText('paddon.management.settings.failed'))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ManagementShell(
        title: context.l10n.productionText('paddon.management.settings.title'),
        activeTab: _rezkaMaster ? null : ManagementDockTab.settings,
        operatorShell: _rezkaMaster,
        selectedRouteName: AppRoutes.adminAdditionalSettings,
        showPrimaryFab: false,
        actions: [
          IconButton(
              onPressed: _saving ? null : _refresh,
              icon: const Icon(Icons.refresh))
        ],
        child: !_canManagePaddons
            ? Center(
                child: Text(context.l10n.productionErrorMessage('forbidden')))
            : FutureBuilder<PaddonManagementSettings>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: AppLoadingIndicator());
                  }
                  if (snapshot.hasError) {
                    return AppRetryState(onRetry: _refresh);
                  }
                  return ListView(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 144),
                      children: [
                        if (!_rezkaMaster) const AdminAppUpdateSettingsCard(),
                        Card(
                            child: SwitchListTile(
                          key: const ValueKey('paddon-free-movement-switch'),
                          title: Text(context.l10n.productionText(
                              'paddon.management.free_movement.title')),
                          subtitle: Text(context.l10n.productionText(
                              'paddon.management.free_movement.description')),
                          value: snapshot.data?.freeMovementEnabled ?? false,
                          onChanged: _saving ? null : _setEnabled,
                        )),
                        Card(
                            child: SwitchListTile(
                          key:
                              const ValueKey('paddon-worker-visibility-switch'),
                          title: Text(context.l10n.productionText(
                              'paddon.management.worker_visibility.title')),
                          subtitle: Text(context.l10n.productionText(
                              'paddon.management.worker_visibility.description')),
                          value:
                              snapshot.data?.workerVisibilityEnabled ?? false,
                          onChanged: _saving
                              ? null
                              : (enabled) => _saveSettings(
                                  workerVisibilityEnabled: enabled),
                        )),
                        if (!_rezkaMaster) const AdminLaminationSettingsCard(),
                        if (!_rezkaMaster) const AdminQolipStartSettingsCard(),
                        if (_saving) const LinearProgressIndicator(),
                      ]);
                },
              ),
      );
}
