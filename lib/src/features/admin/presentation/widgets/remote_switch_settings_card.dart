import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/session/session_read_scope.dart';
import '../../../../core/widgets/cards/switch_settings_card.dart';
import '../../state/switch_settings_controller.dart';

typedef SaveSetting<T> = void Function(Future<T> Function() write);

class RemoteSwitchSettingsCard<T extends Object> extends StatefulWidget {
  RemoteSwitchSettingsCard({
    required this.read,
    required this.loadError,
    required this.saveError,
    required this.settings,
  }) : super(key: ValueKey(currentSessionReadScope()));

  final Future<T> Function() read;
  final String loadError;
  final String saveError;
  final List<SwitchSetting> Function(T? value, SaveSetting<T> save) settings;

  @override
  State<RemoteSwitchSettingsCard<T>> createState() =>
      _RemoteSwitchSettingsCardState<T>();
}

class _RemoteSwitchSettingsCardState<T extends Object>
    extends State<RemoteSwitchSettingsCard<T>> {
  late final _controller = SwitchSettingsController<T>(() => widget.read());

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save(Future<T> Function() write) {
    _controller.save(write, onResult: (saved) {
      if (!mounted) return;
      final message = saved ? context.l10n.settingsSaved : widget.saveError;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        if (!_controller.canManage) return const SizedBox.shrink();
        return SwitchSettingsCard(
          busy: _controller.busy,
          error: _controller.loadFailed ? widget.loadError : null,
          onRetry: _controller.load,
          settings: widget.settings(_controller.value, _save),
        );
      },
    );
  }
}
