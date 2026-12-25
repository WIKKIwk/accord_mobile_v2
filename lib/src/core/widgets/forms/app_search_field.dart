import '../../localization/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../navigation/native_back_button.dart';
import 'package:material_ui/material_ui.dart';

class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
    this.pageTitle,
    this.onActivate,
    this.onBack,
    this.onBackWithContext,
    this.fallbackRoute,
    this.leadingIcon = Icons.arrow_back_rounded,
    this.leadingTooltip,
    this.showLeading = true,
    this.searchCloseKey,
    this.enabled = true,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;

  /// Show a title and search button until the field receives focus or a query.
  final String? pageTitle;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback? onActivate;
  final VoidCallback? onBack;
  final void Function(BuildContext context)? onBackWithContext;

  /// Optional destination when this field is on the first route.
  final String? fallbackRoute;

  final IconData leadingIcon;
  final String? leadingTooltip;
  final bool showLeading;
  final Key? searchCloseKey;
  final bool enabled;

  void _handleBack(BuildContext context) {
    if (onBackWithContext != null) {
      onBackWithContext!(context);
      return;
    }
    if (onBack != null) {
      onBack!();
      return;
    }
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
      return;
    }
    final fallback = fallbackRoute;
    if (fallback != null) {
      nav.pushNamedAndRemoveUntil(fallback, (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final searchFill = Color.alphaBlend(
      scheme.outlineVariant.withValues(alpha: 0.08),
      scheme.surfaceContainerLow,
    );
    return ListenableBuilder(
      listenable: Listenable.merge([controller, focusNode]),
      builder: (context, _) {
        final hasText = controller.text.trim().isNotEmpty;
        final searchActive = focusNode.hasFocus;
        final showHint = !hasText && !searchActive;
        final field = Container(
          height: 58,
          decoration: BoxDecoration(
            color: searchFill,
            borderRadius: BorderRadius.circular(999),
          ),
          alignment: Alignment.center,
          child: Row(
            children: [
              const SizedBox(width: 18),
              Expanded(
                child: SizedBox(
                  height: 58,
                  child: Listener(
                    behavior: HitTestBehavior.translucent,
                    onPointerDown: (_) => onActivate?.call(),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Align(
                          alignment: Alignment.center,
                          child: SizedBox(
                            height: 20,
                            child: EditableText(
                              controller: controller,
                              focusNode: focusNode,
                              onChanged: enabled ? onChanged : null,
                              readOnly: !enabled,
                              textAlign: TextAlign.start,
                              textInputAction: TextInputAction.search,
                              maxLines: 1,
                              cursorColor: scheme.primary,
                              backgroundCursorColor: scheme.surfaceContainerLow,
                              style: theme.textTheme.bodyMedium!.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w400,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ),
                        if (!hasText)
                          Align(
                            alignment: Alignment.center,
                            child: AnimatedOpacity(
                              opacity: showHint ? 1 : 0,
                              duration: const Duration(milliseconds: 150),
                              curve: Curves.easeOut,
                              child: IgnorePointer(
                                child: Text(
                                  hintText,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w400,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (searchActive)
                SizedBox.square(
                  dimension: 48,
                  child: IconButton(
                    key: searchCloseKey,
                    tooltip: context.l10n.adminText('action.close'),
                    onPressed: focusNode.unfocus,
                    icon: Icon(
                      Icons.close_rounded,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              else if (hasText)
                SizedBox.square(
                  dimension: 48,
                  child: IconButton(
                    tooltip: context.l10n.adminText('action.clear'),
                    onPressed: enabled ? onClear : null,
                    icon: Icon(
                      Icons.close_rounded,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                const SizedBox(width: 18),
            ],
          ),
        );
        final input = Transform.translate(
          offset: const Offset(0, -1),
          child: field,
        );
        final title = pageTitle;
        return SizedBox(
          width: MediaQuery.sizeOf(context).width - 20,
          height: AppTheme.appBarHeight,
          child: Align(
            alignment: Alignment.center,
            child: Row(
              children: [
                if (showLeading)
                  AnimatedContainer(
                    width: searchActive ? 0 : 38,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    child: ClipRect(
                      child: AnimatedOpacity(
                        opacity: searchActive ? 0 : 1,
                        duration: const Duration(milliseconds: 120),
                        child: leadingIcon == Icons.arrow_back_rounded
                            ? NativeBackButtonSlot(
                                tooltip: leadingTooltip,
                                color: scheme.onSurfaceVariant,
                                onPressed: () => _handleBack(context),
                              )
                            : IconButton(
                                tooltip: leadingTooltip ??
                                    MaterialLocalizations.of(context).backButtonTooltip,
                                style: IconButton.styleFrom(padding: EdgeInsets.zero),
                                onPressed: () => _handleBack(context),
                                icon: Icon(leadingIcon, color: scheme.onSurfaceVariant),
                              ),
                      ),
                    ),
                  ),
                if (showLeading)
                  AnimatedContainer(
                    width: searchActive ? 0 : 6,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                  ),
                Expanded(
                  child: title == null
                      ? input
                      : Stack(
                          alignment: Alignment.center,
                          children: [
                            Offstage(offstage: showHint, child: input),
                            if (showHint)
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      context.l10n.uiText(title),
                                      maxLines: 2,
                                      softWrap: true,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ),
                                  IconButton(
                                    key: const ValueKey('app-search-open'),
                                    tooltip: context.l10n.adminText('action.search'),
                                    onPressed: enabled
                                        ? () {
                                            onActivate?.call();
                                            focusNode.requestFocus();
                                          }
                                        : null,
                                    icon: const Icon(Icons.search_rounded),
                                  ),
                                ],
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
