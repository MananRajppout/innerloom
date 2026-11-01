import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/chat/chat_screen.dart';
import '../features/future_self/widgets/presence_shell.dart';
import '../features/home/home_day.dart';
import '../features/join/account_store.dart';
import '../features/join/join_controller.dart';
import '../features/join/join_flow.dart';
import '../features/growth/growth_screen.dart';
import '../features/journey/journey_screen.dart';
import '../features/letters/letter_screen.dart';
import '../features/letters/letters_screen.dart';
import '../features/vision/vision_screen.dart';
import '../features/onboarding/providers/onboarding_controller.dart';
import '../features/reset/reset_screen.dart';

/// One router for this launch.
///
/// Completion is already restored, so the first location is home or arrival.
/// Home stays closed until then, and a finished arrival does not return there.
final Provider<GoRouter> routerProvider = Provider<GoRouter>((Ref ref) {
  final ValueNotifier<int> refresh = ValueNotifier<int>(0);
  ref.listen<bool>(
    onboardingProvider.select((answers) => answers.completed),
    (bool? previous, bool next) => refresh.value++,
  );
  ref.listen<bool>(
    joinProvider.select((JoinState join) => join.joined),
    (bool? previous, bool next) => refresh.value++,
  );

  final bool atHome =
      ref.read(onboardingProvider).completed || ref.read(joinProvider).joined;
  final GoRouter router = GoRouter(
    initialLocation: atHome ? '/home' : '/',
    refreshListenable: refresh,
    redirect: (context, GoRouterState state) {
      final bool done =
          ref.read(onboardingProvider).completed ||
          ref.read(joinProvider).joined;
      final String path = state.uri.path;
      if (path == '/reset') {
        return null;
      }
      if ((path == '/home' ||
              path == '/chat' ||
              path == '/journey' ||
              path == '/growth' ||
              path == '/vision' ||
              path == '/letters' ||
              path.startsWith('/letter/')) &&
          !done) {
        return '/';
      }
      if (path == '/' && done) {
        return '/home';
      }
      return null;
    },
    routes: <RouteBase>[
      ShellRoute(
        builder: (context, state, child) {
          return PresenceShell(
            showReset: state.uri.path != '/reset',
            child: child,
          );
        },
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            name: 'onboarding',
            builder: (context, state) => const JoinFlow(),
          ),
          GoRoute(
            path: '/home',
            name: 'home',
            builder: (context, state) => const HomeDay(),
          ),
          GoRoute(
            path: '/chat',
            name: 'chat',
            builder: (context, state) => const ChatScreen(),
          ),
          GoRoute(
            path: '/journey',
            name: 'journey',
            builder: (context, state) => const JourneyScreen(),
          ),
          GoRoute(
            path: '/growth',
            name: 'growth',
            builder: (context, state) => const GrowthScreen(),
          ),
          GoRoute(
            path: '/vision',
            name: 'vision',
            builder: (context, state) => const VisionScreen(),
          ),
          GoRoute(
            path: '/letters',
            name: 'letters',
            builder: (context, state) => const LettersScreen(),
          ),
          GoRoute(
            path: '/letter/:id',
            name: 'letter',
            builder: (context, state) =>
                LetterScreen(id: state.pathParameters['id'] ?? ''),
          ),
          GoRoute(
            path: '/reset',
            name: 'reset',
            builder: (context, state) => const ResetScreen(),
          ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
