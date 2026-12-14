import '../../../app/app_routes.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/widgets/pickers/calendar_period_header.dart';
import '../../../core/widgets/pickers/calendar_period_cell.dart';
import '../../shared/models/app_models.dart';
import 'widgets/archive_calendar_page.dart';
import 'werka_archive_list_screen.dart';
import 'package:material_ui/material_ui.dart';

class WerkaArchiveYearlyCalendarScreen extends StatefulWidget {
  const WerkaArchiveYearlyCalendarScreen({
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
  State<WerkaArchiveYearlyCalendarScreen> createState() =>
      _WerkaArchiveYearlyCalendarScreenState();
}

class _WerkaArchiveYearlyCalendarScreenState
    extends State<WerkaArchiveYearlyCalendarScreen> {
  late int _startYear;
  bool _loading = true;
  Object? _error;
  Set<int> _activeYears = <int>{};

  @override
  void initState() {
    super.initState();
    _startYear = DateTime.now().year - 5;
    _loadYears();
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

  Future<void> _loadYears() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final from = DateTime(_startYear, 1, 1);
    final to = DateTime(_startYear + 11, 12, 31);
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
      final activeYears = <int>{};
      for (final item in result.items) {
        final created = parseCreatedLabelTimestamp(item.createdLabel);
        if (created == null) {
          continue;
        }
        if (created.year >= _startYear && created.year <= _startYear + 11) {
          activeYears.add(created.year);
        }
      }
      setState(() {
        _activeYears = activeYears;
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

  void _openYear(int year) {
    final from = DateTime(year, 1, 1);
    final to = DateTime(year, 12, 31);
    Navigator.of(context).pushNamed(
      AppRoutes.werkaArchiveList,
      arguments: WerkaArchiveListArgs(
        kind: widget.kind,
        period: WerkaArchivePeriod.yearly,
        from: from,
        to: to,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final years = [
      for (int year = _startYear; year <= _startYear + 11; year++) year,
    ];

    return ArchiveCalendarPage(
      kind: widget.kind,
      period: WerkaArchivePeriod.yearly,
      loading: _loading,
      error: _error,
      empty: _activeYears.isEmpty,
      onRefresh: _loadYears,
      children: [
        CalendarPeriodHeader(
          label: '${years.first} - ${years.last}',
          onStep: (step) {
            setState(() => _startYear += 12 * step);
            _loadYears();
          },
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            const spacing = 10.0;
            final cellWidth =
                (constraints.maxWidth - (spacing * 2)) / 3;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final year in years)
                  CalendarPeriodCell(
                    key: ValueKey('archive_year_$year'),
                    width: cellWidth,
                    label: context.l10n.uiText('$year'),
                    active: _activeYears.contains(year),
                    onTap: () => _openYear(year),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
