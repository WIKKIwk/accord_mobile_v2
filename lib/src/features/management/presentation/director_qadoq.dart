import 'package:flutter/widgets.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../shared/models/app_models.dart';
import 'management_home_screen.dart';

class DirectorQadoqScreen extends StatefulWidget {
  const DirectorQadoqScreen({super.key});

  @override
  State<DirectorQadoqScreen> createState() => _DirectorQadoqScreenState();
}

class _DirectorQadoqScreenState extends State<DirectorQadoqScreen> {
  final session = AppSession.instance;
  final scope = currentSessionReadScope();
  SessionProfile? view;
  bool failed = false;
  bool closed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (failed) setState(() => failed = false);
    try {
      final result = await MobileApi.instance.qadoqWorkspace(scope);
      if (closed || !mounted || scope != currentSessionReadScope()) return;
      session.enterQadoq(result);
      setState(() => view = result);
    } catch (_) {
      if (mounted && !closed) setState(() => failed = true);
    }
  }

  void _leave() {
    closed = true;
    if (view case final active?) session.leaveQadoq(active);
  }

  @override
  void dispose() {
    _leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        onPopInvokedWithResult: (popped, _) {
          if (popped) _leave();
        },
        child: view != null && session.inQadoq
            ? const ManagementHomeScreen()
            : AppShell(
                title: 'Qadoq',
                subtitle: '',
                backFallbackRoute: AppRoutes.directorHome,
                child: Center(
                  child: failed
                      ? AppRetryState(
                          onRetry: _load, message: 'Qadoq bo‘limi ochilmadi')
                      : const AppLoadingIndicator(),
                ),
              ),
      );
}
