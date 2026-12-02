import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/providers/supabase_provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_components.dart';
import '../../auth/presentation/providers.dart';
import '../data/profile_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Mi perfil')),
    body: ref
        .watch(currentProfileProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) =>
              Center(child: Text('No se pudo cargar el perfil: $e')),
          data: (profile) {
            final user = ref.watch(supabaseProvider).auth.currentUser;
            if (profile == null || user == null) {
              return const Center(child: Text('Perfil aún no disponible.'));
            }
            final isMechanic = profile['role'] == 'MECHANIC';
            return ListView(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
              children: [
                AppPageIntro(
                  title: 'Mi perfil',
                  subtitle: 'Tu información de cuenta',
                  icon: Icons.account_circle_outlined,
                ),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.midnight,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: Colors.white.withValues(alpha: .16),
                        foregroundImage: profile['avatar_url'] == null
                            ? null
                            : NetworkImage(profile['avatar_url'] as String),
                        child: profile['avatar_url'] == null
                            ? const Icon(
                                Icons.person,
                                color: Colors.white,
                                size: 30,
                              )
                            : null,
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile['full_name']?.toString() ?? 'Usuario',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.skyBlue.withValues(alpha: .20),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                isMechanic ? 'MECÁNICO' : 'CLIENTE',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  letterSpacing: .6,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _ProfileInfoCard(
                  icon: Icons.email_outlined,
                  label: 'Correo electrónico',
                  value: user.email ?? '—',
                ),
                _ProfileInfoCard(
                  icon: Icons.phone_outlined,
                  label: 'Teléfono',
                  value: profile['phone']?.toString() ?? 'No registrado',
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => ref.read(authRepositoryProvider).signOut(),
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Cerrar sesión'),
                ),
              ],
            );
          },
        ),
  );
}

class _ProfileInfoCard extends StatelessWidget {
  const _ProfileInfoCard({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: AppColors.border),
    ),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.paleSky,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.electricBlue, size: 18),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: const TextStyle(
                  color: AppColors.mutedText,
                  fontSize: 9,
                  letterSpacing: .55,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
