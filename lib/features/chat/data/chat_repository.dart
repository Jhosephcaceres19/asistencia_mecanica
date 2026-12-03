import 'package:supabase_flutter/supabase_flutter.dart';

class ChatRepository {
  const ChatRepository(this.client);
  final SupabaseClient client;
  Future<List<Map<String, dynamic>>> history(String requestId) async =>
      await client
          .from('messages')
          .select('id, service_request_id, sender_id, content, created_at')
          .eq('service_request_id', requestId)
          .order('created_at', ascending: true);
  Future<void> send(String requestId, String content) async {
    final text = content.trim();
    if (text.isEmpty) return;
    await client.from('messages').insert({
      'service_request_id': requestId,
      'sender_id': client.auth.currentUser!.id,
      'content': text,
    });
  }

  RealtimeChannel watch(
    String requestId,
    void Function(Map<String, dynamic>) onMessage,
  ) => client
      .channel('messages:$requestId')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'messages',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'service_request_id',
          value: requestId,
        ),
        callback: (payload) => onMessage(payload.newRecord),
      )
      .subscribe();
  Future<void> close(RealtimeChannel channel) async =>
      client.removeChannel(channel);
}
