part of 'admin_item_detail_screen.dart';

const _maxItemCoverBytes = 6 * 1024 * 1024;

extension _AdminItemCoverEdit on _AdminItemDetailScreenState {
  bool get _canReplaceCover =>
      AppSession.instance.can('admin.access') &&
      !AppSession.instance.isTestModeSession;

  Future<void> _replaceCover(AdminItemDetail detail) async {
    if (!_canReplaceCover || _saving || _changingGroup || _deleting) return;
    final scope = currentSessionReadScope();
    bool isCurrent() =>
        mounted &&
        scope == currentSessionReadScope() &&
        _itemCode == detail.code;

    void showMessage(String key) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.adminText(key))),
      );
    }

    _applyStateChange(() => _saving = true);
    try {
      final pick = widget.pickCoverImage;
      final image = await (pick?.call() ??
          ImagePicker().pickImage(
            source: ImageSource.gallery,
            maxWidth: 1800,
            maxHeight: 1800,
            imageQuality: 84,
          ));
      if (image == null || !isCurrent()) return;
      final length = await image.length();
      if (!isCurrent()) return;
      if (length == 0 || length > _maxItemCoverBytes) {
        showMessage('detail.item_cover_size');
        return;
      }
      final bytes = await image.readAsBytes();
      if (!mounted || !isCurrent()) return;
      if (bytes.isEmpty || bytes.length > _maxItemCoverBytes) {
        showMessage('detail.item_cover_size');
        return;
      }
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          final l10n = dialogContext.l10n;
          return AlertDialog(
            title: Text(l10n.adminText('detail.item_cover_replace')),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: Image.memory(
                bytes,
                fit: BoxFit.contain,
                cacheWidth: 480,
                errorBuilder: (context, _, __) =>
                    Text(l10n.adminText('detail.item_cover_invalid')),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(l10n.adminText('action.cancel')),
              ),
              FilledButton(
                key: const ValueKey('admin-item-cover-confirm'),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(l10n.adminText('action.save')),
              ),
            ],
          );
        },
      );
      if (confirmed != true || !isCurrent()) return;
      final result = await MobileApi.instance.adminReplaceItemCover(
        itemCode: detail.code,
        expectedImageId: detail.coverImageId,
        bytes: bytes,
      );
      if (!isCurrent()) return;
      final updated = detail.copyWith(
        coverImageId: result.imageId,
        orderImageOrderId: '',
        updatedAtUnix: result.updatedAtUnix,
      );
      _applyStateChange(() {
        _changed = true;
        _detailFuture = Future.value(updated);
      });
      showMessage('detail.item_cover_saved');
    } on MobileApiException catch (error) {
      if (!isCurrent()) return;
      if (error.statusCode == 409) {
        showMessage('detail.item_cover_changed');
        _applyStateChange(() => _detailFuture = _load());
      } else if (error.code == 'item_cover_invalid_image') {
        showMessage('detail.item_cover_invalid');
      } else if (error.statusCode == 413 ||
          error.code == 'item_cover_invalid_size') {
        showMessage('detail.item_cover_size');
      } else {
        showMessage('detail.item_cover_failed');
      }
    } catch (_) {
      if (isCurrent()) showMessage('detail.item_cover_failed');
    } finally {
      if (mounted) _applyStateChange(() => _saving = false);
    }
  }
}
