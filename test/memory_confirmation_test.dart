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
import 'package:loop_break/features/memory/memory_confirmation.dart';
import 'package:loop_break/features/memory/memory_proposal.dart';
import 'package:loop_break/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a confirmed line is only that sentence, and taking it back leaves nothing', () async {
    final SharedPreferences prefs = await openMemory();
    final ConfirmedMemories store = ConfirmedMemories(prefs);
    const String conversation =
        'The walk was long. Please remember that my sister matters. I am tired.';

    final ConfirmedMemory? kept = await store.keep('my sister matters.');

    expect(kept, isNotNull);
    expect(store.read(), hasLength(1));
    expect(store.read().single.text, 'my sister matters.');
    expect(
      prefs.getString(ConfirmedMemories.key),
      isNot(contains(conversation)),
    );
    expect(prefs.getStringList(AccountStore.memoriesKey), isNull);

    await store.withdraw(kept!.id);

    expect(store.read(), isEmpty);
    expect(prefs.getString(ConfirmedMemories.key), isNull);
  });

  testWidgets(
    'keep returns to the chat, and actually no leaves nothing to retrieve',
    (WidgetTester tester) async {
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
        'The day was long. Please remember that my sister matters.',
      );
      await tester.tap(find.text('Send'));
      await tester.pump();
      await tester.pump();

      expect(source.calls, 1);
      expect(find.text(MemoryProposal.onlyThis), findsOneWidget);
      expect(find.text(MemoryConfirmation.keep), findsOneWidget);
      expect(find.text('I hear that.'), findsNothing);
      expect(find.text(MemoryConfirmation.promise), findsNothing);

      await tester.tap(find.text(MemoryConfirmation.keep));
      await tester.pump();
      await tester.pump();

      expect(source.calls, 1);
      expect(find.text('I hear that.'), findsOneWidget);
      expect(find.text(MemoryConfirmation.promise), findsOneWidget);
      expect(find.text(MemoryConfirmation.release), findsOneWidget);
      expect(find.text('Saved'), findsNothing);
      expect(find.text('Memory added'), findsNothing);
      expect(find.text('Great'), findsNothing);
      final List<ConfirmedMemory> kept = ConfirmedMemories(prefs).read();
      expect(kept, hasLength(1));
      expect(kept.single.text, 'my sister matters.');
      expect(
        prefs.getString(ConfirmedMemories.key),
        isNot(contains('I hear that.')),
      );
      expect(
        prefs.getString(ConfirmedMemories.key),
        isNot(contains('The day was long')),
      );
      expect(prefs.getStringList(AccountStore.memoriesKey), isNull);
      expect(ChatLog(prefs).read(), hasLength(2));

      await tester.tap(find.text(MemoryConfirmation.release));
      await tester.pump();
      await tester.pump();

      expect(ConfirmedMemories(prefs).read(), isEmpty);
      expect(prefs.getString(ConfirmedMemories.key), isNull);
      expect(find.text(MemoryConfirmation.promise), findsNothing);
      expect(find.text('I hear that.'), findsOneWidget);
      expect(source.calls, 1);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('another message ends the undo and leaves the promise', (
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
    await tester.tap(find.text(MemoryConfirmation.keep));
    await tester.pump();
    await tester.pump();

    expect(ConfirmedMemories(prefs).read(), hasLength(1));

    await tester.enterText(find.byType(EditableText), 'The evening was quiet.');
    await tester.tap(find.text('Send'));
    await tester.pump();

    expect(find.text(MemoryConfirmation.release), findsNothing);
    expect(ConfirmedMemories(prefs).read().single.text, 'my sister matters.');
    expect(source.calls, 2);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a confirmed line is still there after the app starts again', (
    WidgetTester tester,
  ) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'I hear that.',
    });
    final SharedPreferences prefs = await _prepare(tester);

    await _openChat(tester, prefs, source);
    await _keepSister(tester);
    await tester.enterText(find.byType(EditableText), 'The evening was quiet.');
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();

    expect(find.text(MemoryConfirmation.release), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    final _Scripted restarted = _Scripted(<String, Object>{
      'paragraph': 'I hear that.',
    });
    await _openChat(tester, prefs, restarted);

    expect(ConfirmedMemories(prefs).read().single.text, 'my sister matters.');
    expect(find.text(MemoryConfirmation.promise), findsNothing);
    expect(find.text(MemoryConfirmation.release), findsNothing);
    expect(find.text('I hear that.'), findsNWidgets(2));
    expect(restarted.calls, 0);
    expect(ChatLog(prefs).read().first.text, isNot('my sister matters.'));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a confirmed line remains if the app stops during the undo', (
    WidgetTester tester,
  ) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'I hear that.',
    });
    final SharedPreferences prefs = await _prepare(tester);

    await _openChat(tester, prefs, source);
    await _keepSister(tester);

    expect(find.text(MemoryConfirmation.release), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(ConfirmedMemories(prefs).read().single.text, 'my sister matters.');

    await _openChat(
      tester,
      prefs,
      _Scripted(<String, Object>{'paragraph': 'I hear that.'}),
    );

    expect(ConfirmedMemories(prefs).read().single.text, 'my sister matters.');
    expect(find.text(MemoryConfirmation.release), findsNothing);
    expect(find.text(MemoryConfirmation.promise), findsNothing);
    expect(find.text('I hear that.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an evening keep can be taken back before leaving', (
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
    await tester.tap(find.text(MemoryConfirmation.keep));
    await tester.pump();
    await tester.pump();

    expect(closed, 0);
    expect(find.text(MemoryConfirmation.promise), findsOneWidget);
    expect(ConfirmedMemories(prefs).read().single.text, 'my sister matters.');
    expect(
      prefs.getString(ConfirmedMemories.key),
      isNot(contains('Please remember that')),
    );

    await tester.tap(find.text(MemoryConfirmation.release));
    await tester.pump();
    await tester.pump();

    expect(ConfirmedMemories(prefs).read(), isEmpty);
    expect(find.text(MemoryConfirmation.promise), findsNothing);

    await tester.tap(find.text(EveningScript.leave));
    await tester.pump();

    expect(closed, 1);
    expect(DayLog(prefs, null).entries(), hasLength(1));
    expect(prefs.getStringList(AccountStore.memoriesKey), isNull);
    expect(prefs.getString(ConfirmedMemories.key), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<SharedPreferences> _prepare(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  return openMemory();
}

Future<void> _openChat(
  WidgetTester tester,
  SharedPreferences prefs,
  ChatSource source,
) async {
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
}

Future<void> _keepSister(WidgetTester tester) async {
  await tester.enterText(
    find.byType(EditableText),
    'Please remember that my sister matters.',
  );
  await tester.tap(find.text('Send'));
  await tester.pump();
  await tester.pump();
  await tester.tap(find.text(MemoryConfirmation.keep));
  await tester.pump();
  await tester.pump();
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
