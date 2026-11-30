import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/providers/supabase_provider.dart';
import '../data/service_request_repository.dart';
final serviceRequestRepositoryProvider = Provider((ref) => ServiceRequestRepository(ref.watch(supabaseProvider)));
final myRequestsProvider = FutureProvider((ref) => ref.watch(serviceRequestRepositoryProvider).mine());
final pendingRequestsProvider = FutureProvider((ref) => ref.watch(serviceRequestRepositoryProvider).pending());
