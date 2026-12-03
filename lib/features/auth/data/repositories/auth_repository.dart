import 'package:supabase_flutter/supabase_flutter.dart';

class AuthRepository {
  const AuthRepository(this.client);
  final SupabaseClient client;
  Stream<AuthState> get authChanges => client.auth.onAuthStateChange;
  User? get currentUser => client.auth.currentUser;
  Future<void> signInWithGoogle(String redirectUrl) async =>
      client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirectUrl,
        scopes: 'email profile',
        authScreenLaunchMode: LaunchMode.externalApplication,
      );
  Future<void> signOut() => client.auth.signOut();
}
