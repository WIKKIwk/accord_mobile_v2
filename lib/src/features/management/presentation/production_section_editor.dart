part of 'director_menu.dart';

typedef _Section = Map<String, dynamic>;

class _Catalog {
  _Catalog(_Section data)
      : sections = (data['items'] as List).cast<_Section>(),
        masters = {
          for (final m in data['masters'] as List)
            m['id'] as String: m['name'] as String
        },
        materials = Map<String, String>.from(data['materials'] as Map);

  final List<_Section> sections;
  final Map<String, String> masters, materials;
}

class _SectionEditor extends StatefulWidget {
  const _SectionEditor({required this.catalog, this.section});
  final _Catalog catalog;
  final _Section? section;
  @override
  State<_SectionEditor> createState() => _SectionEditorState();
}

class _SectionEditorState extends State<_SectionEditor> {
  final scope = currentSessionReadScope();
  late final name =
      TextEditingController(text: widget.section?['name'] as String?);
  late final masters = Set<String>.from(widget.section?['masters'] ?? []);
  late final materials =
      Set<String>.from((widget.section?['materials'] as Map?)?.keys ?? []);
  late bool locked = widget.section?['locked'] == true;
  bool busy = false;
  bool get archived => widget.section?['archived'] == true;
  bool get current => mounted && scope == currentSessionReadScope();
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> _pick(
      String title, Map<String, String> options, Set<String> selected,
      {required bool multiple}) async {
    final items = options.keys
        .where((id) => multiple || !selected.contains(id))
        .toList()
      ..sort((a, b) =>
          options[a]!.toLowerCase().compareTo(options[b]!.toLowerCase()));
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(options.isEmpty
              ? 'Tanlash uchun ma’lumot topilmadi'
              : 'Barchasi tanlangan')));
      return;
    }
    String subtitle(String id) =>
        options.values.where((name) => name == options[id]).length > 1
            ? id
            : '';
    bool matches(String id, String query) =>
        options[id]!.toLowerCase().contains(query.trim().toLowerCase());

    final picked = await showModalBottomSheet<Set<String>>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        sheetAnimationStyle: kM3PickerSheetAnimation,
        builder: (context) {
          void add(String id) => Navigator.pop(context, {...selected, id});
          if (!multiple) {
            return M3PickerSheet<String>(
              title: title,
              hintText: 'Qidirish',
              items: items,
              itemTitle: (id) => options[id]!,
              itemSubtitle: subtitle,
              matchesQuery: matches,
              onSelected: add,
            );
          }
          return M3AsyncPickerSheet<String>(
            title: title,
            hintText: 'Qidirish',
            pageSize: items.length,
            loadPage: (query, offset, limit) async => items
                .where((id) => matches(id, query))
                .skip(offset)
                .take(limit)
                .toList(),
            itemTitle: (id) => options[id]!,
            itemSubtitle: subtitle,
            itemKey: (id) => id,
            multiSelectOnTap: true,
            initialSelectedKeys: selected,
            selectedCountLabel: (count) => '$title ($count)',
            confirmSelectionTooltip: 'Tanlovni saqlash',
            onSelected: add,
            onMultiSelected: (ids) => Navigator.pop(context, <String>{
              ...selected.where((id) => !options.containsKey(id)),
              ...ids,
            }),
          );
        });
    if (picked != null && current) {
      setState(() => selected
        ..clear()
        ..addAll(picked));
    }
  }

  Future<void> _save({bool archive = false}) async {
    if (!current || busy) return;
    if (archive &&
        await showM3ConfirmDialog(
                context: context,
                title: 'Bo‘lim arxivlansinmi?',
                message:
                    'Bu bo‘lim orqali berilgan xomashyo ruxsatlari va sozlamalar bloki bekor qilinadi. Tarix saqlanadi.',
                confirmLabel: 'Arxivlash',
                cancelLabel: 'Bekor qilish') !=
            true) {
      return;
    }
    if (!current || busy) return;
    setState(() => busy = true);
    try {
      final saved = await MobileApi.instance.saveProductionSection(scope, {
        if (widget.section != null) ...{
          'id': widget.section!['id'],
          'revision': widget.section!['revision']
        },
        'name': name.text.trim(),
        'masters': masters.toList(),
        'materials': materials.toList(),
        'locked': locked,
        'archived': archive,
      });
      if (!mounted || !current) return;
      _sectionRevision.value++;
      Navigator.pop(context, saved);
    } catch (e) {
      if (mounted && current) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e is MobileApiException
                ? e.message
                : 'Bo‘lim saqlanmadi. Ro‘yxatni yangilang.')));
      }
    } finally {
      if (current) setState(() => busy = false);
    }
  }

  Widget _selection(String label, IconData icon, Map<String, String> options,
      Set<String> selected,
      {bool multiple = false}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ListTile(
          leading: Icon(icon),
          title: Text(label),
          subtitle: Text('${selected.length} ta tanlangan'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _pick(label, options, selected, multiple: multiple)),
      if (selected.isNotEmpty)
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Wrap(spacing: 6, children: [
              for (final id in selected)
                InputChip(
                    label: Text(options[id] ?? '$id (nofaol)'),
                    onDeleted: () => setState(() => selected.remove(id))),
            ])),
      const SizedBox(height: 8),
    ]);
  }

  Future<void> _settings(String id, bool additional) async {
    if (!current) return;
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => PreparationApparatusWorkersScreen(
                additional: additional,
                target: (
                  sectionId: widget.section!['id'] as String,
                  masterRef: id
                ))));
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.catalog;
    final assigned = (widget.section?['masters'] as List? ?? []).cast<String>();
    final shared = masters
        .where((id) => data.sections.any((s) =>
            s['id'] != widget.section?['id'] &&
            s['archived'] == false &&
            (s['masters'] as List).contains(id)))
        .toList();
    return PopScope(
        canPop: !busy,
        child: AppShell(
            nativeTopBar: true,
            nativeTopBarBottomInset: 0,
            contentPadding: EdgeInsets.zero,
            title:
                widget.section == null ? 'Yangi bo‘lim' : 'Bo‘lim sozlamalari',
            subtitle: '',
            appBarBottomLoading: busy,
            child: Material(
                type: MaterialType.transparency,
                child: AbsorbPointer(
                    absorbing: busy,
                    child: ListView(
                        padding: const EdgeInsets.fromLTRB(4, 4, 4, 40),
                        children: [
                          Card(
                            color: Colors.white,
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                              child: Column(children: [
                                TextField(
                                    controller: name,
                                    maxLength: 100,
                                    onChanged: (_) => setState(() {}),
                                    decoration: const InputDecoration(
                                        labelText: 'Bo‘lim nomi',
                                        prefixIcon:
                                            Icon(Icons.factory_outlined))),
                                _selection('Masterlar', Icons.groups_outlined,
                                    data.masters, masters),
                                _selection('Xomashyolar', Icons.layers_outlined,
                                    data.materials, materials,
                                    multiple: true),
                              ]),
                            ),
                          ),
                          const Text(
                              'Tanlangan xomashyolar bo‘limdagi har bir masterga biriktiriladi.'),
                          SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title:
                                  const Text('Master sozlamalarini bloklash'),
                              subtitle: const Text(
                                  'Master apparat va qo‘shimcha sozlamalarni faqat ko‘radi.'),
                              value: locked,
                              onChanged: (v) => setState(() => locked = v)),
                          if (shared.isNotEmpty)
                            Text(
                                'Bir nechta bo‘limda ishlaydi: ${shared.map((id) => data.masters[id]).join(", ")}. Apparat sozlamalari umumiy. Bir bo‘limdagi blok boshqalarida ham amal qiladi.'),
                          const SizedBox(height: 12),
                          SwitcherAddButton(
                              buttonKey:
                                  const ValueKey('production-section-save'),
                              padding: EdgeInsets.zero,
                              label: archived ? 'Tiklash' : 'Saqlash',
                              icon: Icons.check_rounded,
                              onPressed: busy || name.text.trim().isEmpty
                                  ? null
                                  : () => _save()),
                          if (!archived && widget.section != null) ...[
                            for (final id in assigned.where((id) =>
                                masters.contains(id) &&
                                data.masters.containsKey(id))) ...[
                              Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(10, 22, 10, 8),
                                  child: Text(data.masters[id]!,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium)),
                              M3SegmentSpacedColumn(children: [
                                for (final additional in [false, true])
                                  MenuActionRow(
                                      slot: M3SegmentedListGeometry
                                          .standaloneListSlotForIndex(
                                              additional ? 1 : 0, 2),
                                      title: additional
                                          ? 'Qo‘shimcha sozlamalar'
                                          : 'Apparat sozlamalari',
                                      icon: additional
                                          ? Icons.tune_rounded
                                          : Icons
                                              .precision_manufacturing_outlined,
                                      onTap: () => _settings(id, additional)),
                              ])
                            ],
                            const SizedBox(height: 18),
                            TextButton.icon(
                                icon: const Icon(Icons.archive_outlined),
                                onPressed: () => _save(archive: true),
                                label: const Text('Arxivlash')),
                          ],
                        ])))));
  }
}
