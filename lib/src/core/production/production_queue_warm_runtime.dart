import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../../features/production/state/sequence_warm_store.dart';
import '../../features/shared/models/app_models.dart' show UserRole;
import '../api/mobile_api.dart';
import '../session/session_read_scope.dart';
import '../session/state/app_session.dart';
import 'worker_queue_warm_store.dart';
import 'supply_tasks_warm_store.dart';
import 'preparation_orders_warm_store.dart';

/// Prepares active queues and Qolip names before their routes are opened.
/// Queue stores hand their socket to the visible page; the Qolip catalog
/// prepares one name page without a socket or polling loop.
class ProductionQueueWarmRuntime extends StatefulWidget {
  const ProductionQueueWarmRuntime({super.key, required this.child});

  final Widget child;

  @override
  State<ProductionQueueWarmRuntime> createState() =>
      _ProductionQueueWarmRuntimeState();
}

class _ProductionQueueWarmRuntimeState extends State<ProductionQueueWarmRuntime>
    with WidgetsBindingObserver {
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    AppSession.instance.revision.addListener(_synchronize);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _synchronize();
    });
  }

  void _synchronize() {
    final session = AppSession.instance;
    final profile = session.profile;
    final enabled = session.isLoggedIn && !session.isTestModeSession;
    if (enabled && profile?.role == UserRole.qolipchi) {
      if (_foreground) unawaited(QolipCatalogStore.instance.prepare());
    } else {
      QolipCatalogStore.instance.reset();
    }
    final supplyKind = supplyTasksRoleKind();
    final preparation = enabled && preparationOrdersWarmEnabled();
    if (preparation) {
      if (_foreground) unawaited(PreparationOrdersWarmStore.instance.prepare());
    } else {
      PreparationOrdersWarmStore.instance.reset();
    }
    final admin = enabled &&
        !preparation &&
        supplyKind == null &&
        (session.can('admin.access') || session.can('production.map.manage') || session.can('production.map.read'));
    if (supplyKind != null) {
      if (_foreground) {
        unawaited(SupplyTasksWarmStore.instance.prepare(kind: supplyKind));
      }
    } else {
      SupplyTasksWarmStore.instance.reset();
    }
    ProductionSequenceWarmStore.instance.configure(
      scope: admin ? currentProductionSequenceWarmScope() : null,
      profileRef: profile?.ref,
      foreground: _foreground,
    );
    if (enabled &&
        !admin &&
        !preparation &&
        supplyKind == null &&
        session.can('apparatus.queue.read')) {
      if (_foreground) {
        unawaited(WorkerQueueWarmStore.instance.start(
          scope: currentSessionReadScope(),
          preferenceAccount: jsonEncode([
            MobileApi.baseUrl,
            profile?.role.name,
            profile?.ref,
          ]),
        ));
      } else {
        WorkerQueueWarmStore.instance.pause();
      }
    } else {
      WorkerQueueWarmStore.instance.reset();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // An inactive transition can be a system dialog. Hidden/paused are the
    // points at which sockets must be suspended; resume proves continuity.
    if (state == AppLifecycleState.resumed) {
      _foreground = true;
      _synchronize();
    } else if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _foreground = false;
      _synchronize();
    }
  }

  @override
  void dispose() {
    AppSession.instance.revision.removeListener(_synchronize);
    WidgetsBinding.instance.removeObserver(this);
    ProductionSequenceWarmStore.instance.configure(
      scope: null,
      foreground: false,
    );
    WorkerQueueWarmStore.instance.reset();
    SupplyTasksWarmStore.instance.reset();
    PreparationOrdersWarmStore.instance.reset();
    QolipCatalogStore.instance.reset();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
