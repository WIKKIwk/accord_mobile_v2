import '../../core/session/state/app_session.dart';
import '../../features/shared/models/app_models.dart';
import '../app_routes.dart';
import 'role_routes.dart';
import 'route_capabilities.dart';

abstract final class RouteAccess {
  static bool canOpen(String? routeName) {
    final session = AppSession.instance;
    if (session.inQadoq && allows(routeName, profile: session.workspaceProfile,
        isLoggedIn: session.isLoggedIn)) {
      return true;
    }
    if (session.preparationWorkspace != null &&
        (directorPreparationCards.contains(routeName) ||
         routeName == AppRoutes.preparationTransferHistory ||
         routeName == AppRoutes.inventoryMovements ||
         routeName == AppRoutes.gscaleMode)) {
      return allows(routeName, profile: session.operationalProfile,
          isLoggedIn: session.isLoggedIn);
    }
    return allows(
      routeName,
      profile: session.profile,
      isLoggedIn: session.isLoggedIn,
    );
  }

  static bool allows(
    String? routeName, {
    required SessionProfile? profile,
    required bool isLoggedIn,
  }) {
    if (Uri.tryParse(routeName ?? '')?.path == AppRoutes.apparatusPaddons) {
      routeName = AppRoutes.apparatusPaddons;
    }
    if (profile?.role == UserRole.hr) {
      if (routeName == null || routeName == AppRoutes.login) return true;
      return isLoggedIn && profile!.hasCapability('hr.access') &&
          const {AppRoutes.hrHome, AppRoutes.profile, AppRoutes.pinSetupEntry,
            AppRoutes.pinSetupConfirm}.contains(routeName);
    }
    if (profile?.role == UserRole.director) {
      if (routeName == null || routeName == AppRoutes.login) return true;
      return isLoggedIn && profile!.hasCapability('director.access') &&
          directorRoutes.contains(routeName);
    }
    if (profile?.role == UserRole.tayyorlovIshchisi) {
      return routeName == null ||
          routeName == AppRoutes.login ||
          routeName == AppRoutes.profile ||
          routeName == AppRoutes.preparationWorkerQueue ||
          routeName == AppRoutes.preparationWorkerDaily ||
          routeName == AppRoutes.rawMaterialSplitHistory ||
          routeName == AppRoutes.workerDailyWaste ||
          routeName == AppRoutes.pinSetupEntry ||
          routeName == AppRoutes.pinSetupConfirm;
    }
    if (routeName == AppRoutes.preparationWorkerQueue ||
        routeName == AppRoutes.preparationWorkerDaily) {
      return false;
    }
    if (routeName == null ||
        routeName == AppRoutes.login ||
        routeName == AppRoutes.profile ||
        routeName == AppRoutes.chat ||
        routeName == AppRoutes.chatDirectory ||
        routeName == AppRoutes.chatDetail ||
        routeName == AppRoutes.chatParticipantProfile ||
        routeName == AppRoutes.pinSetupEntry ||
        routeName == AppRoutes.pinSetupConfirm) {
      return true;
    }
    if (!isLoggedIn || profile == null) {
      return false;
    }
    if (routeName == AppRoutes.workerDailyWaste) {
      return profile.role == UserRole.aparatchi &&
          profile.hasCapability('apparatus.queue.read');
    }
    const wasteRoutes = {AppRoutes.wasteReceiving, AppRoutes.wasteWarehouses};
    if (wasteRoutes.contains(routeName) ||
        profile.role == UserRole.chiqindiQabulchi) {
      return wasteRoutes.contains(routeName) &&
          profile.role == UserRole.chiqindiQabulchi &&
          profile.hasCapability('waste.receive');
    }
    final isMetalayzerRoute = routeName == AppRoutes.metalayzer ||
        routeName == AppRoutes.metalayzerMaterials;
    if (profile.role == UserRole.metalayzer) {
      return isMetalayzerRoute && profile.hasCapability('metalayzer.access');
    }
    if (isMetalayzerRoute) return false;
    if (routeName == AppRoutes.materialPaddons) {
      return profile.role == UserRole.materialTaminotchi &&
          profile.hasCapability('gscale.catalog.read');
    }
    if (routeName == AppRoutes.inventoryMovements) {
      if (profile.role == UserRole.materialTaminotchi) {
        return profile.hasCapability('inventory.movement.manage') ||
            profile.hasCapability('gscale.catalog.read');
      }
      if (profile.role == UserRole.tayyorlovMasteri) {
        return profile.hasCapability('preparation.access');
      }
    }
    if (profile.role == UserRole.rezkaMaster) {
      return profile.hasCapability('rezka.master.access') &&
          rezkaMasterRoutes.contains(routeName);
    }
    // The brigader workspace reuses the selected admin surfaces, including their
    // detail and action routes, while its backend enforces the same boundary.
    if (profile.role == UserRole.brigader) {
      return profile.hasCapability('brigader.access') &&
          brigaderRoutes.contains(routeName);
    }
    if (profile.role != UserRole.tayyorlovMasteri &&
        preparationManagementRoutes.contains(routeName)) {
      return false;
    }
    if (profile.role == UserRole.salesManager &&
        !salesManagerRoutes.contains(routeName)) {
      return false;
    }
    if (routeName == AppRoutes.qolipProductTransfer &&
        profile.role != UserRole.qolipchi) {
      return false;
    }
    if ((routeName == AppRoutes.adminReport ||
            routeName == AppRoutes.adminPushConfig ||
            routeName == AppRoutes.adminAdditionalSettings) &&
        profile.role != UserRole.admin) {
      return false;
    }
    if ((routeName == AppRoutes.rawMaterialSplit ||
            routeName == AppRoutes.rawMaterialSplitHistory) &&
        profile.role != UserRole.homashyoRezkachi) {
      return false;
    }
    final required = routeCapabilities[routeName];
    if (required == null) {
      return false;
    }
    return profile.hasAnyCapability(required);
  }
}
