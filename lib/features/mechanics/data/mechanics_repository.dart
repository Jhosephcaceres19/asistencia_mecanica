import 'package:supabase_flutter/supabase_flutter.dart';

class MechanicsRepository {
  const MechanicsRepository(this.client);
  final SupabaseClient client;
  static const _withDetails =
      'id, full_name, phone, avatar_url, mechanic_profiles(description, years_experience, workshop_name, is_available, mechanic_specialties(specialty_id, specialties(id, name, description)))';
  Future<List<Map<String, dynamic>>> list() async => await client
      .from('profiles')
      .select(_withDetails)
      .eq('role', 'MECHANIC')
      .order('full_name');
  Future<Map<String, dynamic>?> get(String id) async => await client
      .from('profiles')
      .select(_withDetails)
      .eq('id', id)
      .eq('role', 'MECHANIC')
      .maybeSingle();
  Future<Map<String, dynamic>?> getMine() async => await client
      .from('profiles')
      .select(_withDetails)
      .eq('id', client.auth.currentUser!.id)
      .maybeSingle();
  Future<void> save({
    required String? description,
    required int yearsExperience,
    required String? workshopName,
  }) async => client.from('mechanic_profiles').upsert({
    'id': client.auth.currentUser!.id,
    'description': description,
    'years_experience': yearsExperience,
    'workshop_name': workshopName,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  });
  Future<void> setAvailability(bool value) async => client
      .from('mechanic_profiles')
      .update({
        'is_available': value,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      })
      .eq('id', client.auth.currentUser!.id);
  Future<void> setSpecialties(List<int> ids) async {
    final id = client.auth.currentUser!.id;
    await client.from('mechanic_specialties').delete().eq('mechanic_id', id);
    if (ids.isNotEmpty) {
      await client
          .from('mechanic_specialties')
          .insert(
            ids
                .map(
                  (specialtyId) => {
                    'mechanic_id': id,
                    'specialty_id': specialtyId,
                  },
                )
                .toList(),
          );
    }
  }
}
