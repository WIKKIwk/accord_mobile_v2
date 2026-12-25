part of 'director_menu.dart';

class _DirectorSectionHome extends StatefulWidget {
  const _DirectorSectionHome({required this.catalog, required this.section});

  final _Catalog catalog;
  final _Section section;

  @override
  State<_DirectorSectionHome> createState() => _DirectorSectionHomeState();
}

class _DirectorSectionHomeState extends State<_DirectorSectionHome> {
  final scope = currentSessionReadScope();
  late final masters = List<String>.from(widget.section['masters'] as List);
  late String? master = masters.firstOrNull;
  bool busy = false;

  bool get current =>
      mounted &&
      currentSessionReadScope() == scope &&
      ModalRoute.of(context)?.isCurrent == true;

  Future<void> _settings() async {
    if (!current || busy) return;
    final saved = await Navigator.of(context).push<_Section>(MaterialPageRoute(
        builder: (_) =>
            _SectionEditor(catalog: widget.catalog, section: widget.section)));
    if (mounted && current && saved != null) Navigator.pop(context);
  }

  Future<void> _open(String route) async {
    final id = master;
    if (busy || !current) return;
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Bo‘limga master biriktirilmagan'),
        action: SnackBarAction(label: 'Biriktirish', onPressed: _settings),
      ));
      return;
    }
    setState(() => busy = true);
    final session = AppSession.instance;
    try {
      final target = await MobileApi.instance
          .preparationWorkspace(scope, widget.section['id'] as String, id);
      if (!mounted || !current) return;
      session.enterPreparation(target);
      try {
        await Navigator.of(context).pushNamed(route);
      } finally {
        session.leavePreparation(target);
      }
    } catch (_) {
      if (mounted && current) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Master ma’lumotlarini yuklab bo‘lmadi. Qayta urinib ko‘ring.')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppShell(
        title: widget.section['name'] as String,
        subtitle: '',
        nativeTopBar: true,
        showProfileAction: false,
        appBarBottomLoading: busy,
        contentPadding: EdgeInsets.zero,
        backFallbackRoute: AppRoutes.directorHome,
        drawer: DirectorMenu(
            drawer: true,
            onNavigate: (route) => DrawerNavigation.openRoute(context, route)),
        bottom: const DirectorDock(),
        actions: [
          if (masters.length > 1)
            PopupMenuButton<String>(
              tooltip: 'Master',
              enabled: !busy,
              initialValue: master,
              onSelected: (value) => setState(() => master = value),
              itemBuilder: (_) => [
                for (final id in masters)
                  CheckedPopupMenuItem(
                      value: id,
                      checked: master == id,
                      child: Text(widget.catalog.masters[id] ?? id)),
              ],
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 84),
                    child: Text(widget.catalog.masters[master] ?? master!,
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
                const Icon(Icons.arrow_drop_down),
              ]),
            ),
          IconButton(
              tooltip: 'Statistika',
              icon: const Icon(Icons.assessment_outlined),
              onPressed: busy
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) =>
                          DirectorView.production(widget.section)))),
          IconButton(
              tooltip: 'Bo‘lim sozlamalari',
              icon: const Icon(Icons.settings_outlined),
              onPressed: busy ? null : _settings),
        ],
        child: ListView(
          padding: const EdgeInsets.only(top: 4, bottom: 24),
          children: [PreparationHomeCards(director: true, onOpen: _open)],
        ),
      );
}
