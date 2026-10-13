import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_break/app.dart';
import 'package:loop_break/features/join/account_store.dart';
import 'package:loop_break/features/join/join_controller.dart';
import 'package:loop_break/features/join/join_script.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a declined memory still joins, and the password is not stored',
    () async {
      final SharedPreferences prefs = await openMemory();
      final ProviderContainer container = ProviderContainer(
        overrides: memoryScope(prefs),
      );
      addTearDown(container.dispose);
      final JoinController join = container.read(joinProvider.notifier);

      join.begin();
      join.continueMeet();
      join.acceptAdult();
      join.acceptTerms();
      join.chooseMemory(false);
      await join.signUp('avery@example.com', 'long-enough');
      expect(container.read(joinProvider).step, JoinStep.verify);
      await join.confirmEmail();
      await join.skipName();
      await join.skipMatters();
      await join.skipQualities();

      expect(container.read(joinProvider).joined, isTrue);
      expect(prefs.getString(AccountStore.passwordKey), isNot('long-enough'));
      expect(prefs.getStringList(AccountStore.memoriesKey), isEmpty);
      expect(prefs.getString(AccountStore.policyKey), JoinScript.policyVersion);
      expect(prefs.getBool('completed'), isTrue);
    },
  );

  test('an account cannot be created twice, and home stays closed', () async {
    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(await openMemory()),
    );
    addTearDown(container.dispose);
    final JoinController join = container.read(joinProvider.notifier);
    join.chooseMemory(false);
    await join.signUp('avery@example.com', 'long-enough');
    await join.signUp('avery@example.com', 'long-enough');
    expect(container.read(joinProvider).failure, AccountFailure.duplicate);
    expect(container.read(joinProvider).joined, isFalse);
  });

  test('closing the app before a personal answer does not save it', () async {
    final SharedPreferences prefs = await openMemory();
    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(prefs),
    );
    addTearDown(container.dispose);
    final JoinController join = container.read(joinProvider.notifier);
    join.chooseMemory(true);
    await join.signUp('avery@example.com', 'long-enough');
    await join.confirmEmail();
    expect(prefs.getString(AccountStore.nameKey) ?? '', isEmpty);

    final ProviderContainer resumed = ProviderContainer(
      overrides: memoryScope(prefs),
    );
    addTearDown(resumed.dispose);
    expect(resumed.read(joinProvider).step, JoinStep.name);
    expect(resumed.read(joinProvider).joined, isFalse);
  });

  testWidgets('welcome offers begin and sign in, and reset stays reachable', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: memoryScope(await openMemory()),
        child: const InnerloomApp(),
      ),
    );
    expect(find.text(JoinScript.welcomeTitle), findsOneWidget);
    expect(find.text(JoinScript.begin), findsOneWidget);
    expect(find.text(JoinScript.signIn), findsOneWidget);
    expect(find.text('Emergency Reset'), findsOneWidget);

    await tester.tap(find.text(JoinScript.begin));
    await tester.pump();
    await tester.ensureVisible(find.text(JoinScript.continueLabel));
    await tester.pump();
    await tester.tap(find.text(JoinScript.continueLabel));
    await tester.pump();
    await tester.ensureVisible(find.text(JoinScript.adultNo));
    await tester.pump();
    await tester.tap(find.text(JoinScript.adultNo));
    await tester.pump();
    expect(find.text(JoinScript.adultClosed), findsOneWidget);
    expect(find.text('Emergency Reset'), findsOneWidget);
    expect(find.text('How are you arriving today?'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('not now can be taken back', () async {
    final SharedPreferences prefs = await openMemory();
    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(prefs),
    );
    addTearDown(container.dispose);
    final JoinController join = container.read(joinProvider.notifier);
    join.begin();
    join.continueMeet();
    join.acceptAdult();
    await join.declineTerms();
    expect(container.read(joinProvider).step, JoinStep.closed);
    expect(container.read(joinProvider).closedMessage, JoinScript.termsClosed);

    final ProviderContainer resumed = ProviderContainer(
      overrides: memoryScope(prefs),
    );
    addTearDown(resumed.dispose);
    expect(resumed.read(joinProvider).step, JoinStep.closed);
    expect(resumed.read(joinProvider).closedMessage, JoinScript.termsClosed);
    resumed.read(joinProvider.notifier).reopen();
    expect(resumed.read(joinProvider).step, JoinStep.terms);
  });

  test('a typed name survives back, and a password is not stored', () async {
    final SharedPreferences prefs = await openMemory();
    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(prefs),
    );
    addTearDown(container.dispose);
    final JoinController join = container.read(joinProvider.notifier);
    await join.chooseMemory(false);
    await join.editEmail('avery@example.com');
    join.editPassword('secret-password');
    await join.back();
    expect(container.read(joinProvider).step, JoinStep.memory);
    expect(container.read(joinProvider).email, 'avery@example.com');
    expect(container.read(joinProvider).password, 'secret-password');
    expect(
      prefs.getKeys().map((String key) => '${prefs.get(key)}').join('\n'),
      isNot(contains('secret-password')),
    );

    await join.signUp('avery@example.com', 'long-enough');
    await join.confirmEmail();
    await join.editName('My daughter');
    await join.back();
    expect(container.read(joinProvider).step, JoinStep.verify);
    expect(container.read(joinProvider).name, 'My daughter');

    final ProviderContainer resumed = ProviderContainer(
      overrides: memoryScope(prefs),
    );
    addTearDown(resumed.dispose);
    expect(resumed.read(joinProvider).name, 'My daughter');
    expect(resumed.read(joinProvider).password, isEmpty);
  });

  test('password problems are named separately from the email', () async {
    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(await openMemory()),
    );
    addTearDown(container.dispose);
    final JoinController join = container.read(joinProvider.notifier);

    await join.signUp('avery@example.com', '');
    expect(container.read(joinProvider).failure, AccountFailure.passwordEmpty);
    await join.signUp('avery@example.com', 'short');
    expect(container.read(joinProvider).failure, AccountFailure.passwordShort);
    await join.signUp('not-an-email', 'long-enough');
    expect(container.read(joinProvider).failure, AccountFailure.email);
  });

  testWidgets(
    'not now returns to the terms, and a name is still in the field',
    (WidgetTester tester) async {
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
      final JoinController join = container.read(joinProvider.notifier);
      join.begin();
      join.continueMeet();
      join.acceptAdult();
      join.declineTerms();
      await tester.pump();
      expect(find.text(JoinScript.termsClosed), findsOneWidget);
      expect(find.text(JoinScript.ready), findsOneWidget);
      await tester.ensureVisible(find.text(JoinScript.ready));
      await tester.pump();
      await tester.tap(find.text(JoinScript.ready));
      await tester.pump();
      expect(find.text(JoinScript.acceptTerms), findsOneWidget);

      join.chooseMemory(false);
      await join.signUp('avery@example.com', 'long-enough');
      await join.confirmEmail();
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'My daughter');
      await tester.pump();
      await tester.ensureVisible(find.text(JoinScript.back));
      await tester.pump();
      await tester.tap(find.text(JoinScript.back));
      await tester.pump();
      await tester.ensureVisible(find.text(JoinScript.markVerified));
      await tester.pump();
      await tester.tap(find.text(JoinScript.markVerified));
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        'My daughter',
      );

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
