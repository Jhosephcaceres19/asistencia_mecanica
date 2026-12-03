import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_components.dart';
import '../../../shared/providers/supabase_provider.dart';
import '../../auth/domain/app_mode.dart';
import '../../auth/presentation/providers.dart';
import 'providers.dart';

class RequestDetailScreen extends ConsumerStatefulWidget {
  const RequestDetailScreen({required this.id, super.key});
  final String id;

  @override
  ConsumerState<RequestDetailScreen> createState() =>
      _RequestDetailScreenState();
}

class _RequestDetailScreenState extends ConsumerState<RequestDetailScreen> {
  late Future<Map<String, dynamic>> requestFuture;

  @override
  void initState() {
    super.initState();
    requestFuture = ref.read(serviceRequestRepositoryProvider).get(widget.id);
  }

  void reloadRequest() {
    setState(() {
      requestFuture = ref.read(serviceRequestRepositoryProvider).get(widget.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.id;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle del servicio')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: requestFuture,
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
          final assignedMechanicId = request['mechanic_id']?.toString();
          final ownRequestMessage =
              'No puedes atender tu propia solicitud con la misma cuenta. Usa otra cuenta de cliente para pedir asistencia y esta cuenta de mecánico para atenderla.';
          final mechanicActionBlock = isOwnRequest
              ? ownRequestMessage
              : assignedMechanicId != userId
              ? 'Solo el mecánico que aceptó esta solicitud puede iniciar el recorrido.'
              : null;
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
                    if (isOwnRequest) {
                      await _showActionAlert(
                        context,
                        title: 'No puedes atender tu propia solicitud',
                        message: ownRequestMessage,
                      );
                      return;
                    }
                    final confirmed = await _confirmAction(
                      context,
                      title: 'Aceptar servicio',
                      message: '¿Quieres aceptar esta solicitud? Quedarás asignado como mecánico y podrás iniciar el recorrido cuando estés listo.',
                      confirmLabel: 'Aceptar servicio',
                    );
                    if (!confirmed || !context.mounted) return;
                    try {
                      await ref
                          .read(serviceRequestRepositoryProvider)
                          .accept(id);
                      ref.invalidate(myRequestsProvider);
                      ref.invalidate(pendingRequestsProvider);
                      reloadRequest();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Solicitud aceptada.')),
                        );
                      }
                    } on PostgrestException catch (e) {
                      if (context.mounted) {
                        await _showActionAlert(
                          context,
                          title: 'No se pudo aceptar',
                          message: _friendlyStatusError(e),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        await _showActionAlert(
                          context,
                          title: 'No se pudo aceptar',
                          message: '$e',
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
                  onChanged: reloadRequest,
                  blockedMessage: mechanicActionBlock,
                ),
              if (mechanic && status == 'EN_ROUTE')
                _StatusButton(
                  id: id,
                  next: 'IN_PROGRESS',
                  label: 'Confirmar llegada',
                  onChanged: reloadRequest,
                  blockedMessage: mechanicActionBlock,
                ),
              if (mechanic && status == 'IN_PROGRESS')
                _StatusButton(
                  id: id,
                  next: 'COMPLETED',
                  label: 'Completar servicio',
                  onChanged: reloadRequest,
                  blockedMessage: mechanicActionBlock,
                ),
              if (isOwnRequest && (status == 'PENDING' || status == 'ACCEPTED'))
                _StatusButton(
                  id: id,
                  next: 'CANCELLED',
                  label: 'Cancelar solicitud',
                  onChanged: reloadRequest,
                  destructive: true,
                ),
              if (['EN_ROUTE', 'IN_PROGRESS'].contains(status))
                Padding(
                  padding: const EdgeInsets.only(top: 10),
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
              if (status == 'ACCEPTED')
                OutlinedButton.icon(
                  onPressed: () => context.push('/tracking/$id'),
                  icon: const Icon(Icons.map_rounded),
                  label: const Text('Ver mapa del servicio'),
                ),
              if (status != 'PENDING' &&
                  status != 'CANCELLED' &&
                  status != 'COMPLETED' &&
                  status != 'REJECTED')
                OutlinedButton.icon(
                  onPressed: () => context.push('/chat/$id'),
                  icon: const Icon(Icons.chat),
                  label: const Text('Abrir chat'),
                ),
            ],
          );
        },
      ),
    );
  }
}

Future<void> _showActionAlert(
  BuildContext context, {
  required String title,
  required String message,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    icon: const Icon(Icons.info_outline_rounded),
    title: Text(title),
    content: Text(message),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Entendido'),
      ),
    ],
  ),
);

Future<bool> _confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.help_outline_rounded),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    ) ??
    false;

String _friendlyStatusError(PostgrestException error) {
  final message = error.message.toLowerCase();
  if (error.code == 'P0001' && message.contains('no tienes permiso')) {
    return 'Supabase reconoce esta sesión como el cliente que creó la solicitud. En el teléfono del mecánico, verifica que hayas iniciado sesión con una cuenta de Google distinta a la del cliente. Si son cuentas distintas, la solicitud debe tener el ID del mecánico correcto en mechanic_id.';
  }
  if (error.code == 'P0001' && message.contains('transicion')) {
    return 'El estado actual de la solicitud ya cambió. Vuelve al detalle para cargar el estado actualizado e intenta de nuevo.';
  }
  return '${error.message} (código ${error.code ?? 'sin código'})';
}

class _StatusButton extends ConsumerStatefulWidget {
  const _StatusButton({
    required this.id,
    required this.next,
    required this.label,
    required this.onChanged,
    this.blockedMessage,
    this.destructive = false,
  });
  final String id, next, label;
  final VoidCallback onChanged;
  final String? blockedMessage;
  final bool destructive;

  @override
  ConsumerState<_StatusButton> createState() => _StatusButtonState();
}

class _StatusButtonState extends ConsumerState<_StatusButton> {
  bool busy = false;

  Future<void> changeStatus() async {
    if (busy) return;
    if (widget.blockedMessage != null) {
      await _showActionAlert(
        context,
        title: 'No se puede actualizar el servicio',
        message: widget.blockedMessage!,
      );
      return;
    }

    setState(() => busy = true);
    try {
      final message = switch (widget.next) {
        'EN_ROUTE' => '¿Confirmas que iniciarás el recorrido hacia el cliente? Al confirmar se abrirá el mapa del servicio.',
        'IN_PROGRESS' =>
          '¿Confirmas que llegaste y comenzarás el trabajo mecánico?',
        'COMPLETED' => '¿Confirmas que el servicio terminó? Esta acción cerrará la asistencia.',
        'CANCELLED' => '¿Confirmas que quieres cancelar esta solicitud?',
        _ => '¿Confirmas cambiar el estado del servicio?',
      };
      final confirmed = await _confirmAction(
        context,
        title: widget.label,
        message: message,
        confirmLabel: 'Confirmar',
      );
      if (!confirmed || !mounted) return;

      await ref
          .read(serviceRequestRepositoryProvider)
          .updateStatus(widget.id, widget.next);
      ref.invalidate(myRequestsProvider);
      ref.invalidate(pendingRequestsProvider);
      widget.onChanged();
      if (!mounted) return;
      if (widget.next == 'EN_ROUTE') {
        await context.push<void>('/tracking/${widget.id}');
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Estado actualizado.')));
      }
    } on PostgrestException catch (e) {
      if (mounted) {
        await _showActionAlert(
          context,
          title: 'No se pudo actualizar el servicio',
          message: _friendlyStatusError(e),
        );
      }
    } catch (e) {
      if (mounted) {
        await _showActionAlert(
          context,
          title: 'No se pudo actualizar el servicio',
          message: '$e',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: FilledButton(
      onPressed: busy ? null : changeStatus,
      style: widget.destructive
          ? FilledButton.styleFrom(backgroundColor: AppColors.error)
          : null,
      child: busy
          ? const SizedBox(
              width: 19,
              height: 19,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(widget.label),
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
