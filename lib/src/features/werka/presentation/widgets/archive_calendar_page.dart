import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/navigation/native_back_button.dart';
import '../../../../core/widgets/shell/app_retry_state.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../shared/models/app_models.dart';
import '../archive_title.dart';
import 'werka_dock.dart';

class ArchiveCalendarPage extends StatelessWidget {
  const ArchiveCalendarPage({
    super.key,
    required this.kind,
    required this.period,
    required this.loading,
    required this.error,
    required this.empty,
    required this.onRefresh,
    required this.children,
  });

  final WerkaArchiveKind kind;
  final WerkaArchivePeriod period;
  final bool loading;
  final Object? error;
  final bool empty;
  final RefreshCallback onRefresh;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final title = archiveTitle(context.l10n, kind, period);
    useNativeNavigationTitle(context, title);
    return AppShell(
      title: title,
      subtitle: '',
      nativeTopBar: true,
      nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
      appBarBottomLoading: loading && empty,
      bottom: const WerkaDock(activeTab: null),
      contentPadding: EdgeInsets.zero,
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (empty && loading) return const SizedBox.expand();
    if (empty && error != null) return AppRetryState(onRetry: onRefresh);

    final daily = period == WerkaArchivePeriod.daily;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom + 136.0;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: EdgeInsets.fromLTRB(4, 4, 4, bottomPadding),
        children: [
          Card.filled(
            margin: EdgeInsets.zero,
            color: scheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(daily ? 8 : 28),
            ),
            child: Padding(
              padding: daily
                  ? const EdgeInsets.fromLTRB(16, 18, 16, 18)
                  : const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: daily
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                children: [
                  ...children,
                  if (!daily && empty) ...[
                    const SizedBox(height: 14),
                    Text(
                      context.l10n.archiveCalendarEmptyYear,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
