import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_break/app.dart';
import 'package:loop_break/features/home/day_clock.dart';
import 'package:loop_break/features/home/home_script.dart';
import 'package:loop_break/features/home/screens/home_screen.dart';
import 'package:loop_break/features/onboarding/providers/onboarding_controller.dart';
import 'package:loop_break/routing/app_router.dart';
import 'package:loop_break/theme/app_theme.dart';

import 'support/memory_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('greeting and reflection share one day clock', () {
    expect(DayClock.phase(DateTime(2026, 1, 1, 4, 59)), DayPhase.evening);
    expect(DayClock.phase(DateTime(2026, 1, 1, 5)), DayPhase.morning);
    expect(DayClock.phase(DateTime(2026, 1, 1, 11, 59)), DayPhase.morning);
    expect(DayClock.phase(DateTime(2026, 1, 1, 12)), DayPhase.afternoon);
    expect(DayClock.phase(DateTime(2026, 1, 1, 16, 59)), DayPhase.afternoon);
    expect(DayClock.phase(DateTime(2026, 1, 1, 17)), DayPhase.evening);

    expect(HomeScript.greeting(DateTime(2026, 1, 1, 5)), 'Good morning');
    expect(HomeScript.greeting(DateTime(2026, 1, 1, 12)), 'Good afternoon');
    expect(HomeScript.greeting(DateTime(2026, 1, 1, 17)), 'Good evening');
    expect(HomeScript.greeting(DateTime(2026, 1, 1, 2)), 'Good evening');

    expect(
      HomeScript.reflection(DateTime(2026, 1, 1, 5)),
      'Morning Reflection',
    );
    expect(
      HomeScript.reflection(DateTime(2026, 1, 1, 16, 59)),
      'Morning Reflection',
    );
    expect(HomeScript.reflection(DateTime(2026, 1, 1, 17)), 'Evening Reflection');
    expect(HomeScript.reflection(DateTime(2026, 1, 1, 0)), 'Evening Reflection');
  });

  testWidgets('the first moments are a greeting and one sentence', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await _named('Manan');
    addTearDown(container.dispose);

    await _pumpHome(
      tester,
      container: container,
      now: DateTime(2026, 9, 30, 21),
    );

    expect(find.text('Good evening, Manan.'), findsOneWidget);
    expect(find.text(HomeScript.presence), findsNothing);
    expect(find.text(HomeScript.question), findsNothing);
    expect(find.text('Calm'), findsNothing);
    expect(find.text('Night Reflection'), findsNothing);

    await tester.pump(HomeScript.sentenceDelay);
    expect(find.text(HomeScript.presence), findsOneWidget);
    expect(find.text(HomeScript.question), findsNothing);

    await tester.pump(HomeScript.questionDelay - HomeScript.sentenceDelay);
    expect(find.text(HomeScript.question), findsOneWidget);
    expect(find.text('Calm'), findsNothing);

    await tester.pump(HomeScript.cardsDelay - HomeScript.questionDelay);
    expect(find.text('Calm'), findsOneWidget);
    expect(find.text('Hopeful'), findsNothing);

    await tester.pump(HomeScript.cardStagger);
    expect(find.text('Hopeful'), findsOneWidget);
    expect(find.text('Not Sure'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a choice is answered, then the evening door appears', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await _named('Manan');
    addTearDown(container.dispose);

    await _pumpHome(
      tester,
      container: container,
      now: DateTime(2026, 9, 30, 21),
      size: const Size(390, 1600),
    );
    await tester.pump(HomeScript.cardsDelay + (HomeScript.cardStagger * 6));

    await tester.tap(find.text('Tired'));
    expect(find.text(HomeScript.response(Arrival.tired)), findsNothing);

    await tester.pump(HomeScript.responseDelay);
    expect(find.text(HomeScript.more), findsOneWidget);
    expect(find.text(HomeScript.response(Arrival.tired)), findsNothing);

    await tester.tap(find.text(HomeScript.skip));
    await tester.pump();

    expect(find.text(HomeScript.response(Arrival.tired)), findsOneWidget);
    expect(find.text('Night Reflection'), findsNothing);
    expect(find.textContaining('because you'), findsNothing);
    expect(find.textContaining('Manan'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reduced motion settles the words, and morning keeps its door', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final ProviderContainer container = await _named('Avery');
    addTearDown(container.dispose);

    await _pumpHome(
      tester,
      container: container,
      now: DateTime(2026, 9, 30, 9),
    );

    expect(find.text('Good morning, Avery.'), findsOneWidget);
    expect(find.text(HomeScript.presence), findsOneWidget);
    expect(find.text(HomeScript.question), findsOneWidget);
    expect(find.text('Not Sure'), findsOneWidget);
    expect(find.text('Morning Reflection'), findsOneWidget);

    await tester.tap(find.text('Restless'));
    await tester.pump();
    await tester.tap(find.text(HomeScript.skip));
    await tester.pump();

    expect(find.text(HomeScript.response(Arrival.restless)), findsOneWidget);
    expect(find.text(HomeScript.morningDoor), findsOneWidget);
    expect(find.text('Night Reflection'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a small screen can hold the arrival without overflow', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(await openMemory()),
    );
    addTearDown(container.dispose);

    await _pumpHome(
      tester,
      container: container,
      now: DateTime(2026, 9, 30, 15),
      size: const Size(360, 640),
    );

    expect(find.text('Good afternoon.'), findsOneWidget);
    expect(find.textContaining(','), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(find.text('Low'), 200);
    await tester.tap(find.text('Low'));
    await tester.pump();
    await tester.tap(find.text(HomeScript.skip));
    await tester.pump();

    expect(find.text(HomeScript.response(Arrival.low)), findsOneWidget);
    expect(find.text('Morning Reflection'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a return skips the long opening', (WidgetTester tester) async {
    final ProviderContainer container = await _named('Manan');
    addTearDown(container.dispose);

    await _pumpHome(
      tester,
      container: container,
      now: DateTime(2026, 9, 30, 21),
    );
    await tester.pump(HomeScript.cardsDelay + (HomeScript.cardStagger * 6));
    expect(find.text('Not Sure'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpHome(
      tester,
      container: container,
      now: DateTime(2026, 9, 30, 21),
    );
    expect(find.text(HomeScript.question), findsNothing);
    expect(find.text('Not Sure'), findsNothing);

    await tester.pump(HomeScript.returnDelay);
    expect(find.text('Good evening, Manan.'), findsOneWidget);
    expect(find.text(HomeScript.presence), findsOneWidget);
    expect(find.text(HomeScript.question), findsOneWidget);
    expect(find.text('Not Sure'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('choices are on screen on a small phone', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _loadFonts();

    for (final Size size in <Size>[
      const Size(360, 640),
      const Size(360, 800),
    ]) {
      final ProviderContainer container = await _arrived();
      addTearDown(container.dispose);
      await _pumpArrived(tester, container, size);

      expect(_onScreen(tester, 'Calm', size), isTrue, reason: '$size');
      expect(_onScreen(tester, 'Hopeful', size), isTrue, reason: '$size');
      if (size.height >= 800) {
        expect(_onScreen(tester, 'Low', size), isTrue, reason: '$size');
      }
      if (size.height <= 640) {
        for (final Arrival arrival in HomeScript.arrivals) {
          final String label = HomeScript.label(arrival);
          await tester.scrollUntilVisible(find.text(label), 48);
          expect(
            _onScreen(tester, label, size),
            isTrue,
            reason: '$size $label',
          );
        }
      }
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}

Future<ProviderContainer> _named(String name) async {
  final ProviderContainer container = ProviderContainer(
    overrides: memoryScope(await openMemory()),
  );
  final OnboardingController controller = container.read(
    onboardingProvider.notifier,
  );
  controller.advance();
  controller.advance();
  controller.submitName(name);
  return container;
}

Future<ProviderContainer> _arrived() async {
  final ProviderContainer container = await _named('Manan');
  final OnboardingController controller = container.read(
    onboardingProvider.notifier,
  );
  controller.submitWhatMatters('Peace');
  controller.submitCurrentLoop('The long evenings');
  controller.advance();
  controller.chooseMemory(false);
  await controller.beginToday();
  return container;
}

Future<void> _loadFonts() async {
  final FontLoader fraunces = FontLoader('Fraunces')
    ..addFont(rootBundle.load('assets/fonts/Fraunces.ttf'));
  final FontLoader nunito = FontLoader('NunitoSans')
    ..addFont(rootBundle.load('assets/fonts/NunitoSans.ttf'));
  await fraunces.load();
  await nunito.load();
}

Future<void> _pumpArrived(
  WidgetTester tester,
  ProviderContainer container,
  Size size,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
  tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.view.resetViewPadding);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const InnerloomApp(),
    ),
  );
  container.read(routerProvider).go('/home');
  await tester.pump();
}

bool _onScreen(WidgetTester tester, String text, Size size) {
  final Rect rect = tester.getRect(find.text(text));
  return rect.top >= 24 && rect.bottom <= size.height - 48;
}

Future<void> _pumpHome(
  WidgetTester tester, {
  required ProviderContainer container,
  required DateTime now,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.dark,
        scrollBehavior: AppTheme.scrollBehavior,
        home: Scaffold(body: HomeScreen(now: () => now)),
      ),
    ),
  );
}
