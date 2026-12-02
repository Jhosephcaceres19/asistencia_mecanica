import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_components.dart';
import '../../../shared/providers/supabase_provider.dart';
import '../../auth/domain/app_mode.dart';
import '../../auth/presentation/providers.dart';
import 'providers.dart';

class RequestDetailScreen extends ConsumerWidget {
  const RequestDetailScreen({required this.id, super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Detalle del servicio')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: ref.read(serviceRequestRepositoryProvider).get(id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('No se pudo cargar: ${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final request = snapshot.data!;
        final status = request['status']?.toString() ?? 'PENDING';
        final mechanic = ref.watch(activeModeProvider) == AppMode.mechanic;
        final userId = ref.watch(supabaseProvider).auth.currentUser?.id;
        final isOwnRequest = request['client_id']?.toString() == userId;
        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          children: [
            AppPageIntro(
              title: 'Detalle del servicio',
              subtitle: 'Información y seguimiento',
              icon: Icons.route_rounded,
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.midnight,
                borderRadius: BorderRadius.circular(17),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          request['title'].toString(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      AppStatusPill(status: status),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    request['description'].toString(),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: .86),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 11),
            _RequestInfoCard(
              icon: Icons.directions_car_outlined,
              label: 'VEHÍCULO',
              value:
                  '${request['vehicle_type'] ?? ''} ${request['vehicle_model'] ?? ''}'
                      .trim()
                      .isEmpty
                  ? 'No especificado'
                  : '${request['vehicle_type'] ?? ''} ${request['vehicle_model'] ?? ''}'
                        .trim(),
            ),
            if (request['address'] != null)
              _RequestInfoCard(
                icon: Icons.location_on_outlined,
                label: 'DIRECCIÓN',
                value: request['address'].toString(),
              ),
            if (status == 'PENDING' && mechanic)
              FilledButton(
                onPressed: () async {
                  try {
                    await ref.read(serviceRequestRepositoryProvider).accept(id);
                    ref.invalidate(myRequestsProvider);
                    ref.invalidate(pendingRequestsProvider);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Solicitud aceptada.')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('No se pudo aceptar: $e')),
                      );
                    }
                  }
                },
                child: const Text('Aceptar servicio'),
              ),
            if (mechanic && status == 'ACCEPTED')
              _StatusButton(
                id: id,
                next: 'EN_ROUTE',
                label: 'Iniciar recorrido',
              ),
            if (mechanic && status == 'EN_ROUTE')
              _StatusButton(
                id: id,
                next: 'IN_PROGRESS',
                label: 'Marcar en progreso',
              ),
            if (mechanic && status == 'IN_PROGRESS')
              _StatusButton(
                id: id,
                next: 'COMPLETED',
                label: 'Completar servicio',
              ),
            if (isOwnRequest && (status == 'PENDING' || status == 'ACCEPTED'))
              _StatusButton(
                id: id,
                next: 'CANCELLED',
                label: 'Cancelar solicitud',
                destructive: true,
              ),
            if (status != 'PENDING' &&
                status != 'CANCELLED' &&
                status != 'COMPLETED' &&
                status != 'REJECTED') ...[
              OutlinedButton.icon(
                onPressed: () => context.push('/chat/$id'),
                icon: const Icon(Icons.chat),
                label: const Text('Abrir chat'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.push('/tracking/$id'),
                icon: const Icon(Icons.map),
                label: const Text('Ver mapa / ubicación'),
              ),
            ],
          ],
        );
      },
    ),
  );
}

class _StatusButton extends ConsumerWidget {
  const _StatusButton({
    required this.id,
    required this.next,
    required this.label,
    this.destructive = false,
  });
  final String id, next, label;
  final bool destructive;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: FilledButton(
      onPressed: () async {
        try {
          await ref
              .read(serviceRequestRepositoryProvider)
              .updateStatus(id, next);
          ref.invalidate(myRequestsProvider);
          ref.invalidate(pendingRequestsProvider);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Estado actualizado.')),
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('No se pudo actualizar: $e')),
            );
          }
        }
      },
      style: destructive
          ? FilledButton.styleFrom(backgroundColor: AppColors.error)
          : null,
      child: Text(label),
    ),
  );
}

class _RequestInfoCard extends StatelessWidget {
  const _RequestInfoCard({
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
          child: Icon(icon, size: 18, color: AppColors.electricBlue),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.mutedText,
                  fontSize: 9,
                  letterSpacing: .6,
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
