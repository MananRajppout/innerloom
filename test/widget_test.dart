import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_break/app.dart';
import 'package:loop_break/core/persistence/local_memory.dart';
import 'package:loop_break/features/future_self/widgets/future_self_orb.dart';
import 'package:loop_break/features/onboarding/models/onboarding_answers.dart';
import 'package:loop_break/features/onboarding/providers/onboarding_controller.dart';
import 'package:loop_break/features/onboarding/widgets/chip_selector.dart';
import 'package:loop_break/routing/app_router.dart';
import 'package:loop_break/theme/app_colors.dart';
import 'package:loop_break/theme/app_durations.dart';
import 'package:loop_break/theme/app_theme.dart';

import 'support/legacy_arrival.dart';
import 'support/memory_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settlePage(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(AppDurations.fade);
    await tester.pump(AppDurations.fade);
  }

  Future<void> skipSpeech(WidgetTester tester) async {
    await settlePage(tester);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump(AppDurations.fade);
    await tester.pump();
  }

  testWidgets('arrival waits, then offers Begin', (WidgetTester tester) async {
    await pumpInnerloom(tester);

    expect(find.text('Future Self'), findsOneWidget);
    expect(find.text("I'm here."), findsOneWidget);
    expect(find.text('Innerloom'), findsNothing);
    expect(find.text('Loop Break'), findsNothing);
    expect(find.text('Begin').hitTestable(), findsNothing);
    expect(find.byType(FutureSelfOrb), findsOneWidget);

    final BuildContext context = tester.element(find.text("I'm here."));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(Theme.of(context).scaffoldBackgroundColor, AppColors.background);

    await tester.pump(AppDurations.reveal);
    await tester.pump(AppDurations.fade);

    expect(find.text('Begin').hitTestable(), findsOneWidget);
    expect(find.byType(FutureSelfOrb), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reduced motion shows Begin immediately', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await pumpInnerloom(tester);
    await tester.pump();

    expect(find.text('Begin').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('onboarding stores a name, a loop, and a refusal to remember', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(await openMemory()),
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const LegacyArrivalHost(),
      ),
    );

    await tester.pump(AppDurations.reveal);
    await tester.pump(AppDurations.fade);
    await tester.tap(find.text('Begin').hitTestable());
    await skipSpeech(tester);

    expect(find.text("I'm here to walk beside you."), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await settlePage(tester);

    expect(find.text('What should I call you?'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('What should I call you?'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  Avery  ');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settlePage(tester);

    expect(find.text('What matters most to you right now?'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('What matters most to you right now?'), findsOneWidget);

    await tester.tap(find.text('Peace'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await settlePage(tester);

    expect(find.text('What keeps pulling you back?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'The long evenings');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await skipSpeech(tester);

    expect(
      find.text("So you don't have to carry everything alone."),
      findsOneWidget,
    );
    await tester.tap(find.text('Continue'));
    await skipSpeech(tester);

    expect(find.text('Not yet'), findsOneWidget);
    expect(find.text('Yes'), findsOneWidget);
    await tester.tap(find.text('Not yet'));
    await skipSpeech(tester);

    expect(find.text("I'll remember today."), findsNothing);
    expect(find.text("I won't keep it."), findsOneWidget);
    await tester.tap(find.text('Begin Today').hitTestable());
    await settlePage(tester);

    expect(find.textContaining('Avery'), findsOneWidget);
    expect(
      find.text("You don't have to solve everything today."),
      findsOneWidget,
    );
    expect(find.text('Today'), findsNothing);

    final OnboardingAnswers answers = container.read(onboardingProvider);
    expect(answers.name, 'Avery');
    expect(answers.whatMatters, 'Peace');
    expect(answers.currentLoop, 'The long evenings');
    expect(answers.mayRemember, isFalse);
    expect(answers.completed, isTrue);
    expect(find.byType(FutureSelfOrb), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('system back returns to the previous step', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpInnerloom(tester);
    await tester.pump(AppDurations.reveal);
    await tester.pump(AppDurations.fade);
    await tester.tap(find.text('Begin').hitTestable());
    await settlePage(tester);
    expect(find.text('Hi.'), findsOneWidget);

    final bool popped = await tester.binding.handlePopRoute();
    expect(popped, isTrue);
    await settlePage(tester);

    expect(find.text("I'm here."), findsOneWidget);
    expect(find.text('Hi.'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an outgoing page does not take taps', (
    WidgetTester tester,
  ) async {
    await pumpInnerloom(tester);
    await tester.pump(AppDurations.reveal);
    await tester.pump(AppDurations.fade);
    await tester.tap(find.text('Begin').hitTestable());
    await tester.pump();

    expect(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is IgnorePointer &&
            widget.ignoring &&
            widget.child is FadeTransition,
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('memory is promised only after permission', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(await openMemory()),
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const LegacyArrivalHost(),
      ),
    );

    final OnboardingController controller = container.read(
      onboardingProvider.notifier,
    );
    controller.advance();
    controller.advance();
    controller.submitName('Avery');
    controller.submitWhatMatters('Peace');
    controller.submitCurrentLoop('Work');
    controller.advance();
    controller.chooseMemory(true);
    await tester.pump();
    await tester.pump();

    expect(container.read(onboardingProvider).mayRemember, isTrue);
    expect(find.text("I'll remember today."), findsOneWidget);
    expect(find.text("I won't keep it."), findsNothing);
    expect(container.read(onboardingProvider).mayRemember, isTrue);

    controller.chooseMemory(false);
    expect(container.read(onboardingProvider).mayRemember, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a chip and custom words stay one answer', (
    WidgetTester tester,
  ) async {
    String answer = '';
    String? submitted;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: ChipSelector(
            options: const <String>['Peace', 'Family'],
            hint: 'Or in your own words',
            onChanged: (String value) => answer = value,
            onSubmitted: (String value) => submitted = value,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Peace'));
    await tester.pump();
    expect(answer, 'Peace');

    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(answer, 'Peace');

    await tester.enterText(find.byType(TextField), 'The long evenings');
    await tester.pump();
    expect(answer, 'The long evenings');

    await tester.tap(find.text('Peace'));
    await tester.pump();
    expect(answer, 'Peace');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );

    await tester.enterText(find.byType(TextField), 'Evenings');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(submitted, 'Evenings');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a heard introduction does not type again', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpInnerloom(tester);
    await tester.pump(AppDurations.reveal);
    await tester.pump(AppDurations.fade);
    await tester.tap(find.text('Begin').hitTestable());
    await skipSpeech(tester);
    await tester.tap(find.text('Continue').hitTestable());
    await settlePage(tester);

    final bool popped = await tester.binding.handlePopRoute();
    expect(popped, isTrue);
    await settlePage(tester);

    expect(find.text("I'm here to walk beside you."), findsOneWidget);
    expect(find.text('Continue').hitTestable(), findsOneWidget);
    expect(find.text('Skip').hitTestable(), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('home stays closed until arrival is finished', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(await openMemory()),
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const InnerloomApp(),
      ),
    );
    container.read(routerProvider).go('/home');
    await tester.pump();
    await tester.pump();

    expect(find.text('Innerloom'), findsOneWidget);
    expect(find.text('Today'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a small phone lays the arrival out without overflow', (
    WidgetTester tester,
  ) async {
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

    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(await openMemory()),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const InnerloomApp(),
      ),
    );

    final OnboardingController controller = container.read(
      onboardingProvider.notifier,
    );
    controller.advance();
    await tester.pump();
    expect(tester.takeException(), isNull);

    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    controller.advance();
    controller.submitName('Avery');
    await tester.pump();
    expect(tester.takeException(), isNull);
    tester.view.resetViewInsets();
    await tester.pump();

    controller.submitWhatMatters('Peace');
    await tester.pump();
    expect(tester.takeException(), isNull);

    controller.submitCurrentLoop('Overthinking');
    await tester.pump();
    expect(tester.takeException(), isNull);

    controller.advance();
    await tester.pump();
    expect(tester.takeException(), isNull);

    controller.chooseMemory(false);
    await tester.pump();
    expect(tester.takeException(), isNull);

    final bool began = await controller.beginToday();
    expect(began, isTrue);
    container.read(routerProvider).go('/home');
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('How are you arriving today?'), findsOneWidget);
    expect(find.text('Not Sure'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('words being typed stay on screen', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);

    await pumpInnerloom(tester);
    await tester.pump(AppDurations.reveal);
    await tester.pump(AppDurations.fade);
    await tester.tap(find.text('Begin').hitTestable());
    await settlePage(tester);

    const String marker = 'version of you';
    for (
      int i = 0;
      i < 400 && find.textContaining(marker).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.textContaining(marker), findsWidgets);
    final Rect typed = tester.getRect(find.textContaining(marker).first);
    expect(typed.bottom, lessThanOrEqualTo(640));
    expect(typed.top, lessThan(640));
    expect(typed.bottom, greaterThan(0));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a failed save stays on arrival and says so', (
    WidgetTester tester,
  ) async {
    final prefs = await openMemory();
    final ProviderContainer container = ProviderContainer(
      overrides: [
        ...memoryScope(prefs),
        localMemoryProvider.overrideWithValue(_UnsavedMemory(prefs)),
      ],
    );
    addTearDown(container.dispose);
    final OnboardingController controller = container.read(
      onboardingProvider.notifier,
    );
    controller.advance();
    controller.advance();
    controller.submitName('Avery');
    controller.submitWhatMatters('Peace');
    controller.submitCurrentLoop('The long evenings');
    controller.advance();
    controller.chooseMemory(true);
    controller.hear(OnboardingStep.complete);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const LegacyArrivalHost(),
      ),
    );
    await tester.pump();

    expect(
      find.text("Couldn't save your progress. Please try again."),
      findsNothing,
    );
    await tester.tap(find.text('Begin Today'));
    await tester.pump();

    expect(
      find.text("Couldn't save your progress. Please try again."),
      findsOneWidget,
    );
    expect(find.text("I'll remember today."), findsOneWidget);
    expect(find.text('How are you arriving today?'), findsNothing);
    final OnboardingAnswers answers = container.read(onboardingProvider);
    expect(answers.name, 'Avery');
    expect(answers.whatMatters, 'Peace');
    expect(answers.currentLoop, 'The long evenings');
    expect(answers.completed, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _UnsavedMemory extends LocalMemory {
  _UnsavedMemory(super.prefs);

  @override
  Future<void> remember(OnboardingAnswers answers) {
    throw StateError('disk');
  }
}

Future<void> pumpInnerloom(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: memoryScope(await openMemory()),
      child: const LegacyArrivalHost(),
    ),
  );
}
