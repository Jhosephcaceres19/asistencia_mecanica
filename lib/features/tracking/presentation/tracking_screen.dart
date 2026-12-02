import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_components.dart';
import '../../../shared/providers/supabase_provider.dart';
import '../../service_requests/presentation/providers.dart';
import '../data/tracking_repository.dart';

class TrackingScreen extends ConsumerStatefulWidget {
  const TrackingScreen({required this.requestId, super.key});
  final String requestId;
  @override
  ConsumerState<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends ConsumerState<TrackingScreen> {
  late final TrackingRepository tracking;
  Map<String, dynamic>? request;
  LatLng? livePosition;
  RealtimeChannel? channel;
  StreamSubscription<Position>? gps;
  String? error;
  bool starting = false;
  bool sharing = false;
  DateTime? lastPersistedAt;
  @override
  void initState() {
    super.initState();
    tracking = TrackingRepository(ref.read(supabaseProvider));
    unawaited(load());
  }

  Future<void> load() async {
    try {
      final value = await ref
          .read(serviceRequestRepositoryProvider)
          .get(widget.requestId);
      if (!mounted) return;
      setState(() => request = value);
      channel = tracking.openLocationChannel(
        widget.requestId,
        onLocation: (payload) {
          if (!mounted) return;
          final lat = payload['latitude'], lon = payload['longitude'];
          if (lat is num && lon is num) {
            setState(
              () => livePosition = LatLng(lat.toDouble(), lon.toDouble()),
            );
          }
        },
      );
      final mechanicId = value['mechanic_id']?.toString();
      if (mechanicId != null) {
        try {
          final last = await tracking.lastLocation(mechanicId);
          if (last != null && last['is_sharing'] == true && mounted) {
            setState(
              () => livePosition = LatLng(
                (last['latitude'] as num).toDouble(),
                (last['longitude'] as num).toDouble(),
              ),
            );
          }
        } catch (_) {
          // Realtime can still provide updates when persisted-location RLS denies reads.
        }
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  Future<void> startSharing() async {
    setState(() => starting = true);
    try {
      if (!await tracking.ensurePermission()) {
        throw Exception(
          'Para seguir con la pantalla apagada, activa el GPS y permite '
          'ubicación "Todo el tiempo" en los ajustes de la app. Luego vuelve '
          'y pulsa Compartir mi ubicación.',
        );
      }
      channel ??= tracking.openLocationChannel(
        widget.requestId,
        onLocation: (payload) {
          final lat = payload['latitude'], lon = payload['longitude'];
          if (lat is num && lon is num && mounted) {
            setState(
              () => livePosition = LatLng(lat.toDouble(), lon.toDouble()),
            );
          }
        },
      );
      sharing = true;
      gps = tracking.positions().listen(
        (position) {
          final ch = channel;
          if (ch != null) {
            unawaited(
              tracking.publish(ch, position).catchError((Object e) {
                if (mounted) setState(() => error = '$e');
              }),
            );
          }
          final now = DateTime.now();
          if (lastPersistedAt == null ||
              now.difference(lastPersistedAt!) >= const Duration(minutes: 1)) {
            lastPersistedAt = now;
            unawaited(
              tracking.saveLastPosition(position).catchError((Object e) {
                if (mounted) setState(() => error = '$e');
              }),
            );
          }
          if (mounted) {
            setState(
              () =>
                  livePosition = LatLng(position.latitude, position.longitude),
            );
          }
        },
        onError: (Object e) {
          if (mounted) setState(() => error = '$e');
        },
      );
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => starting = false);
    }
  }

  @override
  void dispose() {
    unawaited(gps?.cancel());
    final ch = channel;
    if (ch != null) unawaited(ref.read(supabaseProvider).removeChannel(ch));
    if (sharing) unawaited(tracking.stopSharing().catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (error != null && request == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ubicación')),
        body: Center(child: Text('No se pudo abrir el seguimiento: $error')),
      );
    }
    if (request == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final clientCoords =
        request!['latitude'] is num && request!['longitude'] is num
        ? LatLng(
            (request!['latitude'] as num).toDouble(),
            (request!['longitude'] as num).toDouble(),
          )
        : null;
    final center = livePosition ?? clientCoords ?? const LatLng(0, 0);
    final isMechanic =
        request!['mechanic_id'] ==
        ref.read(supabaseProvider).auth.currentUser?.id;
    return Scaffold(
      appBar: AppBar(title: const Text('Mapa del servicio')),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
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
                  child: const Icon(
                    Icons.route_rounded,
                    color: AppColors.electricBlue,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request!['title']?.toString() ?? 'Servicio activo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        livePosition == null
                            ? 'Esperando ubicación en vivo'
                            : 'Ubicación recibida en tiempo real',
                        style: const TextStyle(
                          color: AppColors.mutedText,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                AppStatusPill(
                  status: request!['status']?.toString() ?? 'PENDING',
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: AppColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: FlutterMap(
                options: MapOptions(initialCenter: center, initialZoom: 14),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.asistencia_mecanica',
                  ),
                  MarkerLayer(
                    markers: [
                      if (clientCoords != null)
                        Marker(
                          point: clientCoords,
                          width: 44,
                          height: 44,
                          child: const Icon(
                            Icons.location_on,
                            color: AppColors.error,
                            size: 40,
                          ),
                        ),
                      if (livePosition != null)
                        Marker(
                          point: livePosition!,
                          width: 44,
                          height: 44,
                          child: const Icon(
                            Icons.directions_car,
                            color: AppColors.electricBlue,
                            size: 38,
                          ),
                        ),
                    ],
                  ),
                  const RichAttributionWidget(
                    attributions: [
                      TextSourceAttribution('© OpenStreetMap contributors'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text('Conexión GPS: $error'),
            ),
          if (isMechanic &&
              [
                'ACCEPTED',
                'EN_ROUTE',
                'IN_PROGRESS',
              ].contains(request!['status']))
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(
                  onPressed: starting ? null : startSharing,
                  icon: const Icon(Icons.gps_fixed),
                  label: Text(
                    starting ? 'Conectando…' : 'Compartir mi ubicación',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
