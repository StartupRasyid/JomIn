import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/screens/admin_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/verify_email_screen.dart';
import '../../features/events/data/media_picker_service.dart';
import '../../features/events/presentation/screens/editor_canvas_screen.dart';
import '../../features/events/presentation/screens/event_info_form_screen.dart';
import '../../features/events/presentation/screens/post_detail_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/onboarding/presentation/screens/onboarding_interests_screen.dart';
import '../../features/profile/data/profile_model.dart';
import '../../features/profile/screen/edit_profile_screen.dart';
import '../../features/profile/screen/organization_application_screen.dart';
import '../../features/profile/screen/user_profile_screen.dart';
import '../../features/profile/screen/settings_screen.dart';
import '../../features/profile/screen/edit_interests_screen.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) {
        return const SplashScreen();
      },
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) {
        return const RegisterScreen();
      },
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) {
        return const LoginScreen();
      },
    ),
    GoRoute(
      path: '/verify-email',
      builder: (context, state) {
        final email = state.extra is String ? state.extra as String : null;
        return VerifyEmailScreen(
          token: state.uri.queryParameters['token'],
          email: email,
        );
      },
    ),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) {
        final email = state.extra is String ? state.extra as String : null;
        return ForgotPasswordScreen(initialEmail: email);
      },
    ),
    GoRoute(
      path: '/reset-password',
      builder: (context, state) {
        return ResetPasswordScreen(
          token: state.uri.queryParameters['token'],
        );
      },
    ),
    GoRoute(
      path: '/onboarding',
      builder: (context, state) {
        return const OnboardingInterestsScreen();
      },
    ),
    GoRoute(
      path: '/home',
      builder: (context, state) {
        return const HomeScreen();
      },
    ),
    GoRoute(
      path: '/admin',
      builder: (context, state) => const AdminScreen(),
    ),
    GoRoute(
      path: '/editor-canvas',
      builder: (context, state) {
        final mediaList = state.extra as List<PickedMediaResult>? ?? const [];
        return EditorCanvasScreen(selectedMediaList: mediaList);
      },
    ),
    GoRoute(
      path: '/create-event',
      builder: (context, state) {
        if (state.extra is EditorCanvasArgs) {
          final args = state.extra as EditorCanvasArgs;
          return EventInfoFormScreen(
            selectedMediaList: args.selectedMediaList,
            initialDescription: args.initialDescription,
            stickers: args.stickers,
          );
        }
        final mediaList = state.extra as List<PickedMediaResult>? ?? const [];
        return EventInfoFormScreen(selectedMediaList: mediaList);
      },
    ),
    GoRoute(
      path: '/organization-application',
      builder: (context, state) => const OrganizationApplicationScreen(),
    ),
    GoRoute(
      path: '/edit-profile',
      builder: (context, state) {
        final profile = state.extra;
        if (profile is! ProfileModel) {
          return const HomeScreen();
        }
        return EditProfileScreen(profile: profile);
      },
    ),
    GoRoute(
      path: '/profile/:userId',
      builder: (context, state) {
        return UserProfileScreen(userId: state.pathParameters['userId']!);
      },
    ),
    GoRoute(
      path: '/post/:eventId',
      builder: (context, state) {
        return PostDetailScreen(eventId: state.pathParameters['eventId']!);
      },
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/settings/interests',
      builder: (context, state) => const EditInterestsScreen(),
    ),
  ],
);