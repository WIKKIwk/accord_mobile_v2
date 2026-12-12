import 'dart:async';

import '../../../core/api/mobile_api.dart';
import '../../production/presentation/orders/production_orders_screen.dart'
    show productionMapLiveReconnectDelay;
import '../models/preparation_cutting_work.dart';

/// Both Tayyorlov screens use the Admin socket transport and retry schedule.
class PreparationCuttingLive {
  PreparationCuttingLive({
    required this.active,
    required this.onMap,
    required this.onDenied,
    Stream<PreparationWorkMap> Function()? source,
  }) : _source = source ?? MobileApi.instance.preparationCuttingLive;

  final bool Function() active;
  final void Function(PreparationWorkMap) onMap;
  final void Function() onDenied;
  final Stream<PreparationWorkMap> Function() _source;
  StreamSubscription<PreparationWorkMap>? _subscription;
  Timer? _reconnect;
  int _generation = 0;
  int _attempt = 0;

  void start() {
    if (!active() || _subscription != null) return;
    _reconnect?.cancel();
    final generation = ++_generation;
    void retry() {
      if (!active() || generation != _generation) return;
      stop();
      _reconnect = Timer(productionMapLiveReconnectDelay(_attempt++), start);
    }

    _subscription = _source().listen((map) {
      if (!active() || generation != _generation) return;
      _attempt = 0;
      onMap(map);
    }, onError: (Object error, StackTrace trace) {
      if (!active() || generation != _generation) return;
      if (error is MobileApiException &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        onDenied();
      }
      retry();
    }, onDone: retry);
  }

  void stop() {
    _generation++;
    _reconnect?.cancel();
    _reconnect = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
  }
}
