part of 'production_map_editor_screen.dart';

class _NodeEditorForm extends StatelessWidget {
  const _NodeEditorForm({
    required this.title,
    required this.nameController,
    required this.fields,
    required this.onSave,
  });

  final String title;
  final TextEditingController nameController;
  final List<Widget> fields;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _DismissibleBottomSheetFrame(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSheetHandle(
              width: 44,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 18),
            UrduAwareText(
              title,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 14),
            _SheetField(label: 'Nomi', controller: nameController),
            for (final field in fields) ...[
              const SizedBox(height: 10),
              field,
            ],
            const SizedBox(height: 16),
            _PlainActionButton(
              label: 'Saqlash',
              icon: Icons.check_rounded,
              onTap: onSave,
            ),
          ],
        ),
      ),
    );
  }
}
