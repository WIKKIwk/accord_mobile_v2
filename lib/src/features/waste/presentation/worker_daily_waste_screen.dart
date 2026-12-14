import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/widgets/lists/app_segment_surface_card.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../../core/navigation/drawer_navigation.dart';
import '../../aparatchi/presentation/widgets/aparatchi_dock.dart';
import '../../aparatchi/presentation/widgets/aparatchi_navigation_drawer.dart';
import '../../preparation/presentation/preparation_navigation.dart';
import '../../shared/models/app_models.dart';

class WorkerDailyWasteScreen extends StatefulWidget {
  const WorkerDailyWasteScreen({super.key});

  @override
  State<WorkerDailyWasteScreen> createState() => _WorkerDailyWasteScreenState();
}

class _WorkerDailyWasteScreenState extends State<WorkerDailyWasteScreen> {
  static const _tashkentOffset = Duration(hours: 5);
  final _scope = currentSessionReadScope();
  late var _date = _today();
  late var _report = _load();

  DateTime _today() =>
      DateUtils.dateOnly(DateTime.now().toUtc().add(_tashkentOffset));

  Future<WorkerDailyWaste> _load() => MobileApi.instance
      .workerDailyWaste(DateFormat('yyyy-MM-dd', 'en').format(_date));

  Future<void> _reload() async {
    setState(() => _report = _load());
    // The builder handles request errors and displays the retry action.
    await _report.then<void>((_) {}, onError: (Object _) {});
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: _today(),
    );
    if (!mounted ||
        selected == null ||
        selected == _date ||
        _scope != currentSessionReadScope()) {
      return;
    }
    _date = selected;
    await _reload();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppSession.instance.revision,
        builder: (context, _) {
          if (_scope != currentSessionReadScope()) {
            return const SizedBox.shrink();
          }
          final preparation =
              AppSession.instance.profile?.role == UserRole.tayyorlovIshchisi;
          return AppShell(
            title: 'Kunlik chiqindi',
            subtitle: '',
            nativeTopBar: true,
            drawer: preparation
                ? const PreparationWorkerDrawer(
                    tab: PreparationWorkerTab.dailyWaste)
                : AparatchiNavigationDrawer(
                    selectedIndex: 0,
                    selectedRouteName: AppRoutes.workerDailyWaste,
                    onNavigate: (route) =>
                        DrawerNavigation.openRoute(context, route),
                  ),
            bottom: preparation
                ? const PreparationWorkerDock(
                    tab: PreparationWorkerTab.dailyWaste)
                : const AparatchiDock(activeTab: null),
            child: Column(
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.today_outlined),
                    label: Text(DateFormat('dd.MM.yyyy', 'en').format(_date)),
                  ),
                ),
                Expanded(
                  child: FutureBuilder<WorkerDailyWaste>(
                    future: _report,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: AppLoadingIndicator());
                      }
                      if (snapshot.hasError) {
                        return AppRetryState(onRetry: _reload);
                      }
                      return _reportList(context, snapshot.requireData);
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );

  Widget _reportList(BuildContext context, WorkerDailyWaste report) {
    final text = Theme.of(context).textTheme;
    final isMetres = report.unit == 'm';
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          AppSegmentSurfaceCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(isMetres ? 'Jami astatka' : 'Jami chiqindi'),
              trailing: Text(_quantity(report.total, report.unit),
                  style: text.titleLarge),
            ),
          ),
          const SizedBox(height: 8),
          if (report.entries.isEmpty)
            Center(
                child: Text(isMetres
                    ? 'Astatka qaydlari yo‘q'
                    : 'Chiqindi qaydlari yo‘q')),
          for (final entry in report.entries)
            ListTile(
              title: Text(entry.reference ?? entry.detail ?? entry.reason),
              subtitle: Text([
                DateFormat('HH:mm', 'en')
                    .format(entry.recordedAt.add(_tashkentOffset)),
                if (entry.reference != null && entry.detail != null)
                  entry.detail!,
                if (entry.reference != null || entry.detail != null)
                  entry.reason,
              ].join(' · ')),
              trailing: Text(_quantity(entry.quantity, report.unit),
                  style: text.labelLarge),
            ),
        ],
      ),
    );
  }

  String _quantity(double value, String unit) =>
      '${formatQuantity(value, decimalPlaces: 3, trimTrailingZeros: true)} $unit';
}
