import 'dart:convert';

import '../runtime/app_runtime_reset.dart';
import '../accounts/saved_account_runtime.dart';
import '../../network/server_endpoint_store.dart';
import '../../../features/shared/models/app_models.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSessionSnapshot {
  const AppSessionSnapshot({
    required this.token,
    required this.profile,
    required this.werkaHomeBootstrap,
  });

  final String? token;
  final SessionProfile? profile;
  final WerkaHomeData? werkaHomeBootstrap;
}

/// Temporary operational identity. Never persisted as an account or login.
class PreparationWorkspace {
  const PreparationWorkspace(this.sectionId, this.master);
  final String sectionId;
  final SessionProfile master;
}

class AppSession {
  AppSession._();

  static final AppSession instance = AppSession._();
  static const String _tokenKey = 'app_session_token';
  static const String _profileKey = 'app_session_profile';
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  String? token;
  SessionProfile? profile;
  WerkaHomeData? werkaHomeBootstrap;
  ({String owner, String server, PreparationWorkspace target})? _workspace;

  // Only the active Qadoq route owns this view of the logged-in Director.
  ({String server, SessionProfile view})? _qadoq;

  bool get inQadoq {
    final active = _qadoq;
    return active != null && isLoggedIn &&
        profile?.role == UserRole.director &&
        profile!.hasCapability('director.access') &&
        profile!.ref == active.view.ref &&
        active.server == ServerEndpointStore.instance.baseUrl;
  }

  SessionProfile? get workspaceProfile => inQadoq ? _qadoq!.view : profile;

  void enterQadoq(SessionProfile view) {
    if (!isLoggedIn || profile?.role != UserRole.director ||
        !profile!.hasCapability('director.access') || inQadoq ||
        preparationWorkspace != null || profile!.ref != view.ref ||
        view.role != UserRole.brigader || !view.hasCapability('brigader.access')) {
      throw StateError('Qadoq bo‘limiga kirib bo‘lmadi');
    }
    _qadoq = (server: ServerEndpointStore.instance.baseUrl, view: view);
    revision.value++;
  }

  void leaveQadoq(SessionProfile view) {
    if (!identical(_qadoq?.view, view)) return;
    _qadoq = null;
    revision.value++;
  }

  PreparationWorkspace? get preparationWorkspace {
    final active = _workspace;
    if (active == null ||
        !isLoggedIn ||
        profile?.role != UserRole.director ||
        !can('director.access') ||
        active.owner != profile?.ref ||
        active.server != ServerEndpointStore.instance.baseUrl) {
      return null;
    }
    return active.target;
  }

  SessionProfile? get operationalProfile =>
      preparationWorkspace?.master ?? workspaceProfile;
  bool operationalCan(String capability) =>
      operationalProfile?.hasCapability(capability) ?? false;

  String get preparationOwnerSuffix {
    final target = preparationWorkspace;
    return target == null ? '' : ':director:${profile!.ref}:${target.sectionId}';
  }

  void enterPreparation(PreparationWorkspace target) {
    if (!isLoggedIn ||
        profile?.role != UserRole.director ||
        !can('director.access') ||
        preparationWorkspace != null ||
        inQadoq ||
        target.sectionId.isEmpty ||
        target.master.role != UserRole.tayyorlovMasteri ||
        target.master.ref.isEmpty ||
        !target.master.hasCapability('preparation.access')) {
      throw StateError('Tayyorlov bo‘limiga kirib bo‘lmadi');
    }
    _workspace = (
      owner: profile!.ref,
      server: ServerEndpointStore.instance.baseUrl,
      target: target,
    );
    revision.value++;
  }

  void leavePreparation(PreparationWorkspace target) {
    if (!identical(_workspace?.target, target)) return;
    _workspace = null;
    revision.value++;
  }

  bool get isLoggedIn {
    final currentToken = token?.trim();
    final currentProfile = profile;
    return currentToken != null &&
        currentToken.isNotEmpty &&
        currentProfile != null &&
        currentProfile.ref.trim().isNotEmpty;
  }

  bool get isTestModeSession => token == 'test-mode-token';
  String get homeRoute {
    if (!isLoggedIn) {
      return '/';
    }
    if (inQadoq) return '/director-qadoq';
    final profile = this.profile!;
    if (profile.role == UserRole.hr) {
      return profile.hasCapability('hr.access') ? '/hr-home' : '/';
    }
    if (profile.role == UserRole.director) {
      return profile.hasCapability('director.access') ? '/director-home' : '/';
    }
    if (profile.role == UserRole.tayyorlovIshchisi) {
      return '/preparation-worker-queue';
    }
    if (profile.role == UserRole.chiqindiQabulchi &&
        profile.hasCapability('waste.receive')) {
      return '/waste-receiving';
    }
    if (profile.role == UserRole.metalayzer && profile.hasCapability('metalayzer.access')) {
      return '/metalayzer';
    }
    if (profile.role == UserRole.rezkaMaster &&
        profile.hasCapability('rezka.master.access')) {
      return '/apparatus-queue';
    }
    if (profile.role == UserRole.brigader && profile.hasCapability('brigader.access')) {
      return '/brigader-home';
    }
    if (profile.role == UserRole.salesManager && profile.hasCapability('sales.access')) {
      return '/sales-home';
    }
    if (profile.role == UserRole.homashyoRezkachi && profile.hasCapability('raw_material.split')) {
      return '/raw-material-split';
    }
    if (profile.role == UserRole.tayyorlovMasteri && profile.hasCapability('preparation.access')) {
      return '/preparation';
    }
    if (profile.role == UserRole.qolipchi &&
        profile.hasCapability('qolip.manage')) {
      return '/qolip';
    }
    if (profile.hasCapability('admin.access')) {
      return '/admin-home';
    }
    if (profile.hasCapability('werka.access')) {
      return '/werka-home';
    }
    if (profile.hasCapability('supplier.access')) {
      return '/supplier-home';
    }
    if (profile.hasCapability('customer.access')) {
      return '/customer-home';
    }
    if (profile.hasCapability('boyoqchi.access')) {
      return '/boyoqchi-home';
    }
    if (profile.role == UserRole.materialTaminotchi &&
        profile.hasAnyCapability(materialTaminotchiWorkspaceCapabilities)) {
      return '/material-home';
    }
    if (profile.hasAnyCapability(const [
      'admin.access',
      'role.capability.read',
      'role.capability.manage',
      'admin.settings.read',
      'admin.settings.manage',
      'catalog.item.read',
      'catalog.item.create',
      'catalog.item_group.read',
      'catalog.item_group.manage',
      'catalog.item.bulk_move',
      'party.supplier.read',
      'party.supplier.manage',
      'party.supplier.item.assign',
      'party.supplier.code.manage',
      'party.customer.read',
      'party.customer.manage',
      'party.customer.item.assign',
      'party.customer.code.manage',
      'admin.activity.read',
      'werka.code.manage',
      'production.map.manage',
      'factory.location.manage',
      'inventory.movement.manage',
      'raw_material.rule.manage',
      'raw_material.assign',
    ])) {
      return '/admin-home';
    }
    if (profile.hasCapability('apparatus.queue.read')) {
      return '/apparatus-queue';
    }
    if (profile.hasCapability('rezka.split.manage')) {
      return '/rezka-split';
    }
    if (profile.hasCapability('qolip.manage')) {
      return '/qolip';
    }
    if (profile.hasAnyCapability(const [
      'gscale.print',
      'gscale.catalog.read',
      'rps.batch.manage',
    ])) {
      return '/gscale-mode';
    }
    return '/';
  }

  bool get canUseAdminComponents =>
      can('admin.access') ||
      (workspaceProfile?.role == UserRole.brigader && can('brigader.access'));

  bool can(String capability) {
    final current = capability == 'director.access' ? profile : workspaceProfile;
    return current?.hasCapability(capability) ?? false;
  }

  AppSessionSnapshot snapshot() {
    return AppSessionSnapshot(
      token: token,
      profile: profile,
      werkaHomeBootstrap: werkaHomeBootstrap,
    );
  }

  Future<void> restore(AppSessionSnapshot snapshot) async {
    final restoredToken = snapshot.token?.trim() ?? '';
    final restoredProfile = snapshot.profile;
    if (restoredToken.isEmpty || restoredProfile == null) {
      await clear();
      return;
    }
    await setSession(
      token: restoredToken,
      profile: restoredProfile,
      werkaHomeBootstrap: snapshot.werkaHomeBootstrap,
      forceResetSessionScopedState: true,
    );
  }

  Future<void> load() async {
    _workspace = null;
    _qadoq = null;
    final prefs = await SharedPreferences.getInstance();
    final savedAccounts = SavedAccountRuntime.instance;
    if (savedAccounts.hasInitializationFailure) {
      await _clearMemoryPreservingLegacySession();
      return;
    }
    if (savedAccounts.isInitialized) {
      final activeId = savedAccounts.store.activeAccountId;
      final savedSession = activeId == null
          ? null
          : await savedAccounts.store.sessionFor(activeId);
      if (savedSession != null &&
          savedSession.account.baseUrl ==
              ServerEndpointStore.normalize(
                ServerEndpointStore.instance.baseUrl,
              )) {
        token = savedSession.token;
        profile = savedSession.account.profile;
        await prefs.remove(_tokenKey);
        await prefs.remove(_profileKey);
        revision.value++;
        return;
      }
      if (activeId != null) {
        await savedAccounts.store.clearActive();
      }
      await clear();
      return;
    }
    final storedToken = prefs.getString(_tokenKey);
    final storedProfile = prefs.getString(_profileKey);
    if (storedToken == null ||
        storedToken.trim().isEmpty ||
        storedProfile == null ||
        storedProfile.isEmpty) {
      await clear();
      return;
    }
    try {
      final decodedProfile = jsonDecode(storedProfile);
      if (decodedProfile is! Map) {
        throw const FormatException('Stored session profile is not an object');
      }
      final loadedProfile = SessionProfile.fromJson(
        Map<String, dynamic>.from(decodedProfile),
      );
      if (loadedProfile.ref.trim().isEmpty) {
        throw const FormatException('Stored session profile has no ref');
      }
      token = storedToken.trim();
      profile = loadedProfile;
      revision.value++;
    } on Object {
      await clear();
    }
  }

  Future<void> setSession({
    required String token,
    required SessionProfile profile,
    WerkaHomeData? werkaHomeBootstrap,
    bool forceResetSessionScopedState = false,
  }) async {
    final normalizedToken = token.trim();
    if (normalizedToken.isEmpty) {
      throw ArgumentError.value(token, 'token', 'must not be empty');
    }
    if (profile.ref.trim().isEmpty) {
      throw ArgumentError.value(
          profile.ref, 'profile.ref', 'must not be empty');
    }
    final previousProfile = this.profile;
    final previousKey = previousProfile == null
        ? ''
        : '${previousProfile.accessRole?.name ?? 'custom'}:${previousProfile.ref}';
    final nextKey = '${profile.accessRole?.name ?? 'custom'}:${profile.ref}';
    if (forceResetSessionScopedState ||
        (previousKey.isNotEmpty && previousKey != nextKey)) {
      _workspace = null;
      _qadoq = null;
      await AppRuntimeReset.instance.resetSessionScopedState(
        previousProfile: previousProfile,
      );
    }
    final prefs = await SharedPreferences.getInstance();
    if (SavedAccountRuntime.instance.isInitialized) {
      await prefs.remove(_tokenKey);
      await prefs.remove(_profileKey);
    } else {
      await prefs.setString(_tokenKey, normalizedToken);
      await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
    }
    this.token = normalizedToken;
    this.profile = profile;
    this.werkaHomeBootstrap = werkaHomeBootstrap;
    revision.value++;
  }

  Future<void> clear() async {
    final previousProfile = profile;
    token = null;
    _workspace = null;
    _qadoq = null;
    profile = null;
    werkaHomeBootstrap = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_profileKey);
    await AppRuntimeReset.instance.resetSessionScopedState(
      previousProfile: previousProfile,
    );
    revision.value++;
  }

  Future<void> updateProfile(SessionProfile nextProfile) async {
    if (nextProfile.ref.trim().isEmpty) {
      throw ArgumentError.value(
        nextProfile.ref,
        'nextProfile.ref',
        'must not be empty',
      );
    }
    final prefs = await SharedPreferences.getInstance();
    final savedAccounts = SavedAccountRuntime.instance;
    if (savedAccounts.isInitialized) {
      final store = savedAccounts.store;
      await store.runAccountOperation(() async {
        final activeId = store.activeAccountId;
        if (activeId != null) {
          await store.updateProfile(activeId, nextProfile);
        }
        await prefs.remove(_profileKey);
        profile = nextProfile;
        revision.value++;
      });
      return;
    } else {
      await prefs.setString(_profileKey, jsonEncode(nextProfile.toJson()));
    }
    profile = nextProfile;
    revision.value++;
  }

  Future<void> _clearMemoryPreservingLegacySession() async {
    final previousProfile = profile;
    token = null;
    _workspace = null;
    _qadoq = null;
    profile = null;
    werkaHomeBootstrap = null;
    await AppRuntimeReset.instance.resetSessionScopedState(
      previousProfile: previousProfile,
      preserveLegacyLoginCredentials: true,
    );
    revision.value++;
  }

  WerkaHomeData? consumeWerkaHomeBootstrap() {
    final value = werkaHomeBootstrap;
    werkaHomeBootstrap = null;
    return value;
  }
}
