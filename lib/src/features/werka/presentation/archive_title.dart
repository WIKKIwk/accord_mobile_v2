import '../../../core/localization/app_localizations.dart';
import '../../shared/models/app_models.dart';

String archiveTitle(
  AppLocalizations l10n,
  WerkaArchiveKind kind, [
  WerkaArchivePeriod? period,
]) {
  final kindTitle = switch (kind) {
    WerkaArchiveKind.received => l10n.archiveReceivedTitle,
    WerkaArchiveKind.sent => l10n.archiveSentTitle,
    WerkaArchiveKind.returned => l10n.archiveReturnedTitle,
  };
  if (period == null) return kindTitle;
  final periodTitle = switch (period) {
    WerkaArchivePeriod.daily => l10n.archiveDailyTitle,
    WerkaArchivePeriod.monthly => l10n.archiveMonthlyTitle,
    WerkaArchivePeriod.yearly => l10n.archiveYearlyTitle,
    WerkaArchivePeriod.custom => l10n.archiveCustomRangeTitle,
  };
  return '$kindTitle • $periodTitle';
}
