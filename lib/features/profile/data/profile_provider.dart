import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/providers/supabase_provider.dart';
import 'profile_repository.dart';

final profileRepositoryProvider = Provider(
  (ref) => ProfileRepository(ref.watch(supabaseProvider)),
);
final currentProfileProvider = FutureProvider((ref) {
  final user = ref.watch(supabaseProvider).auth.currentUser;
  return user == null
      ? Future<Map<String, dynamic>?>.value(null)
      : ref.watch(profileRepositoryProvider).getProfile(user.id);
});
