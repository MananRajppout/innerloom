import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_break/app.dart';
import 'package:loop_break/features/home/day_clock.dart';
import 'package:loop_break/features/home/home_script.dart';
import 'package:loop_break/features/day/day_log.dart';
import 'package:loop_break/features/home/home_day.dart';
import 'package:loop_break/features/home/screens/home_screen.dart';
import 'package:loop_break/features/onboarding/providers/onboarding_controller.dart';
import 'package:loop_break/features/evening/evening_script.dart';
import 'package:loop_break/features/morning/morning_script.dart';
import 'package:loop_break/features/reflection/reflection_script.dart';
import 'package:loop_break/routing/app_router.dart';
import 'package:loop_break/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the question stays true from morning through the afternoon', () {
    expect(ReflectionScript.question, 'What is true for you today?');
    expect(ReflectionScript.question.contains('this morning'), isFalse);
    expect(ReflectionScript.question.contains('?'), isTrue);
    expect('?'.allMatches(ReflectionScript.question).length, 1);
    expect(
      ReflectionScript.response,
      'I heard you. Nothing else is asked of you.',
    );
    expect('?'.allMatches(ReflectionScript.response).length, 0);
  });

  testWidgets('the door waits until the morning room is open', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await _named();
    addTearDown(container.dispose);

    await _pumpHome(tester, container, DateTime(2026, 10, 11, 9));

    expect(find.text('Morning Reflection'), findsNothing);
    expect(find.text(ReflectionScript.question), findsNothing);

    await tester.pump(HomeScript.cardsDelay + (HomeScript.cardStagger * 6));
    expect(find.text('Morning Reflection'), findsOneWidget);
    expect(find.text('Night Reflection'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('evening keeps the arrival room', (WidgetTester tester) async {
    final ProviderContainer container = await _named();
    addTearDown(container.dispose);

    await _pumpHome(tester, container, DateTime(2026, 10, 11, 21));
    await tester.pump(HomeScript.cardsDelay + (HomeScript.cardStagger * 6));

    expect(find.text('Not Sure'), findsOneWidget);
    expect(find.text('Evening Reflection'), findsOneWidget);
    expect(find.text('Morning Reflection'), findsOneWidget);
    expect(find.text(ReflectionScript.question), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('afternoon asks about today', (WidgetTester tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final ProviderContainer container = await _named();
    addTearDown(container.dispose);

    await _pumpHome(tester, container, DateTime(2026, 10, 11, 15));
    await tester.scrollUntilVisible(find.text('Morning Reflection'), 200);
    await tester.tap(find.text('Morning Reflection'));
    await tester.pump();

    expect(find.text(MorningScript.intention), findsOneWidget);
    expect(find.textContaining('this morning'), findsNothing);
    expect(find.textContaining('missed'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a reply is shown once, then the door stays closed', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final ProviderContainer container = await _named();
    addTearDown(container.dispose);

    await _pumpHome(tester, container, DateTime(2026, 10, 11, 21));
    await tester.scrollUntilVisible(find.text('Evening Reflection'), 200);
    await tester.tap(find.text('Evening Reflection'));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'The morning is quiet.');
    await tester.pump();
    await tester.tap(find.text(EveningScript.continueLabel));
    await tester.pump();
    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();

    expect(
      find.text(
        EveningScript.reply(stayed: 'The morning is quiet.', unfinished: ''),
      ),
      findsOneWidget,
    );
    expect(find.text(EveningScript.leave), findsOneWidget);
    expect(find.text(EveningScript.stayed), findsNothing);

    await tester.tap(find.text(EveningScript.leave));
    await tester.pump();

    expect(find.text('Good evening, Avery.'), findsOneWidget);
    expect(find.text(ReflectionScript.question), findsNothing);
    expect(find.text('Evening Reflection'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    final ProviderContainer tomorrow = await _named();
    addTearDown(tomorrow.dispose);
    await _pumpHome(tester, tomorrow, DateTime(2026, 10, 11, 9));
    expect(find.text('Morning Reflection'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a long answer still ends on the reply', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final ProviderContainer container = await _named();
    addTearDown(container.dispose);

    await _pumpHome(tester, container, DateTime(2026, 10, 11, 21));
    await tester.scrollUntilVisible(find.text('Evening Reflection'), 200);
    await tester.tap(find.text('Evening Reflection'));
    await tester.pump();

    await tester.enterText(
      find.byType(TextField),
      'I slept badly. '
      'The kitchen was already loud. '
      'I kept the small plan I made last night. '
      'I want breakfast before I answer anyone. '
      'The walk can wait until the light is up. '
      'I am tired and still here. '
      'Nothing needs solving before tea. '
      'I can leave the list on the table. '
      'One kind thing is enough. '
      'Then I can begin.',
    );
    await tester.pump();
    await tester.tap(find.text(EveningScript.continueLabel));
    await tester.pump();
    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();

    expect(find.textContaining('I slept badly.'), findsOneWidget);
    expect(find.text(EveningScript.leave), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('back keeps the draft until the app is closed', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(prefs),
    );
    addTearDown(container.dispose);
    final OnboardingController controller = container.read(
      onboardingProvider.notifier,
    );
    controller.advance();
    controller.advance();
    controller.submitName('Avery');

    await _pumpHome(tester, container, DateTime(2026, 10, 11, 21));
    await tester.pump(HomeScript.cardsDelay + (HomeScript.cardStagger * 6));
    await tester.scrollUntilVisible(find.text('Evening Reflection'), 200);
    await tester.tap(find.text('Evening Reflection'));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'Still here.');
    await tester.pump();

    final bool popped = await tester.binding.handlePopRoute();
    expect(popped, isTrue);
    await tester.pump();

    expect(find.text('Good evening, Avery.'), findsOneWidget);
    expect(find.text('Morning Reflection'), findsOneWidget);
    expect(find.text(EveningScript.stayed), findsNothing);
    expect(prefs.getString(DayLog.eveningDraftKey), contains('Still here'));

    await tester.scrollUntilVisible(find.text('Evening Reflection'), 200);
    await tester.tap(find.text('Evening Reflection'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'Still here.',
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the evening line is ready, and leaving early keeps the door', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await _named();
    addTearDown(container.dispose);

    await _pumpHome(tester, container, DateTime(2026, 10, 11, 21));
    await tester.pump(HomeScript.cardsDelay + (HomeScript.cardStagger * 6));
    await tester.scrollUntilVisible(find.text('Evening Reflection'), 200);
    await tester.tap(find.text('Evening Reflection'));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'I am here.');
    await tester.pump();
    await tester.tap(find.text(EveningScript.continueLabel));
    await tester.pump();
    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();

    expect(
      find.text(EveningScript.reply(stayed: 'I am here.', unfinished: '')),
      findsOneWidget,
    );

    final bool popped = await tester.binding.handlePopRoute();
    expect(popped, isTrue);
    await tester.pump();
    expect(find.text('Good evening, Avery.'), findsOneWidget);
    expect(find.text('Evening Reflection'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a finished day opens again after midnight, evening at 17:00', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final ProviderContainer container = await _named();
    addTearDown(container.dispose);
    DateTime now = DateTime(2026, 10, 11, 9);

    Future<void> show() {
      return tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            scrollBehavior: AppTheme.scrollBehavior,
            home: Scaffold(body: HomeDay(now: () => now)),
          ),
        ),
      );
    }

    await show();
    await tester.scrollUntilVisible(find.text('Morning Reflection'), 200);
    await tester.tap(find.text('Morning Reflection'));
    await tester.pump();
    await tester.tap(find.text(MorningScript.skip));
    await tester.pump();
    await tester.tap(find.text(MorningScript.skip));
    await tester.pump();
    await tester.tap(find.text(MorningScript.finish));
    await tester.pump();
    expect(find.text('Morning Reflection'), findsOneWidget);

    now = DateTime(2026, 10, 11, 21);
    await show();
    await tester.scrollUntilVisible(find.text('Evening Reflection'), 200);
    await tester.tap(find.text('Evening Reflection'));
    await tester.pump();
    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();
    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();
    await tester.tap(find.text(EveningScript.leave));
    await tester.pump();
    expect(find.text('Evening Reflection'), findsNothing);
    expect(find.text('Morning Reflection'), findsOneWidget);

    now = DateTime(2026, 10, 12, 9);
    await tester.pump(const Duration(hours: 15));
    await tester.pump();
    expect(find.text('Morning Reflection'), findsOneWidget);
    expect(find.text('Evening Reflection'), findsNothing);

    now = DateTime(2026, 10, 12, 17);
    await show();
    await tester.scrollUntilVisible(find.text('Evening Reflection'), 200);
    expect(find.text('Morning Reflection'), findsOneWidget);
    expect(find.text('Evening Reflection'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the door returns the next morning without closing the app', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final ProviderContainer container = await _named();
    addTearDown(container.dispose);
    DateTime now = DateTime(2026, 10, 11, 9);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          scrollBehavior: AppTheme.scrollBehavior,
          home: Scaffold(body: HomeDay(now: () => now)),
        ),
      ),
    );
    await tester.tap(find.text('Calm'));
    await tester.pump();
    await tester.tap(find.text(HomeScript.skip));
    await tester.pump();
    expect(find.text(HomeScript.response(Arrival.calm)), findsOneWidget);
    await tester.tap(find.text('Morning Reflection'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Enough for today.');
    await tester.pump();
    await tester.tap(find.text(MorningScript.continueLabel));
    await tester.pump();
    await tester.tap(find.text(MorningScript.skip));
    await tester.pump();
    await tester.tap(find.text(MorningScript.finish));
    await tester.pump();
    expect(find.text(HomeScript.response(Arrival.calm)), findsNothing);
    expect(find.text('Enough for today.'), findsNothing);
    expect(find.text('Morning Reflection'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text(HomeScript.response(Arrival.calm)), findsNothing);
    expect(find.text('Morning Reflection'), findsOneWidget);

    final Duration untilTomorrow = DateTime(
      now.year,
      now.month,
      now.day + 1,
    ).difference(now);
    now = DateTime(2026, 10, 12, 9);
    await tester.pump(untilTomorrow);
    await tester.pump();
    expect(find.text(HomeScript.response(Arrival.calm)), findsNothing);
    expect(find.text('Enough for today.'), findsNothing);
    expect(find.text('Morning Reflection'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a small morning can find the door after arriving', (
    WidgetTester tester,
  ) async {
    await _loadFonts();
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final SharedPreferences prefs = await openMemory(<String, Object>{
      'completed': true,
      'mayRemember': true,
      'name': 'Avery',
      'whatMatters': 'Peace',
      'currentLoop': 'Work',
      'homeSeen': true,
    });
    final ProviderContainer container = ProviderContainer(
      overrides: [
        ...memoryScope(prefs),
        clockProvider.overrideWithValue(() => DateTime(2026, 10, 11, 9)),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const InnerloomApp(),
      ),
    );

    expect(_onScreen(tester, 'Good morning, Avery.'), isTrue);
    expect(_onScreen(tester, 'Calm'), isTrue);

    await tester.tap(find.text('Calm'));
    await tester.pump();
    await tester.tap(find.text(HomeScript.skip));
    await tester.pump();

    expect(_onScreen(tester, HomeScript.response(Arrival.calm)), isTrue);
    expect(_onScreen(tester, 'Morning Reflection'), isTrue);
    final Rect reply = tester.getRect(
      find.text(HomeScript.response(Arrival.calm)),
    );
    final Rect door = tester.getRect(find.text('Morning Reflection'));
    expect(reply.bottom, lessThanOrEqualTo(door.top));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Finish'));
    await tester.pump();
    expect(find.text('Saved.'), findsWidgets);
    expect(container.read(routerProvider).canPop(), isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

bool _onScreen(WidgetTester tester, String text) {
  final Rect rect = tester.getRect(find.text(text));
  final Size view = tester.view.physicalSize / tester.view.devicePixelRatio;
  return rect.top >= 24 && rect.bottom <= view.height - 48;
}

Future<void> _loadFonts() async {
  final FontLoader fraunces = FontLoader('Fraunces')
    ..addFont(rootBundle.load('assets/fonts/Fraunces.ttf'));
  final FontLoader nunito = FontLoader('NunitoSans')
    ..addFont(rootBundle.load('assets/fonts/NunitoSans.ttf'));
  await fraunces.load();
  await nunito.load();
}

Future<ProviderContainer> _named() async {
  final ProviderContainer container = ProviderContainer(
    overrides: memoryScope(await openMemory()),
  );
  final OnboardingController controller = container.read(
    onboardingProvider.notifier,
  );
  controller.advance();
  controller.advance();
  controller.submitName('Avery');
  return container;
}

Future<void> _pumpHome(
  WidgetTester tester,
  ProviderContainer container,
  DateTime now,
) async {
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
