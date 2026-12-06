import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/ws/realtime_socket.dart';
import '../data/auth_models.dart';
import '../data/auth_repository.dart';

enum AuthStatus { initializing, unauthenticated, authenticated }

class AuthState {
  const AuthState({
    this.status = AuthStatus.initializing,
    this.user,
    this.meta = const AppMeta.fallback(),
    this.publicConfig = const PublicConfig.defaults(),
    this.health,
    this.isBusy = false,
    this.errorMessage,
    this.sessionExpiredNotice = false,
  });

  final AuthStatus status;
  final UserSelf? user;
  final AppMeta meta;
  final PublicConfig publicConfig;
  final HealthStatus? health;
  final bool isBusy;
  final String? errorMessage;
  final bool sessionExpiredNotice;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && user != null;

  AuthState copyWith({
    AuthStatus? status,
    UserSelf? user,
    bool clearUser = false,
    AppMeta? meta,
    PublicConfig? publicConfig,
    HealthStatus? health,
    bool clearHealth = false,
    bool? isBusy,
    String? errorMessage,
    bool clearError = false,
    bool? sessionExpiredNotice,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      meta: meta ?? this.meta,
      publicConfig: publicConfig ?? this.publicConfig,
      health: clearHealth ? null : (health ?? this.health),
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      sessionExpiredNotice:
          sessionExpiredNotice ?? this.sessionExpiredNotice,
    );
  }
}

class AuthController extends Notifier<AuthState> {
  AuthController({this.autoBootstrap = true});

  final bool autoBootstrap;
  StreamSubscription<String>? _unauthorizedSub;
  StreamSubscription<WsEvent>? _wsSub;
  bool _bootstrapped = false;

  AuthRepository get _repo => ref.read(authRepositoryProvider);
  RealtimeSocket get _socket => ref.read(realtimeSocketProvider);

  @override
  AuthState build() {
    _unauthorizedSub?.cancel();
    _unauthorizedSub = ref
        .read(apiClientProvider)
        .onUnauthorized
        .listen(handleUnauthorizedErrorCode);

    _wsSub?.cancel();
    _wsSub = _socket.events.listen((event) {
      if (event is WsAccountTerminated) {
        logout(sessionExpired: true);
      }
    });

    ref.onDispose(() {
      _unauthorizedSub?.cancel();
      _wsSub?.cancel();
    });

    if (autoBootstrap && !_bootstrapped) {
      _bootstrapped = true;
      Future.microtask(bootstrap);
    }
    return const AuthState(status: AuthStatus.initializing);
  }

  Future<void> bootstrap() async {
    await refreshCapabilities();

    final token = await _repo.readStoredToken();
    if (token == null || token.trim().isEmpty) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
        isBusy: false,
      );
      return;
    }

    try {
      final me = await _repo.fetchMe();
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: me.user,
        meta: me.meta,
        isBusy: false,
        clearError: true,
        sessionExpiredNotice: false,
      );
      unawaited(_socket.connect());
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.isUnauthorized) {
        await _repo.clearStoredToken();
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          clearUser: true,
          isBusy: false,
          clearError: true,
        );
      } else {
        await _repo.clearStoredToken();
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          clearUser: true,
          isBusy: false,
          errorMessage: e.message,
        );
      }
    } catch (_) {
      await _repo.clearStoredToken();
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
        isBusy: false,
      );
    }
  }

  Future<void> refreshCapabilities() async {
    final configFuture = _repo.fetchPublicConfig().then<PublicConfig?>(
          (value) => value,
          onError: (_, _) => null,
        );
    final healthFuture = _repo.fetchHealth().then<HealthStatus?>(
          (value) => value,
          onError: (_, _) => null,
        );
    final results = await Future.wait<Object?>(<Future<Object?>>[
      configFuture,
      healthFuture,
    ]);
    final config = results[0] as PublicConfig?;
    final health = results[1] as HealthStatus?;
    state = state.copyWith(
      publicConfig: config ?? const PublicConfig.defaults(),
      health: health,
      clearHealth: health == null,
    );
  }

  Future<UserSelf> login({
    required String email,
    required String password,
  }) async {
    return _authenticate(() => _repo.login(email: email, password: password));
  }

  Future<UserSelf> register(RegisterRequest request) async {
    return _authenticate(() => _repo.register(request));
  }

  Future<UserSelf> demoLogin(String persona) async {
    return _authenticate(() => _repo.demoLogin(persona));
  }

  Future<UserSelf> _authenticate(Future<AuthResult> Function() action) async {
    state = state.copyWith(
      isBusy: true,
      clearError: true,
      sessionExpiredNotice: false,
    );
    try {
      final result = await action();
      UserSelf activeUser = result.user;
      AppMeta activeMeta = state.meta;
      try {
        final me = await _repo.fetchMe();
        activeUser = me.user;
        activeMeta = me.meta;
      } catch (_) {
        // Keep initial auth user & fallback meta if /auth/me transiently fails
      }

      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: activeUser,
        meta: activeMeta,
        isBusy: false,
        clearError: true,
        sessionExpiredNotice: false,
      );
      unawaited(_socket.connect());
      return activeUser;
    } on ApiException catch (e) {
      state = state.copyWith(isBusy: false, errorMessage: e.message);
      rethrow;
    } catch (_) {
      const msg = 'Une erreur inattendue est survenue. Veuillez réessayer.';
      state = state.copyWith(isBusy: false, errorMessage: msg);
      throw const ApiException(code: 'UNKNOWN_ERROR', message: msg);
    }
  }

  Future<void> refreshMe() async {
    final me = await _repo.fetchMe();
    state = state.copyWith(
      status: AuthStatus.authenticated,
      user: me.user,
      meta: me.meta,
      clearError: true,
    );
  }

  void updateUser(UserSelf user) {
    state = state.copyWith(
      user: user,
      status: AuthStatus.authenticated,
    );
  }

  Future<OtpVerifyResponse> verifyPhoneOtp({
    required String phone,
    required String code,
  }) async {
    final response = await _repo.verifyPhoneOtp(phone: phone, code: code);
    state = state.copyWith(user: response.user, clearError: true);
    return response;
  }

  void clearError() {
    state = state.copyWith(clearError: true, sessionExpiredNotice: false);
  }

  Future<void> handleUnauthorizedErrorCode(String? code) async {
    if (code == 'UNAUTHORIZED' ||
        code == 'USER_NOT_FOUND' ||
        code == 'INVALID_TOKEN') {
      await logout(sessionExpired: true);
    }
  }

  Future<void> logout({bool sessionExpired = false}) async {
    await _repo.clearStoredToken();
    await _socket.disconnect();
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      clearUser: true,
      isBusy: false,
      clearError: true,
      sessionExpiredNotice: sessionExpired,
    );
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
