import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_motion.dart';
import 'image_search_button.dart';

const AnimationStyle kM3PickerSheetAnimation = AnimationStyle(
  curve: AppMotion.standardDecelerate,
  reverseCurve: AppMotion.standardAccelerate,
  duration: Duration(milliseconds: 360),
  reverseDuration: Duration(milliseconds: 240),
);

const _pickerSheetBorderRadius = BorderRadius.vertical(
  top: Radius.circular(32),
);

class PickerSheetLayout extends StatelessWidget {
  const PickerSheetLayout({
    super.key,
    required this.title,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.body,
    this.focusNode,
    this.supportingText,
    this.onImageSearch,
    this.actions = const [],
  });

  final String title;
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final Widget body;
  final FocusNode? focusNode;
  final String? supportingText;
  final FutureOr<void> Function(String, List<String>)? onImageSearch;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final media = MediaQuery.of(context);
    final keyboardInset = media.viewInsets.bottom;
    final searchBackgroundColor = scheme.surfaceContainerHighest;

    return AnimatedPadding(
      duration: AppMotion.medium,
      curve: AppMotion.standardDecelerate,
      padding: EdgeInsets.only(bottom: keyboardInset),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).maybePop(),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            onTap: () {},
            child: _M3PickerSurface(
              constraints: BoxConstraints(maxHeight: media.size.height * 0.66),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: scheme.outlineVariant,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        ...actions,
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    if ((supportingText ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        supportingText!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    SearchBar(
                      controller: controller,
                      focusNode: focusNode,
                      hintText: hintText,
                      constraints: const BoxConstraints(minHeight: 58),
                      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
                        EdgeInsets.symmetric(horizontal: 18),
                      ),
                      leading: Icon(
                        Icons.search_rounded,
                        size: 26,
                        color: scheme.onSurfaceVariant,
                      ),
                      trailing: onImageSearch != null
                          ? [
                              ImageSearchButton(
                                controller: controller,
                                onSearch: onImageSearch!,
                              ),
                            ]
                          : null,
                      elevation: const WidgetStatePropertyAll<double>(0),
                      backgroundColor: WidgetStatePropertyAll<Color>(
                        searchBackgroundColor,
                      ),
                      side: WidgetStatePropertyAll<BorderSide>(
                        BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.56),
                        ),
                      ),
                      hintStyle: WidgetStatePropertyAll<TextStyle?>(
                        theme.textTheme.titleMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      textStyle: WidgetStatePropertyAll<TextStyle?>(
                        theme.textTheme.titleMedium?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      shape: WidgetStatePropertyAll<OutlinedBorder>(
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onChanged: onChanged,
                    ),
                    const SizedBox(height: 14),
                    Flexible(child: body),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _M3PickerSurface extends StatelessWidget {
  const _M3PickerSurface({required this.constraints, required this.child});

  final BoxConstraints constraints;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: _pickerSheetBorderRadius,
      child: Container(
        constraints: constraints,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: _pickerSheetBorderRadius,
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.24),
          ),
        ),
        child: child,
      ),
    );
  }
}
