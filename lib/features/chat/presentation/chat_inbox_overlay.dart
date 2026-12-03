import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme/app_colors.dart';
import '../../mechanics/presentation/providers.dart';
import '../../profile/data/profile_provider.dart';
import '../../profile/data/profile_repository.dart';

class ChatInboxOverlay extends ConsumerStatefulWidget {
  const ChatInboxOverlay({
    required this.client,
    required this.router,
    required this.child,
    super.key,
  });

  final SupabaseClient client;
  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<ChatInboxOverlay> createState() => _ChatInboxOverlayState();
}

class _ChatInboxOverlayState extends ConsumerState<ChatInboxOverlay> {
  final ValueNotifier<int> inboxRevision = ValueNotifier(0);
  final Map<String, ChatConversation> conversations = {};
  final Map<String, int> unreadByRequest = {};
  RealtimeChannel? channel;
  StreamSubscription<AuthState>? authSubscription;
  String? userId;
  bool loading = false;
  bool configuring = false;
  bool showingInbox = false;
  String? loadError;

  @override
  void initState() {
    super.initState();
    authSubscription = widget.client.auth.onAuthStateChange.listen((_) {
      unawaited(_configure());
    });
    unawaited(_configure());
  }

  Future<void> _configure() async {
    final currentUserId = widget.client.auth.currentUser?.id;
    if (currentUserId == userId && (channel != null || configuring)) return;
    if (currentUserId == null && userId == null) return;
    configuring = true;
    final oldChannel = channel;
    channel = null;
    if (oldChannel != null) {
      await widget.client.removeChannel(oldChannel);
    }
    userId = currentUserId;
    conversations.clear();
    unreadByRequest.clear();
    inboxRevision.value++;
    if (mounted) setState(() {});
    if (currentUserId == null) {
      configuring = false;
      return;
    }

    channel = widget.client
        .channel('chat-inbox:$currentUserId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          callback: (payload) => _onNewMessage(payload.newRecord),
        )
        .subscribe();
    configuring = false;
    try {
      final avatarUpdated = await ProfileRepository(widget.client)
          .syncOwnGoogleAvatar();
      if (avatarUpdated && mounted) {
        ref.invalidate(currentProfileProvider);
        ref.invalidate(mechanicsProvider);
        ref.invalidate(myMechanicProfileProvider);
      }
    } catch (_) {
      // Avatar syncing must not block messages if the profile UPDATE grant is absent.
    }
    await _loadInbox();
  }

  Future<void> _loadInbox() async {
    final currentUserId = userId;
    if (currentUserId == null) return;
    if (mounted) {
      setState(() {
        loading = true;
        loadError = null;
      });
    }
    try {
      final rows = await widget.client
          .from('messages')
          .select('id, service_request_id, sender_id, content, created_at')
          .order('created_at', ascending: false)
          .limit(300);
      final newestByRequest = <String, Map<String, dynamic>>{};
      for (final raw in rows) {
        final row = Map<String, dynamic>.from(raw);
        final requestId = row['service_request_id']?.toString();
        if (requestId != null) {
          newestByRequest.putIfAbsent(requestId, () => row);
        }
      }
      if (newestByRequest.isEmpty) {
        if (mounted) {
          setState(() => loading = false);
          inboxRevision.value++;
        }
        return;
      }

      final requestRows = await widget.client
          .from('service_requests')
          .select('id, title, client_id, mechanic_id')
          .inFilter('id', newestByRequest.keys.toList());
      final requestById = {
        for (final raw in requestRows)
          raw['id'].toString(): Map<String, dynamic>.from(raw),
      };
      final otherIds = <String>{};
      for (final request in requestById.values) {
        final otherId = _otherParticipantId(request, currentUserId);
        if (otherId != null) otherIds.add(otherId);
      }
      final profileById = <String, Map<String, dynamic>>{};
      if (otherIds.isNotEmpty) {
        final profileRows = await widget.client
            .from('profiles')
            .select('id, full_name, avatar_url')
            .inFilter('id', otherIds.toList());
        for (final raw in profileRows) {
          final profile = Map<String, dynamic>.from(raw);
          profileById[profile['id'].toString()] = profile;
        }
      }

      final loaded = <String, ChatConversation>{};
      for (final entry in newestByRequest.entries) {
        final request = requestById[entry.key];
        if (request == null) continue;
        final otherId = _otherParticipantId(request, currentUserId);
        if (otherId == null) continue;
        final profile = profileById[otherId];
        loaded[entry.key] = ChatConversation(
          requestId: entry.key,
          title: profile?['full_name']?.toString().trim().isNotEmpty == true
              ? profile!['full_name'].toString()
              : 'Usuario',
          avatarUrl: profile?['avatar_url']?.toString(),
          requestTitle: request['title']?.toString() ?? 'Servicio mecánico',
          lastMessage: entry.value['content']?.toString() ?? '',
          lastMessageAt: DateTime.tryParse(
            entry.value['created_at']?.toString() ?? '',
          ),
        );
      }
      if (!mounted || userId != currentUserId) return;
      setState(() {
        conversations
          ..clear()
          ..addAll(loaded);
        loading = false;
      });
      inboxRevision.value++;
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          loadError = '$e';
        });
        inboxRevision.value++;
      }
    }
  }

  String? _otherParticipantId(Map<String, dynamic> request, String currentId) {
    final clientId = request['client_id']?.toString();
    final mechanicId = request['mechanic_id']?.toString();
    if (clientId == currentId) return mechanicId;
    if (mechanicId == currentId) return clientId;
    return null;
  }

  Future<void> _onNewMessage(Map<String, dynamic> row) async {
    final currentUserId = userId;
    final requestId = row['service_request_id']?.toString();
    final senderId = row['sender_id']?.toString();
    if (currentUserId == null ||
        requestId == null ||
        senderId == null ||
        senderId == currentUserId) {
      if (senderId == currentUserId) unawaited(_loadInbox());
      return;
    }

    try {
      final request = await widget.client
          .from('service_requests')
          .select('id, title, client_id, mechanic_id')
          .eq('id', requestId)
          .maybeSingle();
      if (!mounted ||
          request == null ||
          _otherParticipantId(request, currentUserId) != senderId) {
        return;
      }
      final profile = await widget.client
          .from('profiles')
          .select('id, full_name, avatar_url')
          .eq('id', senderId)
          .maybeSingle();
      final message = ChatConversation(
        requestId: requestId,
        title: profile?['full_name']?.toString().trim().isNotEmpty == true
            ? profile!['full_name'].toString()
            : 'Usuario',
        avatarUrl: profile?['avatar_url']?.toString(),
        requestTitle: request['title']?.toString() ?? 'Servicio mecánico',
        lastMessage: row['content']?.toString() ?? '',
        lastMessageAt: DateTime.tryParse(row['created_at']?.toString() ?? ''),
      );
      final chatIsOpen =
          widget.router.routeInformationProvider.value.uri.path ==
          '/chat/$requestId';
      if (!mounted || userId != currentUserId) return;
      setState(() {
        conversations[requestId] = message;
        if (!chatIsOpen) {
          unreadByRequest[requestId] = (unreadByRequest[requestId] ?? 0) + 1;
        }
      });
      inboxRevision.value++;
    } catch (_) {
      // RLS remains responsible for limiting events to service participants.
    }
  }

  Future<void> _openInbox() async {
    await _loadInbox();
    final modalContext = widget
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    if (!mounted || modalContext == null || !modalContext.mounted) return;
    setState(() => showingInbox = true);
    final selectedRequestId = await showModalBottomSheet<String>(
      context: modalContext,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => ValueListenableBuilder<int>(
        valueListenable: inboxRevision,
        builder: (sheetContext, revision, child) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * .68,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Text(
                    'Mensajes',
                    style: Theme.of(sheetContext).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                Expanded(
                  child: loading && conversations.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : loadError != null && conversations.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              'No se pudieron cargar los chats: $loadError',
                            ),
                          ),
                        )
                      : conversations.isEmpty
                      ? const Center(child: Text('Todavía no tienes chats.'))
                      : ListView(
                          children: _sortedConversations().map((conversation) {
                            final unread =
                                unreadByRequest[conversation.requestId] ?? 0;
                            return ListTile(
                              leading: _ConversationAvatar(
                                conversation: conversation,
                              ),
                              title: Text(
                                conversation.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${conversation.requestTitle} · ${conversation.lastMessage}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: unread > 0
                                  ? CircleAvatar(
                                      radius: 12,
                                      backgroundColor: AppColors.electricBlue,
                                      child: Text(
                                        unread > 9 ? '9+' : '$unread',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    )
                                  : Text(
                                      _formatTime(conversation.lastMessageAt),
                                    ),
                              onTap: () {
                                unreadByRequest.remove(conversation.requestId);
                                inboxRevision.value++;
                                Navigator.of(sheetContext)
                                    .pop(conversation.requestId);
                              },
                            );
                          }).toList(),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => showingInbox = false);
    if (selectedRequestId != null) {
      await widget.router.push<void>('/chat/$selectedRequestId');
    }
  }

  List<ChatConversation> _sortedConversations() {
    final result = conversations.values.toList()
      ..sort((a, b) {
        final aTime = a.lastMessageAt;
        final bTime = b.lastMessageAt;
        if (aTime == null || bTime == null) return 0;
        return bTime.compareTo(aTime);
      });
    return result;
  }

  String _formatTime(DateTime? date) {
    if (date == null) return '';
    final local = date.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    authSubscription?.cancel();
    inboxRevision.dispose();
    final current = channel;
    if (current != null) unawaited(widget.client.removeChannel(current));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.router.routerDelegate,
    builder: (context, _) {
      final routePath =
          widget.router.routerDelegate.currentConfiguration.uri.path;
      final showButton =
          !showingInbox &&
          userId != null &&
          !['/login', '/choose-mode'].contains(routePath);
      final bottomOffset = routePath.startsWith('/chat/') ? 88.0 : 18.0;
      final unreadTotal = unreadByRequest.values.fold<int>(0, (a, b) => a + b);

      return Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (showButton)
            Positioned(
              right: 18,
              bottom: bottomOffset,
              child: SafeArea(
                top: false,
                left: false,
                right: false,
                child: Material(
                  type: MaterialType.transparency,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Semantics(
                        button: true,
                        label: 'Abrir mensajes',
                        child: FloatingActionButton(
                          heroTag: 'global-chat-inbox',
                          onPressed: _openInbox,
                          backgroundColor: AppColors.electricBlue,
                          foregroundColor: Colors.white,
                          child: const Icon(Icons.chat_bubble_rounded),
                        ),
                      ),
                      if (unreadTotal > 0)
                        Positioned(
                          right: -3,
                          top: -3,
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            constraints: const BoxConstraints(
                              minWidth: 21,
                              minHeight: 21,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.error,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: Text(
                              unreadTotal > 9 ? '9+' : '$unreadTotal',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class ChatConversation {
  const ChatConversation({
    required this.requestId,
    required this.title,
    required this.avatarUrl,
    required this.requestTitle,
    required this.lastMessage,
    required this.lastMessageAt,
  });

  final String requestId;
  final String title;
  final String? avatarUrl;
  final String requestTitle;
  final String lastMessage;
  final DateTime? lastMessageAt;
}

class _ConversationAvatar extends StatelessWidget {
  const _ConversationAvatar({required this.conversation});
  final ChatConversation conversation;

  String get initials {
    final parts = conversation.title
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2);
    final value = parts.map((part) => part[0].toUpperCase()).join();
    return value.isEmpty ? '?' : value;
  }

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 24,
    backgroundColor: AppColors.paleSky,
    foregroundImage: conversation.avatarUrl?.isNotEmpty == true
        ? NetworkImage(conversation.avatarUrl!)
        : null,
    child: Text(
      initials,
      style: const TextStyle(
        color: AppColors.electricBlue,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}
