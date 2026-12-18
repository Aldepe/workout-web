import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage.dart';
import '../data/auth_repository.dart';

sealed class AuthState {
  const AuthState();
}

class SignedOut extends AuthState {
  const SignedOut({this.message});
  final String? message;
}

class SignedIn extends AuthState {
  const SignedIn(this.email);
  final String email;
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    final storage = ref.watch(tokenStorageProvider);
    return storage.refresh != null ? SignedIn(storage.email ?? '') : const SignedOut();
  }

  Future<void> login(String email, String password) async {
    await ref.read(authRepositoryProvider).login(email, password);
    state = SignedIn(email.toLowerCase());
  }

  Future<void> register(String email, String password) async {
    await ref.read(authRepositoryProvider).register(email, password);
    state = SignedIn(email.toLowerCase());
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = const SignedOut();
  }

  void sessionExpired() {
    state = const SignedOut(message: 'Tu sesión ha caducado. Vuelve a entrar.');
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

/// Email of the signed-in user, or null. Providers holding per-user data watch
/// it, so a logout or a change of account discards the previous user's data.
final currentUserProvider = Provider<String?>((ref) {
  final auth = ref.watch(authControllerProvider);
  return auth is SignedIn ? auth.email : null;
});
