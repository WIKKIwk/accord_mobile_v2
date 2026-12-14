import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/filters/date_filter_header.dart';
import '../../../core/widgets/display/animated_calendar_reveal.dart';
import '../../shared/models/app_models.dart';
import 'werka_archive_list_screen.dart';
import 'widgets/archive_calendar_page.dart';
import 'widgets/archive_date_picker.dart';
import 'package:material_ui/material_ui.dart';

class WerkaArchiveDailyCalendarScreen extends StatefulWidget {
  const WerkaArchiveDailyCalendarScreen({
    super.key,
    required this.kind,
    this.archiveLoader,
  });

  final WerkaArchiveKind kind;
  final Future<WerkaArchiveResponse> Function({
    required WerkaArchiveKind kind,
    required WerkaArchivePeriod period,
    DateTime? from,
    DateTime? to,
  })?
  archiveLoader;

  @override
  State<WerkaArchiveDailyCalendarScreen> createState() =>
      _WerkaArchiveDailyCalendarScreenState();
}

class _WerkaArchiveDailyCalendarScreenState
    extends State<WerkaArchiveDailyCalendarScreen> {
  late DateTime _displayMonth;
  DateTime? _selectedDate;
  bool _loading = true;
  Object? _error;
  bool _calendarOpen = false;
  Set<int> _activeDays = <int>{};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayMonth = DateTime(now.year, now.month, 1);
    _selectedDate = DateUtils.dateOnly(now);
    _calendarOpen = false;
    _loadMonth();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _calendarOpen = true;
      });
    });
  }

  Future<WerkaArchiveResponse> _archiveLoader({
    required WerkaArchiveKind kind,
    required WerkaArchivePeriod period,
    DateTime? from,
    DateTime? to,
  }) {
    final loader = widget.archiveLoader;
    if (loader != null) {
      return loader(kind: kind, period: period, from: from, to: to);
    }
    return MobileApi.instance.werkaArchive(
      kind: kind,
      period: period,
      from: from,
      to: to,
    );
  }

  Future<void> _loadMonth() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final monthStart = DateTime(_displayMonth.year, _displayMonth.month, 1);
    final monthEnd = DateTime(_displayMonth.year, _displayMonth.month + 1, 0);
    try {
      final result = await _archiveLoader(
        kind: widget.kind,
        period: WerkaArchivePeriod.monthly,
        from: monthStart,
        to: monthEnd,
      );
      if (!mounted) {
        return;
      }
      final activeDays = <int>{};
      for (final item in result.items) {
        final created = parseCreatedLabelTimestamp(item.createdLabel);
        if (created == null) {
          continue;
        }
        if (created.year == _displayMonth.year &&
            created.month == _displayMonth.month) {
          activeDays.add(created.day);
        }
      }
      setState(() {
        _activeDays = activeDays;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error;
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  String _monthSummaryLabel(AppLocalizations l10n) {
    final count = _activeDays.length;
    if (count == 0) {
      return l10n.archiveCalendarEmptyMonth;
    }
    return '$count ta faol kun';
  }

  void _openDay(DateTime selected) {
    final normalized = DateUtils.dateOnly(selected);
    Navigator.of(context).pushNamed(
      AppRoutes.werkaArchiveList,
      arguments: WerkaArchiveListArgs(
        kind: widget.kind,
        period: WerkaArchivePeriod.daily,
        from: normalized,
        to: normalized,
      ),
    );
  }

  String _selectedDateLabel(BuildContext context) {
    final selected = _selectedDate;
    if (selected == null) {
      return context.l10n.archiveSelectDateAction;
    }
    final localizations = MaterialLocalizations.of(context);
    return localizations.formatMediumDate(selected);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;

    return ArchiveCalendarPage(
      kind: widget.kind,
      period: WerkaArchivePeriod.daily,
      loading: _loading,
      error: _error,
      empty: _activeDays.isEmpty,
      onRefresh: _loadMonth,
      children: [
        Container(
          decoration: BoxDecoration(
            color: scheme.surface.withValues(alpha: 0.28),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.40),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DateFilterHeader(
                title: l10n.archiveDateTitle,
                value: _selectedDateLabel(context),
                valueStyle: AppTheme.archiveSelectionValueStyle(context),
                actionLabel: l10n.archiveSelectDateAction,
                calendarOpen: _calendarOpen,
                onToggle: () => setState(() => _calendarOpen = !_calendarOpen),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  _monthSummaryLabel(l10n),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              AnimatedCalendarReveal(
                open: _calendarOpen,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Theme(
                    data: theme.copyWith(
                      colorScheme: scheme.copyWith(
                        primary: scheme.primary,
                        onPrimary: scheme.onPrimary,
                        surface: scheme.surfaceContainerHigh,
                        onSurface: scheme.onSurface,
                        onSurfaceVariant: scheme.onSurfaceVariant,
                      ),
                    ),
                    child: ArchiveDatePicker(
                      initialDate: _selectedDate ?? _displayMonth,
                      onDisplayedMonthChanged: (value) {
                        final nextMonth = DateTime(
                          value.year,
                          value.month,
                          1,
                        );
                        if (nextMonth == _displayMonth) {
                          return;
                        }
                        setState(() {
                          _displayMonth = nextMonth;
                        });
                        _loadMonth();
                      },
                      onDateChanged: (value) {
                        setState(() {
                          _selectedDate = DateUtils.dateOnly(value);
                          _calendarOpen = false;
                        });
                        _openDay(value);
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
