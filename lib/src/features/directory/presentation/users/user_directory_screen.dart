import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../app/app_routes.dart';
import '../../data/user_directory_repository.dart';
import '../../logic/user_directory.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/session/session.dart';
import '../../../../core/session/session_read_scope.dart';
import '../../../../core/widgets/lists/m3_animated_list_entry.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../../core/widgets/shell/app_retry_state.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../shared/models/app_models.dart';
import '../../state/directory_role_store.dart';
import '../../state/user_directory_cache.dart';
import '../../../../core/widgets/forms/app_search_field.dart';
import '../../../management/presentation/widgets/management_dock.dart';
import '../../../management/presentation/widgets/management_navigation_drawer.dart';
import '../../../../core/navigation/drawer_navigation.dart';
import '../widgets/directory_role_filter.dart';
import '../../../shared/presentation/widgets/user_directory_list.dart';

part 'directory_actions.dart';
part 'directory_list.dart';

class UserDirectoryScreen extends StatefulWidget {
  const UserDirectoryScreen({super.key});

  @override
  State<UserDirectoryScreen> createState() => _UserDirectoryScreenState();
}

class _UserDirectoryScreenState extends State<UserDirectoryScreen> {
  void _applyStateChange(void Function() update) => setState(update);

  static const int _pageSize = 50;
  static const double _prefetchExtentAfterFactor = 2.5;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _usersScrollController = ScrollController();
  final List<AdminUserListEntry> _items = [];
  final List<AdminUserListEntry> _authoritativeItems = [];
  final Map<String, AdminUserListEntry> _exitingItems = {};
  final Set<String> _enteringItemKeys = {};
  final List<AdminWorker> _workers = [];
  final List<AdminRoleAssignment> _assignments = [];
  Timer? _searchDebounce;
  bool _initialLoading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _offset = 0;
  String _searchQuery = '';
  AdminUserKind? _selectedKind;
  bool _roleMenuOpen = false;
  Object? _loadError;
  int _requestGeneration = 0;
  int _listAnimationGeneration = 0;
  bool _animateNextListUpdate = false;

  bool _userManuallySelectedRole = false;

  bool get _admin => AppSession.instance.profile?.role == UserRole.admin;
  bool get _director => AppSession.instance.workspaceProfile?.role == UserRole.director;
  bool get _salesManager =>
      AppSession.instance.profile?.role == UserRole.salesManager;

  @override
  void initState() {
    super.initState();
    _selectedKind = _director ? AdminUserKind.worker : _salesManager
        ? AdminUserKind.customer
        : DirectoryRoleStore.instance.cachedRole;
    if (!_admin && (_selectedKind == AdminUserKind.director || _selectedKind == AdminUserKind.hr)) {
      _selectedKind = AdminUserKind.worker;
    }
    UserDirectoryCache.instance.addListener(_handleUsersChanged);
    _bootstrap();
    unawaited(_restoreSavedRolePreference());
  }

  @override
  void dispose() {
    UserDirectoryCache.instance.removeListener(_handleUsersChanged);
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _usersScrollController.dispose();
    super.dispose();
  }

  String _authoritativeQuery = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppShell(
      animateOnEnter: false,
      drawer: ManagementNavigationDrawer(
        selectedIndex: 1,
        selectedRouteName: AppRoutes.adminSuppliers,
        onNavigate: _openDrawerRoute,
      ),
      title: '',
      subtitle: '',
      nativeTopBar: true,
      automaticallyImplyNativeLeading: false,
      profileActionListenable: _searchFocusNode,
      showProfileActionResolver: () => !_searchFocusNode.hasFocus,
      titleWidget: AppSearchField(
        fallbackRoute: AppSession.instance.homeRoute,
        pageTitle: _director ? 'Xodimlar' : null,
        controller: _searchController,
        focusNode: _searchFocusNode,
        hintText: l10n.adminText('users.search'),
        onChanged: _onSearchChanged,
        onClear: () {
          _searchController.clear();
          _onSearchChanged('');
        },
      ),
      contentPadding: EdgeInsets.zero,
      bottom: const ManagementDock(activeTab: ManagementDockTab.user),
      child: Column(
        children: [
          if (!_salesManager) DirectoryRoleFilter(
            staffOnly: _director,
            includeDirector: _admin,
            selectedKind: _selectedKind,
            expanded: _roleMenuOpen,
            onToggle: () => setState(() => _roleMenuOpen = !_roleMenuOpen),
            onSelect: _selectKind,
          ),
          Expanded(child: _buildUserList(_selectedKind)),
        ],
      ),
    );
  }
}
