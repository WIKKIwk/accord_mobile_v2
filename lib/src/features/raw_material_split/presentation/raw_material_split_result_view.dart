import 'package:flutter/material.dart';

import '../logic/history_labels.dart';
import '../../../core/widgets/feedback/detail_sheet.dart';
import '../../../core/widgets/display/detail_info_row.dart';
import '../models/raw_material_split_models.dart';
import '../../../core/localization/urdu_aware_text.dart';

/// Bo'lish tafsilotlari pastki varag'i.
///
/// Material tarixi tafsilotlar varag'i bilan bir xil tuzilma; ichida
/// har bir rulon uchun alohida qayta chop etish va barchasini qayta
/// chop etish amallari bor.
class RawSplitDetailsSheet extends StatefulWidget {
  const RawSplitDetailsSheet({
    required this.result,
    required this.printerLabel,
    required this.showWifiSelector,
    required this.wifiPrinter,
    required this.onReprint,
    required this.onReprintAll,
    required this.onSelectPrinter,
    required this.onWifiChanged,
    super.key,
  });

  final RawSplitResult result;
  final String? printerLabel;
  final bool showWifiSelector;
  final String wifiPrinter;
  final ValueChanged<RawSplitRoll> onReprint;
  final VoidCallback onReprintAll;
  final VoidCallback onSelectPrinter;
  final ValueChanged<String> onWifiChanged;

  @override
  State<RawSplitDetailsSheet> createState() => _RawSplitDetailsSheetState();
}

class _RawSplitDetailsSheetState extends State<RawSplitDetailsSheet> {
  late String _wifi = widget.wifiPrinter;
  bool _printing = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_printing) return;
    setState(() => _printing = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = widget.result;
    return DetailSheet(
      children: [
        DetailSheetHeader(
          icon: Icons.content_cut,
          title: rawSplitTitle(result),
          subtitle: rawSplitSubtitle(result),
        ),
        DetailInfoRow(
          label: 'Manba QR',
          value: result.source.barcode,
        ),
        DetailInfoRow(
          label: 'Ombor',
          value: result.source.warehouse,
        ),
        if (result.createdAt != null)
          DetailInfoRow(
            label: 'Vaqti',
            value: result.createdAt!,
          ),
        if (result.issueId != null) ...[
          DetailInfoRow(
            label: 'Farq',
            value: result.differenceLabel,
          ),
          DetailInfoRow(
            label: 'Sabab',
            value: result.issueNote ?? '',
          ),
        ],
        const SizedBox(height: 8),
        for (final output in result.outputs)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      UrduAwareText(
                        '${rawSplitDisplay(output.kg)} kg · '
                        '${rawSplitDisplay(output.widthMm)} mm · '
                        '${rawSplitDisplay(output.micron)} mkm'
                        '${output.lengthM != null && output.lengthM!.isNotEmpty ? ' · ${rawSplitDisplay(output.lengthM!)} m' : ''}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(output.labelName),
                      if (output.grossKg != null)
                        UrduAwareText(
                            'Brutto: ${rawSplitDisplay(output.grossKg!)} kg · '
                            'Babina: ${rawSplitDisplay(output.bobinaKg!)} kg'),
                      if (output.lengthM != null &&
                          output.lengthM!.isNotEmpty)
                        UrduAwareText(
                            'Metri: ${rawSplitDisplay(output.lengthM!)} m'),
                      SelectableText(output.barcode),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Shu rulonni qayta chop etish',
                  onPressed: _printing
                      ? null
                      : () => _run(() async => widget.onReprint(output)),
                  icon: const Icon(Icons.print_outlined),
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        if (widget.printerLabel == null)
          OutlinedButton.icon(
            onPressed: _printing ? null : widget.onSelectPrinter,
            icon: const Icon(Icons.print_outlined),
            label: const UrduAwareText('Printer tanlash'),
          )
        else
          Row(
            children: [
              const Icon(Icons.print_outlined, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: UrduAwareText(
                  'Printer: ${widget.printerLabel}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              if (widget.showWifiSelector)
                DropdownButton<String>(
                  value: _wifi,
                  onChanged: _printing
                      ? null
                      : (value) {
                          if (value == null) return;
                          setState(() => _wifi = value);
                          widget.onWifiChanged(value);
                        },
                  items: const [
                    DropdownMenuItem(
                        value: 'godex', child: UrduAwareText('GoDEX')),
                    DropdownMenuItem(
                        value: 'zebra', child: UrduAwareText('Zebra')),
                  ],
                ),
            ],
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _printing
              ? null
              : () => _run(() async => widget.onReprintAll()),
          icon: const Icon(Icons.print_outlined),
          label: const UrduAwareText('Barchasini qayta chop etish'),
        ),
      ],
    );
  }
}

/// Muammo tafsilotlari pastki varag'i — bir xil uslubda.
class RawSplitIssueDetailsSheet extends StatelessWidget {
  const RawSplitIssueDetailsSheet({
    required this.issue,
    required this.hasResult,
    super.key,
  });

  final RawSplitIssue issue;
  final bool hasResult;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DetailSheet(
      children: [
        DetailSheetHeader(
          icon: Icons.warning_amber_rounded,
          title: issue.source.itemName,
          subtitle: issue.check.message,
        ),
        DetailInfoRow(
          label: 'QR',
          value: issue.source.barcode,
        ),
        DetailInfoRow(
          label: 'Asl',
          value: '${rawSplitDisplay(issue.source.kg)} kg · '
              'Atxot: ${issue.enteredWaste.isEmpty ? 'kiritilmagan' : issue.enteredWaste} kg',
        ),
        for (var i = 0; i < issue.outputs.length; i++)
          DetailInfoRow(
            label: '${i + 1}-rulon',
            value:
                '${rawSplitDisplay(issue.outputs[i]['width_mm'] as String)} mm · '
                'Og‘irlik: ${rawSplitDisplay(issue.outputs[i]['gross_kg'] as String)} kg · '
                'Babina: ${rawSplitDisplay(issue.outputs[i]['bobina_kg'] as String)} kg · '
                'Netto: ${rawSplitDisplay(issue.outputs[i]['kg'] as String)} kg',
          ),
        const SizedBox(height: 8),
        UrduAwareText('Sabab: ${issue.note}'),
        UrduAwareText('${issue.actorName} · ${issue.createdAt.toLocal()}',
            style: theme.textTheme.bodySmall),
        UrduAwareText(hasResult
            ? 'Muammo bo‘yicha rulonlar saqlangan.'
            : 'Muammo sababi qayd etilgan.'),
      ],
    );
  }
}

/// Yuklanish holati — material tarixi bilan bir xil.
/// Bo'sh/xato holati xabari — material tarixi bilan bir xil.
