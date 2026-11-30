import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/providers/supabase_provider.dart';
import '../data/profile_provider.dart';
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(appBar: AppBar(title: const Text('Mi perfil')), body: ref.watch(currentProfileProvider).when(loading: () => const Center(child: CircularProgressIndicator()), error: (e, _) => Center(child: Text('No se pudo cargar el perfil: $e')), data: (profile) {
    final user = ref.watch(supabaseProvider).auth.currentUser;
    if (profile == null || user == null) return const Center(child: Text('Perfil aún no disponible.'));
    return ListView(padding: const EdgeInsets.all(20), children: [CircleAvatar(radius: 42, backgroundImage: profile['avatar_url'] == null ? null : NetworkImage(profile['avatar_url'] as String), child: profile['avatar_url'] == null ? const Icon(Icons.person, size: 42) : null), const SizedBox(height: 16), Center(child: Text(profile['full_name']?.toString() ?? 'Usuario', style: Theme.of(context).textTheme.titleLarge)), Center(child: Text(profile['role']?.toString() ?? 'CLIENT')), ListTile(title: const Text('Correo'), subtitle: Text(user.email ?? '—')), ListTile(title: const Text('Teléfono'), subtitle: Text(profile['phone']?.toString() ?? 'No registrado')), const SizedBox(height: 16), OutlinedButton.icon(onPressed: () => ref.read(supabaseProvider).auth.signOut(), icon: const Icon(Icons.logout), label: const Text('Cerrar sesión'))]);
  }));
}
