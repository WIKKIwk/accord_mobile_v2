import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/buttons/app_action_button_styles.dart';
import '../../../core/widgets/navigation/surface_tab_bar.dart';
import '../logic/report_condition.dart';
import 'widgets/report_filter_sheet.dart';
import 'widgets/report_period_picker.dart';
import 'widgets/management_shell.dart';

class ProductionReportScreen extends StatelessWidget {
  const ProductionReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ManagementShell(
      title: l10n.reportTitle,
      selectedRouteName: AppRoutes.adminReport,
      activeTab: null,
      showPrimaryFab: false,
      child: DefaultTabController(
        length: 1,
        child: Builder(
          builder: (context) => Column(
            children: [
              SurfaceTabBar(
                controller: DefaultTabController.of(context),
                tabs: [Tab(text: l10n.adminText('production.orders'))],
              ),
              Expanded(
                  child:
                      _OrdersReport(key: ValueKey(currentSessionReadScope()))),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrdersReport extends StatefulWidget {
  const _OrdersReport({super.key});

  @override
  State<_OrdersReport> createState() => _OrdersReportState();
}

class _OrdersReportState extends State<_OrdersReport> {
  ReportPeriod _period = todayReportPeriod();
  List<ReportCondition> _conditions = [];

  Future<void> _edit() async {
    final scope = currentSessionReadScope();
    final result = await showModalBottomSheet<List<ReportCondition>>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => ReportFilterSheet(conditions: _conditions),
    );
    if (!mounted || result == null || scope != currentSessionReadScope()) {
      return;
    }
    setState(() => _conditions = result);
  }

  String _summary(ReportCondition condition) {
    final text = context.l10n.reportText;
    return [
      if (condition.family != null) text(condition.family!),
      if (condition.machines.isNotEmpty) condition.machines.values.join(', '),
      if (condition.workers.isNotEmpty) condition.workers.values.join(', '),
      if (condition.statuses.isNotEmpty)
        condition.statuses.map((s) => text(s.name)).join(', '),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final filter = l10n.reportText('filter');
    return Material(
        type: MaterialType.transparency,
        child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
            children: [
              Row(children: [
                Expanded(
                    child: ReportPeriodPicker(
                        value: _period,
                        onChanged: (value) => setState(() => _period = value))),
                FilledButton.tonalIcon(
                  style:
                      appCompactActionButtonStyle(Theme.of(context).textTheme),
                  onPressed: _edit,
                  icon: const Icon(Icons.tune_rounded),
                  label: Text(_conditions.isEmpty
                      ? filter
                      : '$filter (${_conditions.length})'),
                ),
              ]),
              for (final condition in _conditions)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: condition == _conditions.first
                      ? null
                      : Text(l10n.reportText('and')),
                  title: Text(_summary(condition)),
                  onTap: _edit,
                  trailing: IconButton(
                    tooltip:
                        MaterialLocalizations.of(context).deleteButtonTooltip,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () =>
                        setState(() => _conditions.remove(condition)),
                  ),
                ),
              const Divider(),
              Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 56, horizontal: 12),
                child: Text(l10n.reportEmpty,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium),
              ),
            ]));
  }
}
