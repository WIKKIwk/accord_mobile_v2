import '../../shared/models/app_models.dart';
import '../models/production_map_models.dart';
import 'apparatus_queue_state.dart';
import 'canonical_apparatus_groups.dart';

bool productionMapUsesFlexoLak(ProductionMapDefinition map, String apparatusId) =>
    map.nodes.any((node) => node.flexoLak && node.apparatusId == apparatusId);

AdminApparatus? productionMapWorkflowApparatus(
  ProductionMapDefinition map,
  AdminApparatus? apparatus,
) {
  if (apparatus == null || !productionMapUsesFlexoLak(map, apparatus.id)) {
    return apparatus;
  }
  return apparatus.copyWith(name: 'Flexo lak', operation: 'laminate');
}

const int laminationColdGlueMaxRollDiameterMm = 600;

class LaminationColdGlueDiameterWarning {
  const LaminationColdGlueDiameterWarning({
    required this.nextApparatusId,
    required this.nextApparatusName,
    this.maxDiameterMm = laminationColdGlueMaxRollDiameterMm,
  });

  final String nextApparatusId;
  final String nextApparatusName;
  final int maxDiameterMm;
}

class ProductionMapChainStage {
  const ProductionMapChainStage({
    required this.nodeId,
    required this.stageId,
    required this.displayTitle,
    this.apparatusId,
  });

  final String nodeId;
  final String stageId;
  final String displayTitle;
  final String? apparatusId;

  bool get isApparatus => apparatusId != null;
}

/// Candidate consumers of one concrete WIP destination. Group identity is
/// occurrence-specific; another use of the same machine is not interchangeable.
List<String> productionMapWipConsumerIds({
  required ProductionMapDefinition map,
  required String nextApparatus,
  required String nextStageNodeId,
  String consumerStageNodeId = '',
}) {
  final stages = productionMapLinearWorkStages(map);
  final apparatus = nextApparatus.trim();
  final nodeId = nextStageNodeId.trim();
  final targets = map.nodes.where((node) =>
      node.kind == 'apparatus' &&
      (nodeId.isNotEmpty
          ? node.id == nodeId
          : apparatus.isNotEmpty && node.apparatusId.trim() == apparatus) &&
      stages.any((stage) => stage.nodeId == node.id));
  if (targets.length != 1) return const [];
  final target = targets.single;
  final group = target.alternativeGroupId.trim();
  final consumerNodeId = consumerStageNodeId.trim();
  if (consumerNodeId.isNotEmpty && consumerNodeId != target.id &&
      !(group.isNotEmpty && map.nodes.any((node) =>
          node.id == consumerNodeId && node.kind == 'apparatus' &&
          node.alternativeGroupId.trim() == group))) {
    return const [];
  }
  final candidates = <String>{
    for (final stage in stages)
      if (stage.apparatusId != null &&
          (stage.nodeId == target.id ||
              (group.isNotEmpty && map.nodes.any((node) =>
                  node.id == stage.nodeId && node.alternativeGroupId.trim() == group))))
        stage.apparatusId!,
  };
  // Destination fields may name different candidates of the same alternative
  // stage. The node still pins the occurrence when a machine appears twice.
  if (apparatus.isNotEmpty && !candidates.contains(apparatus)) return const [];
  return candidates.toList(growable: false);
}

List<ProductionMapChainStage> productionMapLinearWorkStages(
  ProductionMapDefinition map,
) {
  final byId = {for (final node in map.nodes) node.id: node};
  final stages = <ProductionMapChainStage>[];
  final seenStageOccurrences = <String>{};
  var seenApparatus = false;
  for (final nodeId in _reachableNodeIds(map)) {
    final node = byId[nodeId];
    if (node == null) continue;
    if (_isWorkStage(node, seenApparatus)) {
      final nodeStages = _stagesForNode(map, node);
      if (node.kind == 'apparatus' && nodeStages.isNotEmpty) {
        seenApparatus = true;
      }
      for (final stage in nodeStages) {
        if (stage.stageId.isEmpty ||
            !seenStageOccurrences.add(stage.nodeId.trim())) {
          continue;
        }
        stages.add(stage);
      }
    }
  }
  return List<ProductionMapChainStage>.unmodifiable(stages);
}

/// Returns the single path shown in an order's map detail.
///
/// Alternative apparatus nodes are stored as parallel edges in the map. When
/// the group has an assigned apparatus, follow that candidate instead of the
/// first edge in the serialized graph. Unassigned groups retain the existing
/// first-candidate fallback used for display.
List<ProductionMapNode> productionMapDisplayPath(
  ProductionMapDefinition map,
) {
  final byId = {for (final node in map.nodes) node.id: node};
  final byFrom = <String, List<String>>{};
  for (final edge in map.edges) {
    if (byId.containsKey(edge.from) && byId.containsKey(edge.to)) {
      byFrom.putIfAbsent(edge.from, () => <String>[]).add(edge.to);
    }
  }
  final start = map.nodes
      .where((node) => node.kind == 'start')
      .map((node) => node.id)
      .firstWhere((id) => byId.containsKey(id), orElse: () => '');
  if (start.isEmpty) {
    return map.nodes;
  }

  final result = <ProductionMapNode>[];
  final seen = <String>{};
  var current = start;
  while (seen.add(current)) {
    final node = byId[current];
    if (node != null) {
      result.add(node);
    }
    final next = _preferredDisplaySuccessor(
      map,
      byFrom[current] ?? const <String>[],
    );
    if (next == null) {
      break;
    }
    current = next;
  }
  return result.isEmpty ? map.nodes : result;
}

String? _preferredDisplaySuccessor(
  ProductionMapDefinition map,
  List<String> candidateIds,
) {
  if (candidateIds.isEmpty) {
    return null;
  }
  final candidates = <ProductionMapNode>[];
  for (final id in candidateIds) {
    final node = _nodeById(map, id);
    if (node != null) {
      candidates.add(node);
    }
  }
  final groups = <String>{
    for (final node in candidates)
      if (node.kind == 'apparatus' && node.alternativeGroupId.trim().isNotEmpty)
        node.alternativeGroupId.trim(),
  };
  for (final group in groups) {
    final groupNodes = map.nodes.where(
      (node) =>
          node.kind == 'apparatus' && node.alternativeGroupId.trim() == group,
    );
    final assignedApparatusIds = <String>{
      for (final node in groupNodes)
        if (node.alternativeAssignedApparatusId.trim().isNotEmpty)
          node.alternativeAssignedApparatusId.trim(),
    };
    for (final assignedId in assignedApparatusIds) {
      for (final candidate in candidates) {
        if (candidate.kind == 'apparatus' &&
            candidate.alternativeGroupId.trim() == group &&
            candidate.apparatusId.trim() == assignedId) {
          return candidate.id;
        }
      }
    }
  }
  return candidateIds.first;
}

List<String> productionMapAuthorizedOrderApparatus({
  required ProductionMapDefinition map,
  required Iterable<String> assignedApparatus,
}) {
  final assignedIds = {
    for (final value in assignedApparatus)
      if (isCanonicalApparatusId(value)) value.trim(),
  };
  final result = <String>[];
  final seen = <String>{};
  for (final stage in productionMapLinearWorkStages(map)) {
    final apparatusId = stage.apparatusId;
    if (apparatusId == null ||
        !assignedIds.contains(apparatusId) ||
        !seen.add(apparatusId)) {
      continue;
    }
    result.add(apparatusId);
  }
  return List<String>.unmodifiable(result);
}

String? productionMapPreviousWorkStageStation({
  required ProductionMapDefinition map,
  required String station,
}) {
  final stages = _previousPhysicalStageIds(map, station);
  return stages.isEmpty ? null : stages.first;
}

String? productionMapNextWorkStageStation({
  required ProductionMapDefinition map,
  required String station,
}) {
  final stages = _nextPhysicalStageIds(map, station);
  return stages.isEmpty ? null : stages.first;
}

List<ProductionMapChainStage> productionMapNextWorkStagesForNode({
  required ProductionMapDefinition map,
  required String stageNodeId,
}) {
  final stages = productionMapLinearWorkStages(map);
  final normalizedNodeId = stageNodeId.trim();
  if (!stages.any((stage) => stage.nodeId.trim() == normalizedNodeId)) {
    return const [];
  }
  final physicalByNode = {
    for (final stage in stages)
      if (stage.isApparatus) stage.nodeId.trim(): stage,
  };
  final queue = <String>[..._routeSuccessors(map, normalizedNodeId)];
  final visited = <String>{};
  final foundNodes = <String>{};
  final result = <ProductionMapChainStage>[];
  for (var index = 0; index < queue.length; index += 1) {
    final nodeId = queue[index];
    if (!visited.add(nodeId)) continue;
    final node = _nodeById(map, nodeId);
    if (node == null || node.kind == 'end') continue;
    final physicalStage = physicalByNode[nodeId.trim()];
    if (physicalStage != null) {
      for (final candidate in _stagesForNode(map, node)) {
        if (foundNodes.add(candidate.nodeId.trim())) result.add(candidate);
      }
      continue;
    }
    queue.addAll(_routeSuccessors(map, nodeId));
  }
  return List<ProductionMapChainStage>.unmodifiable(result);
}

/// Returns a roll-diameter limit warning when a lamination stage feeds a
/// cold-glue (`Holodniy kley`) machine as its immediate next work stage.
LaminationColdGlueDiameterWarning? productionMapLaminationColdGlueWarning({
  required ProductionMapDefinition map,
  required String station,
  required String stageNodeId,
  required Iterable<AdminApparatus> apparatusCatalog,
}) {
  final trimmedStation = station.trim();
  if (trimmedStation.isEmpty) {
    return null;
  }
  final catalogById = <String, AdminApparatus>{
    for (final apparatus in apparatusCatalog)
      if (apparatus.id.trim().isNotEmpty) apparatus.id.trim(): apparatus,
  };
  final currentApparatus = catalogById[trimmedStation];
  if (currentApparatus == null || !_isLaminationApparatus(currentApparatus)) {
    return null;
  }

  final currentNodeIds = <String>[];
  final preferredNodeId = stageNodeId.trim();
  if (preferredNodeId.isNotEmpty) {
    final node = _nodeById(map, preferredNodeId);
    if (node != null &&
        node.kind == 'apparatus' &&
        productionMapNodeMatchesStation(node: node, station: trimmedStation)) {
      currentNodeIds.add(node.id.trim());
    }
  }
  if (currentNodeIds.isEmpty) {
    final seenNodeIds = <String>{};
    for (final stage in productionMapLinearWorkStages(map)) {
      if (!stage.isApparatus) continue;
      final node = _nodeById(map, stage.nodeId);
      if (node != null &&
          node.kind == 'apparatus' &&
          productionMapNodeMatchesStation(node: node, station: trimmedStation) &&
          seenNodeIds.add(node.id.trim())) {
        currentNodeIds.add(node.id.trim());
      }
    }
  }

  for (final nodeId in currentNodeIds) {
    final nextStages = productionMapNextWorkStagesForNode(
      map: map,
      stageNodeId: nodeId,
    );
    for (final nextStage in nextStages) {
      final nextId = (nextStage.apparatusId ?? '').trim();
      if (nextId.isEmpty) continue;
      final nextApparatus = catalogById[nextId];
      if (!_isColdGlueApparatus(nextId, nextApparatus)) continue;
      final displayName = nextApparatus?.name.trim().isNotEmpty == true
          ? nextApparatus!.name.trim()
          : nextStage.displayTitle.trim();
      return LaminationColdGlueDiameterWarning(
        nextApparatusId: nextId,
        nextApparatusName: displayName,
      );
    }
  }
  return null;
}

bool _isLaminationApparatus(AdminApparatus apparatus) {
  final operation = apparatus.operation.trim().toLowerCase();
  if (operation.isNotEmpty) {
    return operation == 'laminate';
  }
  final family = apparatus.family.trim().toLowerCase();
  final kind = apparatus.kind.trim().toLowerCase();
  return family == 'laminatsiya' ||
      kind == 'laminatsiya' ||
      kind == 'extruder_laminatsiya';
}

bool _isColdGlueApparatus(String apparatusId, AdminApparatus? apparatus) {
  if (apparatus != null) {
    final technology = apparatus.technology.trim().toLowerCase();
    final operation = apparatus.operation.trim().toLowerCase();
    if (technology == 'cold_glue' || operation == 'glue') {
      return true;
    }
    if (technology.isEmpty && operation.isEmpty) {
      final kind = apparatus.kind.trim().toLowerCase();
      final family = apparatus.family.trim().toLowerCase();
      return kind == 'holodniy_kley' || family == 'kley';
    }
    return false;
  }
  return apparatusId.trim().toLowerCase() == 'apparatus:default:holodniy_kley';
}

bool productionMapIncludesBobinaInOutputNet({
  required ProductionMapDefinition map,
  required bool isRezka,
  required String stageNodeId,
}) {
  final nodeId = stageNodeId.trim();
  if (!isRezka || map.includeBobinaInNet != true || nodeId.isEmpty) {
    return false;
  }
  return productionMapLinearWorkStages(map).any(
        (stage) => stage.isApparatus && stage.nodeId.trim() == nodeId,
      ) &&
      productionMapNextWorkStagesForNode(
        map: map,
        stageNodeId: nodeId,
      ).isEmpty;
}

List<ProductionMapChainStage> productionMapOpeningWipSourceStages({
  required ProductionMapDefinition map,
  required Map<String, String> stageStates,
}) {
  final workStages = productionMapLinearWorkStages(map)
      .where((stage) => stage.apparatusId?.trim().isNotEmpty == true)
      .toList(growable: false);
  final orderCompleted = workStages.isNotEmpty &&
      workStages.every(
        (stage) =>
            apparatusQueueOrderStateFromRaw(
              stageStates[stage.nodeId.trim()],
            ) ==
            ApparatusQueueOrderState.completed,
      );
  if (orderCompleted) return const [];

  final result = <ProductionMapChainStage>[];
  for (final stage in workStages) {
    if (stage.apparatusId?.trim().isEmpty != false) continue;
    final targets = productionMapNextWorkStagesForNode(
      map: map,
      stageNodeId: stage.nodeId,
    );
    if (targets.isEmpty) continue;
    result.add(stage);
  }
  return List<ProductionMapChainStage>.unmodifiable(result);
}

bool productionMapIsFinalWorkStageStation({
  required ProductionMapDefinition map,
  required String station,
}) {
  final stationId = station.trim();
  return productionMapLinearWorkStages(map).any(
        (stage) => stage.isApparatus && stage.stageId == stationId,
      ) &&
      productionMapNextWorkStageStation(map: map, station: stationId) == null;
}

bool productionMapMapHasWorkStageForStation({
  required ProductionMapDefinition map,
  required String station,
}) {
  final stationId = station.trim();
  return productionMapLinearWorkStages(map).any(
    (stage) => stage.stageId == stationId,
  );
}

bool productionMapOrderReadyForStation({
  required ProductionMapDefinition map,
  required String orderId,
  required String station,
  required Map<String, Map<String, String>> queueStatesByApparatus,
}) {
  if (!productionMapMapHasWorkStageForStation(map: map, station: station)) {
    return false;
  }
  final previous = productionMapPreviousWorkStageStation(
    map: map,
    station: station,
  );
  if (previous == null) {
    return true;
  }
  final states = queueStatesByApparatus[previous] ?? const <String, String>{};
  return apparatusQueueOrderStateFromRaw(states[orderId.trim()]) ==
      ApparatusQueueOrderState.completed;
}

bool productionMapNodeMatchesStation({
  required ProductionMapNode node,
  required String station,
}) {
  final stationId = station.trim();
  if (stationId.isEmpty || !_isWorkStage(node, true)) {
    return false;
  }
  return _stageIdentity(node) == stationId;
}

ApparatusQueueOrderState? productionMapNodeQueueState({
  required ProductionMapNode node,
  required String orderId,
  required String currentStation,
  required Map<String, String> currentQueueStates,
  required Map<String, Map<String, String>> queueStatesByApparatus,
  required Map<String, String> stageStates,
}) {
  if (node.kind != 'apparatus') {
    return null;
  }
  final stageState = stageStates[node.id.trim()];
  if (stageState != null && stageState.trim().isNotEmpty) {
    return apparatusQueueOrderStateFromRaw(stageState);
  }
  final assignedId = node.alternativeAssignedApparatusId.trim();
  final stationId = node.alternativeGroupId.trim().isNotEmpty || assignedId.isEmpty ? node.apparatusId.trim() : assignedId;
  if (stationId.isEmpty) {
    return null;
  }
  if (productionMapNodeMatchesStation(node: node, station: currentStation)) {
    return apparatusQueueOrderStateFromRaw(currentQueueStates[orderId.trim()]);
  }
  return apparatusQueueOrderStateFromRaw(
    queueStatesByApparatus[stationId]?[orderId.trim()],
  );
}

bool productionMapNodeIsCurrentOccurrence({
  required ProductionMapNode node,
  required String currentStation,
  required String currentStageNodeId,
}) {
  final stageNodeId = currentStageNodeId.trim();
  if (stageNodeId.isNotEmpty) {
    return node.id.trim() == stageNodeId;
  }
  return productionMapNodeMatchesStation(node: node, station: currentStation);
}

String productionMapStageDisplayTitle({
  required ProductionMapDefinition map,
  required String station,
}) {
  final stationId = station.trim();
  for (final stage in productionMapLinearWorkStages(map)) {
    if (stage.stageId == stationId) {
      return stage.displayTitle;
    }
  }
  return stationId;
}

List<String>? productionMapVisibleOrderIdsForStation({
  required Map<String, List<String>> visibleOrderIdsByApparatus,
  required String station,
}) {
  final apparatusId = station.trim();
  if (!isCanonicalApparatusId(apparatusId)) {
    return null;
  }
  return visibleOrderIdsByApparatus[apparatusId];
}

List<ProductionMapSaved> productionMapOrdersVisibleByBackendIds({
  required List<ProductionMapSaved> orders,
  required Map<String, List<String>> visibleOrderIdsByApparatus,
  required String station,
}) {
  final backendOrderIds = productionMapVisibleOrderIdsForStation(
    visibleOrderIdsByApparatus: visibleOrderIdsByApparatus,
    station: station,
  );
  if (backendOrderIds == null || backendOrderIds.isEmpty) {
    return const [];
  }
  final byId = {for (final order in orders) order.map.id.trim(): order};
  return [
    for (final orderId in backendOrderIds)
      if (byId.containsKey(orderId.trim())) byId[orderId.trim()]!,
  ];
}

List<String> _previousPhysicalStageIds(
  ProductionMapDefinition map,
  String station,
) {
  final physicalNodeIds = productionMapLinearWorkStages(map)
      .where((stage) => stage.isApparatus)
      .map((stage) => stage.nodeId)
      .toSet();
  final found = <String>[];
  final seenIds = <String>{};
  for (final node in map.nodes) {
    if (!_isStationNode(node) ||
        !productionMapNodeMatchesStation(node: node, station: station)) {
      continue;
    }
    _collectPhysicalStageIds(
      map: map,
      startId: node.id,
      physicalNodeIds: physicalNodeIds,
      reverse: true,
      found: found,
      seenIds: seenIds,
    );
  }
  return found;
}

List<String> _nextPhysicalStageIds(
  ProductionMapDefinition map,
  String station,
) {
  final physicalNodeIds = productionMapLinearWorkStages(map)
      .where((stage) => stage.isApparatus)
      .map((stage) => stage.nodeId)
      .toSet();
  final found = <String>[];
  final seenIds = <String>{};
  for (final node in map.nodes) {
    if (!_isStationNode(node) ||
        !productionMapNodeMatchesStation(node: node, station: station)) {
      continue;
    }
    _collectPhysicalStageIds(
      map: map,
      startId: node.id,
      physicalNodeIds: physicalNodeIds,
      reverse: false,
      found: found,
      seenIds: seenIds,
    );
  }
  return found;
}

void _collectPhysicalStageIds({
  required ProductionMapDefinition map,
  required String startId,
  required Set<String> physicalNodeIds,
  required bool reverse,
  required List<String> found,
  required Set<String> seenIds,
}) {
  final queue = <String>[
    ...(reverse
        ? _routePredecessors(map, startId)
        : _routeSuccessors(map, startId)),
  ];
  final visited = <String>{};
  for (var index = 0; index < queue.length; index += 1) {
    final nodeId = queue[index];
    if (!visited.add(nodeId)) continue;
    final node = _nodeById(map, nodeId);
    if (node == null || node.kind == (reverse ? 'start' : 'end')) {
      continue;
    }
    if (node.kind == 'apparatus' && physicalNodeIds.contains(node.id)) {
      for (final candidate in _stagesForNode(map, node)) {
        final apparatusId = candidate.apparatusId;
        if (apparatusId != null && seenIds.add(apparatusId)) {
          found.add(apparatusId);
        }
      }
      continue;
    }
    queue.addAll(
      reverse ? _routePredecessors(map, nodeId) : _routeSuccessors(map, nodeId),
    );
  }
}

List<String> _reachableNodeIds(ProductionMapDefinition map) {
  String? start;
  for (final node in map.nodes) {
    if (node.kind == 'start') {
      start = node.id;
      break;
    }
  }
  if (start == null) return const [];
  final queue = <String>[start];
  final visited = <String>{};
  final result = <String>[];
  for (var index = 0; index < queue.length; index += 1) {
    final nodeId = queue[index];
    if (!visited.add(nodeId) || _nodeById(map, nodeId) == null) continue;
    result.add(nodeId);
    queue.addAll(_routeSuccessors(map, nodeId));
  }
  return result;
}

List<String> _routeSuccessors(ProductionMapDefinition map, String nodeId) {
  final node = _nodeById(map, nodeId);
  if (node == null) return const [];
  final operation = _operationNodeIds(map, node);
  return [
    for (final edge in map.edges)
      if (operation.contains(edge.from) && !operation.contains(edge.to) &&
          _routeEdgeAllowed(_nodeById(map, edge.from)!, edge)) edge.to,
  ];
}

List<String> _routePredecessors(ProductionMapDefinition map, String nodeId) {
  final node = _nodeById(map, nodeId);
  if (node == null) return const [];
  final operation = _operationNodeIds(map, node);
  final result = <String>[];
  for (final edge in map.edges) {
    if (!operation.contains(edge.to) || operation.contains(edge.from)) continue;
    final source = _nodeById(map, edge.from);
    if (source != null && _routeEdgeAllowed(source, edge)) {
      result.add(edge.from);
    }
  }
  return result;
}

Set<String> _operationNodeIds(ProductionMapDefinition map, ProductionMapNode node) {
  final group = node.alternativeGroupId.trim();
  if (node.kind != 'apparatus' || group.isEmpty) return {node.id};
  return {for (final candidate in map.nodes)
    if (candidate.kind == 'apparatus' && candidate.alternativeGroupId.trim() == group) candidate.id};
}

bool _routeEdgeAllowed(ProductionMapNode node, ProductionMapEdge edge) {
  if (node.kind != 'condition') return true;
  final branch = _normalizeBranch(edge.branch);
  return branch == 'true' || branch == 'false';
}

String _normalizeBranch(String branch) {
  return switch (branch.trim().toLowerCase()) {
    'ha' || 'yes' || 'true' || '1' => 'true',
    "yo'q" || 'yoq' || 'no' || 'false' || '0' => 'false',
    final value => value,
  };
}

ProductionMapNode? _nodeById(ProductionMapDefinition map, String nodeId) {
  for (final node in map.nodes) {
    if (node.id == nodeId) return node;
  }
  return null;
}

bool _isWorkStage(ProductionMapNode node, bool seenApparatus) {
  return node.kind == 'apparatus' || (node.kind == 'task' && seenApparatus);
}

bool _isStationNode(ProductionMapNode node) {
  return node.kind == 'apparatus' || node.kind == 'task';
}

bool _isUnassignedAlternativeApparatus(ProductionMapNode node) {
  return node.kind == 'apparatus' &&
      node.alternativeGroupId.trim().isNotEmpty;
}

List<ProductionMapChainStage> _stagesForNode(
  ProductionMapDefinition map,
  ProductionMapNode node,
) {
  if (!_isUnassignedAlternativeApparatus(node)) {
    final stageId = _stageIdentity(node);
    if (stageId.isEmpty) return const [];
    final apparatusId = node.kind == 'apparatus' ? stageId : null;
    return [
      ProductionMapChainStage(
        nodeId: node.id,
        stageId: stageId,
        displayTitle: _displayTitle(node),
        apparatusId: apparatusId,
      ),
    ];
  }
  final groupId = node.alternativeGroupId.trim();
  return [
    for (final candidate in map.nodes)
      if (candidate.kind == 'apparatus' &&
          candidate.alternativeGroupId.trim() == groupId &&
          isCanonicalApparatusId(candidate.apparatusId))
        ProductionMapChainStage(
          nodeId: candidate.id,
          stageId: candidate.apparatusId.trim(),
          displayTitle: _displayTitle(candidate),
          apparatusId: candidate.apparatusId.trim(),
        ),
  ];
}

String _stageIdentity(ProductionMapNode node) {
  if (node.kind != 'apparatus') {
    return 'task:${node.id.trim()}';
  }
  return _canonicalApparatusIdentity(node) ?? '';
}

String? _canonicalApparatusIdentity(ProductionMapNode node) {
  if (node.kind != 'apparatus') return null;
  final assignedId = node.alternativeAssignedApparatusId.trim();
  final apparatusId = node.alternativeGroupId.trim().isNotEmpty || assignedId.isEmpty ? node.apparatusId.trim() : assignedId;
  return isCanonicalApparatusId(apparatusId) ? apparatusId : null;
}

String _displayTitle(ProductionMapNode node) {
  final assignedTitle = node.alternativeAssignedTitle.trim();
  if (node.kind == 'apparatus' && node.alternativeGroupId.trim().isEmpty && assignedTitle.isNotEmpty) {
    return assignedTitle;
  }
  return node.title.trim();
}
