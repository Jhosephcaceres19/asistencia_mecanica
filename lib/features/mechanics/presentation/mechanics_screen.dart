import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_components.dart';
import 'providers.dart';

class MechanicsScreen extends ConsumerWidget {
  const MechanicsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Mecánicos')),
    body: ref
        .watch(mechanicsProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => AppEmptyState(
            icon: Icons.cloud_off_rounded,
            title: 'No se pudo cargar',
            message: '$error',
          ),
          data: (mechanics) => mechanics.isEmpty
              ? const AppEmptyState(
                  icon: Icons.handyman_outlined,
                  title: 'Aún no hay mecánicos',
                  message: 'Cuando haya profesionales disponibles, podrás ver aquí sus talleres y especialidades.',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                  children: [
                    const AppPageIntro(
                      title: 'Mecánicos cerca de ti',
                      subtitle: 'Profesionales y talleres de asistencia',
                      icon: Icons.support_agent_rounded,
                    ),
                    for (final mechanic in mechanics)
                      _MechanicCard(mechanic: mechanic),
                  ],
                ),
        ),
  );
}

class _MechanicCard extends StatelessWidget {
  const _MechanicCard({required this.mechanic});
  final Map<String, dynamic> mechanic;

  @override
  Widget build(BuildContext context) {
    final raw = mechanic['mechanic_profiles'];
    final profile = raw is List ? (raw.isEmpty ? null : raw.first) : raw;
    final available = profile is Map && profile['is_available'] == true;
    final specialtiesRaw = profile is Map
        ? profile['mechanic_specialties']
        : null;
    final specialties = specialtiesRaw is List
        ? specialtiesRaw
              .map((entry) => entry['specialties']?['name'])
              .whereType<String>()
              .take(3)
              .join(' · ')
        : '';
    final name = mechanic['full_name']?.toString() ?? 'Mecánico';

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: () => context.push('/mechanic/${mechanic['id']}'),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: AppColors.midnight,
                foregroundImage: mechanic['avatar_url'] == null
                    ? null
                    : NetworkImage(mechanic['avatar_url'].toString()),
                child: mechanic['avatar_url'] == null
                    ? Text(
                        name.characters.first.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profile is Map
                          ? (profile['workshop_name']?.toString() ??
                                'Servicio a domicilio')
                          : 'Servicio a domicilio',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.mutedText,
                      ),
                    ),
                    if (specialties.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        specialties,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.electricBlue,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: available ? AppColors.success : AppColors.warning,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    available ? 'ACTIVO' : 'PAUSADO',
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w900,
                      color: available ? AppColors.success : AppColors.warning,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.mutedText,
                size: 19,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
