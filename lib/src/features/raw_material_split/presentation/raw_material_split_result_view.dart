import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/feedback/worker_order_detail_sheet.dart';
import '../../../core/widgets/feedback/rps_qr_reprint_sheet.dart';
import '../../shared/presentation/widgets/worker_wip_details_sheet.dart';
import '../../../core/widgets/lists/expandable_section_header.dart';
import '../../preparation/presentation/widgets/preparation_cutting_order_summary.dart';
import '../../preparation/presentation/widgets/rezka_mode_options.dart';
import '../../preparation/presentation/widgets/preparation_cut_layout.dart';
import 'raw_split_cut_plan_card.dart';
import '../../../core/widgets/printing/printer_selection_row.dart';
import '../../../core/widgets/feedback/detail_sheet.dart';
import '../../../core/widgets/display/detail_info_row.dart';
import '../logic/history_labels.dart';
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
  }) : onOutput = null;

  const RawSplitDetailsSheet.readOnly(
      {super.key, required this.result, this.onOutput})
      : printerLabel = null,
        showWifiSelector = false,
        wifiPrinter = '',
        onReprint = null,
        onReprintAll = null,
        onSelectPrinter = null,
        onWifiChanged = null;

  final RawSplitResult result;
  final void Function(BuildContext, RawSplitRoll, bool hold)? onOutput;
  final String? printerLabel;
  final bool showWifiSelector;
  final String wifiPrinter;
  final ValueChanged<RawSplitRoll>? onReprint;
  final VoidCallback? onReprintAll;
  final VoidCallback? onSelectPrinter;
  final ValueChanged<String>? onWifiChanged;

  @override
  State<RawSplitDetailsSheet> createState() => _RawSplitDetailsSheetState();
}

class _RawSplitDetailsSheetState extends State<RawSplitDetailsSheet> {
  late String _wifi = widget.wifiPrinter;
  bool _printing = false;
  bool _showCodes = false;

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
    final completedAt = rawSplitTime(result.createdAt);
    final duration = rawSplitDuration(result.durationSeconds);
    final text = theme.textTheme;
    return DetailSheet(
      children: [
        DetailSheetHeader(
          icon: Icons.content_cut,
          title: 'Kesim natijasi',
          subtitle:
              '${result.source.labelName} · ${result.outputs.length} ta rulon',
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 8,
          children: [
            for (final (label, kg) in [
              ('Sarflandi', result.sourceKg),
              ('Olindi', result.outputKg),
              ('Chiqindi', result.wasteKg),
            ])
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UrduAwareText(label, style: text.bodySmall),
                  UrduAwareText('${groupCuttingDigits(rawSplitDisplay(kg))} kg',
                      style: text.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                ],
              ),
          ],
        ),
        const Divider(height: 24),
        DetailInfoRow(
          label: 'Ombor',
          value: result.source.warehouse,
        ),
        if (const {'halves', 'direct', 'small'}.contains(result.cutMode))
          DetailInfoRow(
              label: 'Kesish usuli', value: rezkaModeLabel(result.cutMode!)),
        if (result.cutPositions.isNotEmpty)
          DetailInfoRow(
            label: 'Kesim joylari',
            value: '${result.cutPositions.map(rawSplitDisplay).join(' · ')} mm',
          ),
        if (result.partial)
          DetailInfoRow(
            label: 'Qoldiq',
            value:
                '${rawSplitDisplay(result.remainingLength!)} m · ${rawSplitDisplay(result.remainingKg!)} kg',
          ),
        if (completedAt.isNotEmpty)
          DetailInfoRow(
            label: result.partial ? 'Yechilgan vaqt' : 'Tugatilgan vaqt',
            value: completedAt,
          ),
        if (duration.isNotEmpty)
          DetailInfoRow(label: 'Ish davomiyligi', value: duration),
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
        for (final (index, output) in result.outputs.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _outputCard(context, index, output),
          ),
        if (widget.onOutput == null) ...[
          ExpandableSectionHeader(
            title: localizeUrduUiText('Rulonlarning QR kodlari'),
            leading: const Icon(Icons.qr_code_rounded),
            padding: const EdgeInsets.symmetric(vertical: 8),
            titleStyle: text.titleSmall,
            expanded: _showCodes,
            onTap: () => setState(() => _showCodes = !_showCodes),
          ),
          if (_showCodes)
            for (final (index, roll)
                in [result.source, ...result.outputs].indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 84,
                      child: UrduAwareText(
                          index == 0 ? 'Manba QR' : '$index-rulon',
                          style: text.bodySmall),
                    ),
                    Expanded(
                        child:
                            SelectableText(roll.barcode, style: text.bodySmall)),
                  ],
                ),
              ),
        ],
        if (widget.onReprintAll case final reprintAll?) ...[
          const SizedBox(height: 4),
          if (widget.printerLabel == null)
            OutlinedButton.icon(
              onPressed: _printing ? null : widget.onSelectPrinter,
              icon: const Icon(Icons.print_outlined),
              label: const UrduAwareText('Printer tanlash'),
            )
          else
            PrinterSelectionRow(
              label: widget.printerLabel!,
              showWifiSelector: widget.showWifiSelector,
              wifiPrinter: _wifi,
              onWifiChanged: _printing
                  ? null
                  : (value) {
                      setState(() => _wifi = value);
                      widget.onWifiChanged?.call(value);
                    },
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _printing ? null : () => _run(() async => reprintAll()),
            icon: const Icon(Icons.print_outlined),
            label: const UrduAwareText('Barchasini qayta chop etish'),
          ),
        ],
      ],
    );
  }
  Widget _outputCard(BuildContext context, int index, RawSplitRoll output) {
    const padding = EdgeInsets.symmetric(horizontal: 14, vertical: 10);
    final summary = _SplitRollSummary(
      number: index + 1,
      output: output,
      source: widget.result.source,
    );
    final open = widget.onOutput;
    if (open != null) {
      return WorkerOrderDetailCard(
        padding: EdgeInsets.zero,
        child: WorkerOutputActions(
          onTap: () => open(context, output, false),
          onLongPress: () => open(context, output, true),
          child: Padding(padding: padding, child: summary),
        ),
      );
    }
    return WorkerOrderDetailCard(
      padding: padding,
      child: Row(children: [
        Expanded(child: summary),
        if (widget.onReprint case final reprint?)
          IconButton(
            tooltip: 'Shu rulonni qayta chop etish',
            onPressed: _printing ? null : () => _run(() async => reprint(output)),
            icon: const Icon(Icons.print_outlined),
          ),
      ]),
    );
  }
}

Widget rawSplitOutputQrSheet(RawSplitResult result, RawSplitRoll output,
    Future<String?> Function()? onReprint) {
  return RpsQrReprintSheet(
    title: 'Rulon QR kodi',
    payload: output.barcode,
    itemName: output.labelName,
    details: const [],
    detailsContent: _SplitRollSummary(
      number: result.outputs.indexOf(output) + 1,
      output: output,
      source: result.source,
    ),
    onReprint: onReprint,
    errorMessage: workerOutputPrintError,
  );
}


class _SplitRollSummary extends StatelessWidget {
  const _SplitRollSummary({
    required this.number,
    required this.output,
    required this.source,
  });

  final int number;
  final RawSplitRoll output;
  final RawSplitRoll source;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final length = output.lengthM?.trim() ?? '';
    final lanes = output.lanes;
    final actual = output.astatka;
    final hadavoy = output.isHadavoy;
    final hasHadavoy = lanes.any((lane) => lane.hadavoy);
    final code = actual?.code ?? lanes.singleOrNull?.code;
    final orderMetres = rawSplitOrderMetres(output);
    final titles = {
      for (final order in [...source.cuttingOrders, ...output.cuttingOrders])
        order.code: order.title,
    };
    final orderTitle = titles[code]?.trim() ?? '';
    final showTotal = length.isNotEmpty &&
        (actual != null || code == null || orderMetres == null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        UrduAwareText(
          [
            '$number-rulon',
            '${rawSplitDisplay(output.widthMm)} mm',
            '${rawSplitDisplay(output.micron)} µm',
            if (output.diameterMm case final mm?) 'Ø ${rawSplitDisplay(mm)} mm',
          ].join(' · '),
          style: text.titleSmall?.copyWith(
              color: hadavoy ? theme.hadavoyText : theme.colorScheme.primary,
              fontWeight: FontWeight.w700),
        ),
        if (showTotal)
          _metric(context, 'Jami metraj', '${groupCuttingDigits(rawSplitDisplay(length))} m'),
        if (hadavoy && lanes.length == 1)
          _metric(context, 'Hadavoy',
              orderMetres == null ? '' : '${groupCuttingDigits(orderMetres)} m',
              color: theme.hadavoyText)
        else if (code != null)
          _metric(context, [
            'Buyurtma №$code',
            if (orderTitle.isNotEmpty) orderTitle,
          ].join(' · '), orderMetres == null ? '' : '${groupCuttingDigits(orderMetres)} m')
        else if (lanes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: UrduAwareText(
              '${hasHadavoy ? 'Kadrlar' : 'Buyurtmalar'} · ${rawSplitLaneSummary(lanes, orderTitles: titles)}',
              style: text.bodySmall?.copyWith(
                  color: hasHadavoy ? theme.hadavoyText : null),
            ),
          ),
        if (actual != null)
          PreparationOverrunNote(
            'Astatka',
            hadavoy: hadavoy,
            detail: '${groupCuttingDigits(rawSplitDisplay(actual.metres))} m',
          ),
        _metric(context, 'Sof vazn', '${groupCuttingDigits(rawSplitDisplay(output.kg))} kg'),
        if (output.grossKg != null)
          UrduAwareText(
            'Brutto ${rawSplitDisplay(output.grossKg!)} kg · '
            'Babina ${rawSplitDisplay(output.bobinaKg!)} kg',
            style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
      ],
    );
  }

  Widget _metric(BuildContext context, String label, String value, {Color? color}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          UrduAwareText(label, style: theme.textTheme.bodySmall?.copyWith(
              color: color, fontWeight: color == null ? null : FontWeight.bold)),
          if (value.isNotEmpty)
            UrduAwareText(value, style: theme.textTheme.labelLarge?.copyWith(color: color)),
        ],
      ),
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
