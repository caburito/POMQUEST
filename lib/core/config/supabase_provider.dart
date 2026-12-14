import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'env.dart';

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  if (!Env.hasSupabase) return null;
  try {
    return Supabase.instance.client;
  } catch (_) {
    return null;
  }
});

final previewModeProvider = NotifierProvider<PreviewModeNotifier, bool>(
  PreviewModeNotifier.new,
);

class PreviewModeNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void enter() => state = true;
  void exit() => state = false;
}

final authStateProvider = StreamProvider<Session?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) {
    return Stream<Session?>.value(null);
  }
  return client.auth.onAuthStateChange.map((data) => data.session);
});

final currentSessionProvider = Provider<Session?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  ref.watch(authStateProvider);
  return client.auth.currentSession;
});

/// Verdadeiro apenas para a conta Admin (controlado via `app_metadata.is_admin` no servidor).
final isAdminUserProvider = Provider<bool>((ref) {
  final isGuest = ref.watch(previewModeProvider);
  if (isGuest) return false;
  final user = ref.watch(currentSessionProvider)?.user;
  if (user == null) return false;
  return user.appMetadata['is_admin'] == true ||
      user.email?.toLowerCase() == AuthRepository.adminDefaultEmail;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(supabaseClientProvider));
});

class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient? _client;

  static const adminDefaultEmail = 'admin@pomquest.app';

  /// Permite entrar digitando `Admin` (sem `@`), mapeando para o e-mail da conta Admin.
  static String normalizeLoginIdentifier(String identifier) {
    final trimmed = identifier.trim();
    if (trimmed.toLowerCase() == 'admin') {
      return adminDefaultEmail;
    }
    return trimmed;
  }

  SupabaseClient _requireClient() {
    final client = _client;
    if (client == null) {
      throw StateError(
        'Supabase não configurado. Copie env.example.json para env.json.',
      );
    }
    return client;
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _requireClient().auth.signInWithPassword(
      email: normalizeLoginIdentifier(email),
      password: password,
    );
  }

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String name,
  }) async {
    return _requireClient().auth.signUp(
      email: email.trim(),
      password: password,
      data: {'name': name.trim()},
    );
  }

  Future<void> signInWithGoogle() async {
    await _requireClient().auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb ? null : Env.authRedirectMobile,
    );
  }

  Future<void> updateEmail(String newEmail) async {
    await _requireClient().auth.updateUser(
      UserAttributes(email: newEmail.trim()),
    );
  }

  Future<void> updatePassword(String newPassword) async {
    await _requireClient().auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }

  Future<void> signOut() async {
    await _client?.auth.signOut();
  }
}
