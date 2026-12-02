part of '../mobile_api.dart';

enum MobileServerSwitchStatus {
  switched,
  alreadyActive,
  invalidEndpoint,
  unavailable,
  notMiniRsErp,
  credentialsNotFound,
}

class MobileServerSwitchResult {
  const MobileServerSwitchResult({
    required this.status,
    required this.baseUrl,
    this.version = '',
  });

  final MobileServerSwitchStatus status;
  final String baseUrl;
  final String version;
}

class MobileServerHandshake {
  const MobileServerHandshake({
    required this.service,
    required this.product,
    required this.apiContract,
    required this.version,
  });

  final String service;
  final String product;
  final String apiContract;
  final String version;

  bool get isMiniRsErp =>
      service == 'mini_rs_erp' &&
      product == 'mini_rs_erp' &&
      apiContract == 'v1';

  factory MobileServerHandshake.fromJson(Map<String, dynamic> json) {
    return MobileServerHandshake(
      service: json['service']?.toString().trim() ?? '',
      product: json['product']?.toString().trim() ?? '',
      apiContract: json['api_contract']?.toString().trim() ?? '',
      version: json['version']?.toString().trim() ?? '',
    );
  }
}

class _ServerLoginCredentials {
  const _ServerLoginCredentials(this.phone, this.code);

  final String phone;
  final String code;
}

extension MobileApiServer on MobileApi {
  Future<MobileServerSwitchResult> switchServerEndpoint(
    String raw, {
    bool keepCurrentAccount = false,
  }) {
    final runtime = SavedAccountRuntime.instance;
    if (keepCurrentAccount && runtime.isInitialized) {
      return runtime.store.runAccountOperation(
        () => _switchServerEndpoint(
          raw,
          keepCurrentAccount: true,
          accountOperationHeld: true,
        ),
      );
    }
    return _switchServerEndpoint(raw, keepCurrentAccount: keepCurrentAccount);
  }

  Future<MobileServerSwitchResult> _switchServerEndpoint(
    String raw, {
    required bool keepCurrentAccount,
    bool accountOperationHeld = false,
  }) async {
    final normalized = ServerEndpointStore.normalize(raw);
    if (normalized == null) {
      return const MobileServerSwitchResult(
        status: MobileServerSwitchStatus.invalidEndpoint,
        baseUrl: '',
      );
    }
    if (normalized == MobileApi.baseUrl) {
      return MobileServerSwitchResult(
        status: MobileServerSwitchStatus.alreadyActive,
        baseUrl: normalized,
      );
    }

    final handshake = await _probeServerEndpoint(normalized);
    if (handshake == null) {
      return MobileServerSwitchResult(
        status: MobileServerSwitchStatus.unavailable,
        baseUrl: normalized,
      );
    }
    if (!handshake.isMiniRsErp) {
      return MobileServerSwitchResult(
        status: MobileServerSwitchStatus.notMiniRsErp,
        baseUrl: normalized,
        version: handshake.version,
      );
    }

    final currentProfile = AppSession.instance.profile;
    final credentials = await _credentialsForEndpoint(
      normalized,
      currentProfile: currentProfile,
      keepCurrentAccount: keepCurrentAccount,
    );
    if (credentials == null) {
      return MobileServerSwitchResult(
        status: MobileServerSwitchStatus.credentialsNotFound,
        baseUrl: normalized,
        version: handshake.version,
      );
    }

    late final AuthenticatedMobileAccount loginResult;
    try {
      loginResult = await _loginAt(
        targetBaseUrl: normalized,
        phone: credentials.phone,
        code: credentials.code,
        directTransport: true,
      );
    } on _MobileLoginException catch (error) {
      return MobileServerSwitchResult(
        status: error.statusCode == 401 || error.statusCode == 403
            ? MobileServerSwitchStatus.credentialsNotFound
            : MobileServerSwitchStatus.unavailable,
        baseUrl: normalized,
        version: handshake.version,
      );
    } catch (_) {
      return MobileServerSwitchResult(
        status: MobileServerSwitchStatus.unavailable,
        baseUrl: normalized,
        version: handshake.version,
      );
    }

    if (keepCurrentAccount &&
        !_sameServerAccount(currentProfile, loginResult.profile)) {
      return MobileServerSwitchResult(
        status: MobileServerSwitchStatus.credentialsNotFound,
        baseUrl: normalized,
        version: handshake.version,
      );
    }

    final requiredWorkspaceCapability =
        AppSession.instance.profile?.role == UserRole.brigader
            ? 'brigader.access'
            : AppSession.instance.can('admin.access')
                ? 'admin.access'
                : null;
    if (requiredWorkspaceCapability != null &&
        !loginResult.profile.hasCapability(requiredWorkspaceCapability)) {
      return MobileServerSwitchResult(
        status: MobileServerSwitchStatus.credentialsNotFound,
        baseUrl: normalized,
        version: handshake.version,
      );
    }

    await _activateLoggedInEndpoint(
      baseUrl: normalized,
      loginResult: loginResult,
      phone: credentials.phone,
      code: credentials.code,
      accountOperationHeld: accountOperationHeld,
    );
    return MobileServerSwitchResult(
      status: MobileServerSwitchStatus.switched,
      baseUrl: normalized,
      version: handshake.version,
    );
  }

  bool _sameServerAccount(SessionProfile? current, SessionProfile candidate) =>
      current != null &&
      current.ref.isNotEmpty &&
      current.ref == candidate.ref &&
      current.role == candidate.role;

  Future<_ServerLoginCredentials?> _credentialsForEndpoint(
    String baseUrl, {
    required SessionProfile? currentProfile,
    required bool keepCurrentAccount,
  }) async {
    final savedAccounts = SavedAccountRuntime.instance;
    if (savedAccounts.isInitialized) {
      final store = savedAccounts.store;
      final requiredWorkspaceCapability =
          currentProfile?.role == UserRole.brigader
              ? 'brigader.access'
              : AppSession.instance.can('admin.access')
                  ? 'admin.access'
                  : null;
      SavedAccountSession? fallback;
      for (final account in store.accountsForEndpoint(baseUrl)) {
        final session = await store.sessionFor(account.id);
        if (session == null ||
            session.phone.trim().isEmpty ||
            session.code.trim().isEmpty) {
          continue;
        }
        if (requiredWorkspaceCapability != null &&
            !session.account.profile
                .hasCapability(requiredWorkspaceCapability)) {
          continue;
        }
        if (_sameServerAccount(currentProfile, session.account.profile)) {
          return _ServerLoginCredentials(session.phone, session.code);
        }
        fallback ??= session;
      }
      if (!keepCurrentAccount && fallback != null) {
        return _ServerLoginCredentials(fallback.phone, fallback.code);
      }

      final activeId = store.activeAccountId;
      final activeSession =
          activeId == null ? null : await store.sessionFor(activeId);
      if (activeSession != null &&
          (!keepCurrentAccount ||
              (activeSession.account.baseUrl == MobileApi.baseUrl &&
                  _sameServerAccount(
                      currentProfile, activeSession.account.profile))) &&
          activeSession.phone.trim().isNotEmpty &&
          activeSession.code.trim().isNotEmpty) {
        return _ServerLoginCredentials(
          activeSession.phone,
          activeSession.code,
        );
      }
    }

    if (keepCurrentAccount) {
      return null;
    }
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString(MobileApi._lastPhoneKey)?.trim() ?? '';
    final code = prefs.getString(MobileApi._lastCodeKey)?.trim() ?? '';
    if (phone.isEmpty || code.isEmpty) {
      return null;
    }
    return _ServerLoginCredentials(phone, code);
  }

  Future<void> confirmServerEndpointWithoutLogin(String raw) async {
    final normalized = ServerEndpointStore.normalize(raw);
    if (normalized == null) {
      throw const FormatException('Domen noto‘g‘ri kiritilgan');
    }
    await logout();
    await NativeIrohTransport.resetEndpoint();
    await ServerEndpointStore.instance.setBaseUrl(normalized);
  }

  Future<MobileServerHandshake?> _probeServerEndpoint(String baseUrl) async {
    try {
      final response = await _directGet(
        Uri.parse('$baseUrl/v1/mobile/server/handshake'),
      );
      if (response.statusCode != 200) {
        return null;
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      return MobileServerHandshake.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> _activateLoggedInEndpoint({
    required String baseUrl,
    required AuthenticatedMobileAccount loginResult,
    required String phone,
    required String code,
    required bool accountOperationHeld,
  }) async {
    final savedAccounts = SavedAccountRuntime.instance;
    if (savedAccounts.isInitialized && !accountOperationHeld) {
      await savedAccounts.store.runAccountOperation(
        () => _activateLoggedInEndpointUnlocked(
          baseUrl: baseUrl,
          loginResult: loginResult,
          phone: phone,
          code: code,
        ),
      );
      return;
    }
    await _activateLoggedInEndpointUnlocked(
      baseUrl: baseUrl,
      loginResult: loginResult,
      phone: phone,
      code: code,
    );
  }

  Future<void> _activateLoggedInEndpointUnlocked({
    required String baseUrl,
    required AuthenticatedMobileAccount loginResult,
    required String phone,
    required String code,
  }) async {
    final endpointStore = ServerEndpointStore.instance;
    final previousBaseUrl = endpointStore.baseUrl;
    final previousWasRuntimeOverride = endpointStore.isRuntimeOverride;
    final savedAccounts = SavedAccountRuntime.instance;
    final previousActiveId = savedAccounts.isInitialized
        ? savedAccounts.store.activeAccountId
        : null;
    final previousSession = AppSession.instance.snapshot();
    try {
      String? targetAccountId;
      if (savedAccounts.isInitialized) {
        final target = await savedAccounts.store.upsertAuthenticated(
          baseUrl: baseUrl,
          profile: loginResult.profile,
          token: loginResult.token,
          phone: phone,
          code: code,
          makeActive: false,
        );
        targetAccountId = target.id;
      }

      await NativeIrohTransport.resetEndpoint();
      await endpointStore.setBaseUrl(baseUrl);
      if (savedAccounts.isInitialized) {
        await savedAccounts.store.activate(targetAccountId!);
      } else {
        await _storeLoginCredentials(phone: phone, code: code);
      }
      await AppSession.instance.setSession(
        token: loginResult.token,
        profile: loginResult.profile,
        werkaHomeBootstrap: loginResult.werkaHome,
        forceResetSessionScopedState: true,
      );
    } catch (error, stackTrace) {
      final rollbackErrors = <Object>[];
      if (savedAccounts.isInitialized) {
        try {
          if (previousActiveId == null) {
            await savedAccounts.store.clearActive();
          } else if (savedAccounts.store.activeAccountId != previousActiveId) {
            await savedAccounts.store.activate(previousActiveId);
          }
        } catch (rollbackError) {
          rollbackErrors.add(rollbackError);
        }
      }
      try {
        await NativeIrohTransport.resetEndpoint();
        if (previousWasRuntimeOverride) {
          await endpointStore.setBaseUrl(previousBaseUrl);
        } else {
          await endpointStore.clearOverride();
        }
      } catch (rollbackError) {
        rollbackErrors.add(rollbackError);
      }
      try {
        await AppSession.instance.restore(previousSession);
      } catch (rollbackError) {
        rollbackErrors.add(rollbackError);
      }
      if (rollbackErrors.isNotEmpty) {
        Error.throwWithStackTrace(
          StateError(
            'Server endpoint switch failed and rollback was incomplete: '
            '$error; ${rollbackErrors.join('; ')}',
          ),
          stackTrace,
        );
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
}
