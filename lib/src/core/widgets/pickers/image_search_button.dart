import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../../localization/app_localizations.dart';
import '../../search/image_search_service.dart';

class ImageSearchButton extends StatefulWidget {
  const ImageSearchButton({
    super.key,
    required this.controller,
    required this.onSearch,
  });

  final TextEditingController controller;
  final FutureOr<void> Function(String query, List<String> backgroundQueries)
      onSearch;

  @override
  State<ImageSearchButton> createState() => _ImageSearchButtonState();
}

class _ImageSearchButtonState extends State<ImageSearchButton> {
  bool _scanning = false;

  Future<void> _handleScanSearch() async {
    if (_scanning) return;
    setState(() => _scanning = true);
    final l10n = context.l10n;
    try {
      final source = await _pickSource(context);
      if (!mounted || source == null) return;
      final suggestion =
          await ImageSearchService.instance.pickAndInferSuggestion(source);
      if (!mounted || suggestion == null) return;
      final value = suggestion.displayQuery.trim();
      if (value.isEmpty) return;
      widget.controller.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
      await widget.onSearch(value, suggestion.backgroundQueries);
    } on ImageSearchException catch (error) {
      if (!mounted) return;
      final message = switch (error.failure) {
        ImageSearchFailure.notConfigured => l10n.aiSearchNotConfigured,
        ImageSearchFailure.noResult => l10n.aiSearchNoResult,
        ImageSearchFailure.invalidImage => l10n.imagePickFailed,
        ImageSearchFailure.server => l10n.aiSearchFailed(error.detail),
      };
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<ImageSource?> _pickSource(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return showModalBottomSheet<ImageSource>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded),
                title: Text(l10n.aiSearchTakePhoto),
                onTap: () => Navigator.of(context).pop(ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: Text(l10n.aiSearchChoosePhoto),
                onTap: () => Navigator.of(context).pop(ImageSource.gallery),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _scanning
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: scheme.primary,
            ),
          )
        : IconButton(
            onPressed: _handleScanSearch,
            icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
            splashRadius: 18,
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 28, height: 28),
          );
  }
}
