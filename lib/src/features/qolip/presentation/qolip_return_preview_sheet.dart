import 'package:material_ui/material_ui.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../shared/models/app_models.dart';
import 'qolip_checkout_return.dart';

Future<QolipCheckoutEntry?> showQolipReturnPreviewSheet(
    BuildContext context, String qolipCode,
    {bool readOnly = false}) {
  return showModalBottomSheet<QolipCheckoutEntry>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        _QolipReturnPreviewSheet(qolipCode: qolipCode, readOnly: readOnly),
  );
}

class _QolipReturnPreviewSheet extends StatefulWidget {
  const _QolipReturnPreviewSheet(
      {required this.qolipCode, required this.readOnly});
  final bool readOnly;

  final String qolipCode;

  @override
  State<_QolipReturnPreviewSheet> createState() =>
      _QolipReturnPreviewSheetState();
}

class _QolipReturnPreviewSheetState extends State<_QolipReturnPreviewSheet> {
  late Future<QolipReturnPreview> _preview;

  @override
  void initState() {
    super.initState();
    _preview = _load();
  }

  Future<QolipReturnPreview> _load() =>
      MobileApi.instance.qolipCheckoutReturnPreview(widget.qolipCode);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: FutureBuilder<QolipReturnPreview>(
          future: _preview,
          builder: (context, snapshot) {
            final loading = snapshot.connectionState != ConnectionState.done;
            final preview = loading ? null : snapshot.data;
            final checkout = preview?.checkout;
            final apparatusNames = preview?.apparatusNames ?? const [];
            final hasApparatus = apparatusNames.isNotEmpty;
            final canReturn = checkout != null && preview?.canReturn == true;
            final cell =
                checkout == null ? null : knownQolipReturnCell(checkout);
            final returnPlace = [
              if (checkout != null && checkout.block.trim().isNotEmpty)
                checkout.block,
              if (cell != null) cell,
            ].join(' · ');
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(checkout?.qolipCode ?? widget.qolipCode, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 12),
                if (loading)
                  const LinearProgressIndicator()
                else if (preview == null) ...[
                  Text(qolipErrorMessage(
                    snapshot.error ?? StateError('Missing return preview'),
                    fallback: l10n.qolipStorageText('return_preview_failed'),
                    l10n: l10n,
                  )),
                  TextButton(
                    onPressed: () => setState(() => _preview = _load()),
                    child: Text(l10n.qolipStorageText('retry')),
                  ),
                ] else ...[
                  Text(
                    l10n.qolipStorageText(
                      checkout != null
                          ? 'on_loan'
                          : hasApparatus
                              ? 'on_apparatus'
                              : 'return_details',
                    ),
                    style: theme.textTheme.titleMedium,
                  ),
                  if (preview.mold.description.isNotEmpty)
                    Text(preview.mold.description),
                  if (preview.mold.activity.isNotEmpty)
                    Text(
                        '${l10n.qolipManagementText('usage')} · ${preview.mold.activity}'),
                  if (checkout != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text([
                        l10n.qolipText('checkouts.issued_to'),
                        checkout.issuedToName.trim().isEmpty
                            ? l10n.qolipText('checkouts.unknown_worker')
                            : checkout.issuedToName,
                      ].join(' · ')),
                    ),
                  if (hasApparatus && preview.mold.activity.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(apparatusNames.join(', ')),
                    ),
                  if (checkout != null && returnPlace.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text([
                        l10n.qolipText('checkouts.cell'),
                        returnPlace,
                      ].join(' · ')),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.qolipStorageText(
                      canReturn
                          ? (cell == null
                              ? 'return_choose_cell'
                              : 'return_ready')
                          : hasApparatus
                              ? 'return_wait_apparatus'
                              : 'return_no_checkout',
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(l10n.qolipStorageText('cancel')),
                      ),
                      if (!widget.readOnly)
                        FilledButton(
                          onPressed: canReturn
                              ? () => Navigator.pop(context, checkout)
                              : null,
                          child: Text(l10n.qolipStorageText('return_action')),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
