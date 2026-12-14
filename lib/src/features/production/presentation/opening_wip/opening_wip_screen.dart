import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../app/app_routes.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/formatters/date_time_formatters.dart';
import '../../../../core/formatters/quantity_formatters.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/display/detail_info_row.dart';
import '../../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../../core/widgets/feedback/rps_qr_reprint_sheet.dart';
import '../../../../core/widgets/filters/expandable_filter_chip.dart';
import '../../../../core/widgets/lists/empty_list_card.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../../core/widgets/pickers/m3_picker_sheet.dart';
import '../../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../../core/widgets/shell/app_retry_state.dart';
import '../../../../core/widgets/shell/app_shell.dart' show AppRefreshIndicator;
import '../../../management/presentation/widgets/management_dock.dart';
import '../../../management/presentation/widgets/management_shell.dart';
import '../../../shared/models/wip_batch_status.dart';
import '../../../shared/models/app_models.dart';
import '../../../shared/presentation/widgets/wip_status_chip.dart';
import '../../../shared/presentation/progress_printer_picker.dart';
import '../../data/opening_wip_print.dart';
import '../../data/opening_wip_repository.dart';
import '../../logic/canonical_apparatus_display.dart';
import '../../logic/opening_wip.dart';
import '../../logic/order_search.dart';
import '../../logic/production_map_chain.dart';
import '../../models/production_map_models.dart';
import '../widgets/opened_order_list.dart';

part 'opening_wip_wizard.dart';
part 'batch_list.dart';
part 'batch_labels.dart';

class OpeningWipScreen extends StatefulWidget {
  const OpeningWipScreen({
    super.key,
    this.progressDriverUrlPicker,
  });
  final Future<String?> Function(BuildContext context)? progressDriverUrlPicker;

  @override
  State<OpeningWipScreen> createState() => _OpeningWipScreenState();
}

class _OpeningWipScreenState extends State<OpeningWipScreen> {
  late Future<OpeningWipPageData> _future;
  int _listRefreshToken = 0;

  @override
  void initState() {
    super.initState();
    _future = loadOpeningWipPage();
  }

  Future<void> _reload() async {
    final nextFuture = loadOpeningWipPage();
    setState(() => _future = nextFuture);
    await nextFuture;
  }

  void _handleCreated() {
    if (!mounted) return;
    setState(() => _listRefreshToken++);
  }

  @override
  Widget build(BuildContext context) {
    return ManagementShell(
      title: context.l10n.adminText('production.opening_wip.title'),
      selectedRouteName: AppRoutes.adminOpeningWip,
      activeTab: ManagementDockTab.home,
      bottomDockFadeStrength: null,
      child: ColoredBox(
        color: AppTheme.shellStart(context),
        child: FutureBuilder<OpeningWipPageData>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done &&
                !snapshot.hasData) {
              return const Center(child: AppLoadingIndicator());
            }
            if (snapshot.hasError) {
              return AppRetryState(onRetry: _reload);
            }
            final data = snapshot.data!;
            return DefaultTabController(
              length: 2,
              child: Column(
                children: [
                  Material(
                    color: Theme.of(context).colorScheme.surfaceContainer,
                    child: const TabBar(
                      tabs: [
                        Tab(height: 38, text: 'Opening WIP'),
                        Tab(height: 38, text: 'WIP list'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _OpeningWipWizard(
                          orders: data.orders,
                          apparatusCatalog: data.apparatus,
                          queueSnapshot: data.queueSnapshot,
                          progressDriverUrlPicker:
                              widget.progressDriverUrlPicker,
                          onCreated: _handleCreated,
                        ),
                        _OpeningWipListTab(
                          orders: data.orders,
                          apparatusCatalog: data.apparatus,
                          refreshToken: _listRefreshToken,
                          progressDriverUrlPicker:
                              widget.progressDriverUrlPicker,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
