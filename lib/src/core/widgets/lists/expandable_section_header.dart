import 'package:material_ui/material_ui.dart';

/// Only the header handles taps. Controls below it keep their own gestures.
class ExpandableSectionHeader extends StatelessWidget {
  const ExpandableSectionHeader({
    super.key,
    required this.title,
    required this.expanded,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.titleStyle,
    this.subtitleStyle,
    this.subtitleMaxLines = 2,
    this.padding,
  });

  final String title;
  final String? subtitle;
  final bool expanded;
  final VoidCallback? onTap;
  final Widget? leading;
  final TextStyle? titleStyle;
  final TextStyle? subtitleStyle;
  final int subtitleMaxLines;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    final hasIcon = leading != null;
    return InkWell(
      onTap: onTap,
      borderRadius: hasIcon ? null : BorderRadius.circular(18),
      child: Padding(
        padding: padding ??
            (hasIcon
                ? const EdgeInsetsDirectional.fromSTEB(14, 8, 4, 8)
                : const EdgeInsetsDirectional.fromSTEB(14, 14, 10, 14)),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: hasIcon && !expanded ? 45 : 0),
          child: Row(
            children: [
              if (leading case final icon?) ...[
                icon,
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: hasIcon ? 1 : null,
                      overflow: hasIcon ? TextOverflow.ellipsis : null,
                      style: titleStyle ??
                          theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (subtitle case final text?) ...[
                      SizedBox(height: hasIcon ? 4 : 2),
                      Text(
                        text,
                        maxLines: hasIcon ? subtitleMaxLines : null,
                        overflow: hasIcon ? TextOverflow.ellipsis : null,
                        style: subtitleStyle ??
                            theme.textTheme.bodySmall
                                ?.copyWith(color: color, height: 1.2),
                      ),
                    ],
                  ],
                ),
              ),
              AnimatedRotation(
                turns: expanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: hasIcon ? 22 : null,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
