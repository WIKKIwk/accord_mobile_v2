import 'package:material_ui/material_ui.dart';

import '../scroll/top_refresh_scroll_physics.dart';
import '../shell/app_retry_state.dart';
import '../shell/app_shell.dart';

/// Keeps both the retry button and pull-to-refresh available on an empty list.
class RefreshableRetryList extends StatelessWidget {
  const RefreshableRetryList({
    super.key,
    required this.onRetry,
    required this.padding,
  });

  final RefreshCallback onRetry;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return AppRefreshIndicator(
      onRefresh: onRetry,
      allowRefreshOnShortContent: true,
      child: ListView(
        physics: const TopRefreshScrollPhysics(),
        padding: padding,
        children: [AppRetryState(onRetry: onRetry)],
      ),
    );
  }
}
