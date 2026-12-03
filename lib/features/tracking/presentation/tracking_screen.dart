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
  final MapController mapController = MapController();
  late final TrackingRepository tracking;
  Map<String, dynamic>? request;
  LatLng? livePosition;
  RealtimeChannel? channel;
  StreamSubscription<Position>? gps;
  String? error;
  bool starting = false;
  bool sharing = false;
  DateTime? lastPersistedAt;
  RoadRoute? roadRoute;
  LatLng? lastRoutedFrom;
  DateTime? lastRouteAt;
  bool routeLoading = false;
  bool mapReady = false;
  int routeRequest = 0;
  String? routeError;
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
        onLocation: receiveLocation,
      );
      final mechanicId = value['mechanic_id']?.toString();
      if (mechanicId != null) {
        try {
          final last = await tracking.lastLocation(mechanicId);
          final updatedAt = DateTime.tryParse('${last?['updated_at'] ?? ''}');
          if (last != null &&
              last['is_sharing'] == true &&
              updatedAt != null &&
              DateTime.now().toUtc().difference(updatedAt.toUtc()) <
                  const Duration(minutes: 2) &&
              mounted) {
            setState(
              () => livePosition = LatLng(
                (last['latitude'] as num).toDouble(),
                (last['longitude'] as num).toDouble(),
              ),
            );
            unawaited(refreshRoute());
          }
        } catch (_) {
          // Realtime can still provide updates when persisted-location RLS denies reads.
        }
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
    if (!mounted) return;
    final isAssignedMechanic =
        request?['mechanic_id'] ==
        ref.read(supabaseProvider).auth.currentUser?.id;
    if (isAssignedMechanic &&
        ['EN_ROUTE', 'IN_PROGRESS'].contains(request?['status'])) {
      unawaited(startSharing());
    }
  }

  void receiveLocation(Map<String, dynamic> payload) {
    final lat = payload['latitude'], lon = payload['longitude'];
    if (!mounted || lat is! num || lon is! num) return;
    setState(() => livePosition = LatLng(lat.toDouble(), lon.toDouble()));
    unawaited(refreshRoute());
  }

  Future<void> refreshRoute({bool force = false}) async {
    final destination =
        request?['latitude'] is num && request?['longitude'] is num
        ? LatLng(
            (request!['latitude'] as num).toDouble(),
            (request!['longitude'] as num).toDouble(),
          )
        : null;
    final origin = livePosition;
    if (origin == null || destination == null) return;
    final now = DateTime.now();
    final movedMeters = lastRoutedFrom == null
        ? double.infinity
        : const Distance().as(LengthUnit.Meter, lastRoutedFrom!, origin);
    if (!force &&
        roadRoute != null &&
        movedMeters < 150 &&
        lastRouteAt != null &&
        now.difference(lastRouteAt!) < const Duration(seconds: 45)) {
      return;
    }
    final currentRequest = ++routeRequest;
    if (mounted) setState(() => routeLoading = true);
    try {
      final result = await tracking.roadRoute(origin, destination);
      if (!mounted || currentRequest != routeRequest) return;
      setState(() {
        roadRoute = result;
        lastRoutedFrom = origin;
        lastRouteAt = now;
        routeLoading = false;
        routeError = null;
      });
      if (mapReady && result.points.isNotEmpty) {
        mapController.fitCamera(
          CameraFit.coordinates(
            coordinates: result.points,
            padding: const EdgeInsets.all(54),
            maxZoom: 16,
          ),
        );
      }
    } catch (e) {
      if (mounted && currentRequest == routeRequest) {
        setState(() {
          routeLoading = false;
          routeError = '$e';
        });
      }
    }
  }

  Future<void> startSharing() async {
    if (starting || gps != null) return;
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
        onLocation: receiveLocation,
      );
      sharing = true;
      // Seed the map and publish immediately. The position stream may wait
      // for movement because it has a distance filter.
      final initialPosition = await tracking.currentPosition();
      if (!mounted) return;
      await _handlePosition(initialPosition);
      gps = tracking.positions().listen(
        (position) => unawaited(_handlePosition(position)),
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

  Future<void> _handlePosition(Position position) async {
    final ch = channel;
    if (ch != null) {
      try {
        await tracking.publish(ch, position);
      } catch (e) {
        if (mounted) setState(() => error = '$e');
      }
    }
    final now = DateTime.now();
    if (lastPersistedAt == null ||
        now.difference(lastPersistedAt!) >= const Duration(minutes: 1)) {
      lastPersistedAt = now;
      try {
        await tracking.saveLastPosition(position);
      } catch (e) {
        if (mounted) setState(() => error = '$e');
      }
    }
    if (!mounted) return;
    setState(
      () => livePosition = LatLng(position.latitude, position.longitude),
    );
    unawaited(refreshRoute());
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
                            : 'Mecánico y cliente en seguimiento en vivo',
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
          if (livePosition != null)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.paleSky,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.route,
                    color: AppColors.electricBlue,
                    size: 19,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      roadRoute == null
                          ? routeError != null
                                ? 'No se pudo calcular la ruta'
                                : (routeLoading
                                      ? 'Calculando ruta por calles…'
                                      : 'Preparando ruta…')
                          : '${_formatDistance(roadRoute!.distanceMeters)} · ${_formatDuration(roadRoute!.durationSeconds)} aprox.',
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (routeLoading)
                    const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            ),
          if (livePosition == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text(
                isMechanic
                    ? 'Obteniendo tu ubicación GPS para trazar el recorrido…'
                    : 'Esperando la ubicación en vivo del mecánico…',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.mutedText,
                  fontSize: 11,
                ),
              ),
            ),
          if (routeError != null && roadRoute == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'No se pudo calcular la ruta: $routeError',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: routeLoading
                        ? null
                        : () => unawaited(refreshRoute(force: true)),
                    child: const Text('Reintentar'),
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
                mapController: mapController,
                options: MapOptions(
                  initialCenter: center,
                  initialZoom: 14,
                  onMapReady: () {
                    mapReady = true;
                    unawaited(refreshRoute());
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.asistencia_mecanica',
                  ),
                  if (roadRoute != null && roadRoute!.points.length > 1)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: roadRoute!.points,
                          color: AppColors.electricBlue,
                          strokeWidth: 6,
                          borderColor: Colors.white,
                          borderStrokeWidth: 2,
                        ),
                      ],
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
                    starting
                        ? 'Conectando…'
                        : gps != null
                        ? 'Ubicación compartida en vivo'
                        : 'Compartir mi ubicación',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _formatDistance(double meters) => meters >= 1000
      ? '${(meters / 1000).toStringAsFixed(1)} km'
      : '${meters.round()} m';

  String _formatDuration(double seconds) {
    final minutes = (seconds / 60).ceil();
    if (minutes < 1) return 'menos de 1 min';
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    return remainingMinutes == 0
        ? '$hours h'
        : '$hours h $remainingMinutes min';
  }
}
