import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/data/google_profile.dart';

class ProfileRepository {
  const ProfileRepository(this.client);
  final SupabaseClient client;
  Future<Map<String, dynamic>?> getProfile(String id) async => await client
      .from('profiles')
      .select('id, full_name, phone, role, avatar_url, created_at, updated_at')
      .eq('id', id)
      .maybeSingle();

  Future<bool> syncOwnGoogleAvatar() async {
    final user = client.auth.currentUser;
    if (user == null) return false;
    final avatarUrl = googleAvatarUrl(user);
    if (avatarUrl == null) return false;

    final profile = await client
        .from('profiles')
        .select('avatar_url')
        .eq('id', user.id)
        .maybeSingle();
    final savedAvatar = profile?['avatar_url']?.toString().trim();
    if (profile == null || (savedAvatar != null && savedAvatar.isNotEmpty)) {
      return false;
    }

    await client
        .from('profiles')
        .update({
          'avatar_url': avatarUrl,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', user.id);
    return true;
  }

  Future<void> updateContact({required String fullName, String? phone}) async =>
      client
          .from('profiles')
          .update({
            'full_name': fullName,
            'phone': phone,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', client.auth.currentUser!.id);
}
