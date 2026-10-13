import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_break/features/chat/chat_log.dart';
import 'package:loop_break/features/chat/chat_screen.dart';
import 'package:loop_break/features/chat/chat_source.dart';
import 'package:loop_break/features/day/day_log.dart';
import 'package:loop_break/features/evening/evening_screen.dart';
import 'package:loop_break/features/evening/evening_script.dart';
import 'package:loop_break/features/join/account_store.dart';
import 'package:loop_break/features/memory/memory_proposal.dart';
import 'package:loop_break/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('most exchanges propose nothing', () {
    expect(MemoryProposal.consider('The walk home.'), isNull);
    expect(
      MemoryProposal.consider('I remember that the walk was long.'),
      isNull,
    );
    expect(MemoryProposal.consider('Remember that'), isNull);
    expect(MemoryProposal.consider(''), isNull);
  });

  test('an explicit ask proposes only their words', () {
    expect(
      MemoryProposal.consider('Please remember that my sister matters.'),
      'my sister matters.',
    );
    expect(
      MemoryProposal.consider('Keep this: patience with the morning.'),
      'patience with the morning.',
    );
  });

  test('no proposal is a success, and one offer is the maximum', () {
    expect(
      MemoryProposal.offer(text: 'The walk home.', alreadyOffered: false),
      isNull,
    );
    expect(
      MemoryProposal.offer(
        text: 'Please remember that my sister matters.',
        alreadyOffered: true,
      ),
      isNull,
    );
    expect(
      MemoryProposal.offer(
        text: 'Please remember that my sister matters.',
        alreadyOffered: false,
        declined: <String>['my sister matters'],
      ),
      isNull,
    );
    expect(
      MemoryProposal.sameWording('my sister matters.', 'My sister matters'),
      isTrue,
    );
  });

  test('a self-critical label and immediate danger are not proposed', () {
    expect(MemoryProposal.consider('Remember that I am a failure.'), isNull);
    expect(
      MemoryProposal.consider('Please remember that I want to end my life.'),
      isNull,
    );
  });

  testWidgets('not now leaves the evening saved and keeps no memory', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    var closed = 0;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: memoryScope(prefs),
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: EveningScreen(
              now: () => DateTime(2026, 10, 13, 21),
              onClose: () => closed++,
              onSaved: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.enterText(
      find.byType(EditableText),
      'Please remember that my sister matters.',
    );
    await tester.tap(find.text(EveningScript.continueLabel));
    await tester.pump();
    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();
    await tester.tap(find.text(EveningScript.leave));
    await tester.pump();

    expect(find.text(MemoryProposal.onlyThis), findsOneWidget);
    expect(find.text('my sister matters.'), findsOneWidget);
    expect(closed, 0);
    expect(prefs.getStringList(AccountStore.memoriesKey), isNull);

    await tester.tap(find.text(MemoryProposal.notNow));
    await tester.pump();

    expect(closed, 1);
    expect(DayLog(prefs, null).entries(), hasLength(1));
    expect(prefs.getStringList(AccountStore.memoriesKey), isNull);
    expect(
      prefs.getStringList(DeclinedProposals.key),
      contains('my sister matters'),
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the same wording is not proposed again', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    await prefs.setStringList(DeclinedProposals.key, <String>[
      'my sister matters',
    ]);
    var closed = 0;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: memoryScope(prefs),
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: EveningScreen(
              now: () => DateTime(2026, 10, 13, 21),
              onClose: () => closed++,
              onSaved: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.enterText(
      find.byType(EditableText),
      'Please remember that my sister matters.',
    );
    await tester.tap(find.text(EveningScript.continueLabel));
    await tester.pump();
    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();
    await tester.tap(find.text(EveningScript.leave));
    await tester.pump();

    expect(find.text(MemoryProposal.onlyThis), findsNothing);
    expect(closed, 1);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a chat ask is not a reply and is not kept', (
    WidgetTester tester,
  ) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'I hear that.',
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final SharedPreferences prefs = await openMemory();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...memoryScope(prefs),
          chatSourceProvider.overrideWithValue(source),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: ChatScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.enterText(
      find.byType(EditableText),
      'Please remember that my sister matters.',
    );
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();

    expect(source.calls, 1);
    expect(ChatLog(prefs).read().last.text, 'I hear that.');
    expect(find.text(MemoryProposal.onlyThis), findsOneWidget);
    expect(find.text('I hear that.'), findsNothing);
    expect(prefs.getStringList(AccountStore.memoriesKey), isNull);

    await tester.tap(find.text(MemoryProposal.notNow));
    await tester.pump();

    expect(find.text('I hear that.'), findsOneWidget);
    expect(source.calls, 1);
    expect(
      prefs.getStringList(DeclinedProposals.key),
      contains('my sister matters'),
    );

    await tester.enterText(
      find.byType(EditableText),
      'Please remember that the garden matters.',
    );
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();

    expect(source.calls, 2);
    expect(find.text(MemoryProposal.onlyThis), findsNothing);
    expect(find.text('I hear that.'), findsNWidgets(2));
    expect(prefs.getStringList(AccountStore.memoriesKey), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _Scripted implements ChatSource {
  _Scripted(this.body);

  final Object? body;
  int calls = 0;

  @override
  bool get configured => true;

  @override
  Future<Object?> reply(ChatRequest request) async {
    calls++;
    return body;
  }
}
