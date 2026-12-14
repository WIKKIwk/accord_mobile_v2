import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';

class OrderDocumentNumberLine extends StatelessWidget {
  const OrderDocumentNumberLine({
    super.key,
    required this.number,
    required this.child,
    this.numberFirst = true,
  });

  final String number;
  final Widget child;
  final bool numberFirst;

  @override
  Widget build(BuildContext context) {
    if (number.isEmpty) return child;
    return LayoutBuilder(
      builder: (context, constraints) {
        final label = ConstrainedBox(
          constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.4),
          child: OrderDocumentNumberLabel(number: number),
        );
        return Row(
          children: [
            if (numberFirst) ...[label, const SizedBox(width: 6)],
            Expanded(child: child),
            if (!numberFirst) ...[const SizedBox(width: 6), label],
          ],
        );
      },
    );
  }
}

class OrderDocumentNumberLabel extends StatelessWidget {
  const OrderDocumentNumberLabel({
    super.key,
    required this.number,
    this.showFullNumber = false,
  });

  final String number;
  final bool showFullNumber;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final label = context.l10n.adminText('production.document_number_field');
    final style = showFullNumber
        ? theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700)
        : theme.textTheme.bodySmall?.copyWith(height: 1.05);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF213A29) : const Color(0xFFDFF3DF),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 6,
          vertical: showFullNumber ? 2 : 0,
        ),
        child: Text(
          showFullNumber ? '$label: $number' : number,
          semanticsLabel: '$label: $number',
          maxLines: showFullNumber ? null : 1,
          overflow: showFullNumber ? TextOverflow.visible : TextOverflow.ellipsis,
          style: style?.copyWith(
            color: dark ? const Color(0xFFADDFB6) : const Color(0xFF1C512D),
          ),
        ),
      ),
    );
  }
}

