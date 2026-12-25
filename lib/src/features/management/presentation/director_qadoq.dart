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
import 'widgets/director_dock.dart';

/// One speculative read for the Director menu. It never activates the workspace.
class QadoqPreload {
  QadoqPreload() {
    _result = _fetch();
  }

  final _scope = currentSessionReadScope();
  final _revision = AppSession.instance.revision.value;
  final _age = Stopwatch()..start();
  late final Future<SessionProfile?> _result;

  Future<SessionProfile?> _fetch() async {
    try {
      return await MobileApi.instance.qadoqWorkspace(_scope);
    } catch (_) {
      // Let an explicit visit make a fresh request after a failed preload.
      return null;
    }
  }

  Future<SessionProfile?> read(String scope) async {
    if (_scope != scope ||
        _revision != AppSession.instance.revision.value ||
        _age.elapsed > const Duration(seconds: 30)) {
      return null;
    }
    final profile = await _result;
    return AppSession.instance.revision.value == _revision ? profile : null;
  }
}

class DirectorQadoqScreen extends StatefulWidget {
  const DirectorQadoqScreen({super.key, this.preload});

  final QadoqPreload? preload;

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
    _load(widget.preload);
  }

  Future<void> _load([QadoqPreload? preload]) async {
    if (failed) setState(() => failed = false);
    try {
      final ready = await preload?.read(scope);
      if (closed || !mounted || scope != currentSessionReadScope()) return;
      final result = ready ?? await MobileApi.instance.qadoqWorkspace(scope);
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
                bottom: const DirectorDock(),
                child: Center(
                  child: failed
                      ? AppRetryState(
                          onRetry: _load, message: 'Qadoq bo‘limi ochilmadi')
                      : const AppLoadingIndicator(),
                ),
              ),
      );
}
