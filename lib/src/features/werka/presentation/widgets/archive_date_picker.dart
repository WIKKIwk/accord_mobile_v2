import 'package:material_ui/material_ui.dart';

class ArchiveDatePicker extends StatelessWidget {
  const ArchiveDatePicker({
    super.key,
    required this.initialDate,
    required this.onDateChanged,
    this.onDisplayedMonthChanged,
  });

  final DateTime initialDate;
  final ValueChanged<DateTime> onDateChanged;
  final ValueChanged<DateTime>? onDisplayedMonthChanged;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return CalendarDatePicker(
      initialDate: initialDate,
      firstDate: DateTime(today.year - 5),
      lastDate: DateTime(today.year + 1, 12, 31),
      currentDate: today,
      onDisplayedMonthChanged: onDisplayedMonthChanged,
      onDateChanged: onDateChanged,
    );
  }
}
