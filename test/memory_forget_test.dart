import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_break/features/chat/chat_log.dart';
import 'package:loop_break/features/chat/chat_screen.dart';
import 'package:loop_break/features/chat/chat_source.dart';
import 'package:loop_break/features/memory/memory_confirmation.dart';
import 'package:loop_break/features/memory/memory_edit.dart';
import 'package:loop_break/features/memory/memory_forget.dart';
import 'package:loop_break/features/memory/memory_proposal.dart';
import 'package:loop_break/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'setting aside and forgetting change what a later reply may use',
    () async {
      final SharedPreferences prefs = await openMemory();
      final ConfirmedMemories store = ConfirmedMemories(prefs);
      final ConfirmedMemory? kept = await store.keep('my sister matters.');

      expect(store.forLaterReflection(), hasLength(1));
      await store.setAside(kept!.id);
      expect(store.read().single.text, 'my sister matters.');
      expect(store.forLaterReflection(), isEmpty);

      final ConfirmedMemory? again = await store.keep('my sister matters.');
      expect(again?.id, kept.id);
      expect(store.forLaterReflection(), hasLength(1));

      await store.forget(kept.id);
      expect(store.read(), isEmpty);
      expect(store.forLaterReflection(), isEmpty);
      expect(prefs.getString(ConfirmedMemories.key), isNull);
    },
  );

  testWidgets('forget that waits for the control, then removes the sentence', (
    WidgetTester tester,
  ) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'I hear that.',
    });
    final SharedPreferences prefs = await _prepare(tester);
    await ConfirmedMemories(prefs).keep('my sister matters.');

    await _openChat(tester, prefs, source);
    await tester.enterText(find.byType(EditableText), 'Forget that.');
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();

    expect(source.calls, 1);
    expect(find.text(MemoryForget.forget), findsOneWidget);
    expect(find.text('my sister matters.'), findsOneWidget);
    expect(find.text('I hear that.'), findsNothing);
    expect(ConfirmedMemories(prefs).forLaterReflection(), hasLength(1));

    await tester.tap(find.text(MemoryForget.forget));
    await tester.pump();
    await tester.pump();

    expect(ConfirmedMemories(prefs).read(), isEmpty);
    expect(prefs.getString(ConfirmedMemories.key), isNull);
    expect(find.text('I hear that.'), findsOneWidget);
    expect(find.text('Forgotten'), findsNothing);
    expect(ChatLog(prefs).read().first.text, 'Forget that.');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'set this aside keeps the sentence visible and out of later use',
    (WidgetTester tester) async {
      final _Scripted source = _Scripted(<String, Object>{
        'paragraph': 'I hear that.',
      });
      final SharedPreferences prefs = await _prepare(tester);
      await ConfirmedMemories(prefs).keep('my sister matters.');

      await _openChat(tester, prefs, source);
      await tester.enterText(find.byType(EditableText), 'Forget that.');
      await tester.tap(find.text('Send'));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text(MemoryForget.aside));
      await tester.pump();
      await tester.pump();

      expect(ConfirmedMemories(prefs).read().single.text, 'my sister matters.');
      expect(ConfirmedMemories(prefs).forLaterReflection(), isEmpty);
      expect(find.text('Forgotten'), findsNothing);

      await tester.tap(find.text(MemoryEdit.place));
      await tester.pump();
      expect(find.text('my sister matters.'), findsOneWidget);
      expect(find.text(MemoryForget.asideMark), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('not now leaves the sentence available', (
    WidgetTester tester,
  ) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'I hear that.',
    });
    final SharedPreferences prefs = await _prepare(tester);
    await ConfirmedMemories(prefs).keep('my sister matters.');

    await _openChat(tester, prefs, source);
    await tester.enterText(find.byType(EditableText), 'Forget that.');
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text(MemoryProposal.notNow));
    await tester.pump();

    expect(ConfirmedMemories(prefs).forLaterReflection(), hasLength(1));
    expect(find.text('I hear that.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('several sentences are not chosen for them', (
    WidgetTester tester,
  ) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'I hear that.',
    });
    final SharedPreferences prefs = await _prepare(tester);
    await ConfirmedMemories(prefs).keep('my sister matters.');
    await ConfirmedMemories(prefs).keep('the garden matters.');

    await _openChat(tester, prefs, source);
    await tester.enterText(find.byType(EditableText), 'Forget that.');
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();

    expect(find.text(MemoryForget.forget), findsNothing);
    expect(find.text('I hear that.'), findsOneWidget);
    expect(ConfirmedMemories(prefs).forLaterReflection(), hasLength(2));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a correction and a forgetting are not guessed apart', (
    WidgetTester tester,
  ) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'I hear that.',
    });
    final SharedPreferences prefs = await _prepare(tester);
    await ConfirmedMemories(prefs).keep('my sister matters.');

    await _openChat(tester, prefs, source);
    await tester.enterText(
      find.byType(EditableText),
      "That isn't what I meant. Forget that.",
    );
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();

    expect(find.text(MemoryEdit.instead), findsNothing);
    expect(find.text(MemoryForget.forget), findsNothing);
    expect(find.text('I hear that.'), findsOneWidget);
    expect(ConfirmedMemories(prefs).read().single.text, 'my sister matters.');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  test(
    'a set-aside sentence is visible and unavailable to retrieval',
    () async {
      final SharedPreferences prefs = await openMemory();
      final ConfirmedMemories store = ConfirmedMemories(prefs);
      final ConfirmedMemory? kept = await store.keep('my sister matters.');

      await store.setAside(kept!.id);

      expect(store.read().single.text, 'my sister matters.');
      expect(store.forLaterReflection(), isEmpty);
      expect(
        prefs.getString(ConfirmedMemories.key),
        contains('my sister matters.'),
      );
    },
  );

  testWidgets('a forgotten sentence is gone after the app starts again', (
    WidgetTester tester,
  ) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'I hear that.',
    });
    final SharedPreferences prefs = await _prepare(tester);
    await ConfirmedMemories(prefs).keep('my sister matters.');

    await _openChat(tester, prefs, source);
    await tester.enterText(find.byType(EditableText), 'Forget that.');
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text(MemoryForget.forget));
    await tester.pump();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(ConfirmedMemories(prefs).read(), isEmpty);
    expect(ConfirmedMemories(prefs).forLaterReflection(), isEmpty);
    expect(prefs.getString(ConfirmedMemories.key), isNull);

    await _openChat(
      tester,
      prefs,
      _Scripted(<String, Object>{'paragraph': 'I hear that.'}),
    );
    expect(find.text(MemoryEdit.place), findsNothing);
    expect(find.text('my sister matters.'), findsNothing);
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
