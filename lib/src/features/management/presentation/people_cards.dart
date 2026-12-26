part of 'director_views.dart';

Widget _avatar(_Row? row, {double radius = 18, Object? present = _noPresenceBadge}) {
  final image = _txt(row?['card']?['photo']);
  final avatar = CircleAvatar(
      radius: radius,
      backgroundImage: image.isEmpty ? null : MemoryImage(base64Decode(image)),
      child: image.isEmpty
          ? Icon(Icons.person_outline_rounded, size: radius)
          : null);
  if (present == _noPresenceBadge) return avatar;
  final dotColor = switch (present) {
    true => Colors.green,
    false => Colors.red,
    _ => Colors.grey,
  };
  return Builder(
    builder: (context) {
      final border = Theme.of(context).colorScheme.surfaceContainerLowest;
      return SizedBox.square(
        dimension: radius * 2,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            avatar,
            PositionedDirectional(
              end: -1,
              bottom: -1,
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: border, width: 1.8),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

const Object _noPresenceBadge = Object();

String _presence(_Row r) => switch (r['present']) {
      true => 'Ishda',
      false => 'Ishda emas',
      _ => 'Belgilanmagan'
    };
String _role(_Row r) => _txt(AdminUserListEntry.fromJson({
      ...r,
      'principal_role': r['role'] == 'worker' ? 'aparatchi' : r['role'],
      'source': r['role'] == 'worker' ? 'worker' : 'system_user'
    }).roleLabel);
String _statusLabel(_Row r) =>
    _join([_dept(r), r['card']?['position'] ?? _role(r), _presence(r)]);

extension _People on _ViewState {
  Widget peopleList() {
    final depts = staff.map(_dept).where((s) => s.isNotEmpty).toSet().toList()
      ..sort();
    final work = hr ? null : staffWork;
    final machine = staffMachine;
    Map<MachineKey, StaffMachineWork> groups(_Row person) =>
        work?.entries[staffKey(person)] ?? const {};
    final rows = staff
        .where((r) =>
            (machine == null || groups(r).containsKey(machine)) &&
            (department.isEmpty || department == _dept(r)) &&
            (presence.isEmpty || _presence(r) == presence) &&
            _match(search, [
              _name(r),
              r['phone'],
              _dept(r),
              _role(r),
              r['card']?['position']
            ]))
        .toList();
    rows.sort((a, b) {
      if (machine != null && sort != 'Ism') {
        final key = sort == 'Kilogramm' ? 'kg' : 'meters';
        final x = groups(a)[machine]?.totals[key];
        final y = groups(b)[machine]?.totals[key];
        if (x != y) return x == null ? 1 : y == null ? -1 : y.compareTo(x);
      }
      return _name(a).toLowerCase().compareTo(_name(b).toLowerCase());
    });
    return Column(children: [
      if (!hr) period,
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
          child: Row(children: [
            _pick(presence, 'Davomat', ['Ishda', 'Ishda emas', 'Belgilanmagan'],
                (v) => change(() => presence = v)),
            if (depts.isNotEmpty) ...[
              const SizedBox(width: 6),
              _pick(department, 'Bo‘lim', depts,
                  (v) => change(() => department = v)),
            ],
            if (work != null && work.labels.isNotEmpty) ...[
              const SizedBox(width: 6),
              _pick(machine == null ? '' : work.labels[machine]!, 'Apparat',
                  work.labels.values.toList()..sort(), (label) => change(() {
                    staffMachine = label.isEmpty ? null : work.labels.keys
                        .firstWhere((k) => work.labels[k] == label);
                    sort = 'Ism';
                  })),
            ],
            if (machine != null && machine.$2.isNotEmpty) ...[
              const SizedBox(width: 6),
              _pick(sort, 'Saralash', ['Ism', 'Kilogramm', 'Metr'],
                  (v) => change(() => sort = v),
                  clear: false),
            ],
          ]),
        ),
      ),
      Expanded(
          child: _list(rows.length, (i, slot) {
        final r = rows[i];
        final selected = machine == null
            ? groups(r).values.toList()
            : [groups(r)[machine]!];
        final workValue = hr ? '' : _workLabel(selected);
        final displayValue = workValue == '—' ? '' : workValue;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        return SummaryCard(
            slot: slot,
            cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
            minHeight: 61,
            padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 12, 8),
            leading: _avatar(r, radius: 17, present: r['present']),
            title: _name(r),
            subtitle: _statusLabel(r),
            titleMaxLines: 1,
            subtitleMaxLines: 1,
            titleStyle: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            subtitleStyle: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.05,
            ),
            value: displayValue,
            valueMaxLines: 1,
            valueStyle: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            showChevron: false,
            onTap: () => hr ? editRecord(r) : personDetails(r, selected));
      }, onRefresh: reload)),
    ]);
  }

  Future<void> personDetails(_Row r, List<StaffMachineWork> work) {
    final c = r['card'];
    final user = AdminUserListEntry.fromJson({
      ...r,
      'principal_role': r['role'] == 'worker' ? 'aparatchi' : r['role'],
      'source': r['role'] == 'worker' ? 'worker' : 'system_user'
    });
    final infoFields = <(String, String)>[
      if (_join([r['phone'], _role(r), r['level']]).isNotEmpty)
        ('Lavozim', _join([_role(r), r['level']])),
      if (_txt(r['phone']).isNotEmpty) ('Telefon', _txt(r['phone'])),
      (
        'Tug‘ilgan sana',
        _txt(c?['birth_date']).isEmpty ? 'Kiritilmagan' : _txt(c?['birth_date'])
      ),
      if (_join([
        sections[_area(r)] ?? _areas[_area(r)],
        _dept(r),
        c?['position']
      ]).isNotEmpty)
        (
          'Bo‘lim',
          _join([
            sections[_area(r)] ?? _areas[_area(r)],
            _dept(r),
            c?['position']
          ])
        ),
      if (_join([r['work_date'], _presence(r)]).isNotEmpty)
        ('Davomat', _join([r['work_date'], _presence(r)])),
    ];
    return _open(
        context,
        _name(r),
        Builder(builder: (ctx) {
          final scheme = Theme.of(ctx).colorScheme;
          final dividerColor = scheme.outlineVariant.withValues(alpha: 0.45);
          return ListView(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
              children: [
                Material(
                  color: scheme.surfaceContainerLowest,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                  clipBehavior: Clip.antiAlias,
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                      child: Row(children: [
                        _avatar(r, radius: 26, present: r['present']),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_name(r),
                                  style: Theme.of(ctx)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 2),
                              Text(
                                _join([r['phone'], _role(r), r['level']]),
                                style: Theme.of(ctx)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                        color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ]),
                    ),
                    for (var i = 0; i < infoFields.length; i++) ...[
                      Divider(
                          height: 1,
                          thickness: 1,
                          indent: 18,
                          endIndent: 18,
                          color: dividerColor),
                      GroupedInfoRow(
                        label: infoFields[i].$1,
                        value: infoFields[i].$2,
                        isFirst: false,
                        isLast: i == infoFields.length - 1,
                      ),
                    ],
                  ]),
                ),
                const SizedBox(height: 8),
                ...staffReport(r, work),
                const SizedBox(height: 8),
                MenuActionRow(
                  slot: _slot(0, 1),
                  title: 'ERP profili va faoliyat',
                  icon: Icons.badge_outlined,
                  onTap: () => Navigator.of(ctx).pushNamed(
                      AppRoutes.adminWorkerDetail,
                      arguments: user),
                ),
              ]);
        }));
  }

  Widget incidentList() {
    final rows = incidents
        .where(
            (r) => _match(search, [r['place'], r['description'], r['action']]))
        .toList();
    return Column(children: [
      period,
      FilledButton.icon(
          onPressed: () => editRecord(),
          icon: const Icon(Icons.add),
          label: const Text('Hodisa kiritish')),
      Expanded(child: sources(rows, onRefresh: reload))
    ]);
  }
}

Widget _pick(String value, String label, List<String> choices,
        ValueChanged<String> select, {bool clear = true}) =>
    Builder(builder: (context) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final hasSelection = value.isNotEmpty && (clear || value != 'Ism');
      final text = value.isEmpty ? label : '$label: $value';
      return PopupMenuButton<String>(
        onSelected: select,
        itemBuilder: (_) => [
          if (clear) const PopupMenuItem(value: '', child: Text('Barchasi')),
          for (final v in choices) PopupMenuItem(value: v, child: Text(v))
        ],
        child: Material(
          color: hasSelection
              ? scheme.secondaryContainer
              : scheme.surfaceContainerLowest,
          elevation: 2,
          shadowColor: scheme.shadow.withValues(alpha: 0.18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(
                text,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: hasSelection
                      ? scheme.onSecondaryContainer
                      : scheme.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.expand_more_rounded,
                size: 18,
                color: hasSelection
                    ? scheme.onSecondaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ]),
          ),
        ),
      );
    });

class _RecordForm extends StatefulWidget {
  const _RecordForm(
      {required this.person, required this.scope, required this.sections});
  final Map<String, String> sections;
  final _Row? person;
  final String scope;
  @override
  State<_RecordForm> createState() => _RecordFormState();
}

class _RecordFormState extends State<_RecordForm> {
  late final _Row? r = widget.person;
  late final _Row fields = {...?r?['card'] as _Row?};
  late String area = _area(r ?? {}).isEmpty
      ? (r?['role'] == 'tayyorlov_masteri' ? 'shared' : 'qadoq')
      : _area(r!);
  late bool? present = r?['present'];
  DateTime occurred = DateTime.now().toUtc().add(const Duration(hours: 5));
  final id = DateTime.now().microsecondsSinceEpoch.toString();
  bool busy = false;
  String problem = '';
  bool get valid => mounted && widget.scope == currentSessionReadScope();

  Future<void> photo() async {
    try {
      final image = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 220,
          maxHeight: 220,
          imageQuality: 68);
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (!valid) return;
      setState(() {
        if (bytes.length > 49152) {
          problem = 'Kichikroq surat tanlang';
        } else {
          fields['photo'] = base64Encode(bytes);
          problem = '';
        }
      });
    } catch (_) {
      if (valid) setState(() => problem = 'Surat yuklanmadi');
    }
  }

  Future<void> date() async {
    final now = DateTime.now().toUtc().add(const Duration(hours: 5));
    final d = await showDatePicker(
        context: context,
        initialDate: r == null
            ? occurred
            : DateTime.tryParse(_txt(fields['birth_date'])) ??
                DateTime(now.year - 25),
        firstDate: DateTime(r == null ? 1970 : 1900),
        lastDate: now);
    if (!mounted || !valid || d == null) return;
    if (r != null) {
      setState(
          () => fields['birth_date'] = d.toIso8601String().split('T').first);
    } else {
      final time = await showTimePicker(
          context: context, initialTime: TimeOfDay.fromDateTime(occurred));
      if (!valid || time == null) return;
      setState(() => occurred =
          DateTime.utc(d.year, d.month, d.day, time.hour, time.minute));
    }
  }

  Future<void> save() async {
    if (!valid || busy) return;
    final person = r;
    final name = _txt(fields['name'] ?? person?['name']);
    if (person != null
        ? name.isEmpty
        : _txt(fields['place']).isEmpty ||
            _txt(fields['description']).isEmpty) {
      setState(() => problem = 'Majburiy maydonlarni to‘ldiring');
      return;
    }
    setState(() {
      busy = true;
      problem = '';
    });
    final data = person == null
        ? <String, dynamic>{
            'id': id,
            'area': area,
            'occurred_at':
                occurred.subtract(const Duration(hours: 5)).toIso8601String(),
            'place': fields['place'],
            'description': fields['description'],
            'action': _txt(fields['action']),
          }
        : <String, dynamic>{
            'id': person['id'],
            'role': person['role'],
            'revision': person['revision'],
            'work_date': person['work_date'],
            'name': name,
            'area': area,
            'present': present,
            for (final key in ['department', 'position', 'birth_date', 'photo'])
              key: _txt(fields[key]),
          };
    try {
      await MobileApi.instance
          .savePeopleRecord(widget.scope, data, incident: person == null);
      if (mounted && valid) Navigator.pop(context, true);
    } catch (e) {
      if (valid) {
        setState(() {
          busy = false;
          problem = e is StateError
              ? e.message
              : 'Saqlanmadi. Sana, maydonlar va aloqani tekshiring.';
        });
      }
    }
  }

  Widget field(String key, String label, {int lines = 1}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextFormField(
          initialValue:
              _txt(fields[key] ?? (key == 'name' ? (r?['name']) : null)),
          maxLines: lines,
          maxLength: lines == 1 ? 100 : 800,
          decoration: InputDecoration(labelText: label, counterText: ''),
          onChanged: (v) => fields[key] = v));

  @override
  Widget build(BuildContext context) => AppShell(
      nativeTopBar: true,
      title: r == null ? 'Baxtsiz hodisa' : 'Xodim kartasi',
      subtitle: '',
      child: Material(
          type: MaterialType.transparency,
          child: AbsorbPointer(
              absorbing: busy,
              child: ListView(padding: const EdgeInsets.all(14), children: [
                if (r != null) ...[
                  _avatar({'card': fields}, radius: 42),
                  TextButton(
                      onPressed: photo, child: const Text('Surat tanlash')),
                  field('name', 'To‘liq ism *'),
                  field('department', 'Bo‘lim'),
                  field('position', 'Lavozim'),
                ],
                if (r?['role'] != 'tayyorlov_masteri')
                  DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: area,
                      decoration: const InputDecoration(labelText: 'Yo‘nalish'),
                      items: [
                        for (final a in <String, String>{
                          'qadoq': 'Qadoq',
                          'shared': 'Umumiy',
                          ...widget.sections,
                          if (!widget.sections.containsKey(area))
                            area: _areas[area] ?? 'Arxivdagi bo‘lim',
                        }.entries)
                          DropdownMenuItem(value: a.key, child: Text(a.value))
                      ],
                      onChanged: (v) => setState(() => area = v!)),
                ListTile(
                    onTap: date,
                    leading: const Icon(Icons.calendar_month_outlined),
                    title: Text(r == null
                        ? 'Hodisa vaqti (Toshkent)'
                        : 'Tug‘ilgan sana'),
                    subtitle: Text(r == null
                        ? _when(occurred
                            .subtract(const Duration(hours: 5))
                            .toIso8601String())
                        : _txt(fields['birth_date'] ?? 'Tanlash'))),
                if (r != null) ...[
                  Text('Davomat · ${r!['work_date']}'),
                  Wrap(spacing: 8, children: [
                    for (final value in [true, false])
                      ChoiceChip(
                          label: Text(value ? 'Ishda' : 'Ishda emas'),
                          selected: present == value,
                          onSelected: (_) => setState(() => present = value))
                  ]),
                ] else ...[
                  field('place', 'Hodisa joyi *'),
                  field('description', 'Nima bo‘ldi? *', lines: 4),
                  field('action', 'Ko‘rilgan choralar', lines: 3),
                ],
                if (problem.isNotEmpty)
                  Text(problem,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: busy ? null : save,
                    child: Text(busy ? 'Saqlanmoqda…' : 'Saqlash')),
              ]))));
}
