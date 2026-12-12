import '../../logic/production_map_edit_policy.dart';

String productionMapBranchDisplayLabel(String branch) {
  return switch (branch.trim().toLowerCase()) {
    'true' => 'Shunda',
    'false' => 'Aks holda',
    'flexo_lak_selected_rolls' => 'Tanlangan rulonlar',
    productionMapRetainedFlexoLakBranch => 'Ishlangan rulonlar',
    _ => branch,
  };
}
