part of 'admin_production_map_test_screen.dart';

const _flexoLakApparatusId = 'apparatus:default:asset-005';

extension _AdminProductionMapFlexoLak on _AdminProductionMapTestScreenState {
  String get _graphSignature => jsonEncode([
        nodes.map((node) => node.toJson()).toList(),
        edges.map((edge) => edge.toJson()).toList(),
      ]);

  bool get _isLiveMapFlexoEdit =>
      _orderMode &&
      _orderNumber.trim().isNotEmpty &&
      _savedOrderMapId.isNotEmpty;

  bool get _canEditMapFlexoLak =>
      nodes.any((node) => node.flexoLak) ||
      (_templateDraft?.effectivePrintMethod != 'flexo' &&
          !nodes.any((node) => node.apparatusId == _flexoLakApparatusId) &&
          _apparatusCatalog.any((apparatus) =>
              apparatus.id == _flexoLakApparatusId &&
              apparatus.operation == 'print' &&
              apparatus.technology == 'flexographic'));

  List<ProductionMapEdge> _flexoDirectEdges(ProductionMapNode? lak) {
    if (lak == null) return List.of(edges);
    final inputs = edges.where((edge) => edge.to == lak.id);
    final outputs = edges.where((edge) => edge.from == lak.id);
    final direct = edges
        .where((edge) => edge.from != lak.id && edge.to != lak.id)
        .toList();
    if (inputs.every((edge) => edge.branch.isEmpty)) {
      for (final input in inputs) {
        for (final output in outputs) {
          direct.add(ProductionMapEdge(
            from: input.from,
            to: output.to,
            branch: output.branch,
          ));
        }
      }
    }
    return direct;
  }

  Set<String> _flexoSourceGroup(ProductionMapNode source) => {
        source.id,
        if (source.alternativeGroupId.isNotEmpty)
          for (final node in nodes)
            if (node.alternativeGroupId == source.alternativeGroupId) node.id,
      };

  List<ProductionMapNode> _flexoPlacementSources(
    List<ProductionMapEdge> direct,
    Set<String> currentSources, {
    required bool retained,
  }) {
    final catalog = {
      for (final apparatus in _apparatusCatalog) apparatus.id: apparatus,
    };
    final offered = <String>{};
    return nodes.where((node) {
      if (node.flexoLak || node.kind != 'apparatus') return false;
      final group = _flexoSourceGroup(node);
      final isCurrent = group.any(currentSources.contains);
      if (retained) {
        return isCurrent && offered.addAllNew(group);
      }
      final apparatus = catalog[node.apparatusId];
      final validSource = apparatus?.operation == 'laminate' ||
          (apparatus?.operation == 'print' &&
              apparatus?.technology == 'rotogravure');
      if (isCurrent || !validSource) return false;
      final outgoing = direct.where((edge) => group.contains(edge.from));
      if (outgoing.isEmpty || outgoing.any((edge) => edge.branch.isNotEmpty)) {
        return false;
      }
      final destinations = outgoing.map((edge) => edge.to).toSet();
      if (destinations.any(group.contains) ||
          direct.any((edge) =>
              destinations.contains(edge.to) && !group.contains(edge.from))) {
        return false;
      }
      return offered.addAllNew(group);
    }).toList();
  }

  Future<void> _editMapFlexoLak({bool remove = false}) async {
    if (_savingMap || widget.readOnly) return;
    final lak = nodes.where((node) => node.flexoLak).firstOrNull;
    final inputs = edges.where((edge) => edge.to == lak?.id).toList();
    final retained = inputs
        .any((edge) => edge.branch == productionMapRetainedFlexoLakBranch);
    final direct = _flexoDirectEdges(lak);
    final live =
        _isLiveMapFlexoEdit && !await TestModeController.instance.isEnabled();
    if (!mounted) return;
    if (live &&
        (_editRevision == null || _savedGraphSignature != _graphSignature)) {
      showAdminTopNotice(
        context,
        _editRevision == null
            ? 'Flexo lakni tahrirlash uchun mapni qayta oching.'
            : 'Flexo lakni tahrirlashdan oldin mapdagi o‘zgarishlarni saqlang.',
        tone: AdminTopNoticeTone.error,
      );
      return;
    }

    if (remove && (lak == null || retained)) return;
    String? afterNodeId;
    if (!remove) {
      final sources = _flexoPlacementSources(
        direct,
        inputs.map((edge) => edge.from).toSet(),
        retained: retained,
      );
      final choice = await showDialog<ProductionMapNode>(
        context: context,
        builder: (dialog) => SimpleDialog(
          title: const Text('Flexo lak'),
          children: [
            if (sources.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                child: Text('Flexo lak ulanishi uchun mos bosqich topilmadi.'),
              ),
            for (final source in sources)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog, source),
                child: Text(retained
                    ? 'Yana yoqish: ${source.title}dan keyin'
                    : '${source.title}dan keyin'),
              ),
            if (lak != null && !retained)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog, lak),
                child: const Text('Flexo lakni olib tashlash'),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Bekor qilish'),
            ),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      if (!choice.flexoLak) afterNodeId = choice.id;
    }

    if (live) {
      await _saveLiveFlexoLak(afterNodeId);
      return;
    }
    if (retained || (lak != null && _isNodeLocked(lak.id))) return;

    _updateScreenState(() {
      if (lak != null) nodes.remove(lak);
      edges
        ..clear()
        ..addAll(direct);
      if (afterNodeId == null) return;
      final source = nodes.firstWhere((node) => node.id == afterNodeId);
      final group = _flexoSourceGroup(source);
      final outgoing =
          direct.where((edge) => group.contains(edge.from)).toList();
      final destinations = outgoing.map((edge) => edge.to).toSet();
      final stage = _placeNode(
        _newNode('apparatus_${_nextNodeIndex++}', 'apparatus').copyWith(
          title: 'Flexo lak',
          apparatusId: _flexoLakApparatusId,
          flexoLak: true,
          x: source.x,
          y: source.y + _AdminProductionMapTestScreenState._nodeStepY,
        ),
      );
      nodes.insert(
          nodes.lastIndexWhere((node) => group.contains(node.id)) + 1, stage);
      edges.removeWhere((edge) => group.contains(edge.from));
      edges.addAll(outgoing.map((edge) => edge.from).toSet().map(
            (from) => ProductionMapEdge(from: from, to: stage.id),
          ));
      edges.addAll(destinations.map(
        (to) => ProductionMapEdge(from: stage.id, to: to),
      ));
    });
  }

  Future<void> _saveLiveFlexoLak(String? afterNodeId) async {
    final revision = _editRevision!;
    final scope = currentSessionReadScope();
    _updateScreenState(() => _savingMap = true);
    try {
      String? token;
      while (mounted && currentSessionReadScope() == scope) {
        final result = await MobileApi.instance.adminEditMapFlexoLak(
          _savedOrderMapId,
          expectedRevision: revision,
          afterNodeId: afterNodeId,
          confirmationToken: token,
        );
        if (!mounted || currentSessionReadScope() != scope) return;
        final saved = result.map;
        final nextRevision = result.mapRevision;
        if (saved != null && nextRevision != null) {
          _updateScreenState(() {
            nodes
              ..clear()
              ..addAll(saved.nodes);
            edges
              ..clear()
              ..addAll(saved.edges);
            _editRevision = nextRevision;
            _savedGraphSignature = _graphSignature;
            _syncNextNodeIndexFromExistingNodes();
          });
          showAdminTopNotice(context, 'Flexo lak saqlandi',
              tone: AdminTopNoticeTone.success);
          return;
        }
        final count = result.partialCount;
        final nextToken = result.confirmationToken;
        if (count == null || nextToken == null) {
          throw const FormatException('Flexo lak holati olinmadi');
        }
        final prefix = token == null ? '' : 'Rulonlar holati o‘zgardi. ';
        final message = afterNodeId == null
            ? (result.historyRetained
                ? 'Ishlangan Flexo lak bosqichi tarixda qoladi.'
                : 'Flexo lak mapdan olinadi.')
            : result.selectedRollsOnly
                ? 'Flexo lak tanlangan rulonlarga qo‘llanadi. '
                    'Keyingi rulonlar avvalgi yo‘nalishda davom etadi.'
                : 'Flexo lak tanlangan bosqichdan keyin ulanadi.';
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('Flexo lak'),
            content: Text(
              '$prefix$message'
              '${count > 0 ? ' Kutayotgan $count ta rulonning yo‘nalishi o‘zgaradi.' : ''}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Bekor qilish'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('Tasdiqlash'),
              ),
            ],
          ),
        );
        if (confirmed != true) return;
        token = nextToken;
      }
    } catch (error) {
      if (mounted && currentSessionReadScope() == scope) {
        showAdminTopNotice(
          context,
          error is MobileApiException ? error.message : 'Flexo lak saqlanmadi',
          tone: AdminTopNoticeTone.error,
        );
      }
    } finally {
      if (mounted) _updateScreenState(() => _savingMap = false);
    }
  }
}

extension on Set<String> {
  bool addAllNew(Set<String> group) {
    if (group.any(contains)) return false;
    addAll(group);
    return true;
  }
}
