import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/session/session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms/forms.dart';
import '../../../core/widgets/navigation/app_navigation_bar.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../models/admin_item_group_tree_entry.dart';
import '../../shared/models/app_models.dart';
import '../../../core/widgets/pickers/m3_picker_sheet.dart';
import '../../../core/widgets/forms/app_search_field.dart';
import '../../../core/widgets/filters/expandable_filter_chip.dart';
import '../../../core/widgets/navigation/fab_action_menu.dart';
import '../../management/presentation/widgets/management_dock.dart';
import '../../shared/presentation/widgets/order_image_thumb.dart';
import '../../../core/widgets/cards/summary_card.dart';
import '../../../core/widgets/feedback/top_notice.dart';
import '../../directory/presentation/create/user_create_screen.dart';
import 'dart:async';
import 'package:flutter/material.dart';

part 'admin_item_create_screen__AdminItemCreateScreenState_methods_01.dart';
part 'admin_item_create_screen_widgets_part_01.dart';
part 'admin_item_create_screen_models_part_02.dart';
part 'admin_item_create_screen_declarations_part_03.dart';

const double _itemCreateCardRadius = 18;
const double _itemCreateFieldRadius = 18;

class _AdminItemCreateScreenState extends State<AdminItemCreateScreen> {
  void _applyStateChange(void Function() update) => setState(update);

  final TextEditingController code = TextEditingController();
  final TextEditingController name = TextEditingController();
  final TextEditingController itemGroup = TextEditingController();
  final TextEditingController uom = TextEditingController();
  final TextEditingController _itemsSearchController = TextEditingController();
  final FocusNode _itemsSearchFocusNode = FocusNode();
  final GlobalKey<_AdminItemsListTabState> _itemsListTabKey =
      GlobalKey<_AdminItemsListTabState>();
  late final Future<List<String>> itemGroupsFuture;
  late final Future<List<String>> itemUomsFuture;
  List<AdminItemGroupTreeEntry> _itemGroupTree = const [];
  CustomerDirectoryEntry? selectedCustomer;
  bool saving = false;

  bool get _salesManager =>
      AppSession.instance.profile?.role == UserRole.salesManager;

  @override
  void initState() {
    super.initState();
    _itemsSearchFocusNode.addListener(_handleItemsSearchFocus);
    itemGroup.text = widget.initialItemGroup.trim();
    itemGroupsFuture = _loadItemGroups();
    itemUomsFuture = _loadItemUoms();
    if (widget.openCreateDialog) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_openItemCreateDialog());
        }
      });
    }
  }

  @override
  void dispose() {
    _itemsSearchFocusNode.removeListener(_handleItemsSearchFocus);
    _itemsSearchFocusNode.dispose();
    _itemsSearchController.dispose();
    code.dispose();
    name.dispose();
    itemGroup.dispose();
    uom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final itemsState = _itemsListTabKey.currentState;
    final selectedCount = itemsState?.selectedCount ?? 0;
    return AppShell(
      title: '',
      subtitle: '',
      nativeTopBar: true,
      automaticallyImplyNativeLeading: false,
      nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
      profileActionListenable: _itemsSearchFocusNode,
      showProfileActionResolver: () => !_itemsSearchFocusNode.hasFocus,
      titleWidget: AppSearchField(
        fallbackRoute: AppRoutes.adminHome,
        controller: _itemsSearchController,
        focusNode: _itemsSearchFocusNode,
        hintText: context.l10n.adminText('item.search'),
        onChanged: (value) =>
            _itemsListTabKey.currentState?.notifySearchChanged(value),
        onClear: () {
          _itemsSearchController.clear();
          _itemsListTabKey.currentState?.notifySearchChanged('');
        },
        searchCloseKey: const ValueKey('admin-item-search-close'),
      ),
      bottom: ManagementDock(
        activeTab: ManagementDockTab.settings,
        primaryAction: selectedCount == 0
            ? null
            : SizedBox(
                height: appNavigationBarPrimaryButtonSize,
                child: FloatingActionButton.extended(
                  key: const ValueKey('admin-items-move-fab'),
                  onPressed:
                      itemsState!.moving ? null : itemsState.moveSelected,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      appNavigationBarPrimaryButtonBorderRadius,
                    ),
                  ),
                  icon: itemsState.submittingMove
                      ? const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.drive_file_move_outlined),
                  label: Text(
                    '${context.l10n.adminText('bulk_move.action')} ($selectedCount)',
                  ),
                ),
              ),
        primaryFabActions: [
          FabMenuAction(
            title: context.l10n.adminText('item.add_title'),
            icon: Icons.inventory_2_outlined,
            onTap: _openItemCreateDialog,
          ),
        ],
      ),
      contentPadding: EdgeInsets.zero,
      child: AdminItemsListTab(
        key: _itemsListTabKey,
        searchController: _itemsSearchController,
        embeddedSearchInAppBar: true,
        itemGroupsFuture: itemGroupsFuture,
        onSelectionChanged: () => setState(() {}),
        loadItemsPage: ({
          required query,
          required group,
          required limit,
          required offset,
        }) =>
            MobileApi.instance.adminItemsPage(
          query: query,
          group: group,
          limit: limit,
          offset: offset,
          includeImages: !_salesManager,
        ),
      ),
    );
  }
}
