import 'package:material_ui/material_ui.dart';

class QrReportSummaryCard extends StatelessWidget {
  const QrReportSummaryCard({
    super.key,
    required this.title,
    required this.icon,
    required this.name,
    required this.details,
    required this.background,
    required this.foreground,
  });

  final String title;
  final IconData icon;
  final String name;
  final List<String> details;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card.filled(
      color: background,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: foreground),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: foreground,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              name,
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(details.where((item) => item.trim().isNotEmpty).join(' • ')),
          ],
        ),
      ),
    );
  }
}
