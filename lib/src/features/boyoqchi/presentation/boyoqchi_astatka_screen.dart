import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/date_time_formatters.dart';
import '../../../core/session/state/app_session.dart';
import '../models/returned_paint_models.dart';
import '../state/returned_paint_draft_store.dart';
import 'widgets/paint_request_list_page.dart';
import 'widgets/boyoqchi_dock.dart';
import 'widgets/returned_paint_sheet.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/localization/urdu_aware_text.dart';

typedef BoyoqchiAstatkaLoader = Future<ReturnedPaintRequestPage> Function();
typedef BoyoqchiReturnedPaintCompleter = Future<ReturnedPaintRequest> Function(
  ReturnedPaintCompleteSubmission input,
);

class BoyoqchiAstatkaScreen extends StatefulWidget {
  const BoyoqchiAstatkaScreen({
    super.key,
    this.loader,
    this.completer,
  });

  final BoyoqchiAstatkaLoader? loader;
  final BoyoqchiReturnedPaintCompleter? completer;

  @override
  State<BoyoqchiAstatkaScreen> createState() => _BoyoqchiAstatkaScreenState();
}

class _BoyoqchiAstatkaScreenState extends State<BoyoqchiAstatkaScreen> {
  Future<ReturnedPaintRequestPage> _load() {
    return widget.loader?.call() ??
        MobileApi.instance.boyoqchiReturnedPaintRequests(limit: 100);
  }

  Future<void> _openReturnedPaintInput(
    ReturnedPaintRequest request,
    RefreshCallback refresh,
  ) async {
    final scope = returnedPaintBoyoqchiDraftScope(
      actorRef: AppSession.instance.profile?.ref ?? '',
      requestId: request.id,
    );
    final draft = await ReturnedPaintDraftStore.instance.load(
      scope: scope,
      initialImage: request.image,
    );
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => ReturnedPaintSheet(
        draft: draft,
        orderId: request.orderId,
        apparatus: request.apparatus,
        saveLabel: 'Saqlash',
        onSave: (items) async {
          final input = ReturnedPaintCompleteSubmission(
            requestId: request.id,
            items: items,
          );
          await (widget.completer?.call(input) ??
              MobileApi.instance.completeReturnedPaint(input));
          await ReturnedPaintDraftStore.instance.clear(scope);
          if (mounted) await refresh();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PaintRequestListPage(
      title: 'Astatka',
      routeName: AppRoutes.boyoqchiAstatka,
      activeTab: BoyoqchiDockTab.astatka,
      load: _load,
      errorTitle: 'Astatka ma’lumotlari yuklanmadi',
      emptyTitle: 'Hisoblangan Astatka ma’lumotlari hali yo‘q',
      emptyIcon: Icons.inventory_2_outlined,
      detailsBuilder: (request, refresh) => _AstatkaRequestDetails(
        request: request,
        onReturnedPaintRequested: request.waitingForBoyoqchiInput
            ? () => _openReturnedPaintInput(request, refresh)
            : null,
      ),
    );
  }
}

class _AstatkaRequestDetails extends StatelessWidget {
  const _AstatkaRequestDetails({
    required this.request,
    this.onReturnedPaintRequested,
  });

  final ReturnedPaintRequest request;
  final Future<void> Function()? onReturnedPaintRequested;

  @override
  Widget build(BuildContext context) {
    final calculation = request.calculation;
    final waiting = request.waitingForBoyoqchiInput;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AstatkaInfoRow(
          label: 'Order kodi',
          value: _orderCode(request),
          prominent: true,
        ),
        _AstatkaInfoRow(
          label: 'Operator',
          value: _operator(request),
        ),
        _AstatkaInfoRow(
          label: 'Sana va vaqt',
          value: formatLocalDateTime(request.createdAt),
        ),
        if (request.image case final image?) ...[
          const SizedBox(height: 4),
          ReturnedPaintImageView(
            image: image,
            onTap: () => showReturnedPaintImagePreview(
              context,
              image,
              allowDownload: true,
            ),
          ),
        ],
        const Divider(height: 24),
        if (waiting) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.tertiaryContainer.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: UrduAwareText(
                'Qaytarilgan bo‘yoq qiymatlari kiritilmagan. '
                'Rasmdagi qiymatlarni Bo‘yoqchi to‘ldirishi kerak.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onTertiaryContainer,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onReturnedPaintRequested,
            icon: const Icon(Icons.palette_outlined),
            label: const UrduAwareText('Qaytarilgan bo‘yoq'),
          ),
        ] else if (calculation != null) ...[
          _AstatkaInfoRow(
            label: 'Rasxot jami Mix',
            value: _amount(calculation.rasxotMixTotal),
          ),
          _AstatkaInfoRow(
            label: 'Astatka jami Mix',
            value: _amount(calculation.astatkaMixTotal),
          ),
          _AstatkaInfoRow(
            label: 'Rasxot spirt miqdori',
            value: _amount(calculation.rasxotAlcohol),
          ),
          _AstatkaInfoRow(
            label: 'Astatka spirt miqdori',
            value: _amount(calculation.astatkaAlcohol),
          ),
          _AstatkaInfoRow(
            label: 'Yakuniy ishlatilgan spirt',
            value: _amount(calculation.finalUsedAlcohol),
            prominent: true,
          ),
          const Divider(height: 24),
          _AstatkaInfoRow(
            label: 'Rasxot sof bo‘yoq miqdori',
            value: _amount(calculation.rasxotPurePaint),
          ),
          _AstatkaInfoRow(
            label: 'Astatka sof bo‘yoq miqdori',
            value: _amount(calculation.astatkaPurePaint),
          ),
          _AstatkaInfoRow(
            label: 'Yakuniy ishlatilgan bo‘yoq',
            value: _amount(calculation.finalUsedPaint),
            prominent: true,
            bottomPadding: 0,
          ),
        ] else ...[
          UrduAwareText(
            'Ushbu eski hisobot uchun hisoblash ma’lumoti mavjud emas.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

class _AstatkaInfoRow extends StatelessWidget {
  const _AstatkaInfoRow({
    required this.label,
    required this.value,
    this.prominent = false,
    this.bottomPadding = 8,
  });

  final String label;
  final String value;
  final bool prominent;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: prominent ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _orderCode(ReturnedPaintRequest request) {
  final code = request.orderCode.trim();
  if (code.isNotEmpty) return code;
  final orderId = request.orderId.trim();
  return orderId.isEmpty ? '—' : orderId;
}

String _operator(ReturnedPaintRequest request) {
  final displayName = request.senderDisplayName.trim();
  if (displayName.isNotEmpty) return displayName;
  final senderRef = request.senderRef.trim();
  if (senderRef.isEmpty || senderRef.contains(':')) return '—';
  return senderRef;
}

String _amount(String rawValue) {
  var value = rawValue.trim();
  if (value.contains('.')) {
    value =
        value.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  return value.isEmpty ? '—' : '$value kg';
}
