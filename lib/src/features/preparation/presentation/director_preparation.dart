part of 'preparation_production_screen.dart';

class DirectorPreparationScreen extends StatefulWidget {
  const DirectorPreparationScreen({super.key, this.master, this.initialIndex=0});
  final int initialIndex;
  final AdminUserListEntry? master;

  @override
  State<DirectorPreparationScreen> createState() => _DirectorPreparationState();
}

class _DirectorPreparationState extends State<DirectorPreparationScreen> {
  final _scope = currentSessionReadScope();
  late Future<List<AdminUserListEntry>> _masters = _load();
  late Future<PreparationSnapshot> _snapshot = _read();

  Future<List<AdminUserListEntry>> _load() async {
    final users = <AdminUserListEntry>[];
    while (_scope == currentSessionReadScope()) {
      final page = await MobileApi.instance.adminUserList(
          role: 'tayyorlov_masteri', limit: 50, offset: users.length);
      users.addAll(page.items);
      if (!page.hasMore || page.items.isEmpty) break;
    }
    return users;
  }

  Future<PreparationSnapshot> _read() =>
      MobileApi.instance.directorPreparation(widget.master!.id);

  Future<void> _refresh() async {
    if (_scope != currentSessionReadScope()) return;
    setState(() {
      if (widget.master == null) {
        _masters = _load();
      } else {
        _snapshot = _read();
      }
    });
  }

  Widget _list<T>(Future<T> future, List<Widget> Function(T) rows) =>
      FutureBuilder<T>(
        future: future,
        builder: (context, snapshot) {
          if (_scope != currentSessionReadScope()) {
            return const SizedBox.shrink();
          }
          if (snapshot.hasError) return AppRetryState(onRetry: _refresh);
          if (!snapshot.hasData) {
            return const Center(child: AppLoadingIndicator());
          }
          final children = rows(snapshot.requireData);
          if (children.isEmpty) {
            return const Center(child: Text('Ma’lumot topilmadi'));
          }
          return ListView(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              children: [M3SegmentSpacedColumn(children: children)]);
        },
      );

  @override
  Widget build(BuildContext context) {
    final master = widget.master;
    final slot = M3SegmentedListGeometry.standaloneListSlotForIndex;
    return DefaultTabController(
      length: 3, initialIndex:widget.initialIndex,
      child: AppShell(
        title: master?.name ?? 'Tayyorlov ustalari',
        subtitle: '',
        nativeTopBar: true,
        backFallbackRoute: master == null ? AppRoutes.directorHome : null,
        drawer: master != null
            ? null
            : DirectorMenu(
                drawer: true,
                onNavigate: (route) =>
                    DrawerNavigation.openRoute(context, route)),
        bottom: const DirectorDock(),
        actions: [
          IconButton(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Yangilash')
        ],
        contentPadding: EdgeInsets.zero,
        child: master == null
            ? _list(
                _masters,
                (users) => [
                      for (final (i, user) in users.indexed)
                        MenuActionRow(
                            slot: slot(i, users.length),
                            title: user.name,
                            icon: Icons.person_outline,
                            onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                    builder: (_) => DirectorPreparationScreen(
                                        master: user)))),
                    ])
            : Column(children: [
                Builder(
                    builder: (context) => SurfaceTabBar(
                          controller: DefaultTabController.of(context),
                          tabs: const [
                            Tab(text: 'Ish rejalari'),
                            Tab(text: 'Jurnal'),
                            Tab(text: 'Xomashyolar')
                          ],
                        )),
                Expanded(
                    child: TabBarView(children: [
                  _list(
                      _snapshot,
                      (data) => [
                            for (final (i, order) in data.orders.indexed)
                              _JournalListRow(
                                  slot: slot(i, data.orders.length),
                                  icon: Icons.receipt_long_outlined,
                                  title: order.label,
                                  subtitle: order.saved ? 'Saqlangan' : '',
                                  metrics: [
                                    '${preparationDisplay(order.kg)} kg',
                                    if (order.widthMm != null)
                                      '${order.widthMm} mm',
                                  ].join(' • ')),
                          ]),
                  _DirectorJournal(
                      key: ObjectKey(_snapshot), masterRef: master.id),
                  _list(
                      _snapshot,
                      (data) => [
                            for (final (i, m) in data.materials.indexed)
                              _JournalListRow(
                                  slot: slot(i, data.materials.length),
                                  icon: Icons.science_outlined,
                                  title: m.name,
                                  subtitle: m.code,
                                  metrics: m.balances.entries
                                      .map((e) =>
                                          '${e.key} · ${preparationDisplay(e.value)} kg')
                                      .join(' • ')),
                          ]),
                ])),
              ]),
      ),
    );
  }
}

class _DirectorJournal extends StatefulWidget {
  const _DirectorJournal({super.key, required this.masterRef});
  final String masterRef;

  @override
  State<_DirectorJournal> createState() => _DirectorJournalState();
}

class _DirectorJournalState
    extends _JournalState<_DirectorJournal, PreparationProductionOrder> {
  @override
  Future<PreparationJournalPage<PreparationProductionOrder>> request(
      int offset) async {
    final page = await MobileApi.instance.preparationProductionOrders(
        masterRef: widget.masterRef, offset: offset);
    return PreparationJournalPage(page, page.orders);
  }

  @override
  String identity(PreparationProductionOrder item) => item.id;

  @override
  Widget build(BuildContext context) => journal(
        empty: 'Ishlab chiqarish yozuvlari topilmadi',
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 136),
        rowCount: items.length,
        rowBuilder: (context, i) => _productionOrderRow(context, items[i],
            M3SegmentedListGeometry.standaloneListSlotForIndex(i, items.length),
            masterRef: widget.masterRef),
      );
}
