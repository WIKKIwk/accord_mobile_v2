import '../../../app/app_routes.dart';
import '../../../core/localization/app_localizations.dart';
import 'pin_setup_purpose.dart';
import 'widgets/pin_entry_scaffold.dart';
import 'package:material_ui/material_ui.dart';

class PinSetupEntryScreen extends StatefulWidget {
  const PinSetupEntryScreen({
    super.key,
    this.purpose = PinSetupPurpose.appLock,
  });

  final PinSetupPurpose purpose;

  @override
  State<PinSetupEntryScreen> createState() => _PinSetupEntryScreenState();
}

class _PinSetupEntryScreenState extends State<PinSetupEntryScreen> {
  final TextEditingController _pinController = TextEditingController();

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _handleNext() async {
    final pin = _pinController.text.trim();
    if (pin.length != 4) {
      return;
    }
    final result = await Navigator.of(context).pushNamed(
      AppRoutes.pinSetupConfirm,
      arguments: PinSetupConfirmArgs(
        firstPin: pin,
        purpose: widget.purpose,
      ),
    );
    if (!mounted) {
      return;
    }
    if (result == true) {
      Navigator.of(context).pop(true);
    } else {
      _pinController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PinEntryScaffold(
      title: widget.purpose == PinSetupPurpose.profileSwitch
          ? l10n.switchPinEnterTitle
          : l10n.pinEnterTitle,
      subtitle: '',
      controller: _pinController,
      actionLabel: l10n.nextItemAction,
      onAction: _handleNext,
    );
  }
}
