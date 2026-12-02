import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/providers/supabase_provider.dart';
import '../../auth/domain/app_mode.dart';
import '../../auth/presentation/providers.dart';
import '../data/service_request_repository.dart';

final serviceRequestRepositoryProvider = Provider(
  (ref) => ServiceRequestRepository(ref.watch(supabaseProvider)),
);
final myRequestsProvider = FutureProvider((ref) {
  final repository = ref.watch(serviceRequestRepositoryProvider);
  return ref.watch(activeModeProvider) == AppMode.mechanic
      ? repository.assignedToMe()
      : repository.forClient();
});
final pendingRequestsProvider = FutureProvider(
  (ref) => ref.watch(serviceRequestRepositoryProvider).pending(),
);
