import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/providers/supabase_provider.dart';
import '../data/mechanics_repository.dart';
import '../../specialties/data/specialties_repository.dart';

final mechanicsRepositoryProvider = Provider(
  (ref) => MechanicsRepository(ref.watch(supabaseProvider)),
);
final mechanicsProvider = FutureProvider(
  (ref) => ref.watch(mechanicsRepositoryProvider).list(),
);
final myMechanicProfileProvider = FutureProvider(
  (ref) => ref.watch(mechanicsRepositoryProvider).getMine(),
);
final specialtiesRepositoryProvider = Provider(
  (ref) => SpecialtiesRepository(ref.watch(supabaseProvider)),
);
final specialtiesProvider = FutureProvider(
  (ref) => ref.watch(specialtiesRepositoryProvider).list(),
);
