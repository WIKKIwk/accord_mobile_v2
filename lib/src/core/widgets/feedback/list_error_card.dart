import 'package:material_ui/material_ui.dart';

import '../../localization/urdu_aware_text.dart';

class ListErrorCard extends StatelessWidget {
  const ListErrorCard({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card.filled(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: UrduAwareText('$error'),
        ),
      ),
    );
  }
}
