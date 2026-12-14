import 'package:material_ui/material_ui.dart';

class DialogTitleRow extends StatelessWidget {
  const DialogTitleRow({
    super.key,
    required this.title,
    required this.onClose,
    this.closeTooltip,
  });

  final String title;
  final VoidCallback? onClose;
  final String? closeTooltip;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
        IconButton(
          onPressed: onClose,
          icon: const Icon(Icons.close_rounded),
          tooltip: closeTooltip,
        ),
      ],
    );
  }
}
