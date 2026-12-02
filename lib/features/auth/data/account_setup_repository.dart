import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/app_mode.dart';

class AccountSetupRepository {
  const AccountSetupRepository(this.client);
  final SupabaseClient client;

  Future<void> chooseInitialMode(
    AppMode mode, {
    String? description,
    int yearsExperience = 0,
    String? workshopName,
    List<int> specialtyIds = const [],
  }) async {
    final user = client.auth.currentUser;
    if (user == null) {
      throw const AuthException('Inicia sesión para continuar.');
    }

    final profile = await _ensureProfile(user);
    final currentRole = profile['role']?.toString();
    var promoted = false;

    if (mode == AppMode.mechanic && currentRole != 'MECHANIC') {
      final updated = await client
          .from('profiles')
          .update({
            'role': 'MECHANIC',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', user.id)
          .select('id')
          .maybeSingle();
      if (updated == null) {
        throw const AuthException(
          'Supabase no permitió activar el rol mecánico en tu perfil.',
        );
      }
      promoted = true;
    }

    if (mode == AppMode.mechanic) {
      try {
        final mechanicProfile = <String, dynamic>{
          'id': user.id,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        };
        if (currentRole != 'MECHANIC') {
          mechanicProfile.addAll({
            'description': description,
            'years_experience': yearsExperience,
            'workshop_name': workshopName,
          });
        }
        await client
            .from('mechanic_profiles')
            .upsert(mechanicProfile, onConflict: 'id');
        if (specialtyIds.isNotEmpty) {
          await client
              .from('mechanic_specialties')
              .upsert(
                specialtyIds
                    .map(
                      (specialtyId) => {
                        'mechanic_id': user.id,
                        'specialty_id': specialtyId,
                      },
                    )
                    .toList(),
                onConflict: 'mechanic_id,specialty_id',
                ignoreDuplicates: true,
              );
        }
      } catch (_) {
        if (promoted) {
          await client
              .from('profiles')
              .update({
                'role': 'CLIENT',
                'updated_at': DateTime.now().toUtc().toIso8601String(),
              })
              .eq('id', user.id);
        }
        rethrow;
      }
    }

    await _saveMode(user.userMetadata ?? {}, mode, completeSetup: true);
  }

  Future<Map<String, dynamic>> _ensureProfile(User user) async {
    final existing = await client
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();
    if (existing != null) return existing;

    final metadata = user.userMetadata ?? <String, dynamic>{};
    final emailName = user.email?.split('@').first;
    final fullName = (metadata['full_name'] ?? metadata['name'] ?? emailName)
        ?.toString()
        .trim();
    try {
      await client.from('profiles').insert({
        'id': user.id,
        'full_name': fullName == null || fullName.isEmpty
            ? 'Usuario'
            : fullName,
        'phone': user.phone,
        'avatar_url': (metadata['avatar_url'] ?? metadata['picture'])
            ?.toString(),
        'role': 'CLIENT',
      });
    } on PostgrestException catch (e) {
      // A database trigger may have inserted the profile at the same time.
      if (e.code != '23505') rethrow;
    }

    final created = await client
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();
    if (created == null) {
      throw const AuthException(
        'No se pudo crear tu perfil en public.profiles. Revisa el permiso de inserción y la política profiles_insert_own en Supabase.',
      );
    }
    return created;
  }

  Future<void> switchMode(AppMode mode) async {
    final user = client.auth.currentUser;
    if (user == null) {
      throw const AuthException('Inicia sesión para continuar.');
    }
    final profile = await client
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();
    if (profile == null) {
      throw const AuthException('No se encontró el perfil de esta cuenta.');
    }
    if (mode == AppMode.mechanic && profile['role'] != 'MECHANIC') {
      throw const AuthException('Primero regístrate como mecánico.');
    }
    await _saveMode(user.userMetadata ?? {}, mode, completeSetup: true);
  }

  Future<void> _saveMode(
    Map<String, dynamic> existingMetadata,
    AppMode mode, {
    required bool completeSetup,
  }) async {
    await client.auth.updateUser(
      UserAttributes(
        data: {
          ...existingMetadata,
          'active_mode': mode.value,
          if (completeSetup) 'onboarding_completed': true,
        },
      ),
    );
  }
}
