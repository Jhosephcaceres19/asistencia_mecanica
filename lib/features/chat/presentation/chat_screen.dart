import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme/app_colors.dart';
import '../../../shared/providers/supabase_provider.dart';
import '../data/chat_repository.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({required this.requestId, super.key});
  final String requestId;
  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final controller = TextEditingController();
  final scroll = ScrollController();
  final messages = <Map<String, dynamic>>[];
  late final ChatRepository repository;
  RealtimeChannel? channel;
  bool loading = true, sending = false;
  String? error;
  @override
  void initState() {
    super.initState();
    repository = ChatRepository(ref.read(supabaseProvider));
    unawaited(load());
  }

  Future<void> load() async {
    try {
      final existing = await repository.history(widget.requestId);
      if (!mounted) return;
      setState(() {
        messages.addAll(existing);
        loading = false;
      });
      channel = repository.watch(widget.requestId, (row) {
        if (!mounted || messages.any((m) => m['id'] == row['id'])) return;
        setState(() {
          messages.add(row);
          messages.sort(
            (a, b) => a['created_at'].toString().compareTo(
              b['created_at'].toString(),
            ),
          );
        });
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          error = '$e';
          loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    controller.dispose();
    scroll.dispose();
    final current = channel;
    if (current != null) unawaited(repository.close(current));
    super.dispose();
  }

  Future<void> send() async {
    if (controller.text.trim().isEmpty) return;
    setState(() => sending = true);
    try {
      await repository.send(widget.requestId, controller.text);
      controller.clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo enviar: $e')));
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final myId = ref.watch(supabaseProvider).auth.currentUser?.id;
    return Scaffold(
      appBar: AppBar(title: const Text('Chat del servicio')),
      body: Column(
        children: [
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                ? Center(child: Text('No se pudo abrir el chat: $error'))
                : messages.isEmpty
                ? const Center(
                    child: Text(
                      'Envía un mensaje para iniciar la conversación.',
                    ),
                  )
                : ListView.builder(
                    controller: scroll,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final m = messages[index];
                      final own = m['sender_id'] == myId;
                      return Align(
                        alignment: own
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          constraints: const BoxConstraints(maxWidth: 290),
                          decoration: BoxDecoration(
                            color: own ? AppColors.midnight : Colors.white,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(own ? 16 : 4),
                              bottomRight: Radius.circular(own ? 4 : 16),
                            ),
                            border: own
                                ? null
                                : Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            m['content'].toString(),
                            style: TextStyle(
                              color: own ? Colors.white : AppColors.ink,
                              fontSize: 14,
                              height: 1.35,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Escribe un mensaje',
                      ),
                    ),
                  ),
                  IconButton.filled(
                    onPressed: sending ? null : send,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.electricBlue,
                      foregroundColor: Colors.white,
                    ),
                    icon: sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
