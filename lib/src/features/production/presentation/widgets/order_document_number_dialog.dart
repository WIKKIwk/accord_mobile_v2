import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';

/// Opening returns an empty string when the user explicitly skips the number.
/// A null result cancels the dialog.
Future<String?> showOrderDocumentNumberDialog(
  BuildContext context, {
  required bool opening,
  String initialNumber = '',
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: !opening,
    builder: (_) => _OrderDocumentNumberDialog(
      opening: opening,
      initialNumber: initialNumber,
    ),
  );
}

class _OrderDocumentNumberDialog extends StatefulWidget {
  const _OrderDocumentNumberDialog({
    required this.opening,
    required this.initialNumber,
  });

  final bool opening;
  final String initialNumber;

  @override
  State<_OrderDocumentNumberDialog> createState() =>
      _OrderDocumentNumberDialogState();
}

class _OrderDocumentNumberDialogState
    extends State<_OrderDocumentNumberDialog> {
  late final _number = TextEditingController(text: widget.initialNumber);

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _submit() {
    final number = _number.text.trim();
    if (number.isNotEmpty) Navigator.pop(context, number);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.adminText('production.document_number')),
      content: TextField(
        key: const ValueKey('order-document-number-input'),
        controller: _number,
        autofocus: true,
        maxLength: 120,
        textInputAction: TextInputAction.done,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: l10n.adminText('production.document_number_field'),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('order-document-number-dismiss'),
          onPressed: () => Navigator.pop(context, widget.opening ? '' : null),
          child: Text(l10n.adminText(widget.opening
              ? 'production.document_number_skip'
              : 'action.cancel')),
        ),
        FilledButton(
          key: const ValueKey('order-document-number-submit'),
          onPressed: _number.text.trim().isEmpty ? null : _submit,
          child: Text(l10n.adminText(widget.opening
              ? 'production.document_number_open'
              : 'action.save')),
        ),
      ],
    );
  }
}
