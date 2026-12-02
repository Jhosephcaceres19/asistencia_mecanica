import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/account_mode_screen.dart';
import '../../features/chat/presentation/chat_screen.dart';
import '../../features/tracking/presentation/tracking_screen.dart';
import '../../features/mechanics/presentation/mechanics_screen.dart';
import '../../features/mechanics/presentation/manage_mechanic_profile_screen.dart';
import '../../features/mechanics/presentation/mechanic_detail_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/service_requests/presentation/create_request_screen.dart';
import '../../features/service_requests/presentation/request_detail_screen.dart';
import '../../features/service_requests/presentation/requests_screen.dart';
import '../../features/specialties/presentation/specialties_screen.dart';
import '../home_screen.dart';

class AuthRefreshListenable extends ChangeNotifier {
  AuthRefreshListenable(SupabaseClient client) {
    _subscription = client.auth.onAuthStateChange.listen(
      (_) => notifyListeners(),
    );
  }
  late final StreamSubscription<AuthState> _subscription;
  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

GoRouter createRouter(SupabaseClient client) {
  final refresh = AuthRefreshListenable(client);
  return GoRouter(
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) async {
      final user = client.auth.currentUser;
      final signedIn = client.auth.currentSession != null;
      final isLogin = state.matchedLocation == '/login';
      final isModeSetup = state.matchedLocation == '/choose-mode';
      final onboardingComplete =
          (user?.userMetadata ?? {})['onboarding_completed'] == true;
      final isModeChange = state.uri.queryParameters['change'] == 'true';
      if (!signedIn && !isLogin) return '/login';
      if (signedIn && isLogin) {
        return onboardingComplete ? '/home' : '/choose-mode';
      }
      if (signedIn && !onboardingComplete && !isModeSetup) {
        return '/choose-mode';
      }
      if (signedIn && onboardingComplete && isModeSetup && !isModeChange) {
        return '/home';
      }
      if (!signedIn || user == null) return null;
      final activeMode = (user.userMetadata ?? {})['active_mode']?.toString();
      if (['/mechanics', '/requests/create'].contains(state.matchedLocation) &&
          activeMode != 'MECHANIC') {
        // Client mode is allowed for every account, including mechanic accounts.
        return null;
      }
      if (['/mechanics', '/requests/create'].contains(state.matchedLocation) &&
          activeMode == 'MECHANIC') {
        return '/home';
      }
      if (state.matchedLocation == '/mechanic-profile' ||
          state.matchedLocation == '/specialties') {
        final data = await client
            .from('profiles')
            .select('role')
            .eq('id', user.id)
            .maybeSingle();
        if (data?['role'] != 'MECHANIC' || activeMode != 'MECHANIC') {
          return '/home';
        }
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/choose-mode',
        builder: (_, state) => AccountModeScreen(
          allowModeChange: state.uri.queryParameters['change'] == 'true',
        ),
      ),
      GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(path: '/mechanics', builder: (_, _) => const MechanicsScreen()),
      GoRoute(
        path: '/mechanic-profile',
        builder: (_, _) => const ManageMechanicProfileScreen(),
      ),
      GoRoute(
        path: '/mechanic/:id',
        builder: (_, state) =>
            MechanicDetailScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/specialties',
        builder: (_, _) => const SpecialtiesScreen(),
      ),
      GoRoute(path: '/requests', builder: (_, _) => const RequestsScreen()),
      GoRoute(
        path: '/requests/create',
        builder: (_, _) => const CreateRequestScreen(),
      ),
      GoRoute(
        path: '/requests/:id',
        builder: (_, state) =>
            RequestDetailScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/chat/:requestId',
        builder: (_, state) =>
            ChatScreen(requestId: state.pathParameters['requestId']!),
      ),
      GoRoute(
        path: '/tracking/:requestId',
        builder: (_, state) =>
            TrackingScreen(requestId: state.pathParameters['requestId']!),
      ),
    ],
  );
}
