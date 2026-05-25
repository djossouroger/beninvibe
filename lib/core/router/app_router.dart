import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/feed/presentation/pages/feed_page.dart';
import '../../features/upload/presentation/pages/upload_page.dart';
import '../../features/profile/presentation/pages/profile_page.dart';
import '../../features/wallet/presentation/pages/wallet_page.dart';
import '../../features/dico/presentation/pages/dico_page.dart';
import '../../features/annonces/presentation/pages/annonces_page.dart';
import '../../features/admin/presentation/pages/admin_dashboard_page.dart';
import '../../features/settings/presentation/pages/settings_page.dart';
import '../providers/auth_provider.dart';
import '../../features/main/main_scaffold.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);
  final isAdmin = ref.watch(isAdminProvider);

  return GoRouter(
    initialLocation: '/feed',
    redirect: (context, state) {
      if (authState.isLoading || authState.isRefreshing) {
        return null;
      }

      final isLoggedIn = authState.valueOrNull != null;
      final location = state.matchedLocation;
      final isOnAuth = location == '/login' ||
          location == '/register' ||
          location == '/splash';
      final isProtectedRoute = location == '/upload' ||
          location == '/wallet' ||
          location == '/settings' ||
          location.startsWith('/admin');

      if (!isLoggedIn && isProtectedRoute) return '/login';
      if (isLoggedIn && isOnAuth) {
        return '/feed';
      }
      if (location.startsWith('/admin') && !isAdmin) {
        return '/feed';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(
        path: '/register',
        builder: (_, state) => RegisterPage(
          initialReferralCode: state.uri.queryParameters['ref'] ?? '',
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => MainScaffold(child: child),
        routes: [
          GoRoute(path: '/feed', builder: (_, __) => const FeedPage()),
          GoRoute(path: '/upload', builder: (_, __) => const UploadPage()),
          GoRoute(path: '/dico', builder: (_, __) => const DicoPage()),
          GoRoute(path: '/annonces', builder: (_, __) => const AnnoncesPage()),
          GoRoute(path: '/settings', builder: (_, __) => const SettingsPage()),
          GoRoute(
              path: '/profile/:uid',
              builder: (_, state) =>
                  ProfilePage(uid: state.pathParameters['uid']!)),
          GoRoute(path: '/wallet', builder: (_, __) => const WalletPage()),
          GoRoute(
            path: '/admin/:section',
            builder: (_, state) => AdminDashboardPage(
              section: state.pathParameters['section'] ?? 'videos',
            ),
          ),
        ],
      ),
    ],
  );
});
