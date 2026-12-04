import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';

typedef _LoginProfile = ({
  String name,
  String level,
  String phone,
  bool enabled,
  String? code,
});

class PreparationWorkerLoginScreen extends StatefulWidget {
  const PreparationWorkerLoginScreen({super.key, required this.workerId});

  final String workerId;

  @override
  State<PreparationWorkerLoginScreen> createState() =>
      _PreparationWorkerLoginScreenState();
}

class _PreparationWorkerLoginScreenState
    extends State<PreparationWorkerLoginScreen> {
  final _scope = currentSessionReadScope();
  final _phone = TextEditingController();
  _LoginProfile? _profile;
  bool _busy = false;
  String? _error;

  bool get _current => mounted && _scope == currentSessionReadScope();

  @override
  void initState() {
    super.initState();
    _request();
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _request([Map<String, Object?>? change]) async {
    if (!_current || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final profile = await MobileApi.instance.preparationWorkerLogin(
        widget.workerId,
        change: change,
      );
      if (!_current) return;
      setState(() {
        _profile = profile;
        _phone.text = profile.phone;
      });
    } catch (error) {
      if (!_current) return;
      setState(() {
        _error = error is MobileApiException
            ? error.message
            : 'Ishchi profilini yuklab bo‘lmadi';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmChange(Map<String, Object?> change, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content:
            const Text('Ishchining amaldagi kodi va sessiyasi bekor qilinadi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Bekor qilish'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tasdiqlash'),
          ),
        ],
      ),
    );
    if (confirmed == true && _current) await _request(change);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: AppSession.instance.revision,
      builder: (context, _, __) {
        final profile = _current ? _profile : null;
        final phone = _phone.text.trim();
        final phoneChanged = profile != null && phone != profile.phone;
        return Scaffold(
          appBar: AppBar(
            leading: const BackButton(),
            title: const Text('Ishchi profili'),
          ),
          body: !_current
              ? const SizedBox.shrink()
              : profile == null
                  ? Center(
                      child: _busy
                          ? const AppLoadingIndicator()
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_error ?? 'Profil topilmadi'),
                                TextButton(
                                  onPressed: () => _request(),
                                  child: const Text('Qayta urinish'),
                                ),
                              ],
                            ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                          title: Text(profile.name),
                          subtitle: Text(profile.level),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _phone,
                          enabled: !_busy,
                          keyboardType: TextInputType.phone,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Telefon raqami',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: _busy || !phoneChanged || phone.isEmpty
                              ? null
                              : () async {
                                  final change = {
                                    'action': 'phone',
                                    'phone': phone,
                                  };
                                  if (profile.enabled) {
                                    await _confirmChange(change,
                                        'Telefon raqamini almashtirish');
                                  } else {
                                    await _request(change);
                                  }
                                },
                          child: const Text('Telefonni saqlash'),
                        ),
                        const SizedBox(height: 16),
                        Text(profile.enabled
                            ? 'Kirish yoqilgan'
                            : 'Kirish o‘chiq'),
                        if (profile.code case final code?)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: SelectableText(code),
                            subtitle: const Text('Yangi kirish kodi'),
                            trailing: IconButton(
                              tooltip: 'Kodni nusxalash',
                              onPressed: () =>
                                  Clipboard.setData(ClipboardData(text: code)),
                              icon: const Icon(Icons.copy),
                            ),
                          ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed:
                              _busy || phoneChanged || profile.phone.isEmpty
                                  ? null
                                  : profile.enabled
                                      ? () => _confirmChange(
                                          {'action': 'generate'},
                                          'Kirish kodini yangilash')
                                      : () => _request({'action': 'generate'}),
                          icon: const Icon(Icons.key_outlined),
                          label: Text(profile.enabled
                              ? 'Kodni yangilash'
                              : 'Kirish kodini yaratish'),
                        ),
                        if (profile.enabled)
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _confirmChange({'action': 'disable'},
                                    'Kirishni o‘chirish'),
                            child: const Text('Kirishni o‘chirish'),
                          ),
                        if (_busy) const LinearProgressIndicator(),
                        if (_error case final error?)
                          Text(error,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              )),
                      ],
                    ),
        );
      },
    );
  }
}
