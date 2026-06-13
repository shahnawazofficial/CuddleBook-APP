import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/reset_password_screen.dart';
import '../../features/books/presentation/books_screen.dart';
import '../../features/editor/presentation/editor_screen.dart';
import '../../features/gallery/presentation/gallery_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/moods/presentation/mood_dashboard_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/tasks/presentation/tasks_screen.dart';
import '../auth/auth_controller.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authControllerProvider);
  final isSignedIn = auth.valueOrNull?.isAuthenticated ?? false;
  return GoRouter(
    initialLocation: '/home',
    redirect: (context, state) {
      final authRoute = state.matchedLocation == '/login' || 
                        state.matchedLocation == '/register' ||
                        state.matchedLocation == '/forgot-password' ||
                        state.matchedLocation == '/reset-password';
      if (!isSignedIn && !authRoute) return '/login';
      if (isSignedIn && authRoute) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/register', builder: (context, state) => const RegisterScreen()),
      GoRoute(path: '/forgot-password', builder: (context, state) => const ForgotPasswordScreen()),
      GoRoute(
        path: '/reset-password', 
        builder: (context, state) => ResetPasswordScreen(
          token: state.uri.queryParameters['token'] ?? '',
        ),
      ),
      GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
      GoRoute(path: '/books', builder: (context, state) => const BooksScreen()),
      GoRoute(
        path: '/editor/:bookId/:chapterId',
        builder: (context, state) => EditorScreen(
          bookId: int.parse(state.pathParameters['bookId']!),
          chapterId: int.parse(state.pathParameters['chapterId']!),
        ),
      ),
      GoRoute(path: '/gallery', builder: (context, state) => const GalleryScreen()),
      GoRoute(path: '/moods', builder: (context, state) => const MoodDashboardScreen()),
      GoRoute(path: '/tasks', builder: (context, state) => const TasksScreen()),
      GoRoute(path: '/profile', builder: (context, state) => const ProfileScreen()),
    ],
  );
});
