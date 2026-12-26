import '../../../core/widgets/navigation/native_back_button.dart';
import 'dart:async';
import 'dart:math' as math;

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/files/backup_file_saver.dart';
import '../../../core/formatters/date_time_formatters.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/server_endpoint_store.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback/spring_bottom_sheet.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../../core/widgets/pickers/server_endpoint_switcher_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../../management/presentation/widgets/management_shell.dart';
import '../../../core/localization/urdu_aware_text.dart';

part 'admin_server_monitor_screen__AdminServerMonitorScreenState_methods_01.dart';
part 'admin_server_monitor_screen__AdminServerMonitorScreenState_methods_02.dart';
part 'admin_server_monitor_screen__AdminServerMonitorScreenState_methods_03.dart';
part 'admin_server_monitor_screen_widgets_part_01.dart';
part 'admin_server_monitor_screen_declarations_part_02.dart';
part 'admin_server_monitor_screen_declarations_part_03.dart';
part 'admin_server_monitor_screen_widgets_part_04.dart';

class _AdminServerMonitorScreenState extends State<AdminServerMonitorScreen> {
  void _applyStateChange(void Function() update) => setState(update);

  AdminServerMonitorReport? _report;
  Object? _error;
  bool _loading = true;
  bool _liveConnected = false;
  DateTime? _lastUpdated;
  final List<int> _latencySamples = <int>[];
  StreamSubscription<AdminServerMonitorLiveEvent>? _liveSubscription;
  int _liveGeneration = 0;
  bool _startingBackup = false;
  String? _downloadingBackupId;
  double _downloadProgress = 0;
  bool _importingBackup = false;
  double _importProgress = 0;
  String? _pendingImportJobId;
  bool _switchingServer = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSnapshot());
    _startLiveStream();
  }

  @override
  void dispose() {
    _liveGeneration++;
    unawaited(_liveSubscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _goHomeOrPop();
        }
      },
      child: ManagementShell(
        leading: NativeBackButtonSlot(
          onPressed: _goHomeOrPop,
        ),
        title: context.l10n.adminText('server.title'),
        selectedRouteName: AppRoutes.adminServerMonitor,
        activeTab: null,
        child: _buildBody(context),
      ),
    );
  }
}
