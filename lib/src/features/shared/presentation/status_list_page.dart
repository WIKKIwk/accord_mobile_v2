import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lists/empty_list_card.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/navigation/native_back_button.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../../core/widgets/shell/app_shell.dart';

typedef StatusListState<T> = ({List<T> items, bool loading, Object? error});

/// Hosts a segmented list. The caller owns the query, refresh and navigation.
class StatusListPage<T> extends StatelessWidget {
  const StatusListPage({
    super.key,
    required this.title,
    required this.emptyText,
    required this.listenable,
    required this.read,
    required this.onRefresh,
    required this.itemBuilder,
    this.bottom,
    this.physics,
  });

  final String title;
  final String emptyText;
  final Listenable listenable;
  final StatusListState<T> Function() read;
  final RefreshCallback onRefresh;
  final Widget Function(BuildContext, T, int index, int count) itemBuilder;
  final Widget? bottom;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    useNativeNavigationTitle(context, title);
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom + 136.0;
    return AppShell(
      title: title,
      subtitle: '',
      nativeTopBar: true,
      nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
      bottom: bottom,
      contentPadding: EdgeInsets.zero,
      child: ListenableBuilder(
        listenable: listenable,
        builder: (context, _) {
          final (:items, :loading, :error) = read();
          if (items.isEmpty) {
            if (loading) return const Center(child: AppLoadingIndicator());
            if (error != null) return AppRetryState(onRetry: onRefresh);
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  child: EmptyListCard(
                    text: emptyText,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    textStyle: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
            );
          }
          return AppRefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              physics: physics,
              padding: EdgeInsets.fromLTRB(0, 4, 0, bottomPadding),
              children: [
                M3SegmentSpacedColumn(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  children: [
                    for (final (index, item) in items.indexed)
                      itemBuilder(context, item, index, items.length),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
