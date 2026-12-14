import '../../../../core/formatters/name_initials.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/timers/retry_after_countdown.dart';
import '../../../../core/widgets/forms/inline_phone_field.dart';
import '../../../../core/widgets/buttons/app_action_button_styles.dart';
import '../../../../core/widgets/display/app_detail_field.dart';
import '../../../../core/widgets/shell/app_retry_state.dart';
import '../../../../core/widgets/pickers/searchable_selection_sheet.dart';
import '../../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../../core/widgets/lists/app_segment_surface_card.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../shared/presentation/widgets/profile_controls_toggle.dart';
import '../../logic/assignment_scope.dart';
import '../../../shared/models/app_models.dart';
import '../../../shared/presentation/widgets/access_code_field.dart';
import '../../../shared/presentation/widgets/profile_info_chip.dart';
import '../../../chat/models/chat_models.dart';
import '../../../chat/presentation/widgets/chat_profile_action_button.dart';
import 'dart:async';

import '../widgets/apparatus_assignment_card.dart';
import '../../../management/presentation/widgets/management_dock.dart';
import '../../../shared/presentation/widgets/profile_header.dart';
import '../widgets/warehouse_assignment_editor.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

part 'party_actions.dart';
part 'party_profile.dart';
part 'party_detail_card.dart';
part 'party_panel.dart';
part 'party_item_sheets.dart';

const double _customerDetailPanelGap = 4;
const double _customerDetailButtonRadius = 14;

typedef MaterialItemGroupsUpdater = Future<AdminCustomerDetail> Function({
  required String ref,
  required List<String> assignedItemGroups,
});

class PartyDetailScreen extends StatefulWidget {
  const PartyDetailScreen({
    super.key,
    required this.partyRef,
    this.detailLoader,
    this.title = 'Profil',
    this.profileSubtitle = 'Haridor profili',
    this.emptyName = 'Customer',
    this.namelessLabel = 'Nomsiz haridor',
    this.customerManagementEnabled = false,
    this.itemManagementEnabled = true,
    this.removeEnabled = true,
    this.isMaterialTaminotchi = false,
    this.chatTarget,
    this.phoneUpdater,
    this.codeRegenerator,
    this.materialItemGroupsLoader,
    this.materialItemGroupsUpdater,
    this.materialWarehousesLoader,
    this.materialWarehouseAssigner,
    this.materialWarehouseUnassigner,
  });

  const PartyDetailScreen.customer({
    Key? key,
    required String partyRef,
    required bool canManage,
    String? title,
    ChatDirectoryEntry? chatTarget,
  }) : this(
          key: key,
          partyRef: partyRef,
          title: title ?? 'Customer',
          customerManagementEnabled: canManage,
          itemManagementEnabled: canManage,
          removeEnabled: canManage,
          chatTarget: chatTarget,
        );

  PartyDetailScreen.materialSupplier({
    Key? key,
    required String partyRef,
    required bool canManage,
    String? title,
    ChatDirectoryEntry? chatTarget,
  }) : this(
          key: key,
          partyRef: partyRef,
          title: title ?? 'Material taminotchisi',
          profileSubtitle: 'Material ta’minotchisi profili',
          emptyName: 'Material taminotchisi',
          namelessLabel: 'Nomsiz material ta’minotchisi',
          customerManagementEnabled: canManage,
          itemManagementEnabled: false,
          removeEnabled: false,
          isMaterialTaminotchi: true,
          chatTarget: chatTarget,
          detailLoader: MobileApi.instance.adminMaterialTaminotchiDetail,
          phoneUpdater: MobileApi.instance.adminUpdateMaterialTaminotchiPhone,
          codeRegenerator: MobileApi.instance.adminRegenerateMaterialTaminotchiCode,
        );

  final String partyRef;
  final Future<AdminCustomerDetail> Function(String ref)? detailLoader;
  final String title;
  final String profileSubtitle;
  final String emptyName;
  final String namelessLabel;
  final bool customerManagementEnabled;
  final bool itemManagementEnabled;
  final bool removeEnabled;
  final bool isMaterialTaminotchi;
  final ChatDirectoryEntry? chatTarget;
  final Future<AdminCustomerDetail> Function({
    required String ref,
    required String phone,
  })? phoneUpdater;
  final Future<AdminCustomerDetail> Function(String ref)? codeRegenerator;
  final Future<List<String>> Function()? materialItemGroupsLoader;
  final MaterialItemGroupsUpdater? materialItemGroupsUpdater;
  final Future<List<AdminWarehouse>> Function()? materialWarehousesLoader;
  final WarehouseEditorAssigner? materialWarehouseAssigner;
  final WarehouseEditorUnassigner? materialWarehouseUnassigner;

  @override
  State<PartyDetailScreen> createState() => _PartyDetailScreenState();
}

class _PartyDetailScreenState extends State<PartyDetailScreen> {
  void _applyStateChange(void Function() update) => setState(update);

  AdminCustomerDetail? _detail;
  Object? _loadError;
  bool _loading = true;
  bool _savingPhone = false;
  bool _regeneratingCode = false;
  bool _removing = false;
  bool _addingItem = false;
  bool _editingMaterialItemGroups = false;
  bool _adminPanelExpanded = false;
  String? _removingItemCode;
  bool _changed = false;
  late final RetryAfterCountdown _retryAfter;
  int get _retryAfterSec => _retryAfter.seconds;

  @override
  void initState() {
    super.initState();
    _retryAfter = RetryAfterCountdown(onChanged: _refreshRetryAfter);
    unawaited(_reload());
  }

  @override
  void dispose() {
    _retryAfter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final screenTitle = widget.title == 'Profil'
        ? l10n.adminText('profile.title')
        : widget.title;
    final profileSubtitle = widget.profileSubtitle == 'Haridor profili'
        ? l10n.adminText('detail.customer_profile')
        : widget.profileSubtitle;
    final namelessLabel = widget.namelessLabel == 'Nomsiz haridor'
        ? l10n.adminText('detail.nameless_customer')
        : widget.namelessLabel;
    final AdminCustomerDetail detail = _detail ??
        AdminCustomerDetail(
          ref: widget.partyRef,
          name: _loading
              ? l10n.adminText('detail.loading')
              : widget.emptyName == 'Customer'
                  ? l10n.adminText('detail.customer')
                  : widget.emptyName,
          phone: _loading
              ? l10n.adminText('detail.loading')
              : l10n.adminText('profile.entered'),
          avatarUrl: '',
          code: _loading
              ? l10n.adminText('detail.loading')
              : l10n.adminText('profile.not_generated'),
          codeLocked: false,
          codeRetryAfterSec: _retryAfterSec,
          assignedItems: const [],
        );
    final materialWarehouseEditor =
        widget.isMaterialTaminotchi && _detail != null
            ? WarehouseAssignmentEditor(
                assignedWarehouses: detail.assignedWarehouses,
                principalRole: UserRole.materialTaminotchi,
                principalRef: detail.ref,
                displayName: detail.name,
                reloadAssignedWarehouses: () async =>
                    (await _loadDetail()).assignedWarehouses,
                onChanged: (warehouses) {
                  _changed = true;
                  if (mounted) {
                    setState(() {
                      _detail = _detail?.copyWith(
                        assignedWarehouses: warehouses,
                      );
                    });
                  }
                },
                assignedMessage: l10n.adminText(
                  'detail.material_scope_message',
                ),
                chipKeyPrefix: 'admin-material-detail-warehouse-',
                addButtonKey: 'admin-material-detail-add-warehouse',
                warehousesLoader: widget.materialWarehousesLoader,
                warehouseAssigner: widget.materialWarehouseAssigner,
                warehouseUnassigner: widget.materialWarehouseUnassigner,
                buttonRadius: _customerDetailButtonRadius,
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
        title: screenTitle,
        subtitle: '',
        nativeTopBar: true,
        nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
        contentPadding: EdgeInsets.zero,
        bottom: const ManagementDock(activeTab: ManagementDockTab.user),
        child: ListView(
          key: const ValueKey('admin-customer-detail-scroll'),
          padding: const EdgeInsets.fromLTRB(
            _customerDetailPanelGap,
            _customerDetailPanelGap,
            _customerDetailPanelGap,
            116,
          ),
          children: [
            AppSegmentSurfaceCard(
              padding: EdgeInsets.zero,
              child: _PartyDetailCard(
                detail: detail,
                refreshAvatarUrl: () async => (await _loadDetail()).avatarUrl,
                statusLabel: _loading
                    ? l10n.adminText('detail.loading')
                    : _loadError != null
                        ? l10n.adminText('detail.error')
                        : _detail == null
                            ? l10n.adminText('detail.empty')
                            : l10n.adminText('detail.ready'),
                profileSubtitle: profileSubtitle,
                namelessLabel: namelessLabel,
                customerManagementEnabled: widget.customerManagementEnabled,
                itemManagementEnabled: widget.itemManagementEnabled,
                removeEnabled: widget.removeEnabled,
                isMaterialTaminotchi: widget.isMaterialTaminotchi,
                chatTarget: widget.chatTarget,
                warehouseEditor: materialWarehouseEditor,
                expanded:
                    widget.customerManagementEnabled && _adminPanelExpanded,
                savingPhone: _savingPhone,
                regeneratingCode: _regeneratingCode,
                removing: _removing,
                addingItem: _addingItem,
                editingMaterialItemGroups: _editingMaterialItemGroups,
                removingItemCode: _removingItemCode,
                onExpandedChanged: (expanded) {
                  setState(() => _adminPanelExpanded = expanded);
                },
                onSavePhone: _savePhone,
                onAddItem: _addItem,
                onRemoveItem: _removeItem,
                onEditMaterialItemGroups: _editMaterialItemGroups,
                onRegenerateCode: _regenerateCode,
                onCopyCode: _copyCode,
                onRemove: _removeCustomer,
              ),
            ),
            if (widget.customerManagementEnabled) ...[
              const SizedBox(height: 12),
              ApparatusAssignmentCard(
                customerRef: widget.partyRef,
                materialTaminotchi: widget.isMaterialTaminotchi,
                onChanged: () => _changed = true,
              ),
            ],
            if (_loadError != null) ...[
              const SizedBox(height: 12),
              AppRetryState(onRetry: _reload, padding: EdgeInsets.zero),
            ],
          ],
        ),
      ),
    );
  }
}
