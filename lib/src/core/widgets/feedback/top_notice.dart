import 'dart:async';

import 'package:material_ui/material_ui.dart';

part 'top_notice_lifetime.dart';

enum TopNoticeTone { success, error }

const _sheetNoticeAnimationDuration = Duration(milliseconds: 220);

/// Anchored sheet notices slide from the bottom; other notices use a top banner.
void showTopNotice(
  BuildContext context,
  String message, {
  IconData? icon,
  GlobalKey? anchorKey,
  required TopNoticeTone tone,
}) {
  if (anchorKey != null) {
    dismissTopNotice();
    if (_showAnchoredBottomNotice(
      context,
      message,
      icon: icon,
      anchorKey: anchorKey,
      tone: tone,
    )) {
      return;
    }
  }
  showTimedTopBanner(
    context,
    _noticeBanner(context, Text(message), icon: icon, tone: tone),
    duration: const Duration(seconds: 5),
  );
}

void showTimedTopBanner(
  BuildContext context,
  MaterialBanner banner, {
  required Duration duration,
}) {
  dismissTopNotice();
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) {
    return;
  }
  // Remove any exiting banner before starting the next one's timer.
  messenger.removeCurrentMaterialBanner();
  final handle = _TopNoticeHandle(() {
    if (messenger.mounted) messenger.hideCurrentMaterialBanner();
  });
  final controller = messenger.showMaterialBanner(
    MaterialBanner(
      key: banner.key,
      content: _NoticeContent(
        owner: messenger.context,
        handle: handle,
        child: banner.content,
      ),
      contentTextStyle: banner.contentTextStyle,
      actions: banner.actions,
      elevation: banner.elevation,
      leading: banner.leading,
      minActionBarHeight: banner.minActionBarHeight,
      backgroundColor: banner.backgroundColor,
      surfaceTintColor: banner.surfaceTintColor,
      shadowColor: banner.shadowColor,
      dividerColor: banner.dividerColor,
      padding: banner.padding,
      margin: banner.margin,
      leadingPadding: banner.leadingPadding,
      forceActionsBelow: banner.forceActionsBelow,
      overflowAlignment: banner.overflowAlignment,
      animation: banner.animation,
      onVisible: banner.onVisible,
    ),
  );
  unawaited(controller.closed.then((_) => handle.abandon()));
  _currentTopNotice = handle;
  handle.autoCloseAfter(duration);
}

void dismissTopNotice() {
  final handle = _currentTopNotice;
  _currentTopNotice = null;
  handle?.close();
}

bool _showAnchoredBottomNotice(
  BuildContext context,
  String message, {
  required GlobalKey anchorKey,
  IconData? icon,
  required TopNoticeTone tone,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final anchorContext = anchorKey.currentContext;
  final renderObject = anchorContext?.findRenderObject();
  if (overlay == null || renderObject is! RenderBox || !renderObject.hasSize) {
    return false;
  }
  final visibility = ValueNotifier<double>(1);
  Timer? exitTimer;
  late final OverlayEntry entry;
  late final _TopNoticeHandle handle;
  void closeNotice() {
    if (_currentTopNotice == handle) {
      _currentTopNotice = null;
    }
    handle.close();
  }

  entry = OverlayEntry(
    builder: (context) {
      final mediaQuery = MediaQuery.of(context);
      return Positioned.fill(
        child: IgnorePointer(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final anchor = anchorKey.currentContext?.findRenderObject();
              final overlayBox = overlay.context.findRenderObject();
              if (anchor is! RenderBox ||
                  !anchor.hasSize ||
                  overlayBox is! RenderBox) {
                return const SizedBox.shrink();
              }
              final topLeft = anchor.localToGlobal(
                Offset.zero,
                ancestor: overlayBox,
              );
              final bounds = (topLeft & anchor.size).intersect(
                Rect.fromLTRB(
                  0,
                  0,
                  constraints.maxWidth,
                  constraints.maxHeight - mediaQuery.viewInsets.bottom,
                ),
              );
              if (bounds.isEmpty) {
                return const SizedBox.shrink();
              }
              final bottomInset = (mediaQuery.padding.bottom -
                      (constraints.maxHeight - bounds.bottom))
                  .clamp(0.0, mediaQuery.padding.bottom)
                  .toDouble();
              return Stack(
                children: [
                  Positioned.fromRect(
                    rect: bounds,
                    child: ClipRect(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: ValueListenableBuilder<double>(
                          valueListenable: visibility,
                          builder: (context, target, child) {
                            return TweenAnimationBuilder<double>(
                              tween: Tween<double>(begin: 0, end: target),
                              duration: _sheetNoticeAnimationDuration,
                              curve: Curves.easeOutCubic,
                              builder: (context, value, child) {
                                return FractionalTranslation(
                                  translation: Offset(0, 1 - value),
                                  child: Opacity(opacity: value, child: child),
                                );
                              },
                              child: child,
                            );
                          },
                          child: _noticeBanner(
                            context,
                            _NoticeContent(
                              owner: overlay.context,
                              handle: handle,
                              child: Text(message),
                            ),
                            icon: icon,
                            tone: tone,
                            bottomInset: bottomInset,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
    },
  );
  handle = _TopNoticeHandle(
    () {
      exitTimer?.cancel();
      entry.remove();
      entry.dispose();
      visibility.dispose();
    },
    onTimeout: () {
      visibility.value = 0;
      exitTimer = Timer(_sheetNoticeAnimationDuration, closeNotice);
    },
  );
  overlay.insert(entry);
  _currentTopNotice = handle;
  handle.autoCloseAfter(const Duration(seconds: 5));
  return true;
}

MaterialBanner _noticeBanner(
  BuildContext context,
  Widget content, {
  IconData? icon,
  required TopNoticeTone tone,
  double bottomInset = 0,
}) {
  const successBackground = Color(0xFFE6F4EA);
  const successForeground = Color(0xFF173A24);
  const errorBackground = Color(0xFFFCE8E6);
  const errorForeground = Color(0xFF5F1412);
  return MaterialBanner(
    elevation: 0,
    backgroundColor: switch (tone) {
      TopNoticeTone.success => successBackground,
      TopNoticeTone.error => errorBackground,
    },
    surfaceTintColor: Colors.transparent,
    shadowColor: Colors.transparent,
    dividerColor: Colors.transparent,
    padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottomInset),
    leading: icon == null ? null : Icon(icon),
    content: content,
    contentTextStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: switch (tone) {
            TopNoticeTone.success => successForeground,
            TopNoticeTone.error => errorForeground,
          },
        ),
    actions: const [SizedBox.shrink()],
    minActionBarHeight: 0,
  );
}
