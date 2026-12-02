import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileRepository {
  const ProfileRepository(this.client);
  final SupabaseClient client;
  Future<Map<String, dynamic>?> getProfile(String id) async => await client
      .from('profiles')
      .select('id, full_name, phone, role, avatar_url, created_at, updated_at')
      .eq('id', id)
      .maybeSingle();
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
