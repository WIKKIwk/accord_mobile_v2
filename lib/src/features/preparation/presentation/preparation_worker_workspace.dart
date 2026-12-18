import 'package:material_ui/material_ui.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../raw_material_split/presentation/raw_material_split_screen.dart';
import '../models/preparation_models.dart';
import 'preparation_cutting_work_screen.dart';
import 'preparation_navigation.dart';

class PreparationWorkerWorkspace extends StatefulWidget {
  const PreparationWorkerWorkspace({super.key});

  @override
  State<PreparationWorkerWorkspace> createState() =>
      _PreparationWorkerWorkspaceState();
}

class _PreparationWorkerWorkspaceState extends State<PreparationWorkerWorkspace> {
  late Future<PreparationWorkerApparatus?> _assignment =
      MobileApi.instance.preparationWorkerApparatus();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PreparationWorkerApparatus?>(
      future: _assignment,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          switch (snapshot.data) {
            case PreparationWorkerApparatus.preparation:
              return const PreparationCuttingWorkScreen();
            case PreparationWorkerApparatus.large:
            case PreparationWorkerApparatus.small:
            case PreparationWorkerApparatus.metalayzer:
              return RawMaterialSplitScreen(apparatusLabel: snapshot.data!.label);
            case null:
              break;
          }
        }
        return AppShell(
          title: 'Tayyorlov',
          subtitle: '',
          bottom: const PreparationWorkerDock(tab: PreparationWorkerTab.queue),
          child: Center(
            child: snapshot.connectionState != ConnectionState.done
                ? const AppLoadingIndicator()
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(snapshot.hasError
                          ? 'Apparatni yuklab bo‘lmadi'
                          : 'Sizga hali apparat biriktirilmagan'),
                      TextButton(
                        onPressed: () => setState(() {
                          _assignment =
                              MobileApi.instance.preparationWorkerApparatus();
                        }),
                        child: const Text('Yangilash'),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
