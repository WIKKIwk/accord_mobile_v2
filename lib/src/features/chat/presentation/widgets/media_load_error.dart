import 'package:material_ui/material_ui.dart';

class MediaLoadError extends StatelessWidget {
  const MediaLoadError({super.key, required this.icon, required this.label})
      : _preview = false;

  const MediaLoadError.preview({super.key, required this.label})
      : icon = Icons.broken_image_outlined,
        _preview = true;

  final IconData icon;
  final String label;
  final bool _preview;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon,
            color: _preview ? Colors.white : Colors.white70,
            size: _preview ? 48 : 52),
        SizedBox(height: _preview ? 10 : 12),
        Text(label, style: const TextStyle(color: Colors.white)),
      ],
    );
  }
}
