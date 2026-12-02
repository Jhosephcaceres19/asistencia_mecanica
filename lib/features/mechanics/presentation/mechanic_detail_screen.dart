import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_components.dart';
import 'providers.dart';

class MechanicDetailScreen extends ConsumerWidget {
  const MechanicDetailScreen({required this.id, super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Perfil profesional')),
    body: FutureBuilder<Map<String, dynamic>?>(
      future: ref.read(mechanicsRepositoryProvider).get(id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('No se pudo cargar: ${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final mechanic = snapshot.data;
        if (mechanic == null) {
          return const Center(child: Text('Mecánico no encontrado.'));
        }
        final profiles = mechanic['mechanic_profiles'];
        final p = profiles is List
            ? (profiles.isEmpty ? null : profiles.first)
            : profiles;
        final rawSpecialties = p is Map ? p['mechanic_specialties'] : null;
        final specialties = rawSpecialties is List
            ? rawSpecialties
                  .map((e) => e['specialties']?['name'])
                  .whereType<String>()
                  .join(', ')
            : '';
        final available = p is Map && p['is_available'] == true;
        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          children: [
            AppPageIntro(
              title: mechanic['full_name']?.toString() ?? 'Mecánico',
              subtitle: 'Perfil profesional',
              icon: Icons.verified_user_outlined,
            ),
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.midnight, Color(0xFF10458D)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 29,
                    backgroundColor: Colors.white.withValues(alpha: .16),
                    foregroundImage: mechanic['avatar_url'] == null
                        ? null
                        : NetworkImage(mechanic['avatar_url'].toString()),
                    child: mechanic['avatar_url'] == null
                        ? Text(
                            (mechanic['full_name']?.toString().isNotEmpty ??
                                    false)
                                ? mechanic['full_name']
                                      .toString()[0]
                                      .toUpperCase()
                                : 'M',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 20,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p is Map
                              ? (p['workshop_name']?.toString() ??
                                    'Servicio a domicilio')
                              : 'Servicio a domicilio',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: available
                                    ? AppColors.success
                                    : AppColors.warning,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              available ? 'DISPONIBLE' : 'NO DISPONIBLE',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                letterSpacing: .5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 13),
            _DetailCard(
              title: 'Sobre el mecánico',
              icon: Icons.person_outline_rounded,
              child: Text(
                p is Map
                    ? (p['description']?.toString() ??
                          'Descripción profesional no disponible.')
                    : 'Perfil profesional pendiente.',
                style: const TextStyle(
                  color: AppColors.mutedText,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
            _DetailCard(
              title: 'Experiencia',
              icon: Icons.workspace_premium_outlined,
              child: Text(
                p is Map
                    ? '${p['years_experience'] ?? 0} años de experiencia'
                    : 'No especificada',
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _DetailCard(
              title: 'Especialidades',
              icon: Icons.handyman_outlined,
              child: specialties.isEmpty
                  ? const Text(
                      'Sin especialidades registradas',
                      style: TextStyle(
                        color: AppColors.mutedText,
                        fontSize: 13,
                      ),
                    )
                  : Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: specialties
                          .split(', ')
                          .map(
                            (name) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.paleSky,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                name,
                                style: const TextStyle(
                                  color: AppColors.electricBlue,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => context.push('/requests/create'),
              icon: const Icon(Icons.build_rounded),
              label: const Text('Solicitar asistencia'),
            ),
          ],
        );
      },
    ),
  );
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({
    required this.title,
    required this.icon,
    required this.child,
  });
  final String title;
  final IconData icon;
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: AppColors.electricBlue, size: 18),
            const SizedBox(width: 7),
            Text(
              title,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}
