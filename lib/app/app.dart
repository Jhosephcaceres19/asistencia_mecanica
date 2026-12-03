import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/chat/presentation/chat_inbox_overlay.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class AsistenciaApp extends StatefulWidget {
  const AsistenciaApp({super.key, required this.client});
  final SupabaseClient client;
  @override
  State<AsistenciaApp> createState() => _AsistenciaAppState();
}

class _AsistenciaAppState extends State<AsistenciaApp> {
  late final GoRouter router = createRouter(widget.client);
  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Asistencia Mecánica',
    theme: AppTheme.light,
    routerConfig: router,
    builder: (context, child) => ChatInboxOverlay(
      client: widget.client,
      router: router,
      child: child ?? const SizedBox.shrink(),
    ),
    debugShowCheckedModeBanner: false,
  );
}
