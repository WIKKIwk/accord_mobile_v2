part of '../production_orders_screen.dart';

class _CompletionRequestsSection extends StatelessWidget {
  const _CompletionRequestsSection({
    required this.requests,
    required this.apparatusCatalog,
    required this.expandedRequestId,
    required this.onExpandedChanged,
  });
  final List<AdminCompletionRequestNotification> requests;
  final List<AdminApparatus> apparatusCatalog;
  final String? expandedRequestId;
  final void Function(AdminCompletionRequestNotification request, bool expanded)
      onExpandedChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            requests.any((request) => !request.decisionRequired)
                ? context.l10n.productionText(
                    'worker.completion.notifications',
                  )
                : context.l10n.productionText(
                    'worker.completion.requests',
                  ),
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 8),
        M3SegmentSpacedColumn(
          padding: EdgeInsets.zero,
          children: [
            for (var index = 0; index < requests.length; index++)
              _CompletionRequestRow(
                slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
                  index,
                  requests.length,
                ),
                request: requests[index],
                apparatusLabel: canonicalApparatusDisplayLabel(
                  requests[index].apparatus,
                  apparatusCatalog,
                ),
                expanded: expandedRequestId == requests[index].eventId.trim(),
                onExpandedChanged: (expanded) =>
                    onExpandedChanged(requests[index], expanded),
              ),
          ],
        ),
      ],
    );
  }
}

class _CompletionRequestRow extends StatelessWidget {
  const _CompletionRequestRow({
    required this.slot,
    required this.request,
    required this.apparatusLabel,
    required this.expanded,
    required this.onExpandedChanged,
  });
  final M3SegmentVerticalSlot slot;
  final AdminCompletionRequestNotification request;
  final String apparatusLabel;
  final bool expanded;
  final ValueChanged<bool> onExpandedChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final code = completionRequestDisplayCode(request);
    final worker = _closedActorLabel(
      displayName: request.workerDisplayName,
      role: request.workerRole,
      ref: request.workerRef,
    );
    final decisionRequired = request.decisionRequired;
    final title = decisionRequired
        ? context.l10n.productionText(
            'worker.completion.zero_title',
            values: {'code': code},
          )
        : context.l10n.productionText(
            'worker.completion.remainder_title',
            values: {'code': code},
          );
    final subtitle = decisionRequired
        ? context.l10n.productionText(
            'worker.completion.zero_subtitle',
            values: {
              'worker': worker,
              'apparatus': apparatusLabel,
            },
          )
        : context.l10n.productionText(
            'worker.completion.remainder_subtitle',
            values: {
              'worker': worker,
              'apparatus': apparatusLabel,
            },
          );

    return ExpandableSummaryCard(
      title: title,
      subtitle: subtitle,
      compact: true,
      backgroundColor:
          (decisionRequired ? scheme.errorContainer : scheme.secondaryContainer)
              .withValues(alpha: 0.32),
      icon: decisionRequired
          ? Icons.priority_high_rounded
          : Icons.info_outline_rounded,
      iconColor: decisionRequired
          ? scheme.onErrorContainer
          : scheme.onSecondaryContainer,
      iconBackground: scheme.errorContainer,
      slot: slot,
      expanded: expanded,
      onExpandedChanged: onExpandedChanged,
      detailsBuilder: (context) => _CompletionRequestDetail(
        request: request,
        apparatusLabel: apparatusLabel,
      ),
    );
  }
}

class _CompletionRequestDetail extends StatelessWidget {
  const _CompletionRequestDetail({
    required this.request,
    required this.apparatusLabel,
  });
  final AdminCompletionRequestNotification request;
  final String apparatusLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final lines = <String>[
      if (request.orderTitle.trim().isNotEmpty)
        '${context.l10n.productionText('worker.completion.product')}: ${request.orderTitle.trim()}',
      if (request.productCode.trim().isNotEmpty)
        '${context.l10n.productionText('worker.completion.code')}: ${request.productCode.trim()}',
      '${context.l10n.productionText('worker.detail.kind.machine')}: $apparatusLabel',
      '${context.l10n.productionText('worker.completion.worker')}: ${_closedActorLabel(
        displayName: request.workerDisplayName,
        role: request.workerRole,
        ref: request.workerRef,
      )}',
      if (_closedLogTimeLabel(request.createdAtUnix).isNotEmpty)
        '${context.l10n.productionText('worker.completion.time')}: ${_closedLogTimeLabel(request.createdAtUnix)}',
    ];
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 58, end: 12, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                line,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Text(
            request.description.trim(),
            style: theme.textTheme.bodyMedium?.copyWith(
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
