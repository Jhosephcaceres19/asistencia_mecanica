import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/profile/data/profile_provider.dart';
import '../features/mechanics/presentation/providers.dart';
import '../features/service_requests/presentation/providers.dart';
import '../features/auth/domain/app_mode.dart';
import '../features/auth/presentation/providers.dart';
import 'theme/app_colors.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      child: ref
          .watch(currentProfileProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) =>
                _LoadError(message: 'No se pudo cargar el perfil: $error'),
            data: (profile) {
              final accountIsMechanic = profile?['role'] == 'MECHANIC';
              final isMechanic =
                  ref.watch(activeModeProvider) == AppMode.mechanic;
              final userName = profile?['full_name']?.toString() ?? 'Usuario';
              return RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(currentProfileProvider);
                  ref.invalidate(myRequestsProvider);
                  ref.invalidate(pendingRequestsProvider);
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                  children: [
                    _IdentityHeader(
                      name: userName,
                      avatarUrl: profile?['avatar_url']?.toString(),
                      isMechanic: isMechanic,
                      accountIsMechanic: accountIsMechanic,
                      onProfile: () => context.push('/profile'),
                      onRequests: () => context.push('/requests'),
                      onToggleMode: () async {
                        final next = isMechanic
                            ? AppMode.client
                            : AppMode.mechanic;
                        try {
                          await ref
                              .read(accountSetupRepositoryProvider)
                              .switchMode(next);
                          ref.invalidate(activeModeProvider);
                          ref.invalidate(myRequestsProvider);
                          ref.invalidate(pendingRequestsProvider);
                        } catch (error) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'No se pudo cambiar de modo: $error',
                                ),
                              ),
                            );
                          }
                        }
                      },
                    ),
                    const SizedBox(height: 18),
                    if (isMechanic)
                      const _MechanicAvailabilityCard()
                    else
                      _ClientHero(
                        onRequest: () => context.push('/requests/create'),
                        onFindMechanic: () => context.push('/mechanics'),
                      ),
                    const SizedBox(height: 20),
                    _SectionHeading(
                      title: isMechanic
                          ? 'Actividad del taller'
                          : 'Tu asistencia',
                      actionLabel: 'Ver todo',
                      onAction: () => context.push('/requests'),
                    ),
                    const SizedBox(height: 8),
                    _RecentServicePanel(isMechanic: isMechanic),
                    const SizedBox(height: 20),
                    _SectionHeading(
                      title: isMechanic ? 'Accesos rápidos' : 'Encuentra ayuda',
                    ),
                    const SizedBox(height: 8),
                    if (isMechanic) ...[
                      _DashboardAction(
                        icon: Icons.assignment_outlined,
                        tint: AppColors.electricBlue,
                        title: 'Solicitudes pendientes',
                        subtitle: 'Revisa y acepta nuevos servicios',
                        onTap: () => context.push('/requests'),
                      ),
                      _DashboardAction(
                        icon: Icons.handyman_outlined,
                        tint: AppColors.success,
                        title: 'Perfil profesional',
                        subtitle: 'Taller, experiencia y especialidades',
                        onTap: () => context.push('/mechanic-profile'),
                      ),
                    ] else ...[
                      _DashboardAction(
                        icon: Icons.search_rounded,
                        tint: AppColors.electricBlue,
                        title: 'Buscar mecánicos',
                        subtitle: 'Conoce talleres y especialidades',
                        onTap: () => context.push('/mechanics'),
                      ),
                      _DashboardAction(
                        icon: Icons.history_rounded,
                        tint: AppColors.warning,
                        title: 'Historial de solicitudes',
                        subtitle: 'Consulta el estado de tus servicios',
                        onTap: () => context.push('/requests'),
                      ),
                    ],
                    if (!accountIsMechanic)
                      _DashboardAction(
                        icon: Icons.handyman_rounded,
                        tint: AppColors.success,
                        title: 'Ofrecer servicios como mecánico',
                        subtitle: 'Activa tu perfil profesional',
                        onTap: () => context.push('/choose-mode?change=true'),
                      ),
                  ],
                ),
              );
            },
          ),
    ),
  );
}

class _IdentityHeader extends StatelessWidget {
  const _IdentityHeader({
    required this.name,
    required this.avatarUrl,
    required this.isMechanic,
    required this.accountIsMechanic,
    required this.onProfile,
    required this.onRequests,
    required this.onToggleMode,
  });

  final String name;
  final String? avatarUrl;
  final bool isMechanic;
  final bool accountIsMechanic;
  final VoidCallback onProfile;
  final VoidCallback onRequests;
  final VoidCallback onToggleMode;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: AppColors.midnight,
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Icon(
          Icons.car_repair_rounded,
          color: Colors.white,
          size: 25,
        ),
      ),
      const SizedBox(width: 11),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  isMechanic ? 'MECÁNICO · ASISTENCIA' : 'CLIENTE · ASISTENCIA',
                  style: const TextStyle(
                    fontSize: 10,
                    letterSpacing: .35,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mutedText,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      _HeaderIconButton(icon: Icons.assignment_outlined, onTap: onRequests),
      if (accountIsMechanic) ...[
        const SizedBox(width: 6),
        _HeaderIconButton(
          icon: Icons.swap_horiz_rounded,
          onTap: onToggleMode,
          tooltip: isMechanic
              ? 'Cambiar a modo cliente'
              : 'Cambiar a modo mecánico',
        ),
      ],
      const SizedBox(width: 7),
      GestureDetector(
        onTap: onProfile,
        child: CircleAvatar(
          radius: 19,
          backgroundColor: AppColors.paleSky,
          foregroundImage: avatarUrl == null || avatarUrl!.isEmpty
              ? null
              : NetworkImage(avatarUrl!),
          child: avatarUrl == null || avatarUrl!.isEmpty
              ? const Icon(
                  Icons.person_outline,
                  color: AppColors.midnight,
                  size: 20,
                )
              : null,
        ),
      ),
    ],
  );
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
  });
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Tooltip(
        message: tooltip ?? '',
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, size: 19, color: AppColors.midnight),
        ),
      ),
    ),
  );
}

class _ClientHero extends StatelessWidget {
  const _ClientHero({required this.onRequest, required this.onFindMechanic});
  final VoidCallback onRequest;
  final VoidCallback onFindMechanic;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [AppColors.midnight, Color(0xFF10458D)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: AppColors.midnight.withValues(alpha: .16),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bolt_rounded, size: 15, color: AppColors.skyBlue),
              SizedBox(width: 5),
              Text(
                'ASISTENCIA EN CARRETERA',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  letterSpacing: .6,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          '¿Tu vehículo necesita ayuda?',
          style: TextStyle(
            color: Colors.white,
            fontSize: 21,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          'Encuentra un mecánico y sigue tu servicio desde el mapa.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: .82),
            fontSize: 13,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 17),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: onRequest,
                icon: const Icon(Icons.add_road_rounded, size: 18),
                label: const Text('Pedir ayuda'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.electricBlue,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 9),
            IconButton.filledTonal(
              onPressed: onFindMechanic,
              tooltip: 'Buscar mecánicos',
              icon: const Icon(Icons.search_rounded),
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.midnight,
                minimumSize: const Size(50, 50),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _MechanicAvailabilityCard extends ConsumerWidget {
  const _MechanicAvailabilityCard();
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(myMechanicProfileProvider)
      .when(
        loading: () => const _PanelLoading(),
        error: (error, _) =>
            _InlineError(message: 'No se pudo cargar disponibilidad: $error'),
        data: (own) {
          final raw = own?['mechanic_profiles'];
          final profile = raw is List ? (raw.isEmpty ? null : raw.first) : raw;
          final available = profile is Map && profile['is_available'] == true;
          return Container(
            padding: const EdgeInsets.fromLTRB(16, 15, 12, 15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: available
                        ? AppColors.successWash
                        : AppColors.paleSky,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.storefront_rounded,
                    color: available
                        ? AppColors.success
                        : AppColors.electricBlue,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'DISPONIBILIDAD',
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: .65,
                          fontWeight: FontWeight.w800,
                          color: AppColors.mutedText,
                        ),
                      ),
                      const SizedBox(height: 4),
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
                          Flexible(
                            child: Text(
                              available
                                  ? 'Listo para nuevos servicios'
                                  : 'Pausado',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: available,
                  onChanged: (value) async {
                    try {
                      await ref
                          .read(mechanicsRepositoryProvider)
                          .setAvailability(value);
                      ref.invalidate(myMechanicProfileProvider);
                      ref.invalidate(mechanicsProvider);
                    } catch (error) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('No se pudo actualizar: $error'),
                          ),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          );
        },
      );
}

class _RecentServicePanel extends ConsumerWidget {
  const _RecentServicePanel({required this.isMechanic});
  final bool isMechanic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(myRequestsProvider)
        .when(
          loading: () => const _PanelLoading(),
          error: (error, _) => _InlineError(
            message: 'No se pudieron cargar los servicios: $error',
          ),
          data: (requests) {
            final active = requests
                .where(
                  (request) => const [
                    'PENDING',
                    'ACCEPTED',
                    'EN_ROUTE',
                    'IN_PROGRESS',
                  ].contains(request['status']),
                )
                .toList();
            if (active.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.paleSky,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.route_rounded,
                        color: AppColors.electricBlue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMechanic
                                ? 'Sin servicios activos'
                                : 'Aún no tienes asistencias',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isMechanic
                                ? 'Las nuevas solicitudes aparecerán aquí.'
                                : 'Cuando pidas ayuda, podrás seguirla aquí.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            final request = active.first;
            final status = request['status']?.toString() ?? 'PENDING';
            final id = request['id'].toString();
            final state = _requestStatus(status);
            final vehicle =
                '${request['vehicle_type'] ?? ''} ${request['vehicle_model'] ?? ''}'
                    .trim();

            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: AppColors.electricBlue,
                        size: 19,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          request['title']?.toString() ?? 'Asistencia mecánica',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _StatusBadge(
                        label: state.$1,
                        background: state.$2,
                        foreground: state.$3,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    vehicle.isEmpty ? 'Vehículo sin especificar' : vehicle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.mutedText,
                    ),
                  ),
                  const SizedBox(height: 13),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => context.push('/requests/$id'),
                          icon: const Icon(Icons.open_in_new_rounded, size: 17),
                          label: const Text('Ver servicio'),
                        ),
                      ),
                      if (status == 'ACCEPTED') ...[
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          onPressed: () => context.push('/tracking/$id'),
                          tooltip: 'Ver mapa',
                          icon: const Icon(Icons.map_outlined),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.paleSky,
                            foregroundColor: AppColors.electricBlue,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (status == 'EN_ROUTE' || status == 'IN_PROGRESS') ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => context.push('/tracking/$id'),
                        icon: const Icon(Icons.map_rounded),
                        label: Text(
                          status == 'EN_ROUTE'
                              ? 'Volver al mapa del recorrido'
                              : 'Abrir mapa del servicio',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
  }
}

(StatusLabel, Color, Color) _requestStatus(String status) => switch (status) {
  'PENDING' => ('PENDIENTE', AppColors.warningWash, AppColors.warning),
  'ACCEPTED' => ('ACEPTADO', AppColors.paleSky, AppColors.electricBlue),
  'EN_ROUTE' => ('EN CAMINO', AppColors.successWash, AppColors.success),
  'IN_PROGRESS' => ('EN SERVICIO', AppColors.successWash, AppColors.success),
  _ => (status, AppColors.paleSky, AppColors.ink),
};
typedef StatusLabel = String;

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.background,
    required this.foreground,
  });
  final String label;
  final Color background, foreground;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 9,
        letterSpacing: .3,
        fontWeight: FontWeight.w900,
        color: foreground,
      ),
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.actionLabel, this.onAction});
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: AppColors.ink,
          ),
        ),
      ),
      if (actionLabel != null)
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.electricBlue,
            visualDensity: VisualDensity.compact,
          ),
          child: Text(
            actionLabel!,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
        ),
    ],
  );
}

class _DashboardAction extends StatelessWidget {
  const _DashboardAction({
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final Color tint;
  final String title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 2),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: tint.withValues(alpha: .10),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: tint, size: 21),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 12, color: AppColors.mutedText),
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppColors.mutedText,
        ),
      ),
    ),
  );
}

class _PanelLoading extends StatelessWidget {
  const _PanelLoading();
  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(18),
      child: CircularProgressIndicator(),
    ),
  );
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: AppColors.errorWash,
      borderRadius: BorderRadius.circular(15),
    ),
    child: Text(
      message,
      style: const TextStyle(
        color: AppColors.error,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.error),
      ),
    ),
  );
}
