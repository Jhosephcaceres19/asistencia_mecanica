import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_components.dart';
import '../../mechanics/presentation/providers.dart';

class SpecialtiesScreen extends ConsumerWidget {
  const SpecialtiesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Especialidades')),
    body: ref
        .watch(specialtiesProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => AppEmptyState(
            icon: Icons.cloud_off_rounded,
            title: 'No se pudieron cargar',
            message: '$error',
          ),
          data: (items) => items.isEmpty
              ? const AppEmptyState(
                  icon: Icons.handyman_outlined,
                  title: 'Aún sin especialidades',
                  message: 'Las especialidades se mostrarán aquí cuando estén registradas.',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                  children: [
                    const AppPageIntro(
                      title: 'Especialidades',
                      subtitle: 'Servicios de los mecánicos registrados',
                      icon: Icons.build_circle_outlined,
                    ),
                    for (final item in items)
                      Container(
                        margin: const EdgeInsets.only(bottom: 9),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.paleSky,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: const Icon(
                                Icons.handyman_outlined,
                                color: AppColors.electricBlue,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item['name'].toString(),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: AppColors.ink,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  if (item['description'] != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      item['description'].toString(),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.mutedText,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.mutedText,
                              size: 19,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
  );
}
