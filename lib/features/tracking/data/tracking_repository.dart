import 'dart:convert';
import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RoadRoute {
  const RoadRoute({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
}

class TrackingRepository {
  const TrackingRepository(this.client);
  final SupabaseClient client;

  static const _routingBaseUrl = String.fromEnvironment(
    'ROUTING_BASE_URL',
    defaultValue: 'https://router.project-osrm.org',
  );

  Future<RoadRoute> roadRoute(LatLng origin, LatLng destination) async {
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final base = _routingBaseUrl.replaceFirst(RegExp(r'/+$'), '');
      final uri =
          Uri.parse(
            '$base/route/v1/driving/${origin.longitude},${origin.latitude};'
            '${destination.longitude},${destination.latitude}',
          ).replace(
            queryParameters: {
              'overview': 'full',
              'geometries': 'geojson',
              'steps': 'false',
            },
          );
      final request = await http
          .getUrl(uri)
          .timeout(const Duration(seconds: 10));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'El servicio de rutas respondió ${response.statusCode}.',
        );
      }
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final routes = decoded['routes'] as List<dynamic>?;
      if (decoded['code'] != 'Ok' || routes == null || routes.isEmpty) {
        throw const FormatException('No se encontró una ruta por calles.');
      }
      final route = routes.first as Map<String, dynamic>;
      final geometry = route['geometry'] as Map<String, dynamic>;
      final coordinates = geometry['coordinates'] as List<dynamic>;
      return RoadRoute(
        points: coordinates
            .map(
              (point) => LatLng(
                (point[1] as num).toDouble(),
                (point[0] as num).toDouble(),
              ),
            )
            .toList(growable: false),
        distanceMeters: (route['distance'] as num).toDouble(),
        durationSeconds: (route['duration'] as num).toDouble(),
      );
    } finally {
      http.close(force: true);
    }
  }

  Future<bool> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.always) {
      // Background sharing requires the user to enable "Allow all the time".
      await Geolocator.openAppSettings();
      return false;
    }
    return permission == LocationPermission.always;
  }

  Future<Position> currentPosition() => Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: Duration(seconds: 15),
    ),
  );

  Stream<Position> positions() {
    if (Platform.isAndroid) {
      return Geolocator.getPositionStream(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
          intervalDuration: const Duration(seconds: 10),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'Asistencia Mecánica',
            notificationText: 'Compartiendo ubicación del servicio activo',
            notificationChannelName: 'Seguimiento de servicio',
            enableWakeLock: true,
            setOngoing: true,
          ),
        ),
      );
    }
    if (Platform.isIOS) {
      return Geolocator.getPositionStream(
        locationSettings: AppleSettings(
          accuracy: LocationAccuracy.high,
          activityType: ActivityType.automotiveNavigation,
          distanceFilter: 10,
          pauseLocationUpdatesAutomatically: false,
          allowBackgroundLocationUpdates: true,
          showBackgroundLocationIndicator: true,
        ),
      );
    }
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    );
  }

  RealtimeChannel openLocationChannel(
    String requestId, {
    required void Function(Map<String, dynamic>) onLocation,
  }) => client
      .channel(
        'service:$requestId:location',
        opts: const RealtimeChannelConfig(private: true),
      )
      .onBroadcast(
        event: 'location',
        callback: (payload) => onLocation(payload),
      )
      .subscribe();
  Future<void> publish(RealtimeChannel channel, Position position) async {
    await channel.sendBroadcastMessage(
      event: 'location',
      payload: {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  Future<void> saveLastPosition(Position position) async =>
      client.from('mechanic_locations').upsert({
        'mechanic_id': client.auth.currentUser!.id,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'is_sharing': true,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });

  Future<void> stopSharing() async => client
      .from('mechanic_locations')
      .update({
        'is_sharing': false,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      })
      .eq('mechanic_id', client.auth.currentUser!.id);
  Future<Map<String, dynamic>?> lastLocation(String mechanicId) async =>
      await client
          .from('mechanic_locations')
          .select('latitude, longitude, accuracy, is_sharing, updated_at')
          .eq('mechanic_id', mechanicId)
          .maybeSingle();
}
