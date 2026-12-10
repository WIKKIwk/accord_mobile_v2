import 'package:flutter/material.dart';

Future<Map<String, Object?>?> showPreparationRezkaSetup(
  BuildContext context,
  List<({String id, String name, int? maxWidth})> machines,
  Map<String, dynamic>? saved,
) {
  final ids = {for (final machine in machines) machine.id};
  final selected = <String, String?>{};
  final widths = <String, String>{};
  for (final key in ['large', 'small']) {
    final machine = saved?[key] as Map?;
    final id = machine?['apparatus_id'] as String?;
    selected[key] = ids.contains(id) ? id : null;
    widths[key] =
        machine?['max_width_mm']?.toString() ?? (key == 'small' ? '1600' : '');
  }
  final form = GlobalKey<FormState>();
  return showDialog<Map<String, Object?>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Rezka apparatlari'),
        content: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (key, label) in [
                  ('large', 'Katta Rezka'),
                  ('small', 'Kichik Rezka'),
                ]) ...[
                  DropdownButtonFormField<String>(
                    initialValue: selected[key],
                    decoration: InputDecoration(labelText: label),
                    isExpanded: true,
                    items: [
                      for (final machine in machines)
                        DropdownMenuItem(
                            value: machine.id, child: Text(machine.name)),
                    ],
                    onChanged: (id) => setState(() => selected[key] = id),
                    validator: (id) => id == null
                        ? 'Apparatni tanlang'
                        : selected['large'] == selected['small']
                            ? 'Apparatlar har xil bo‘lishi kerak'
                            : null,
                  ),
                  TextFormField(
                    initialValue: widths[key],
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: '$label maksimal kirish eni',
                      suffixText: 'mm',
                    ),
                    onChanged: (value) => widths[key] = value,
                    validator: (value) {
                      final width = int.tryParse(value?.trim() ?? '');
                      if (width == null || width < 1 || width > 4294967295) {
                        return 'Musbat butun en kiriting';
                      }
                      if (key == 'small' && width > 1600) {
                        return 'Kichik Rezka limiti 1600 mm';
                      }
                      final limit = machines
                          .where((machine) => machine.id == selected[key])
                          .firstOrNull
                          ?.maxWidth;
                      if (limit != null && width > limit) {
                        return 'Apparat limiti $limit mm';
                      }
                      if (key == 'large' &&
                          width <=
                              (int.tryParse(widths['small']!.trim()) ?? 0)) {
                        return 'Kichik Rezka enidan katta bo‘lsin';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Bekor qilish'),
          ),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              Navigator.pop(context, {
                for (final key in ['large', 'small'])
                  key: {
                    'apparatus_id': selected[key]!,
                    'max_width_mm': int.parse(widths[key]!.trim()),
                  },
              });
            },
            child: const Text('Saqlash'),
          ),
        ],
      ),
    ),
  );
}
