import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_components.dart';
import '../../auth/domain/app_mode.dart';
import '../../auth/presentation/providers.dart';
import 'providers.dart';

class RequestsScreen extends ConsumerWidget {
  const RequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Solicitudes')),
    body: Builder(
      builder: (context) {
        final mechanic = ref.watch(activeModeProvider) == AppMode.mechanic;
        if (!mechanic) {
          return Column(
            children: [
              const AppPageIntro(
                title: 'Mis solicitudes',
                subtitle: 'Estado e historial de asistencia',
                icon: Icons.route_rounded,
              ),
              Expanded(
                child: _requestList(
                  context,
                  ref,
                  ref.watch(myRequestsProvider),
                  emptyTitle: 'Aún no tienes solicitudes',
                  emptyMessage:
                      'Cuando pidas asistencia, podrás seguirla desde aquí.',
                ),
              ),
            ],
          );
        }
        return DefaultTabController(
          length: 2,
          child: Column(
            children: [
              const AppPageIntro(
                title: 'Servicios',
                subtitle: 'Solicitudes nuevas y trabajos asignados',
                icon: Icons.assignment_rounded,
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.paleSky,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const TabBar(
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.all(Radius.circular(11)),
                  ),
                  labelColor: AppColors.ink,
                  unselectedLabelColor: AppColors.mutedText,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                  tabs: [
                    Tab(text: 'Pendientes'),
                    Tab(text: 'Mis servicios'),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: TabBarView(
                  children: [
                    _requestList(
                      context,
                      ref,
                      ref.watch(pendingRequestsProvider),
                      emptyTitle: 'Todo al día',
                      emptyMessage: 'No hay solicitudes pendientes.',
                    ),
                    _requestList(
                      context,
                      ref,
                      ref.watch(myRequestsProvider),
                      emptyTitle: 'Sin servicios asignados',
                      emptyMessage:
                          'Tus trabajos activos e historial aparecerán aquí.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  Widget _requestList(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<Map<String, dynamic>>> state, {
    required String emptyTitle,
    required String emptyMessage,
  }) => state.when(
    loading: () => const Center(child: CircularProgressIndicator()),
    error: (error, _) => AppEmptyState(
      icon: Icons.cloud_off_rounded,
      title: 'No se pudieron cargar',
      message: '$error',
    ),
    data: (requests) => requests.isEmpty
        ? AppEmptyState(
            icon: Icons.route_rounded,
            title: emptyTitle,
            message: emptyMessage,
          )
        : RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(myRequestsProvider);
              ref.invalidate(pendingRequestsProvider);
            },
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
              itemCount: requests.length,
              itemBuilder: (context, index) =>
                  _RequestCard(request: requests[index]),
            ),
          ),
  );
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request});
  final Map<String, dynamic> request;
  @override
  Widget build(BuildContext context) {
    final id = request['id'].toString();
    final vehicle =
        '${request['vehicle_type'] ?? ''} ${request['vehicle_model'] ?? ''}'
            .trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/requests/$id'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      request['title']?.toString() ?? 'Asistencia mecánica',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppStatusPill(
                    status: request['status']?.toString() ?? 'PENDING',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.directions_car_outlined,
                    size: 15,
                    color: AppColors.electricBlue,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      vehicle.isEmpty ? 'Vehículo sin especificar' : vehicle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.mutedText,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.mutedText,
                    size: 18,
                  ),
                ],
              ),
              if (request['created_at'] != null) ...[
                const SizedBox(height: 8),
                Text(
                  _formatDate(request['created_at'].toString()),
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.mutedText,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String raw) {
    final date = DateTime.tryParse(raw)?.toLocal();
    if (date == null) return '';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}
