import 'package:supabase_flutter/supabase_flutter.dart';

class SpecialtiesRepository {
  const SpecialtiesRepository(this.client);
  final SupabaseClient client;
  Future<List<Map<String, dynamic>>> list() async => await client
      .from('specialties')
      .select('id, name, description')
      .order('name');
}
