import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/feedback/dialog_title_row.dart';
import '../../aparatchi/presentation/widgets/aparatchi_dock.dart';
import '../../aparatchi/presentation/widgets/aparatchi_navigation_drawer.dart';
import '../../preparation/models/preparation_models.dart'
    show PreparationWorkerApparatus, newPreparationRequestId;
import '../../preparation/presentation/preparation_navigation.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms/icon_picker_field.dart';
import '../../../core/widgets/forms/forms.dart';
import '../../../core/widgets/lists/expandable_summary_card.dart';
import '../../../core/widgets/lists/lists.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../shared/models/app_models.dart';
import '../../../core/widgets/pickers/m3_picker_sheet.dart';
import '../../directory/presentation/worker/worker_detail_screen.dart';
import '../../production/logic/canonical_apparatus_display.dart';
import '../../directory/presentation/widgets/apparatus_scope_picker.dart';
import '../../../core/widgets/navigation/fab_action_menu.dart';
import '../../management/presentation/widgets/management_dock.dart';
import '../../management/presentation/widgets/management_navigation_drawer.dart';
import '../../../core/navigation/drawer_navigation.dart';
import '../../../core/widgets/navigation/surface_tab_bar.dart';
import '../../../core/widgets/feedback/app_dialog_action_row.dart';
import '../../../core/widgets/feedback/top_notice.dart';

part 'admin_worker_settings_screen__AdminWorkerSettingsScreenState_methods_01.dart';
part 'admin_worker_settings_screen__AdminWorkerSettingsScreenState_methods_02.dart';
part 'admin_worker_settings_screen_helpers_part_01.dart';
part 'admin_worker_settings_screen_widgets_part_02.dart';
part 'admin_worker_settings_screen_models_part_03.dart';
part 'admin_worker_settings_screen_widgets_part_04.dart';
part 'admin_worker_settings_screen_widgets_part_05.dart';
part 'admin_worker_settings_screen_widgets_part_06.dart';
part 'admin_preparation_teams_tab.dart';

const List<String> adminWorkerLevels = [
  'Brigader',
  ..._preparationWorkerLevels,
];

const _preparationWorkerLevels = [
  'Master',
  '1 - darajali',
  '2 - darajali',
  '3 - darajali',
];

const Map<String, String> adminWorkerStartDayLabels = {
  'monday': 'Dushanba',
  'tuesday': 'Seshanba',
  'wednesday': 'Chorshanba',
  'thursday': 'Payshanba',
  'friday': 'Juma',
  'saturday': 'Shanba',
  'sunday': 'Yakshanba',
};

const double _workerSettingsPanelGap = 4;

class _AdminWorkerSettingsScreenState extends State<AdminWorkerSettingsScreen>
    with SingleTickerProviderStateMixin {
  void _applyStateChange(void Function() update) => setState(update);

  late Future<_WorkerSettingsData> _future;
  late TabController _tabController;
  bool get _rezkaMaster =>
      AppSession.instance.profile?.role == UserRole.rezkaMaster;
  final _sessionScope = currentSessionReadScope();
  bool get _currentPreparationSession =>
      _sessionScope == currentSessionReadScope();
  late final bool _showPreparationTeams = !widget.preparation &&
      AppSession.instance.profile?.role == UserRole.admin;

  int _workersVersion = 0;
  int _groupsVersion = 0;
  String? _selectedWorkerId;
  String? _deactivatingWorkerId;
  final Set<String> _savingApparatusWorkerIds = <String>{};

  @override
  void initState() {
    super.initState();
    _tabController =
        TabController(length: _showPreparationTeams ? 3 : 2, vsync: this);
    _future = _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.preparation) {
      return AppShell(
        drawer: const PreparationDrawer(
          selectedRouteName: AppRoutes.preparationWorkers,
        ),
        title: context.l10n.adminText('worker.tabs_workers'),
        subtitle: '',
        nativeTopBar: true,
        nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
        bottom: ValueListenableBuilder<int>(
          valueListenable: AppSession.instance.revision,
          builder: (context, _, __) => FutureBuilder<_WorkerSettingsData>(
            future: _future,
            builder: (context, snapshot) => PreparationDock(
              selectedRouteName: AppRoutes.preparationWorkers,
              primaryFabActions: _currentPreparationSession &&
                      snapshot.connectionState == ConnectionState.done &&
                      snapshot.hasData
                  ? [
                      FabMenuAction(
                        title: context.l10n.adminText('worker.add'),
                        icon: Icons.person_add_alt_1_rounded,
                        onTap: _openWorkerCreateDialog,
                      ),
                    ]
                  : null,
            ),
          ),
        ),
        contentPadding: EdgeInsets.zero,
        child: ListenableBuilder(
          listenable: AppSession.instance.revision,
          builder: (context, _) => _currentPreparationSession
              ? _buildWorkersTab()
              : const SizedBox.shrink(),
        ),
      );
    }
    if (_rezkaMaster) {
      return AppShell(
        drawer: AparatchiNavigationDrawer(
          selectedIndex: -1,
          selectedRouteName: AppRoutes.adminWorkerSettings,
          onNavigate: _openDrawerRoute,
        ),
        title: context.l10n.adminText('worker.title'),
        subtitle: '',
        nativeTopBar: true,
        nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
        bottom: const AparatchiDock(activeTab: null, showPrimaryFab: false),
        contentPadding: EdgeInsets.zero,
        child: _buildWorkersTab(),
      );
    }
    return AppShell(
      drawer: ManagementNavigationDrawer(
        selectedIndex: 1,
        selectedRouteName: AppRoutes.adminWorkerSettings,
        onNavigate: _openDrawerRoute,
      ),
      title: context.l10n.adminText('worker.title'),
      subtitle: '',
      nativeTopBar: true,
      nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
      bottom: ListenableBuilder(
        listenable: _tabController,
        builder: (context, _) => ManagementDock(
          showPrimaryFab: _tabController.index != 2,
          activeTab: null,
          primaryFabActions: [
            FabMenuAction(
              title: context.l10n.adminText('worker.add'),
              icon: Icons.person_add_alt_1_rounded,
              onTap: _openWorkerCreateDialog,
            ),
            FabMenuAction(
              title: context.l10n.adminText('worker.group_add'),
              icon: Icons.groups_2_outlined,
              onTap: _openWorkerGroupCreateDialog,
            ),
          ],
        ),
      ),
      contentPadding: EdgeInsets.zero,
      child: Column(
        children: [
          SurfaceTabBar(
            controller: _tabController,
            tabs: [
              Tab(
                height: 38,
                text: context.l10n.adminText('worker.tabs_workers'),
              ),
              Tab(
                height: 38,
                text: context.l10n.adminText('worker.tabs_groups'),
              ),
              if (_showPreparationTeams)
                Tab(
                    height: 38,
                    text: context.l10n.adminText('worker.preparation_teams')),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildWorkersTab(),
                _WorkerGroupsTab(
                  workersVersion: _workersVersion,
                  groupsVersion: _groupsVersion,
                ),
                if (_showPreparationTeams) const _AdminPreparationTeamsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
