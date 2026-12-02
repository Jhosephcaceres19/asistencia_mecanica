import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TrackingRepository {
  const TrackingRepository(this.client);
  final SupabaseClient client;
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
