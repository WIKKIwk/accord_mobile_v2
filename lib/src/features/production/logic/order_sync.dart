import '../../shared/models/app_models.dart';
import '../models/production_map_models.dart';

int productionOrdersRevision(List<ProductionMapSaved> orders) {
  return Object.hashAll(
    orders.map(
      (item) => Object.hash(
        item.map.id,
        item.map.code,
        item.map.orderNumber,
        item.map.title,
        item.map.productCode,
        item.map.rollCount,
        item.map.widthMm,
        item.map.nodes.length,
        Object.hashAll(
          item.map.nodes.map(
            (node) => Object.hash(
              node.id,
              node.kind,
              node.title,
              node.alternativeGroupId,
              node.alternativeAssignedTitle,
            ),
          ),
        ),
        item.map.edges.length,
        Object.hashAll(
          item.map.edges.map(
            (edge) => Object.hash(edge.from, edge.to, edge.branch),
          ),
        ),
      ),
    ),
  );
}

bool sameApparatusRevisions(
  List<AdminApparatus> current,
  List<AdminApparatus> next,
) {
  return current.length == next.length &&
      current.every(
        (item) => next.any(
          (candidate) =>
              candidate.id == item.id &&
              candidate.sourceRevision == item.sourceRevision &&
              candidate.sourceAasxSha256 == item.sourceAasxSha256,
        ),
      );
}

bool ordersOrApparatusChanged({
  required List<ProductionMapSaved> currentOrders,
  required List<ProductionMapSaved> nextOrders,
  required List<AdminApparatus> currentApparatus,
  required List<AdminApparatus> nextApparatus,
}) {
  return productionOrdersRevision(nextOrders) !=
          productionOrdersRevision(currentOrders) ||
      !sameApparatusRevisions(
        currentApparatus,
        nextApparatus,
      );
}

/// Canonical snapshot apply decision for the revision guard.
///
/// - null incoming revision (legacy backend) => [applyLegacy] so the caller
///   falls back to content comparison instead of crashing.
/// - incoming < last => stale, ignore.
/// - incoming == last => duplicate, do not rewrite `_orders`.
/// - incoming > last (or no last yet) => apply once.
enum CanonicalSnapshotDecision {
  apply,
  ignoreStale,
  ignoreDuplicate,
  applyLegacy
}

CanonicalSnapshotDecision canonicalSnapshotDecision({
  required int? incomingRevision,
  required int? lastAppliedRevision,
  String incomingEpoch = '',
  String lastAppliedEpoch = '',
  Set<String> retiredEpochs = const {},
}) {
  if (incomingEpoch.isNotEmpty && retiredEpochs.contains(incomingEpoch)) {
    return CanonicalSnapshotDecision.ignoreStale;
  }
  if (incomingEpoch.isNotEmpty && incomingEpoch != lastAppliedEpoch) {
    return CanonicalSnapshotDecision.apply;
  }
  if (incomingRevision == null) return CanonicalSnapshotDecision.applyLegacy;
  if (lastAppliedRevision == null) return CanonicalSnapshotDecision.apply;
  if (incomingRevision < lastAppliedRevision) {
    return CanonicalSnapshotDecision.ignoreStale;
  }
  if (incomingRevision == lastAppliedRevision) {
    return CanonicalSnapshotDecision.ignoreDuplicate;
  }
  return CanonicalSnapshotDecision.apply;
}
