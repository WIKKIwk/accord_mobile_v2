import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../app/app_routes.dart';
import '../../../../core/formatters/name_initials.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/session/session.dart';
import '../../../../core/session/session_read_scope.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/timers/retry_after_countdown.dart';
import '../../../../core/widgets/forms/inline_phone_field.dart';
import '../../../../core/widgets/buttons/app_action_button_styles.dart';
import '../../../../core/widgets/lists/app_segment_surface_card.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../shared/presentation/widgets/profile_controls_toggle.dart';
import '../../logic/assignment_scope.dart';
import '../../../shared/models/app_models.dart';
import '../../../shared/presentation/widgets/access_code_field.dart';
import '../../../shared/presentation/widgets/profile_info_chip.dart';
import '../../../chat/models/chat_models.dart';
import '../../../chat/presentation/widgets/chat_profile_action_button.dart';
import '../../../preparation/models/preparation_models.dart';
import '../../../preparation/presentation/preparation_navigation.dart';
import '../widgets/preparation_responsibility_editor.dart';
import '../../../production/logic/canonical_apparatus_display.dart';
import '../../../management/presentation/widgets/management_dock.dart';
import '../../../shared/presentation/widgets/profile_header.dart';
import '../widgets/warehouse_assignment_editor.dart';
import '../../../../core/localization/urdu_aware_text.dart';

part 'worker_actions.dart';
part 'worker_profile.dart';
part 'preparation_worker_access.dart';
part 'worker_panel.dart';

const double _workerDetailPanelGap = 4;
const double _workerDetailFieldRadius = 14;

class _WorkerDetailScreenState extends State<WorkerDetailScreen> {
  void _applyStateChange(void Function() update) => setState(update);

  AdminWorkerDetail? _detail;
  AdminWorkerProfileDetail? _profileDetail;
  List<AdminApparatus> _apparatus = const <AdminApparatus>[];
  Object? _profileDetailError;
  Object? _loadError;
  bool _loading = true;
  bool _profileLoading = false;
  bool _savingPhone = false;
  bool _regeneratingCode = false;
  bool _adminPanelExpanded = false;
  bool _changed = false;
  final _sessionScope = currentSessionReadScope();
  bool? _preparationLoginEnabled;
  bool get _current => mounted &&
      (!widget.preparation || _sessionScope == currentSessionReadScope());
  bool get _showActivity => !widget.preparation && !_isSystemUser;
  List<String> _assignedWarehouses = const <String>[];
  List<PreparationResponsibility> _assignedResponsibilities =
      const <PreparationResponsibility>[];
  late final RetryAfterCountdown _retryAfter;
  int get _retryAfterSec => _retryAfter.seconds;

  String get _workerId => widget.entry.id.trim();
  bool get _isQolipchi =>
      widget.entry.kind == AdminUserKind.qolipchi ||
      widget.entry.principalRole == UserRole.qolipchi;
  bool get _isSystemUser =>
      widget.entry.kind == AdminUserKind.qolipchi ||
      widget.entry.kind == AdminUserKind.boyoqchi ||
      widget.entry.kind == AdminUserKind.tayyorlovMasteri ||
      widget.entry.kind == AdminUserKind.homashyoRezkachi ||
      widget.entry.kind == AdminUserKind.hr ||
      widget.entry.kind == AdminUserKind.director ||
      widget.entry.kind == AdminUserKind.salesManager ||
      widget.entry.kind == AdminUserKind.brigader ||
      widget.entry.kind == AdminUserKind.rezkaMaster ||
      widget.entry.kind == AdminUserKind.metalayzer ||
      widget.entry.kind == AdminUserKind.chiqindiQabulchi;
  bool get _isWasteReceiver =>
      widget.entry.kind == AdminUserKind.chiqindiQabulchi ||
      widget.entry.principalRole == UserRole.chiqindiQabulchi;
  bool get _warehouseManagementEnabled =>
      (_isQolipchi ||
          widget.entry.kind == AdminUserKind.tayyorlovMasteri ||
          widget.entry.kind == AdminUserKind.homashyoRezkachi ||
          widget.entry.kind == AdminUserKind.metalayzer ||
          _isWasteReceiver) &&
      !widget.readOnly;
  bool get _isTayyorlovMasteri =>
      widget.entry.kind == AdminUserKind.tayyorlovMasteri ||
      widget.entry.principalRole == UserRole.tayyorlovMasteri;
  bool get _responsibilityManagementEnabled =>
      _isTayyorlovMasteri && !widget.readOnly;
  UserRole get _warehousePrincipalRole {
    if (_isWasteReceiver) return UserRole.chiqindiQabulchi;
    return switch (widget.entry.kind) {
      AdminUserKind.metalayzer => UserRole.metalayzer,
      AdminUserKind.homashyoRezkachi => UserRole.homashyoRezkachi,
      _ => _isQolipchi ? UserRole.qolipchi : UserRole.tayyorlovMasteri,
    };
  }

  @override
  void initState() {
    super.initState();
    _retryAfter = RetryAfterCountdown(onChanged: _refreshRetryAfter);
    if (widget.preparation) {
      AppSession.instance.revision.addListener(_preparationSessionChanged);
    }
    unawaited(_reload());
  }

  @override
  void dispose() {
    if (widget.preparation) {
      AppSession.instance.revision.removeListener(_preparationSessionChanged);
    }
    _retryAfter.dispose();
    super.dispose();
  }

  void _preparationSessionChanged() {
    if (_current) return;
    setState(() {
      _detail = null;
      _preparationLoginEnabled = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!_current) return const SizedBox.shrink();
    final detail = _detail ??
        AdminWorkerDetail(
          id: _workerId,
          name: widget.entry.name,
          phone:
              _loading ? l10n.adminText('detail.loading') : widget.entry.phone,
          avatarUrl: '',
          level: widget.entry.roleLabel,
          code: _loading ? l10n.adminText('detail.loading') : '',
          codeLocked: false,
          codeRetryAfterSec: _retryAfterSec,
        );
    final warehouseEditor = _warehouseManagementEnabled
        ? WarehouseAssignmentEditor(
            assignedWarehouses: _assignedWarehouses,
            principalRole: _warehousePrincipalRole,
            principalRef: _workerId,
            displayName: detail.name,
            reloadAssignedWarehouses: _loadAssignedWarehouses,
            onChanged: (warehouses) {
              _changed = true;
              if (mounted) {
                setState(() => _assignedWarehouses = warehouses);
              }
            },
            assignedMessage: l10n.adminText('detail.warehouse_scope'),
            chipKeyPrefix: 'admin-qolipchi-detail-warehouse-',
            addButtonKey: 'admin-qolipchi-detail-add-warehouse',
            warehousesLoader: widget.warehousesLoader,
            warehouseAssigner: widget.warehouseAssigner,
            warehouseUnassigner: widget.warehouseUnassigner,
            buttonRadius: _workerDetailFieldRadius,
          )
        : null;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          return;
        }
        Navigator.of(context).pop(_changed);
      },
      child: AppShell(
        title: l10n.adminText('profile.title'),
        subtitle: '',
        nativeTopBar: true,
        nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
        contentPadding: EdgeInsets.zero,
        bottom: widget.preparation
            ? const PreparationDock(
                selectedRouteName: AppRoutes.preparationWorkers,
                showPrimaryFab: false,
              )
            : const ManagementDock(activeTab: ManagementDockTab.user),
        child: ColoredBox(
          color: AppTheme.shellStart(context),
          child: ListView(
            key: const ValueKey('admin-worker-detail-scroll'),
            padding: const EdgeInsets.fromLTRB(
              _workerDetailPanelGap,
              _workerDetailPanelGap,
              _workerDetailPanelGap,
              116,
            ),
            children: [
              AppSegmentSurfaceCard(
                padding: EdgeInsets.zero,
                child: _WorkerProfileExpandableCard(
                  detail: detail,
                  refreshAvatarUrl: widget.preparation
                      ? null
                      : () async => (await _loadDetail()).avatarUrl,
                  readOnly: widget.readOnly ||
                      (widget.preparation && _preparationLoginEnabled == null),
                  chatTarget: widget.chatTarget,
                  warehouseManagementEnabled: _warehouseManagementEnabled,
                  assignedWarehouses: _assignedWarehouses,
                  warehouseEditor: warehouseEditor,
                  statusLabel: _loading
                      ? l10n.adminText('detail.loading')
                      : _loadError != null
                          ? l10n.adminText('detail.error')
                          : l10n.adminText('detail.ready'),
                  expanded: _adminPanelExpanded,
                  savingPhone: _savingPhone,
                  regeneratingCode: _regeneratingCode,
                  onExpandedChanged: (expanded) {
                    setState(() => _adminPanelExpanded = expanded);
                  },
                  onSavePhone: _savePhone,
                  onRegenerateCode: _regenerateCode,
                  onCopyCode: _copyCode,
                  preparationLoginEnabled: _preparationLoginEnabled,
                  onDisablePreparationLogin: _disablePreparationLogin,
                ),
              ),
              if (_isTayyorlovMasteri && !widget.readOnly) ...[
                const SizedBox(height: 12),
                AppSegmentSurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: _responsibilityManagementEnabled
                      ? PreparationResponsibilityEditor(
                          assigned: _assignedResponsibilities,
                          principalRef: _workerId,
                          displayName: detail.name,
                          reloadAssigned: _loadAssignedResponsibilities,
                          onChanged: (items) {
                            _changed = true;
                            if (mounted) {
                              setState(() => _assignedResponsibilities = items);
                            }
                          },
                          buttonRadius: _workerDetailFieldRadius,
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            UrduAwareText(
                              'Javobgar homashyolar',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final item in _assignedResponsibilities)
                                  Chip(
                                    key: ValueKey(
                                        'admin-prep-resp-read-${item.materialId}'),
                                    avatar: const Icon(
                                        Icons.inventory_2_outlined,
                                        size: 17),
                                    label: Text(item.materialName.isEmpty
                                        ? item.materialId
                                        : item.materialName),
                                  ),
                                if (_assignedResponsibilities.isEmpty)
                                  const UrduAwareText(
                                      'Hech qanday homashyo biriktirilmagan.'),
                              ],
                            ),
                          ],
                        ),
                ),
              ],
              if (_showActivity) ...[
                const SizedBox(height: 12),
                _WorkerAssignmentSummaryCard(
                  detail: _profileDetail,
                  apparatus: _apparatus,
                  loading: _profileLoading,
                  error: _profileDetailError,
                  onRetry: _reloadProfileDetail,
                ),
              ],
              if (_showActivity && (!widget.readOnly || AppSession.instance.profile?.role == UserRole.director)) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  style: appOutlinedActionButtonStyle(
                    borderRadius: _workerDetailFieldRadius,
                  ),
                  onPressed: () => Navigator.of(context).pushNamed(
                    AppRoutes.adminWorkerProfileDetail,
                    arguments: widget.entry,
                  ),
                  child: Text(l10n.adminText('detail.worker_activity')),
                ),
              ],
              if (_loadError != null) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  style: appOutlinedActionButtonStyle(
                    borderRadius: _workerDetailFieldRadius,
                  ),
                  onPressed: _reload,
                  child: Text(l10n.adminText('detail.reload')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
