import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/production/production_day.dart';
import '../../../../core/widgets/pickers/calendar_period_cell.dart';
import '../../../../core/widgets/pickers/calendar_period_header.dart';

enum ReportPeriodKind { today, yesterday, day, month, range }

typedef ReportPeriod = ({ReportPeriodKind kind, DateTimeRange dates});

ReportPeriod todayReportPeriod() {
  final date = productionToday();
  return (
    kind: ReportPeriodKind.today,
    dates: DateTimeRange(start: date, end: date)
  );
}

class ReportPeriodPicker extends StatelessWidget {
  const ReportPeriodPicker(
      {super.key, required this.value, required this.onChanged});

  final ReportPeriod value;
  final ValueChanged<ReportPeriod> onChanged;

  Future<void> _select(BuildContext context, ReportPeriodKind kind) async {
    final today = productionToday();
    final start = value.dates.start;
    final first = DateTime(2000);
    DateTime? day;
    switch (kind) {
      case ReportPeriodKind.today:
        day = today;
      case ReportPeriodKind.yesterday:
        day = DateTime(today.year, today.month, today.day - 1);
      case ReportPeriodKind.day:
        day = await showDatePicker(
          context: context,
          initialDate: start,
          currentDate: today,
          firstDate: first,
          lastDate: today,
        );
      case ReportPeriodKind.month:
        var year = start.year;
        day = await showDialog<DateTime>(
          context: context,
          builder: (context) => StatefulBuilder(builder: (context, update) {
            final local = MaterialLocalizations.of(context);
            return AlertDialog(
              title: CalendarPeriodHeader(
                label: '$year',
                onStep: (step) => update(() {
                  year = (year + step).clamp(first.year, today.year);
                }),
              ),
              content: SingleChildScrollView(
                child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      for (int month = 1;
                          month <= (year == today.year ? today.month : 12);
                          month++)
                        CalendarPeriodCell(
                          width: 102,
                          label: local
                              .formatMonthYear(DateTime(year, month))
                              .split(' ')
                              .first,
                          active: year == start.year && month == start.month,
                          onTap: () =>
                              Navigator.pop(context, DateTime(year, month)),
                        ),
                    ]),
              ),
            );
          }),
        );
      case ReportPeriodKind.range:
        final dates = await showDateRangePicker(
          context: context,
          firstDate: first,
          lastDate: today,
          currentDate: today,
          initialEntryMode: DatePickerEntryMode.calendarOnly,
          initialDateRange: value.kind == kind ? value.dates : null,
          builder: (context, child) => DatePickerTheme(
            data: DatePickerTheme.of(context).copyWith(
              rangePickerHeaderHeadlineStyle:
                  Theme.of(context).textTheme.bodySmall,
            ),
            child: child!,
          ),
        );
        if (dates != null && context.mounted) {
          onChanged((kind: kind, dates: dates));
        }
        return;
    }
    if (day == null || !context.mounted) return;
    final end = kind == ReportPeriodKind.month
        ? DateTime(day.year, day.month + 1, 0)
        : day;
    onChanged((kind: kind, dates: DateTimeRange(start: day, end: end)));
  }

  @override
  Widget build(BuildContext context) {
    final local = MaterialLocalizations.of(context);
    final text = context.l10n.reportText;
    final dates = value.dates;
    final label = switch (value.kind) {
      ReportPeriodKind.month => local.formatMonthYear(dates.start),
      ReportPeriodKind.range =>
        '${local.formatCompactDate(dates.start)} – ${local.formatCompactDate(dates.end)}',
      ReportPeriodKind.day => local.formatCompactDate(dates.start),
      _ => text(value.kind.name),
    };
    return PopupMenuButton<ReportPeriodKind>(
      tooltip: context.l10n.dateLabel,
      onSelected: (kind) => _select(context, kind),
      itemBuilder: (_) => [
        for (final kind in ReportPeriodKind.values)
          CheckedPopupMenuItem(
              value: kind,
              checked: kind == value.kind,
              child: Text(text(kind.name))),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.calendar_month_outlined, size: 20),
          const SizedBox(width: 8),
          Flexible(
              child:
                  Text(label, style: Theme.of(context).textTheme.titleSmall)),
          const Icon(Icons.arrow_drop_down),
        ]),
      ),
    );
  }
}
