import '../../features/catalog/logic/item_option_order.dart';
import '../../features/directory/logic/assignment_scope.dart';
import '../../features/production/logic/apparatus_queue_state.dart';
import '../production/production_day.dart';
import '../session/session_read_scope.dart';
import '../models/order_product.dart';
import '../models/production_combo.dart';
export '../models/production_combo.dart';
export '../models/order_product.dart';
export 'qolip/qolip_rework_request_id.dart';
import 'qolip/qolip_rework_request_id.dart';
import '../../features/production/logic/canonical_apparatus_groups.dart';
import '../../features/production/logic/production_map_chain.dart';
import '../../features/production/logic/production_map_pechat_rules.dart';
import '../../features/shared/models/app_models.dart';
import '../../features/shared/models/inventory_movement_models.dart';
import '../../features/catalog/logic/item_groups.dart';
import '../../features/catalog/models/item_group_tree_entry.dart';
import '../../features/production/models/production_map_models.dart';
import '../../features/admin/telegram/models/telegram_models.dart';
import '../../features/chat/models/chat_models.dart';
import '../../features/chat/models/chat_media_models.dart';
import '../../features/boyoqchi/models/returned_paint_models.dart';
import '../../features/preparation/models/preparation_history.dart';
import '../../features/preparation/models/preparation_cutting_work.dart';
import '../../features/preparation/models/preparation_models.dart';
import '../../features/preparation/models/preparation_production_models.dart';
export '../../features/preparation/models/preparation_production_models.dart';
import '../../features/material_link/models/material_link_request.dart';
import '../../features/raw_material_split/models/raw_material_split_models.dart';
import '../../features/metalayzer/models/metalayzer_material.dart';
export '../../features/metalayzer/models/metalayzer_material.dart';
import '../../features/shared/models/stock_entry_lookup.dart';
import '../customer/customer_priority.dart';
import '../notifications/service/push_messaging_service.dart';
import '../notifications/service/firebase_client_config.dart';
import '../native_iroh_transport.dart';
import '../native_usb_printer.dart';
import '../print_transport.dart';
import '../localization/app_localizations.dart';
import '../realtime/warehouse_live_client.dart';
import '../realtime/live_upgrade_failure.dart';
import '../search/search_activity_store.dart';
import '../search/search_normalizer.dart';
import '../network/server_endpoint_store.dart';
import '../network/mobile_http_client.dart';
import '../network/resilient_api_read.dart';
import '../network/api_transport_policy.dart';
import '../session/accounts/saved_account_runtime.dart';
import '../session/session.dart';
import '../test_mode/test_mode_controller.dart';
import '../test_mode/test_mode_demo_data.dart';
import 'dart:async';
import 'dart:math' as waste_math;
import 'dart:convert';
import '../realtime/delta_status_map.dart';
import '../realtime/sequence_delta.dart' as sequence_delta;

import 'package:crypto/crypto.dart' show Digest, sha256;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'json_payload_decoder.dart';
import 'admin/apparatus_transfer_command_store.dart';
import '../cache/order_image_cache.dart';

part 'mobile_api_private_live.dart';
part 'mobile_api_json.dart';
part 'admin/mobile_api_admin.dart';
part 'admin/mobile_api_admin_combos.dart';
part 'admin/mobile_api_material_link.dart';
part 'admin/mobile_api_worker_material_use.dart';
part 'admin/mobile_api_layer_roll_journal.dart';
part 'admin/mobile_api_material_start_receipt.dart';
part 'admin/mobile_api_order_alert.dart';
part 'admin/mobile_api_push_config.dart';
part 'admin/mobile_api_order_images.dart';
part 'admin/mobile_api_admin_settings_monitor.dart';
part 'admin/mobile_api_admin_app_update_settings.dart';
part 'admin/mobile_api_admin_production_queue_runtime.dart';
part 'admin/mobile_api_admin_queue_models.dart';
part 'admin/mobile_api_admin_order_lifecycle.dart';
part 'admin/mobile_api_admin_bosma_astatka.dart';
part 'admin/mobile_api_admin_layer_remainders.dart';
part 'admin/mobile_api_admin_production_map.dart';
part 'admin/mobile_api_pending_orders.dart';
part 'admin/mobile_api_opened_order_edit.dart';
part 'admin/mobile_api_admin_order_summary.dart';
part 'admin/mobile_api_admin_capacity_schedule.dart';
part 'admin/mobile_api_admin_queue_state.dart';
part 'admin/mobile_api_admin_queue_snapshot_cache_codec.dart';
part 'admin/mobile_api_admin_sequence_move.dart';
part 'admin/mobile_api_worker_order_list.dart';
part 'admin/mobile_api_supply_tasks.dart';
part 'admin/mobile_api_admin_order_page.dart';
part 'admin/mobile_api_production_report.dart';
part 'admin/mobile_api_admin_stage_participants.dart';
part 'admin/mobile_api_admin_queue_action_models.dart';
part 'admin/mobile_api_admin_queue_work_activity.dart';
part 'admin/mobile_api_admin_queue_action.dart';
part 'admin/mobile_api_admin_queue_action_result.dart';
part 'admin/mobile_api_admin_queue_action_result_test_mode.dart';
part 'admin/mobile_api_admin_queue_action_result_test_mode_context.dart';
part 'admin/mobile_api_admin_queue_action_result_test_mode_start.dart';
part 'admin/mobile_api_admin_queue_action_result_test_mode_worker_handoff.dart';
part 'admin/mobile_api_admin_queue_action_result_test_mode_pause.dart';
part 'admin/mobile_api_admin_queue_action_result_test_mode_merge.dart';
part 'admin/mobile_api_admin_queue_action_result_test_mode_roll_complete.dart';
part 'admin/mobile_api_admin_queue_action_result_test_mode_resume.dart';
part 'admin/mobile_api_admin_queue_action_result_test_mode_complete.dart';
part 'admin/mobile_api_admin_queue_action_result_backend.dart';
part 'admin/mobile_api_admin_print_preflight.dart';
part 'admin/mobile_api_admin_order_scan_bootstrap.dart';
part 'admin/mobile_api_admin_rezka_output_report.dart';
part 'admin/mobile_api_admin_production_map_state_delta.dart';
part 'admin/mobile_api_admin_production_map_snapshot_decoder.dart';
part 'admin/mobile_api_admin_users_list.dart';
part 'admin/mobile_api_director.dart';
part 'admin/mobile_api_admin_raw_materials.dart';
part 'admin/mobile_api_admin_progress_qr.dart';
part 'admin/mobile_api_admin_users_workers.dart';
part 'admin/mobile_api_admin_suppliers_customers.dart';
part 'admin/mobile_api_admin_qolip_orders.dart';
part 'admin/mobile_api_qolip_start_settings.dart';
part 'admin/mobile_api_admin_opening_wip.dart';
part 'admin/mobile_api_admin_training.dart';
part 'admin/mobile_api_admin_telegram.dart';
part 'admin/mobile_api_admin_items.dart';
part 'admin/mobile_api_admin_item_groups.dart';
part 'admin/mobile_api_paddons.dart';
part 'admin/mobile_api_rezka_master.dart';
part 'admin/mobile_api_paddon_transfer.dart';
part 'admin/mobile_api_re_pause.dart';
part 'admin/mobile_api_temporary_pause.dart';
part 'admin/mobile_api_cancel_start.dart';
part 'admin/mobile_api_scanned_wip.dart';
part 'admin/mobile_api_reactivation.dart';
part 'admin/mobile_api_reactivation_reclose.dart';
part 'admin/mobile_api_factory_locations.dart';
part 'admin/mobile_api_inventory_movements.dart';
part 'auth/mobile_api_auth_profile.dart';
part 'calculate/mobile_api_calculate.dart';
part 'chat/mobile_api_chat.dart';
part 'boyoqchi/mobile_api_boyoqchi.dart';
part 'preparation/mobile_api_preparation.dart';
part 'preparation/mobile_api_preparation_history.dart';
part 'preparation/mobile_api_material_paddons.dart';
part 'preparation/mobile_api_preparation_production.dart';
part 'preparation/mobile_api_preparation_orders.dart';
part 'preparation/mobile_api_preparation_cutting.dart';
part 'preparation/mobile_api_preparation_warehouses.dart';
part 'preparation/mobile_api_preparation_materials.dart';
part 'raw_material_split/mobile_api_raw_material_split.dart';
part 'raw_material_split/raw_split_live.dart';
part 'metalayzer/mobile_api_metalayzer.dart';
part 'customer/mobile_api_customer.dart';
part 'gscale/mobile_api_gscale.dart';
part 'qolip/mobile_api_qolip.dart';
part 'qolip/mobile_api_qolip_product_transfer.dart';
part 'qolip/mobile_api_qolip_shared_sets.dart';
part 'qolip/mobile_api_qolip_management.dart';
part 'qolip/mobile_api_qolip_reworks.dart';
part 'qolip/mobile_api_qolip_storage.dart';
part 'qolip/mobile_api_qolip_storage_watch.dart';
part 'qolip/mobile_api_qolip_storage_print.dart';
part 'qolip/mobile_api_qolip_order_products.dart';
part 'qolip/mobile_api_qolip_products_cache.dart';
part 'qolip/mobile_api_qolip_catalog.dart';
part 'qolip/mobile_api_qolip_product_information.dart';
part 'qolip/mobile_api_qolip_catalog_store.dart';
part 'rezka/mobile_api_rezka.dart';
part 'server/mobile_api_server.dart';
part 'supplier/mobile_api_supplier_notifications.dart';
part 'werka/mobile_api_werka.dart';
part 'werka/mobile_api_werka_paddons.dart';
part 'calculate/mobile_api_calculate_models_part_02.dart';
part 'calculate/mobile_api_calculate_models_part_01.dart';
part 'calculate/mobile_api_calculate_helpers_part_04.dart';
part 'calculate/mobile_api_calculate_declarations_part_03.dart';
part 'admin/mobile_api_admin_queue_state_models_part_02.dart';
part 'admin/mobile_api_inventory_movements_helpers_part_01.dart';
part 'admin/mobile_api_admin_production_map_MobileApiAdminProductionMap_methods_01.dart';
part 'admin/mobile_api_admin_training_MobileApiAdminTrainingWorkspace_methods_03.dart';
part 'admin/mobile_api_admin_order_lifecycle_declarations_part_02.dart';
part 'admin/mobile_api_admin_queue_models_helpers_part_02.dart';
part 'admin/mobile_api_admin_users_workers_models_part_01.dart';
part 'admin/mobile_api_admin_items_MobileApiAdminItems_methods_01.dart';
part 'admin/mobile_api_admin_order_lifecycle_MobileApiAdminOrderLifecycle_methods_02.dart';
part 'admin/mobile_api_admin_training_MobileApiAdminTrainingWorkspace_methods_02.dart';
part 'admin/mobile_api_admin_production_queue_runtime_helpers_part_02.dart';
part 'admin/mobile_api_admin_progress_qr_declarations_part_01.dart';
part 'admin/mobile_api_admin_settings_monitor_declarations_part_01.dart';
part 'admin/mobile_api_inventory_movements_MobileApiInventoryMovements_methods_02.dart';
part 'admin/mobile_api_admin_raw_materials_helpers_part_02.dart';
part 'admin/mobile_api_admin_items_helpers_part_01.dart';
part 'admin/mobile_api_admin_raw_materials_MobileApiAdminRawMaterials_methods_02.dart';
part 'admin/mobile_api_admin_suppliers_customers_MobileApiAdminSuppliersCustomers_methods_01.dart';
part 'admin/mobile_api_admin_production_queue_runtime_declarations_part_01.dart';
part 'admin/mobile_api_admin_raw_materials_MobileApiAdminRawMaterials_methods_03.dart';
part 'admin/mobile_api_admin_users_workers_MobileApiAdminUsersWorkers_methods_02.dart';
part 'admin/mobile_api_admin_opening_wip_declarations_part_02.dart';
part 'admin/mobile_api_inventory_movements_MobileApiInventoryMovements_methods_03.dart';
part 'admin/mobile_api_admin_production_map_models_part_01.dart';
part 'admin/mobile_api_admin_queue_state_helpers_part_01.dart';
part 'admin/mobile_api_admin_items_MobileApiAdminItems_methods_05.dart';
part 'admin/mobile_api_admin_progress_qr_declarations_part_04.dart';
part 'admin/mobile_api_admin_users_workers_MobileApiAdminUsersWorkers_methods_01.dart';
part 'admin/mobile_api_admin_opening_wip_declarations_part_01.dart';
part 'admin/mobile_api_admin_raw_materials_declarations_part_01.dart';
part 'admin/mobile_api_admin_opening_wip_helpers_part_03.dart';
part 'admin/mobile_api_admin_items_helpers_part_02.dart';
part 'admin/mobile_api_admin_raw_materials_MobileApiAdminRawMaterials_methods_01.dart';
part 'admin/mobile_api_admin_suppliers_customers_MobileApiAdminSuppliersCustomers_methods_02.dart';
part 'admin/mobile_api_admin_capacity_schedule_declarations_part_02.dart';
part 'admin/mobile_api_inventory_movements_MobileApiInventoryMovements_methods_01.dart';
part 'admin/mobile_api_admin_training_helpers_part_01.dart';
part 'admin/mobile_api_admin_items_MobileApiAdminItems_methods_04.dart';
part 'admin/mobile_api_admin_queue_models_declarations_part_01.dart';
part 'admin/mobile_api_admin_training_MobileApiAdminTrainingWorkspace_methods_01.dart';
part 'admin/mobile_api_admin_progress_qr_declarations_part_02.dart';
part 'admin/mobile_api_admin_settings_monitor_declarations_part_02.dart';
part 'admin/mobile_api_admin_capacity_schedule_helpers_part_01.dart';
part 'admin/mobile_api_admin_items_MobileApiAdminItems_methods_03.dart';
part 'admin/mobile_api_admin_order_lifecycle_MobileApiAdminOrderLifecycle_methods_01.dart';
part 'admin/mobile_api_admin_progress_qr_helpers_part_03.dart';
part 'admin/mobile_api_admin_order_lifecycle_declarations_part_01.dart';
part 'admin/mobile_api_admin_items_MobileApiAdminItems_methods_02.dart';
part 'admin/mobile_api_admin_training_declarations_part_02.dart';
part 'admin/mobile_api_admin_production_map_helpers_part_02.dart';
part 'admin/mobile_api_admin_production_map_MobileApiAdminProductionMap_methods_02.dart';
part 'qolip/mobile_api_qolip_MobileApiQolip_methods_03.dart';
part 'qolip/mobile_api_qolip_models_part_01.dart';
part 'qolip/mobile_api_qolip_MobileApiQolip_methods_02.dart';
part 'qolip/mobile_api_qolip_MobileApiQolip_methods_04.dart';
part 'qolip/mobile_api_qolip_MobileApiQolip_methods_01.dart';
part 'gscale/mobile_api_gscale_models_part_02.dart';
part 'waste/mobile_api_waste.dart';
part 'gscale/mobile_api_gscale_declarations_part_01.dart';
part 'werka/mobile_api_werka_MobileApiWerka_methods_02.dart';
part 'werka/mobile_api_werka_MobileApiWerka_methods_01.dart';
part 'admin/mobile_api_admin_queue_action_result_test_mode_MobileApiAdminQueueActionResultTestMode_resplit_class.dart';
part 'admin/mobile_api_admin_queue_action_result_test_mode_MobileApiAdminQueueActionResultTestMode_resplit_class_MobileApiAdminQueueActionResultTestMode_resplit2_methods_01.dart';

final _testModeOrderCreationReplies = <String, (String, ProductionMapSaveWithOrderResult)>{};
final _testModeOrderCreationLocks = <String, Future<void>>{};

Future<ProductionMapSaveWithOrderResult> _withTestModeOrderCreationLock(
  String key, Future<ProductionMapSaveWithOrderResult> Function() action,
) async {
  if (!key.startsWith('zakaz-draft-')) return action();
  while (_testModeOrderCreationLocks[key] != null) {
    await _testModeOrderCreationLocks[key];
  }
  final completion = Completer<void>();
  _testModeOrderCreationLocks[key] = completion.future;
  try { return await action(); } finally {
    _testModeOrderCreationLocks.remove(key);
    completion.complete();
  }
}

class MobileApiException implements Exception {
  const MobileApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.apparatusOptions = const [],
    this.details = const [],
    this.activeKadrCount,
    this.scannedKadrCount,
    this.orderTitle = '',
    this.requestId,
    this.diagnostics = const {},
  });

  final String code;
  final String message;
  final int? statusCode;
  final List<String> apparatusOptions;
  final List<String> details;
  final int? activeKadrCount;
  final int? scannedKadrCount;
  final String orderTitle;
  final String? requestId;
  final Map<String, dynamic> diagnostics;

  @override
  String toString() => message;
}

String maskPushToken(String token) {
  final trimmed = token.trim();
  if (trimmed.isEmpty) {
    return '<empty>';
  }
  if (trimmed.length <= 12) {
    return trimmed;
  }
  return '${trimmed.substring(0, 6)}...${trimmed.substring(trimmed.length - 6)}';
}

Stream<T> withLiveStreamSilenceTimeout<T>(
  Stream<T> source, {
  Duration timeout = const Duration(seconds: 7),
}) {
  return source.timeout(timeout);
}

class MobileApi {
  MobileApi._();

  static final MobileApi instance = MobileApi._();
  static const String _lastCodeKey = 'last_login_code';
  static const String _lastPhoneKey = 'last_login_phone';
  static const int werkaPickerLimit = 50;

  static const String compiledBaseUrl = ServerEndpointStore.compiledBaseUrl;
  static const Duration _requestTimeout = Duration(seconds: 10);
  int _canonicalMutationCounter = 0;
  Future<bool>? _reauthenticationInFlight;
  // Clients are reused for keep-alive/TLS. Zone scoping preserves http's
  // runWithClient injection contract instead of capturing a test client in
  // this process-wide singleton.
  final _httpClients = Expando<http.Client>();
  http.Client get _httpClient =>
      _httpClients[Zone.current] ??= createMobileHttpClient();
  final _queueSnapshotReads =
      Expando<Map<String, Future<AdminApparatusQueueSnapshot>>>();
  int _queueSnapshotReadEpoch = 0;
  _QolipProductsCache? _qolipProductsSnapshot;

  Future<http.Response> _mutationRequest(
    Future<http.Response> Function() send,
  ) {
    // A read started before any mutation (including admin freeze/material
    // edits) must not be shared with a read requested after it finishes.
    _queueSnapshotReadEpoch++;
    try {
      return send().whenComplete(() { _queueSnapshotReadEpoch++; });
    } catch (_) {
      _queueSnapshotReadEpoch++;
      rethrow;
    }
  }

  static String get baseUrl => ServerEndpointStore.instance.baseUrl;

  Map<String, String> _headers(String token) {
    return {'Authorization': 'Bearer $token'};
  }

  String _nextCanonicalMutationIdempotencyKey(String operation) {
    _canonicalMutationCounter++;
    final micros = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final counter = _canonicalMutationCounter.toRadixString(36);
    return 'mobile:canonical-apparatus:$operation:$micros-$counter';
  }

  Map<String, String> _canonicalMutationHeaders(
    String token,
    String idempotencyKey,
  ) {
    return _headers(token)
      ..['Content-Type'] = 'application/json'
      ..['idempotency-key'] = idempotencyKey;
  }

  Map<String, String>? _workspaceHeaders(Uri uri, Map<String, String>? headers) {
    final target = AppSession.instance.preparationWorkspace;
    if (headers == null || !headers.containsKey('Authorization') ||
        uri.origin != Uri.parse(baseUrl).origin) {
      return headers;
    }
    final path = uri.path;
    if (AppSession.instance.inQadoq &&
        (path == '/v1/telegram/start' || const [
          'admin/', 'calculate', 'chat', 'notifications', 'gscale/', 'rps/batch',
          'returned-paint', 'material-link-requests', 'worker-material-use',
          'stock-entry', 'layer-roll-readings', 'preparation/production/notes/scan',
          'auth/live-ticket',
        ].any((root) => path.startsWith('/v1/mobile/$root')))) {
      return {...headers, 'x-director-workspace': 'qadoq'};
    }
    if (target == null) return headers;
    if (!const [
      '/v1/mobile/preparation/', '/v1/mobile/raw-material-paddons',
      '/v1/mobile/admin/inventory/', '/v1/mobile/admin/raw-material-stock',
      '/v1/mobile/admin/raw-material-assignments', '/v1/mobile/admin/raw-material-history',
      '/v1/mobile/gscale/items', '/v1/mobile/gscale/material-receipt/',
      '/v1/mobile/rps/batch/',
    ].any(path.startsWith)) {
      return headers;
    }
    return {...headers, ..._masterHeaders(target)};
  }

  Map<String, String> _masterHeaders(PreparationWorkspace target) => {
    'x-preparation-section': target.sectionId,
    'x-preparation-master': target.master.ref,
  };

  Future<http.Response> _get(Uri uri, {
    Map<String, String>? headers,
    bool retryTransient = false,
    Duration timeout = _requestTimeout,
  }) {
    headers = _workspaceHeaders(uri, headers);
    if (!retryTransient) {
      if (NativeIrohTransport.canUseFor(uri)) {
        return NativeIrohTransport.send(
          method: 'GET',
          fallbackClient: _httpClient,
          uri: uri,
          headers: headers,
        ).timeout(timeout);
      }
      return _httpClient.get(uri, headers: headers).timeout(timeout);
    }
    return resilientApiRead(uri, (abortTrigger) async {
      if (NativeIrohTransport.canUseFor(uri)) {
        return NativeIrohTransport.send(
          method: 'GET',
          fallbackClient: _httpClient,
          uri: uri,
          headers: headers,
        );
      }
      final request = http.AbortableRequest('GET', uri, abortTrigger: abortTrigger)
        ..headers.addAll(headers ?? const {});
      return http.Response.fromStream(await _httpClient.send(request));
    }, attemptTimeout: timeout);
  }

  Future<http.Response> _post(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
    Duration timeout = _requestTimeout,
    bool invalidatesSnapshots = true,
  }) {
    headers = _workspaceHeaders(uri, headers);
    Future<http.Response> send() {
      if (NativeIrohTransport.canUseFor(uri)) {
        return NativeIrohTransport.send(
          method: 'POST',
          fallbackClient: _httpClient,
          uri: uri,
          headers: headers,
          body: body,
        ).timeout(timeout);
      }
      return _httpClient
          .post(uri, headers: headers, body: body)
          .timeout(timeout);
    }
    return invalidatesSnapshots ? _mutationRequest(send) : send();
  }

  Future<http.Response> _put(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
    Duration timeout = _requestTimeout,
  }) => _mutationRequest(() {
    headers = _workspaceHeaders(uri, headers);
    if (NativeIrohTransport.canUseFor(uri)) {
      return NativeIrohTransport.send(
        method: 'PUT',
        fallbackClient: _httpClient,
        uri: uri,
        headers: headers,
        body: body,
      ).timeout(timeout);
    }
    return _httpClient.put(uri, headers: headers, body: body).timeout(timeout);
  });

  Future<http.Response> _patch(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) => _mutationRequest(() {
    headers = _workspaceHeaders(uri, headers);
    if (NativeIrohTransport.canUseFor(uri)) {
      return NativeIrohTransport.send(
        method: 'PATCH',
        fallbackClient: _httpClient,
        uri: uri,
        headers: headers,
        body: body,
      ).timeout(_requestTimeout);
    }
    return _httpClient
        .patch(uri, headers: headers, body: body)
        .timeout(_requestTimeout);
  });

  Future<http.Response> _delete(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) => _mutationRequest(() {
    headers = _workspaceHeaders(uri, headers);
    if (NativeIrohTransport.canUseFor(uri)) {
      return NativeIrohTransport.send(
        method: 'DELETE',
        fallbackClient: _httpClient,
        uri: uri,
        headers: headers,
        body: body,
      ).timeout(_requestTimeout);
    }
    return _httpClient
        .delete(uri, headers: headers, body: body)
        .timeout(_requestTimeout);
  });

  Future<http.Response> _directGet(Uri uri) {
    return _httpClient.get(uri).timeout(_requestTimeout);
  }

  Future<http.Response> _directPost(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) {
    return _httpClient
        .post(uri, headers: headers, body: body)
        .timeout(_requestTimeout);
  }

  String requireToken() {
    final String? token = AppSession.instance.token;
    final normalizedToken = token?.trim();
    if (normalizedToken == null || normalizedToken.isEmpty) {
      throw Exception('No session token');
    }
    return normalizedToken;
  }

  Uri adminWarehouseLiveUri() => privateLiveUri('/v1/mobile/admin/warehouses/live');

  Stream<Map<String, dynamic>> adminWarehouseLiveEvents() async* {
    if (await TestModeController.instance.isEnabled()) {
      return;
    }
    yield* connectPrivateLive(adminWarehouseLiveUri());
  }

  Future<http.Response> _sendAuthorized(
    Future<http.Response> Function() send,
  ) async {
    final http.Response response = await send();
    if (response.statusCode != 401) {
      return response;
    }

    final bool refreshed = await _reauthenticateFromStorage();
    if (!refreshed) {
      return response;
    }
    return send();
  }

  Future<http.StreamedResponse> _sendMultipartAuthorized(
    Future<http.StreamedResponse> Function() send,
  ) async {
    return _sendStreamedAuthorized(send);
  }

  Future<http.StreamedResponse> _sendStreamedAuthorized(
    Future<http.StreamedResponse> Function() send,
  ) async {
    final http.StreamedResponse response = await send();
    if (response.statusCode != 401) {
      return response;
    }

    final bool refreshed = await _reauthenticateFromStorage();
    if (!refreshed) {
      return response;
    }
    return send();
  }

  Future<bool> _reauthenticateFromStorage() async {
    final inFlight = _reauthenticationInFlight;
    if (inFlight != null) {
      return inFlight;
    }
    late final Future<bool> refresh;
    refresh = _performStoredAccountReauthentication().whenComplete(() {
      if (identical(_reauthenticationInFlight, refresh)) {
        _reauthenticationInFlight = null;
      }
    });
    _reauthenticationInFlight = refresh;
    return refresh;
  }

  Future<bool> _performStoredAccountReauthentication() async {
    final savedAccounts = SavedAccountRuntime.instance;
    if (savedAccounts.isInitialized) {
      final store = savedAccounts.store;
      try {
        return await store.runAccountOperation(() async {
          final activeId = store.activeAccountId;
          final savedSession =
              activeId == null ? null : await store.sessionFor(activeId);
          if (savedSession == null ||
              savedSession.phone.isEmpty ||
              savedSession.code.isEmpty) {
            await store.clearActive();
            await AppSession.instance.clear();
            return false;
          }
          try {
            final result = await _loginAt(
              targetBaseUrl: savedSession.account.baseUrl,
              phone: savedSession.phone,
              code: savedSession.code,
            );
            await store.upsertAuthenticated(
              baseUrl: savedSession.account.baseUrl,
              profile: result.profile,
              token: result.token,
              phone: savedSession.phone,
              code: savedSession.code,
              makeActive: true,
            );
            await AppSession.instance.setSession(
              token: result.token,
              profile: result.profile,
              werkaHomeBootstrap: result.werkaHome,
            );
            return true;
          } catch (_) {
            await store.clearActive();
            await AppSession.instance.clear();
            return false;
          }
        });
      } catch (_) {
        return false;
      }
    }
    final prefs = await SharedPreferences.getInstance();
    final String phone = prefs.getString(_lastPhoneKey)?.trim() ?? '';
    final String code = prefs.getString(_lastCodeKey)?.trim() ?? '';
    if (phone.isEmpty || code.isEmpty) {
      return false;
    }

    try {
      await _performLogin(phone: phone, code: code);
      return true;
    } catch (_) {
      await AppSession.instance.clear();
      return false;
    }
  }
}
