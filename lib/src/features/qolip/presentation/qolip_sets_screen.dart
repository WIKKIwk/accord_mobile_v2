import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback/spring_bottom_sheet.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../../core/widgets/forms/app_search_field.dart';
import '../../../core/widgets/navigation/fab_action_menu.dart';
import '../../shared/models/app_models.dart';
import '../state/qolip_data_revision.dart';
import 'qolip_color_picker.dart';
import 'qolip_home_screen.dart' show showQolipSetCreateSheet;
import 'qolip_management_dialogs.dart';
import 'qolip_set_name_dialog.dart';
import 'qolip_products_screen.dart' show QolipCodeRow;
import 'widgets/qolip_dock.dart';
import 'widgets/qolip_navigation_drawer.dart';

class QolipSetsScreen extends StatefulWidget {
  const QolipSetsScreen({super.key});
  @override
  State<QolipSetsScreen> createState() => _QolipSetsScreenState();
}

class _QolipSetsScreenState extends State<QolipSetsScreen> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  late Future<List<QolipManagedSet>> _future;
  String? _expanded;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    QolipStorageWatch.instance.addListener(_refreshAvailability);
    _future = MobileApi.instance.qolipManagedSets();
  }

  @override
  void dispose() {
    QolipStorageWatch.instance.removeListener(_refreshAvailability);
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _refreshAvailability() {
    setState(() {
      _future = MobileApi.instance.qolipManagedSets();
    });
  }

  Future<void> _reload() async {
    final future = MobileApi.instance.qolipManagedSets();
    setState(() {
      _future = future;
    });
    await future;
  }

  void _openFabAction() {
    if (_saving) return;
    _focus.unfocus();
    showDockActionMenu(context, actions: [
      FabMenuAction(
        title: context.l10n.qolipManagementText('create'),
        icon: Icons.add_rounded,
        onTap: () => unawaited(_create()),
      ),
    ]);
  }

  Future<void> _create() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final created = await showQolipSetCreateSheet(context);
      if (!mounted || created == null) return;
      setState(() {
        _search.clear();
        _expanded = created.set.id;
      });
      QolipDataRevision.notifyLocationsChanged();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.l10n.qolipManagementText('created',
              values: {'code': created.set.id}))));
      await _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(qolipErrorMessage(error, l10n: context.l10n))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _add(QolipManagedSet entry) async {
    final used =
        entry.set.members.map((m) => qolipPantonNumber(m.qolipColor)).toSet();
    final available = List.generate(qolipPantonMaxNumber, (i) => i + 1)
        .where((i) => !used.contains(i))
        .firstOrNull;
    final saved = await showQolipMoldAddDialog(
      context,
      scope:
          '${entry.set.id}\n${context.l10n.qolipManagementText('set_scope')}',
      initialSize: entry.set.members.firstOrNull?.qolipSize ?? 0,
      availablePantonNumber: available,
      onSave: (draft) async {
        await MobileApi.instance.qolipEditSet(current: entry, add: [draft]);
      },
    );
    if (!mounted) return;
    if (saved == true) QolipDataRevision.notifyLocationsChanged();
    // Also refresh after a rejected stale fingerprint.
    await _reload();
  }

  Future<void> _actions(QolipManagedSet entry) async {
    if (_saving) return;
    _focus.unfocus();
    final action = await showSpringBottomSheet<String>(
      context: context,
      builder: (_) => AppActionSheet<String>(
        title: entry.displayName,
        subtitle: entry.name.isEmpty ? null : entry.set.id,
        actions: [
          AppActionSheetAction(
            title: context.l10n.qolipManagementText('rename'),
            icon: Icons.edit_outlined,
            value: 'rename',
          ),
        ],
      ),
    );
    if (!mounted || action != 'rename' || _saving) return;
    setState(() => _saving = true);
    try {
      final saved = await showDialog<QolipManagedSet>(
        context: context,
        barrierDismissible: false,
        builder: (_) => QolipSetNameDialog(entry: entry),
      );
      if (!mounted || saved == null) return;
      if (entry.set.supportsRecipe) {
        QolipDataRevision.notifyLocationsChanged();
        await _reload();
        return;
      }
      final sets = await _future;
      if (!mounted) return;
      setState(() {
        _future = Future.value([
          for (final set in sets)
            if (set.set.id == saved.set.id) saved else set,
        ]);
      });
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.qolipManagementText('renamed'))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _remove(QolipManagedSet entry, QolipProduct mold) async {
    final l10n = context.l10n;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.qolipManagementText('delete_title')),
        content: Text([
          l10n.qolipManagementText('delete_body',
              values: {'code': mold.qolipCode}),
          if (entry.set.members.length == 1)
            l10n.qolipManagementText('delete_last'),
        ].join('\n\n')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.qolipText('action.cancel'))),
          FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.qolipText('action.delete'))),
        ],
      ),
    );
    if (!mounted || accepted != true) return;
    setState(() => _saving = true);
    try {
      await MobileApi.instance
          .qolipEditSet(current: entry, remove: [mold.qolipCode]);
      QolipDataRevision.notifyLocationsChanged();
      if (mounted) await _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(qolipErrorMessage(error, l10n: l10n))));
        await _reload();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _navigate(String route) {
    if (route != AppRoutes.qolipSets) {
      Navigator.of(context).pushReplacementNamed(route);
    }
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.l10n.adminText('detail.code_copied'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppShell(
      title: '',
      subtitle: '',
      nativeTopBar: true,
      automaticallyImplyNativeLeading: false,
      profileActionListenable: _focus,
      showProfileActionResolver: () => !_focus.hasFocus,
      titleWidget: AppSearchField(
        controller: _search,
        focusNode: _focus,
        hintText: l10n.qolipManagementText('search'),
        onChanged: (_) => setState(() {}),
        onClear: () => setState(_search.clear),
        onBackWithContext: (context) =>
            AppShellDrawerScope.maybeOf(context)?.openDrawer(),
        leadingIcon: Icons.menu_rounded,
        leadingTooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
      ),
      drawer: QolipNavigationDrawer(
          selectedIndex: 9,
          selectedRouteName: AppRoutes.qolipSets,
          onNavigate: _navigate),
      bottom: ValueListenableBuilder<bool>(
        valueListenable: dockActionMenuOpen,
        builder: (context, menuOpen, _) => QolipDock(
          activeTab: null,
          showPrimaryFab: !menuOpen,
          onPrimaryFabTap: _openFabAction,
        ),
      ),
      contentPadding: EdgeInsets.zero,
      child: ColoredBox(
        color: AppTheme.shellStart(context),
        child: FutureBuilder<List<QolipManagedSet>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: AppLoadingIndicator());
            }
            if (snapshot.hasError) return AppRetryState(onRetry: _reload);
            final query = _search.text.trim().toLowerCase();
            final entries = (snapshot.data ?? const <QolipManagedSet>[])
                .where((entry) =>
                    entry.set.members.isNotEmpty &&
                    [
                      entry.name,
                      entry.set.id,
                      ...entry.set.productLabels,
                      ...entry.set.members.map((m) => m.qolipCode)
                    ].any((value) => value.toLowerCase().contains(query)))
                .toList();
            return RefreshIndicator(
              onRefresh: _reload,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                    4, 4, 4, MediaQuery.viewPaddingOf(context).bottom + 112),
                itemCount: entries.isEmpty ? 1 : entries.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: M3SegmentedListGeometry.gap),
                itemBuilder: (context, index) {
                  if (entries.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                          child: Text(l10n.qolipManagementText('empty'))),
                    );
                  }
                  final entry = entries[index];
                  final members = entry.set.members;
                  final loans = members.where((m) => m.mold.onLoan).length;
                  final stocked = members.where((m) => m.mold.inStock).length;
                  final expanded = _expanded == entry.set.id;
                  final slot =
                      M3SegmentedListGeometry.standaloneListSlotForIndex(
                          index, entries.length);
                  final radius = M3SegmentedListGeometry.borderRadius(
                      slot, M3SegmentedListGeometry.cornerRadiusForSlot(slot));
                  return Material(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: radius,
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListTile(
                          key: ValueKey('qolip-set-${entry.set.id}'),
                          leading: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .secondaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.layers_outlined,
                                size: 22,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSecondaryContainer),
                          ),
                          title: Text(entry.displayName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.5)),
                          subtitle: Text([
                            if (entry.name.isNotEmpty) entry.set.id,
                            l10n.qolipText('products.mold_count',
                                values: {'count': entry.set.members.length}),
                            if (loans > 0)
                              '${l10n.qolipStorageText('on_loan')} $loans/${members.length}',
                            if (stocked > 0)
                              '${l10n.qolipManagementText('in_stock')} $stocked/${members.length}',
                            if (entry.set.unavailableReason.isNotEmpty &&
                                !(loans > 0 &&
                                    entry.set.unavailableReason ==
                                        'qolip_in_use'))
                              l10n.qolipAvailabilityText(
                                  entry.set.unavailableReason),
                          ].join(' · ')),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: () => _copy(entry.set.id),
                                tooltip: l10n.qolipManagementText('copy_code'),
                                icon: const Icon(Icons.copy_outlined, size: 18),
                              ),
                              Icon(expanded
                                  ? Icons.expand_less
                                  : Icons.expand_more),
                            ],
                          ),
                          onTap: _saving
                              ? null
                              : () => setState(() =>
                                  _expanded = expanded ? null : entry.set.id),
                          onLongPress: _saving ? null : () => _actions(entry),
                        ),
                        if (expanded)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Divider(height: 1),
                                const SizedBox(height: 12),
                                Text(
                                    l10n.qolipManagementText('linked', values: {
                                      'count': entry.set.productLabels.length
                                    }),
                                    style:
                                        Theme.of(context).textTheme.labelLarge),
                                if (entry.set.productLabels.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                        entry.set.productLabels.join(', '),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall),
                                  ),
                                const SizedBox(height: 12),
                                for (final mold in entry.set.members)
                                  QolipCodeRow(
                                    product: mold,
                                    selectionMode: false,
                                    selected: false,
                                    onTap: () => _copy(mold.qolipCode),
                                    onCodeTap: () => _copy(mold.qolipCode),
                                    onLongPress: null,
                                    onEdit: () {},
                                    trailing: IconButton(
                                      tooltip: l10n.qolipText('action.delete'),
                                      onPressed: _saving ||
                                              mold.isInUse ||
                                              mold.mold.reason.isNotEmpty
                                          ? null
                                          : () => _remove(entry, mold),
                                      icon: const Icon(
                                          Icons.delete_outline_rounded),
                                    ),
                                  ),
                                const SizedBox(height: 8),
                                FilledButton.tonalIcon(
                                  onPressed: _saving ? null : () => _add(entry),
                                  icon: const Icon(Icons.add),
                                  label: Text(l10n.qolipManagementText('add')),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
