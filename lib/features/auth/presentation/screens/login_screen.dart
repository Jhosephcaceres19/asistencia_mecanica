import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../shared/providers/supabase_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}
class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool loading = false;
  String? error;
  Future<void> login() async {
    setState(() { loading = true; error = null; });
    try {
      await ref.read(supabaseProvider).auth.signInWithOAuth(OAuthProvider.google, redirectTo: SupabaseConfig.redirectUrl, authScreenLaunchMode: LaunchMode.externalApplication);
    } catch (e) { if (mounted) setState(() => error = 'No se pudo iniciar sesión. ${e.toString()}'); }
    finally { if (mounted) setState(() => loading = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.car_repair, size: 72, color: Color(0xFF1769AA)), const SizedBox(height: 18),
    Text('Asistencia Mecánica', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
    const SizedBox(height: 8), const Text('Ayuda confiable para seguir tu camino.'), const SizedBox(height: 28),
    if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
    FilledButton.icon(onPressed: loading ? null : login, icon: loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.login), label: const Text('Continuar con Google')),
  ])))));
}
