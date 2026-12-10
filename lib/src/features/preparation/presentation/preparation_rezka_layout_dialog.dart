import 'package:flutter/material.dart';

import '../../../core/formatters/quantity_formatters.dart';
import '../logic/preparation_cutting.dart';

typedef RezkaLaneDraft = ({String orderId, String label, double width});

Future<List<String>?> confirmPreparationRezkaLayout(
  BuildContext context, {
  required Map<String, dynamic>? settings,
  required CuttingRun run,
  required Map<String, ({String label, double width})> orders,
  List<String> previousOrder = const [],
}) async {
  if (settings?['rezka_apparatus_enabled'] != true && previousOrder.isEmpty) {
    return const [];
  }
  final count = run.lanes.values.fold(0, (sum, count) => sum + count);
  if (count < 2 || run.variants.isNotEmpty) {
    if (previousOrder.isNotEmpty) {
      throw const FormatException(
          'Rezka sxemasiga kamida ikkita kadr va variantsiz bichim kerak.');
    }
    if (count < 2) return const [];
    final continueManually = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Variantli bichim'),
        content:
            const Text('Bu bichim odatdagi qo‘lda kesish oqimida ochiladi.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Bekor qilish')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Davom etish')),
        ],
      ),
    );
    return continueManually == true ? const [] : null;
  }
  if (count > 100 ||
      settings?['rezka_setup'] == null ||
      settings?['rezka_apparatus_enabled'] != true) {
    throw const FormatException(
        'Katta va Kichik Rezka sozlangan bo‘lishi va bichimda ko‘pi bilan 100 ta kadr bo‘lishi kerak.');
  }
  final remaining = Map<String, int>.of(run.lanes);
  final order = <String>[];
  for (final id in previousOrder) {
    final left = remaining[id] ?? 0;
    if (left == 0) continue;
    order.add(id);
    remaining[id] = left - 1;
  }
  for (final id in orders.keys) {
    order.addAll(List.filled(remaining[id] ?? 0, id));
  }
  if (order.length != count) {
    throw const FormatException('Bichimdagi buyurtmalarni qayta yuklang.');
  }
  return pickPreparationRezkaLaneOrder(context, [
    for (final id in order)
      (orderId: id, label: orders[id]!.label, width: orders[id]!.width),
  ]);
}

Future<List<String>?> pickPreparationRezkaLaneOrder(
  BuildContext context,
  List<RezkaLaneDraft> lanes,
) {
  final indexes = List.generate(lanes.length, (index) => index);
  return showDialog<List<String>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Kadrlarning chapdan o‘ngga tartibi'),
        content: SizedBox(
          width: 440,
          height: (lanes.length * 72.0 + 48).clamp(140.0, 380.0).toDouble(),
          child: Column(
            children: [
              const Text(
                  'Rulondagi haqiqiy ketma-ketlikka moslab kadrlarni suring.'),
              Expanded(
                child: ReorderableListView(
                  onReorderItem: (from, to) => setState(() {
                    indexes.insert(to, indexes.removeAt(from));
                  }),
                  children: [
                    for (final (position, index) in indexes.indexed)
                      ListTile(
                        key: ValueKey(index),
                        leading: Text('${position + 1}'),
                        title: Text(lanes[index].label),
                        subtitle: Text(
                            '${formatQuantity(lanes[index].width, decimalPlaces: 6, trimTrailingZeros: true)} mm'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Bekor qilish')),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              [for (final index in indexes) lanes[index].orderId],
            ),
            child: const Text('Tartibni tasdiqlash'),
          ),
        ],
      ),
    ),
  );
}
