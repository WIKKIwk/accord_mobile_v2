import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../scanner/reliable_scanner_session.dart';

/// Reports route coverage for every scanner surface in the app.
final RouteObserver<ModalRoute<dynamic>> reliableScannerRouteObserver =
    RouteObserver<ModalRoute<dynamic>>();

class ReliableScannerLifecycle extends StatefulWidget {
  const ReliableScannerLifecycle({
    super.key,
    required this.session,
    required this.child,
    this.routeObserver,
  });

  final ReliableScannerSession session;
  final Widget child;
  final RouteObserver<ModalRoute<dynamic>>? routeObserver;

  @override
  State<ReliableScannerLifecycle> createState() =>
      _ReliableScannerLifecycleState();
}

class _ReliableScannerLifecycleState extends State<ReliableScannerLifecycle>
    with WidgetsBindingObserver, RouteAware {
  ModalRoute<dynamic>? _route;

  RouteObserver<ModalRoute<dynamic>> get _observer =>
      widget.routeObserver ?? reliableScannerRouteObserver;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(
      widget.session.setAppLifecycleState(
        WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed,
      ),
    );
    // Let the child MobileScanner finish attaching its barcode subscription
    // before the session starts the native camera. Otherwise an early native
    // barcode event can be emitted while the Dart onDetect listener is not
    // attached yet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(widget.session.attach());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (_route != route) {
      final previousRoute = _route;
      if (previousRoute != null) {
        _observer.unsubscribe(this);
      }
      _route = route;
      if (route != null) {
        _observer.subscribe(this, route);
      }
    }
    final session = widget.session;
    // Route visibility changes can synchronously stop or start the controller,
    // which notifies its camera view. Apply them after this build completes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.session != session || _route != route) {
        return;
      }
      unawaited(session.setRouteVisible(route?.isCurrent ?? true));
    });
  }

  @override
  void didUpdateWidget(covariant ReliableScannerLifecycle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session == widget.session &&
        oldWidget.routeObserver == widget.routeObserver) {
      return;
    }
    if (oldWidget.routeObserver != widget.routeObserver && _route != null) {
      (oldWidget.routeObserver ?? reliableScannerRouteObserver)
          .unsubscribe(this);
      _observer.subscribe(this, _route!);
    }
    if (oldWidget.session != widget.session) {
      unawaited(oldWidget.session.detach());
      unawaited(
        widget.session.setAppLifecycleState(
          WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed,
        ),
      );
      unawaited(widget.session.setRouteVisible(_route?.isCurrent ?? true));
      unawaited(widget.session.attach());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(widget.session.setAppLifecycleState(state));
  }

  @override
  void didPush() {
    unawaited(widget.session.setRouteVisible(true));
  }

  @override
  void didPushNext() {
    unawaited(widget.session.setRouteVisible(false));
  }

  @override
  void didPopNext() {
    unawaited(widget.session.setRouteVisible(true));
  }

  @override
  void didPop() {
    unawaited(widget.session.setRouteVisible(false));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_route != null) {
      _observer.unsubscribe(this);
    }
    unawaited(widget.session.detach());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class ReliableMobileScanner extends StatelessWidget {
  const ReliableMobileScanner({
    super.key,
    required this.session,
    this.onDetect,
    this.onDetectError,
    this.fit = BoxFit.cover,
    this.errorBuilder,
    this.overlayBuilder,
    this.placeholderBuilder,
    this.scanWindow,
    this.scanWindowUpdateThreshold = 0,
    this.tapToFocus = false,
  });

  final ReliableScannerSession session;
  final void Function(BarcodeCapture barcodes)? onDetect;
  final void Function(Object error, StackTrace stackTrace)? onDetectError;
  final BoxFit fit;
  final Widget Function(BuildContext, MobileScannerException)? errorBuilder;
  final LayoutWidgetBuilder? overlayBuilder;
  final WidgetBuilder? placeholderBuilder;
  final Rect? scanWindow;
  final double scanWindowUpdateThreshold;
  final bool tapToFocus;

  @override
  Widget build(BuildContext context) {
    return ReliableScannerLifecycle(
      session: session,
      child: MobileScanner(
        controller: session.controller,
        onDetect: onDetect,
        onDetectError: onDetectError ?? session.handleDetectionError,
        fit: fit,
        errorBuilder: errorBuilder,
        overlayBuilder: overlayBuilder,
        placeholderBuilder: placeholderBuilder,
        scanWindow: scanWindow,
        scanWindowUpdateThreshold: scanWindowUpdateThreshold,
        useAppLifecycleState: false,
        tapToFocus: tapToFocus,
      ),
    );
  }
}
