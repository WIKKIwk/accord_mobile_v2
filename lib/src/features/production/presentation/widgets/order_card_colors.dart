import 'package:material_ui/material_ui.dart';

import '../../logic/order_card_tone.dart';
import 'production_sequence_row.dart';

Color? orderCardBackgroundColor(
  BuildContext context,
  OrderCardTone tone,
) {
  if (tone == OrderCardTone.neutral) {
    return null;
  }
  final accent = switch (tone) {
    OrderCardTone.printPreflight ||
    OrderCardTone.printPreflightPassed =>
      Colors.transparent,
    OrderCardTone.inProgress => productionSequenceInProgressAccent,
    OrderCardTone.waitingNextStage => const Color(0xFF1565C0),
    OrderCardTone.paused => productionSequencePausedAccent,
    OrderCardTone.frozen => productionSequenceFrozenAccent,
    OrderCardTone.issue => const Color(0xFFC62828),
    OrderCardTone.completed => const Color(0xFF2E7D32),
    OrderCardTone.neutral => Colors.transparent,
  };
  return productionSequenceTint(context, accent);
}

Gradient? orderCardBackgroundGradient(OrderCardTone tone) {
  if (tone == OrderCardTone.printPreflightPassed) {
    return const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF4B8F2F),
        Color(0xFF9BD34B),
        Color(0xFFD9F294),
        Colors.white,
      ],
      stops: [0.0, 0.38, 0.70, 1.0],
    );
  }
  if (tone != OrderCardTone.printPreflight) return null;
  return const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF7E86A8),
      Color(0xFFE5BFC4),
      Color(0xFFF4FAFC),
    ],
    stops: [0.0, 0.52, 1.0],
  );
}
