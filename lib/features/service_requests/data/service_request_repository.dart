import 'package:supabase_flutter/supabase_flutter.dart';

class ServiceRequestRepository {
  const ServiceRequestRepository(this.client);
  final SupabaseClient client;
  static const _fullColumns =
      'id, client_id, mechanic_id, title, description, vehicle_type, vehicle_model, latitude, longitude, address, status, created_at, updated_at';
  Future<List<Map<String, dynamic>>> mine() async {
    final user = client.auth.currentUser!;
    return await client
        .from('service_requests')
        .select(_fullColumns)
        .or('client_id.eq.${user.id},mechanic_id.eq.${user.id}')
        .order('created_at', ascending: false);
  }

  Future<List<Map<String, dynamic>>> forClient() async => await client
      .from('service_requests')
      .select(_fullColumns)
      .eq('client_id', client.auth.currentUser!.id)
      .order('created_at', ascending: false);

  Future<List<Map<String, dynamic>>> assignedToMe() async => await client
      .from('service_requests')
      .select(_fullColumns)
      .eq('mechanic_id', client.auth.currentUser!.id)
      .order('created_at', ascending: false);

  // Pending cards never request exact address or coordinates from PostgREST.
  Future<List<Map<String, dynamic>>> pending() async => await client
      .from('service_requests')
      .select(
        'id, title, description, vehicle_type, vehicle_model, status, created_at',
      )
      .eq('status', 'PENDING')
      .order('created_at', ascending: false);
  Future<Map<String, dynamic>> get(String id) async {
    final basic = await client
        .from('service_requests')
        .select(
          'id, client_id, mechanic_id, title, description, vehicle_type, vehicle_model, status, created_at, updated_at',
        )
        .eq('id', id)
        .single();
    final isParticipant =
        basic['client_id'] == client.auth.currentUser?.id ||
        basic['mechanic_id'] == client.auth.currentUser?.id;
    if (basic['status'] == 'PENDING' || !isParticipant) return basic;
    final location = await client
        .from('service_requests')
        .select('latitude, longitude, address')
        .eq('id', id)
        .single();
    return {...basic, ...location};
  }

  Future<void> create({
    required String title,
    required String description,
    String? vehicleType,
    String? vehicleModel,
    required double latitude,
    required double longitude,
    String? address,
  }) async => client.from('service_requests').insert({
    'client_id': client.auth.currentUser!.id,
    'title': title,
    'description': description,
    'vehicle_type': vehicleType,
    'vehicle_model': vehicleModel,
    'latitude': latitude,
    'longitude': longitude,
    'address': address,
  });
  Future<void> accept(String id) async =>
      client.rpc('accept_service_request', params: {'p_request_id': id});
  Future<void> updateStatus(String id, String status) async => client.rpc(
    'update_service_request_status',
    params: {'p_request_id': id, 'p_new_status': status},
  );
}
