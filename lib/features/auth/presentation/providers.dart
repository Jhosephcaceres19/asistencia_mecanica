import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/supabase_config.dart';
import '../../../shared/providers/supabase_provider.dart';
import '../../profile/data/profile_provider.dart';
import '../data/account_setup_repository.dart';
import '../data/repositories/auth_repository.dart';
import '../domain/app_mode.dart';

final authRepositoryProvider = Provider(
  (ref) => AuthRepository(ref.watch(supabaseProvider)),
);
final authChangesProvider = StreamProvider(
  (ref) => ref.watch(authRepositoryProvider).authChanges,
);
final authRedirectProvider = Provider((ref) => SupabaseConfig.redirectUrl);
final accountSetupRepositoryProvider = Provider(
  (ref) => AccountSetupRepository(ref.watch(supabaseProvider)),
);
final activeModeProvider = Provider<AppMode>((ref) {
  ref.watch(authChangesProvider);
  final user = ref.watch(supabaseProvider).auth.currentUser;
  final profile = ref
      .watch(currentProfileProvider)
      .maybeWhen(data: (value) => value, orElse: () => null);
  if (profile?['role'] != 'MECHANIC') return AppMode.client;
  return AppModeValue.parse((user?.userMetadata ?? {})['active_mode']) ??
      AppMode.mechanic;
});
