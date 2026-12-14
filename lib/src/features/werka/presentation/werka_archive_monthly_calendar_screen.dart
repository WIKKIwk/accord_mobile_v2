import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/widgets/pickers/calendar_period_header.dart';
import '../../../core/widgets/pickers/calendar_period_cell.dart';
import '../../shared/models/app_models.dart';
import 'widgets/archive_calendar_page.dart';
import 'werka_archive_list_screen.dart';
import 'package:material_ui/material_ui.dart';

class WerkaArchiveMonthlyCalendarScreen extends StatefulWidget {
  const WerkaArchiveMonthlyCalendarScreen({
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
  })? archiveLoader;

  @override
  State<WerkaArchiveMonthlyCalendarScreen> createState() =>
      _WerkaArchiveMonthlyCalendarScreenState();
}

class _WerkaArchiveMonthlyCalendarScreenState
    extends State<WerkaArchiveMonthlyCalendarScreen> {
  late int _displayYear;
  bool _loading = true;
  Object? _error;
  Set<int> _activeMonths = <int>{};

  @override
  void initState() {
    super.initState();
    _displayYear = DateTime.now().year;
    _loadYear();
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

  Future<void> _loadYear() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final from = DateTime(_displayYear, 1, 1);
    final to = DateTime(_displayYear, 12, 31);
    try {
      final result = await _archiveLoader(
        kind: widget.kind,
        period: WerkaArchivePeriod.yearly,
        from: from,
        to: to,
      );
      if (!mounted) {
        return;
      }
      final activeMonths = <int>{};
      for (final item in result.items) {
        final created = parseCreatedLabelTimestamp(item.createdLabel);
        if (created == null) {
          continue;
        }
        if (created.year == _displayYear) {
          activeMonths.add(created.month);
        }
      }
      setState(() {
        _activeMonths = activeMonths;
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

  void _openMonth(int month) {
    final from = DateTime(_displayYear, month, 1);
    final to = DateTime(_displayYear, month + 1, 0);
    Navigator.of(context).pushNamed(
      AppRoutes.werkaArchiveList,
      arguments: WerkaArchiveListArgs(
        kind: widget.kind,
        period: WerkaArchivePeriod.monthly,
        from: from,
        to: to,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);

    return ArchiveCalendarPage(
      kind: widget.kind,
      period: WerkaArchivePeriod.monthly,
      loading: _loading,
      error: _error,
      empty: _activeMonths.isEmpty,
      onRefresh: _loadYear,
      children: [
        CalendarPeriodHeader(
          label: '$_displayYear',
          onStep: (step) {
            setState(() => _displayYear += step);
            _loadYear();
          },
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (int month = 1; month <= 12; month++)
              CalendarPeriodCell(
                key: ValueKey('archive_month_$month'),
                width: 100,
                label: localizations
                    .formatMonthYear(DateTime(_displayYear, month, 1))
                    .split(' ')
                    .first,
                active: _activeMonths.contains(month),
                onTap: () => _openMonth(month),
              ),
          ],
        ),
      ],
    );
  }
}
