import 'package:material_ui/material_ui.dart';

import '../../localization/app_localizations.dart';
import '../../localization/urdu_aware_text.dart';
import '../display/app_detail_field.dart';

/// An inline phone editor. Return false from [onSave] to keep the draft open.
class InlinePhoneField extends StatefulWidget {
  const InlinePhoneField({
    super.key,
    required String phone,
    required this.saving,
    required this.onSave,
    this.inputKey,
    this.actionKey,
    this.hintText = '+998 90 123 45 67',
    this.compactAction = false,
  })  : _phone = phone,
        _controller = null;

  /// The caller owns the controller and may share it with a larger form.
  const InlinePhoneField.controlled({
    super.key,
    required TextEditingController controller,
    required this.saving,
    required this.onSave,
    this.inputKey,
    this.actionKey,
    this.hintText = '+998 90 123 45 67',
    this.compactAction = false,
  })  : _controller = controller,
        _phone = null;

  final String? _phone;
  final TextEditingController? _controller;
  final bool saving;
  final Future<bool> Function(String phone) onSave;
  final Key? inputKey;
  final Key? actionKey;
  final String hintText;
  final bool compactAction;

  @override
  State<InlinePhoneField> createState() => _InlinePhoneFieldState();
}

class _InlinePhoneFieldState extends State<InlinePhoneField> {
  TextEditingController? _local;
  bool _editing = false;

  TextEditingController get _controller => widget._controller ?? _local!;

  @override
  void initState() {
    super.initState();
    if (widget._controller == null) {
      _local = TextEditingController(text: widget._phone!.trim());
    }
  }

  @override
  void didUpdateWidget(covariant InlinePhoneField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget._controller != null) {
      _local?.dispose();
      _local = null;
    } else if (_local == null) {
      _local = TextEditingController(text: widget._phone!.trim());
    } else if (!_editing && widget._phone != oldWidget._phone) {
      _local!.text = widget._phone!.trim();
    }
  }

  @override
  void dispose() {
    _local?.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final saved = await widget.onSave(_controller.text);
    if (mounted && saved) {
      setState(() => _editing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final phone = (widget._phone ?? _controller.text).trim();
    final compact = widget.compactAction;
    final action = IconButton(
      key: widget.actionKey,
      tooltip: _editing
          ? l10n.adminText('profile.save_phone')
          : phone.isEmpty
              ? l10n.adminText('profile.enter_phone')
              : l10n.adminText('profile.update_phone'),
      padding: compact ? EdgeInsets.zero : null,
      constraints:
          compact ? const BoxConstraints.tightFor(height: 32, width: 32) : null,
      visualDensity: compact ? VisualDensity.compact : null,
      style: compact
          ? IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              backgroundColor: Colors.transparent,
              foregroundColor: theme.colorScheme.onSurface,
            )
          : null,
      onPressed: widget.saving
          ? null
          : _editing
              ? _submit
              : () => setState(() => _editing = true),
      icon: widget.saving
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              _editing ? Icons.check_rounded : Icons.edit_rounded,
              size: compact ? 20 : null,
            ),
    );
    return AppDetailField(
      child: Row(
        children: [
          Expanded(
            child: _editing
                ? TextField(
                    key: widget.inputKey,
                    controller: _controller,
                    autofocus: true,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      hintText: localizeUrduUiText(widget.hintText),
                    ),
                    style: theme.textTheme.titleMedium,
                    onSubmitted: (_) => _submit(),
                  )
                : Text(
                    phone.isEmpty ? l10n.adminText('profile.entered') : phone,
                    style: theme.textTheme.titleMedium,
                  ),
          ),
          if (compact)
            SizedBox.square(dimension: 32, child: action)
          else
            action,
        ],
      ),
    );
  }
}
