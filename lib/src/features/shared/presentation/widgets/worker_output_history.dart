import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/urdu_aware_text.dart';
import '../../../../core/widgets/scanner/raw_material_scan_dialog.dart';
import 'worker_wip_details_sheet.dart';

/// The report stays scoped to the outputs loaded by the calling worker page.
class WorkerOutputHistory<T> extends StatefulWidget {
  const WorkerOutputHistory({
    super.key,
    this.sheetKey,
    required this.title,
    required this.subtitle,
    required this.items,
    required this.summary,
    required this.itemBuilder,
    this.placeholder,
    this.beforeSummary,
    this.newestFirst = false,
    this.compact = false,
    this.qrFor,
    this.searchTitle,
    this.manualLabel,
    this.notFoundLabel,
  });

  final Key? sheetKey;
  final String title, subtitle;
  final List<T> items;
  final Widget summary;
  final Widget Function(T item, int index) itemBuilder;
  final Widget? placeholder, beforeSummary;
  final bool newestFirst, compact;
  final String Function(T item)? qrFor;
  final String? searchTitle, manualLabel, notFoundLabel;

  @override
  State<WorkerOutputHistory<T>> createState() => _WorkerOutputHistoryState<T>();
}

class _WorkerOutputHistoryState<T> extends State<WorkerOutputHistory<T>> {
  int? _searchIndex;
  bool _searchingQr = false;
  bool _searchNotFound = false;

  String get _searchTitle =>
      widget.searchTitle ??
      context.l10n.productionText('worker.wip.history.search_qr');

  Future<void> _searchQr() async {
    if (_searchingQr) return;
    setState(() {
      _searchingQr = true;
      _searchNotFound = false;
    });
    try {
      final scanned = await showRawMaterialScanDialog(
        context,
        title: _searchTitle,
        manualLabel: widget.manualLabel ??
            context.l10n.productionText('worker.wip.history.enter_qr'),
      );
      if (!mounted || scanned == null) return;
      final qr = scanned.trim().toUpperCase();
      final index = widget.items.indexWhere(
        (item) => widget.qrFor!(item).trim().toUpperCase() == qr,
      );
      setState(() {
        _searchIndex = index < 0 ? null : index;
        _searchNotFound = index < 0;
      });
    } finally {
      if (mounted) setState(() => _searchingQr = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final items = widget.items;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;

    final compact = widget.compact;
    final search = widget.qrFor != null;
    final onSearch =
        !_searchingQr && widget.placeholder == null && items.isNotEmpty
            ? _searchQr
            : null;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          widget.subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    return SafeArea(
      key: widget.sheetKey,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (compact && search)
                Row(children: [
                  Expanded(child: heading),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    key: const ValueKey('worker-wip-search-qr'),
                    tooltip: _searchTitle,
                    onPressed: onSearch,
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                  ),
                ])
              else
                heading,
              SizedBox(height: compact ? 8 : 16),
              Flexible(
                fit: compact ? FlexFit.loose : FlexFit.tight,
                child: widget.placeholder ??
                    ListView(
                      key: const ValueKey('worker-wip-history-sheet'),
                      shrinkWrap: compact,
                      padding: compact
                          ? EdgeInsets.zero
                          : const EdgeInsets.only(bottom: 8),
                      children: [
                        if (widget.beforeSummary case final header?) header,
                        widget.summary,
                        if (!compact) const SizedBox(height: 12),
                        for (final index in widget.newestFirst
                            ? List.generate(
                                items.length, (i) => items.length - 1 - i)
                            : List.generate(items.length, (i) => i))
                          if (_searchIndex == null || index == _searchIndex)
                            Padding(
                              padding: compact
                                  ? EdgeInsets.zero
                                  : const EdgeInsets.only(bottom: 10),
                              child: widget.itemBuilder(items[index], index),
                            ),
                      ],
                    ),
              ),
              if (search) ...[
                if (_searchNotFound) ...[
                  const SizedBox(height: 8),
                  Text(
                    widget.notFoundLabel ??
                        context.l10n.productionText(
                          'worker.wip.history.qr_not_found',
                        ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.error,
                    ),
                  ),
                ],
                if (_searchIndex != null)
                  TextButton.icon(
                    key: const ValueKey('worker-wip-show-all'),
                    onPressed: () => setState(() {
                      _searchIndex = null;
                      _searchNotFound = false;
                    }),
                    icon: const Icon(Icons.list_rounded),
                    label: Text(context.l10n.productionText(
                      'worker.wip.history.show_all',
                    )),
                  ),
                if (!compact) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const ValueKey('worker-wip-search-qr'),
                    onPressed: onSearch,
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: Text(_searchTitle),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class WorkerOutputSummary extends StatelessWidget {
  const WorkerOutputSummary(
      {super.key,
      required this.title,
      this.description,
      required this.children});
  final String title;
  final String? description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card.filled(
      key: const ValueKey('worker-wip-count'),
      color: scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: scheme.onTertiaryContainer,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            if (description != null) const SizedBox(height: 4),
            if (description != null)
              Text(
                description!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onTertiaryContainer,
                    ),
              ),
            ...children,
          ],
        ),
      ),
    );
  }
}

class WorkerOutputTotalLine extends StatelessWidget {
  const WorkerOutputTotalLine(
      {super.key,
      required this.label,
      required this.value,
      this.missingCount = 0});
  final String label, value;
  final int missingCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onTertiaryContainer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: $value',
          style: theme.textTheme.bodySmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (missingCount > 0)
          Text(
            context.l10n.productionText(
              'worker.wip.history.partial_total',
              values: {'count': missingCount},
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
      ],
    );
  }
}

class WorkerOutputCard extends StatelessWidget {
  const WorkerOutputCard({
    super.key,
    required this.index,
    required this.title,
    required this.children,
    this.status,
    this.onTap,
    this.onLongPress,
  });
  final int index;
  final String title;
  final List<Widget> children;
  final Widget? status;
  final VoidCallback? onTap, onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card.filled(
      color: scheme.surfaceContainerHighest,
      child: WorkerOutputActions(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: scheme.secondaryContainer,
                    foregroundColor: scheme.onSecondaryContainer,
                    child: UrduAwareText('${index + 1}'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (status case final status?) ...[
                    const SizedBox(width: 8),
                    Flexible(child: status),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}
