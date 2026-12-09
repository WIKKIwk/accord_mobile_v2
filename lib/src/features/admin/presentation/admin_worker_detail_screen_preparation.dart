part of 'admin_worker_detail_screen.dart';

extension _PreparationWorkerProfile on _AdminWorkerDetailScreenState {
  Future<({AdminWorkerDetail detail, bool enabled})> _loadPreparationLogin([
    Map<String, Object?>? change,
  ]) async {
    final login = await MobileApi.instance.preparationWorkerLogin(
      _workerId,
      change: change,
    );
    return (
      detail: AdminWorkerDetail(
        id: _workerId,
        name: login.name,
        phone: login.phone,
        avatarUrl: '',
        level: login.level,
        code: login.code ?? '',
        codeLocked: false,
        codeRetryAfterSec: 0,
      ),
      enabled: login.enabled,
    );
  }

  Future<void> _disablePreparationLogin() async {
    await _changePreparationLogin(
      {'action': 'disable'},
      confirmationTitle: 'Kirishni o‘chirish',
    );
  }

  Future<bool> _changePreparationLogin(
    Map<String, Object?> change, {
    String? confirmationTitle,
  }) async {
    if (!_current ||
        _preparationLoginEnabled == null ||
        _savingPhone ||
        _regeneratingCode) {
      return false;
    }
    if (confirmationTitle != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(confirmationTitle),
          content: const Text(
            'Ishchining amaldagi kodi va sessiyasi bekor qilinadi.',
          ),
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
      if (confirmed != true || !_current || _savingPhone || _regeneratingCode) {
        return false;
      }
    }
    final savingPhone = change['action'] == 'phone';
    _applyStateChange(() {
      _savingPhone = savingPhone;
      _regeneratingCode = !savingPhone;
    });
    try {
      final login = await _loadPreparationLogin(change);
      if (!_current) return false;
      _applyStateChange(() {
        _detail = login.detail;
        _preparationLoginEnabled = login.enabled;
        _changed = true;
      });
      return true;
    } catch (error) {
      if (_current) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is MobileApiException
                  ? error.message
                  : 'Ishchi profilini saqlab bo‘lmadi',
            ),
          ),
        );
      }
      return false;
    } finally {
      if (mounted) {
        _applyStateChange(() {
          _savingPhone = false;
          _regeneratingCode = false;
        });
      }
    }
  }
}
