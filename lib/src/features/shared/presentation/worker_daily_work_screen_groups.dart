part of 'worker_daily_work_screen.dart';

class _DailyWorkOrderGroupCardState extends State<_DailyWorkOrderGroupCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final group = widget.group;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey('daily-work-order-header-${group.key}'),
                onTap: () => setState(() => _expanded = !_expanded),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 4, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.receipt_long_rounded,
                        size: 20,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: () {
                          final hasOrderTitle =
                              group.orderTitle.trim().isNotEmpty &&
                                  group.orderTitle.trim().toLowerCase() !=
                                      group.orderId.trim().toLowerCase();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (hasOrderTitle) ...[
                                Row(
                                  children: [
                                    Text(
                                      context.l10n
                                          .productionText('worker.daily.order'),
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    UrduAwareText(
                                      ' • ',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: scheme.outline,
                                      ),
                                    ),
                                    Flexible(
                                      child: Text(
                                        group.orderId,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: scheme.primary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  group.orderTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ] else ...[
                                Text(
                                  context.l10n
                                      .productionText('worker.daily.order'),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  group.orderId,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ],
                          );
                        }(),
                      ),
                      const SizedBox(width: 8),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          child: UrduAwareText(
                            '${group.batches.length} ${context.l10n.productionText('worker.daily.wip')}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSecondaryContainer,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        _expanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeInOut,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Column(
                        children: [
                          for (var index = 0;
                              index < group.batches.length;
                              index++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _DailyWorkWipCard(
                                key: ValueKey(
                                  'daily-work-wip-card-${group.batches[index].batchId}',
                                ),
                                batch: group.batches[index],
                                index: index,
                                onLongPress: () =>
                                    widget.onLongPress(group.batches[index]),
                                onEdit: _canCorrectWip(group.batches[index]) &&
                                        !widget.isCorrecting(
                                          group.batches[index],
                                        )
                                    ? () => widget.onEdit(group.batches[index])
                                    : null,
                                apparatusLabel: widget.apparatusLabel,
                              ),
                            ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyWorkSummary extends StatelessWidget {
  const _DailyWorkSummary({
    required this.date,
    required this.workerName,
    required this.metrics,
    required this.onChooseDate,
  });

  final DateTime date;
  final String workerName;
  final List<(String, String)> metrics;
  final VoidCallback onChooseDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card.filled(
      margin: EdgeInsets.zero,
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 10, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.productionText('worker.daily'),
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FilledButton.icon(
                      onPressed: onChooseDate,
                      style: appCompactActionButtonStyle(theme.textTheme),
                      icon: const Icon(Icons.calendar_month_rounded, size: 18),
                      label: Text(
                        context.l10n.productionText('worker.action.select'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            UrduAwareText(
              '${_dailyWorkDateLabel(date)} • $workerName',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, value) in metrics)
                  LabeledMetric(
                    foreground: scheme.onPrimaryContainer,
                    label: label,
                    value: value,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyWorkWipCard extends StatefulWidget {
  const _DailyWorkWipCard({
    super.key,
    required this.batch,
    required this.index,
    required this.onLongPress,
    required this.apparatusLabel,
    this.onEdit,
  });

  final AdminProgressBatch batch;
  final int index;
  final VoidCallback onLongPress;
  final String Function(String value) apparatusLabel;
  final VoidCallback? onEdit;

  @override
  State<_DailyWorkWipCard> createState() => _DailyWorkWipCardState();
}
