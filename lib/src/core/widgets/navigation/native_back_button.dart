import '../../native_back_button_bridge.dart';
import '../display/shared_header_title.dart';
import 'package:material_ui/material_ui.dart';

bool useNativeBackButton(BuildContext context) {
  return NativeBackButtonBridge.shouldUseNativeBackButton(context);
}

bool useNativeNavigationTitle(BuildContext context, String title) {
  return NativeBackButtonBridge.useNativeNavigationTitle(context, title);
}

class NativeNavigationTitleHeader extends StatelessWidget {
  const NativeNavigationTitleHeader({
    super.key,
    required this.title,
    this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 18),
  });

  final String title;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final showFlutterBackButton = !useNativeNavigationTitle(context, title);
    if (!showFlutterBackButton) {
      return const SizedBox(height: 8);
    }
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HeaderLeadingTransition(
            child: NativeBackButtonSlot(
              filledTonal: true,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(child: SharedHeaderTitle(title: title)),
        ],
      ),
    );
  }
}

/// Shared back control for toolbars, search fields and nested headers.
class NativeBackButtonSlot extends StatelessWidget {
  const NativeBackButtonSlot({
    super.key,
    required this.onPressed,
    this.tooltip,
    this.color,
    this.filledTonal = false,
  });

  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? color;
  final bool filledTonal;

  /// Leave root pages and full-screen dialog close buttons to AppBar.
  static Widget? implied(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route == null ||
        !route.impliesAppBarDismissal ||
        (route is PageRoute && route.fullscreenDialog)) {
      return null;
    }
    return NativeBackButtonSlot(
        onPressed: () => Navigator.of(context).maybePop());
  }

  @override
  Widget build(BuildContext context) {
    if (useNativeBackButton(context)) return const SizedBox.shrink();

    const icon = Icon(Icons.arrow_back_rounded);
    final style = IconButton.styleFrom(
      padding: EdgeInsets.zero,
      fixedSize: const Size.square(40),
      tapTargetSize: MaterialTapTargetSize.padded,
    );
    final label =
        tooltip ?? MaterialLocalizations.of(context).backButtonTooltip;
    // AppBar gives custom leading widgets the full toolbar height. Loosen those
    // constraints so the ink circle stays the same size as a standard button.
    return Center(
      widthFactor: 1,
      heightFactor: 1,
      child: filledTonal
          ? IconButton.filledTonal(
              onPressed: onPressed, tooltip: label, style: style, icon: icon)
          : onPressed == null || tooltip != null
              ? IconButton(
                  onPressed: onPressed,
                  tooltip: label,
                  color: color,
                  style: style,
                  icon: icon)
              : ActionIconTheme(
                  data: ActionIconThemeData(backButtonIconBuilder: (_) => icon),
                  child: BackButton(
                      onPressed: onPressed, color: color, style: style),
                ),
    );
  }
}
