import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:loop_break/features/future_self/widgets/presence_shell.dart';
import 'package:loop_break/features/home/home_day.dart';
import 'package:loop_break/features/onboarding/onboarding_flow.dart';
import 'package:loop_break/features/onboarding/providers/onboarding_controller.dart';
import 'package:loop_break/features/reset/reset_screen.dart';
import 'package:loop_break/theme/app_theme.dart';

/// The previous local arrival, kept under test while join is the app entry.
class LegacyArrivalHost extends ConsumerStatefulWidget {
  const LegacyArrivalHost({super.key});

  @override
  ConsumerState<LegacyArrivalHost> createState() => _LegacyArrivalHostState();
}

class _LegacyArrivalHostState extends ConsumerState<LegacyArrivalHost> {
  late final GoRouter _router = GoRouter(
    initialLocation: ref.read(onboardingProvider).completed ? '/home' : '/',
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
            builder: (context, state) => const OnboardingFlow(),
          ),
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeDay(),
          ),
          GoRoute(
            path: '/reset',
            builder: (context, state) => const ResetScreen(),
          ),
        ],
      ),
    ],
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      routerConfig: _router,
    );
  }
}
