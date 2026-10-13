import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_break/features/chat/chat_log.dart';
import 'package:loop_break/features/chat/chat_screen.dart';
import 'package:loop_break/features/chat/chat_source.dart';
import 'package:loop_break/features/memory/memory_confirmation.dart';
import 'package:loop_break/features/memory/memory_edit.dart';
import 'package:loop_break/features/memory/memory_proposal.dart';
import 'package:loop_break/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a correction replaces the words and leaves the rest alone', () async {
    final SharedPreferences prefs = await openMemory();
    final ConfirmedMemories store = ConfirmedMemories(prefs);
    final ConfirmedMemory? kept = await store.keep('my sister matters.');
    final ConfirmedMemory? other = await store.keep('the garden matters.');

    expect(
      MemoryEdit.correction(text: 'The day was long.', lines: store.read()),
      isNull,
    );
    expect(
      MemoryEdit.correction(
        text: "That isn't what I meant.",
        lines: <ConfirmedMemory>[kept!],
      ),
      kept,
    );
    expect(
      MemoryEdit.correction(
        text: "That isn't what I meant.",
        lines: store.read(),
      ),
      isNull,
    );
    expect(
      MemoryEdit.correction(
        text: "That isn't what I meant. my sister matters.",
        lines: store.read(),
      )?.id,
      kept.id,
    );

    final ConfirmedMemory? revised = await store.revise(
      kept.id,
      'my brother matters.',
    );

    expect(revised?.id, kept.id);
    expect(store.read().map((ConfirmedMemory line) => line.text), <String>[
      'my brother matters.',
      'the garden matters.',
    ]);
    expect(prefs.getString(ChatLog.key), isNull);
    expect(await store.revise(kept.id, '   '), isNull);
    expect(await store.revise('missing', 'another line'), isNull);
    expect(
      store
          .read()
          .singleWhere((ConfirmedMemory line) => line.id == other!.id)
          .text,
      'the garden matters.',
    );
  });

  testWidgets('saying the line is wrong replaces only that sentence', (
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
      "That isn't what I meant.",
    );
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();

    expect(source.calls, 1);
    expect(find.text(MemoryEdit.kept), findsOneWidget);
    expect(find.text('my sister matters.'), findsOneWidget);
    expect(find.text('I hear that.'), findsNothing);
    expect(find.text(MemoryConfirmation.promise), findsNothing);

    await tester.enterText(find.byType(EditableText), 'my brother matters.');
    await tester.pump();
    expect(find.text('my brother matters.'), findsOneWidget);
    await tester.tap(find.text(MemoryEdit.instead));
    await tester.pump();
    await tester.pump();

    expect(ConfirmedMemories(prefs).read().single.text, 'my brother matters.');
    expect(find.text('I hear that.'), findsOneWidget);
    expect(find.text(MemoryConfirmation.promise), findsNothing);
    expect(find.text('Updated'), findsNothing);
    expect(ChatLog(prefs).read().first.text, "That isn't what I meant.");
    expect(ChatLog(prefs).read().last.text, 'I hear that.');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('not now leaves the confirmed sentence as it was', (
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
      "That isn't what I meant.",
    );
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text(MemoryProposal.notNow));
    await tester.pump();

    expect(ConfirmedMemories(prefs).read().single.text, 'my sister matters.');
    expect(find.text('I hear that.'), findsOneWidget);
    expect(find.text(MemoryEdit.kept), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('several sentences are not guessed', (WidgetTester tester) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'I hear that.',
    });
    final SharedPreferences prefs = await _prepare(tester);
    final ConfirmedMemories store = ConfirmedMemories(prefs);
    await store.keep('my sister matters.');
    await store.keep('the garden matters.');

    await _openChat(tester, prefs, source);
    await tester.enterText(
      find.byType(EditableText),
      "That isn't what I meant.",
    );
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();

    expect(find.text(MemoryEdit.kept), findsNothing);
    expect(find.text('I hear that.'), findsOneWidget);
    expect(store.read(), hasLength(2));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a rejected reply does not open a correction', (
    WidgetTester tester,
  ) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'I know why you feel this.',
    });
    final SharedPreferences prefs = await _prepare(tester);
    await ConfirmedMemories(prefs).keep('my sister matters.');

    await _openChat(tester, prefs, source);
    await tester.enterText(
      find.byType(EditableText),
      "That isn't what I meant.",
    );
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();

    expect(find.text(MemoryEdit.kept), findsNothing);
    expect(ConfirmedMemories(prefs).read().single.text, 'my sister matters.');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a new proposal stays a proposal', (WidgetTester tester) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'I hear that.',
    });
    final SharedPreferences prefs = await _prepare(tester);
    await ConfirmedMemories(prefs).keep('my sister matters.');

    await _openChat(tester, prefs, source);
    await tester.enterText(
      find.byType(EditableText),
      "Please remember that the garden matters. That isn't what I meant.",
    );
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();

    expect(find.text(MemoryProposal.onlyThis), findsOneWidget);
    expect(
      find.text("the garden matters. That isn't what I meant."),
      findsOneWidget,
    );
    expect(find.text(MemoryEdit.kept), findsNothing);
    expect(ConfirmedMemories(prefs).read().single.text, 'my sister matters.');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'what was kept can change one sentence and leaves the chat as it was',
    (WidgetTester tester) async {
      final _Scripted source = _Scripted(<String, Object>{
        'paragraph': 'I hear that.',
      });
      final SharedPreferences prefs = await _prepare(tester);
      await ConfirmedMemories(prefs).keep('my sister matters.');
      await ConfirmedMemories(prefs).keep('the garden matters.');

      await _openChat(tester, prefs, source);
      await tester.tap(find.text(MemoryEdit.place));
      await tester.pump();

      expect(find.text('my sister matters.'), findsOneWidget);
      expect(find.text('the garden matters.'), findsOneWidget);
      await tester.tap(find.text('my sister matters.'));
      await tester.pump();
      expect(find.text(MemoryEdit.kept), findsOneWidget);

      await tester.tap(find.text(MemoryProposal.notNow));
      await tester.pump();
      expect(ConfirmedMemories(prefs).read(), hasLength(2));
      expect(source.calls, 0);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test('only the edited sentence remains for a later retrieval', () async {
    final SharedPreferences prefs = await openMemory();
    final ConfirmedMemories store = ConfirmedMemories(prefs);
    final ConfirmedMemory? kept = await store.keep('my sister matters.');

    await store.revise(kept!.id, 'my brother matters.');

    expect(store.read(), hasLength(1));
    expect(store.read().single.id, kept.id);
    expect(store.read().single.text, 'my brother matters.');
    final String raw = prefs.getString(ConfirmedMemories.key)!;
    expect(raw, contains('my brother matters.'));
    expect(raw, isNot(contains('my sister')));
  });

  testWidgets('editing and a later proposal do not make a second memory', (
    WidgetTester tester,
  ) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'I hear that.',
    });
    final SharedPreferences prefs = await _prepare(tester);
    final ConfirmedMemory? kept = await ConfirmedMemories(prefs)
        .keep('my sister matters.');

    await _openChat(tester, prefs, source);
    await tester.enterText(
      find.byType(EditableText),
      "That isn't what I meant.",
    );
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();
    await tester.enterText(find.byType(EditableText), 'my brother matters.');
    await tester.pump();
    await tester.tap(find.text(MemoryEdit.instead));
    await tester.pump();
    await tester.pump();

    await tester.enterText(
      find.byType(EditableText),
      'Please remember that my brother matters.',
    );
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();
    expect(find.text(MemoryProposal.onlyThis), findsOneWidget);
    await tester.tap(find.text(MemoryConfirmation.keep));
    await tester.pump();
    await tester.pump();

    await tester.enterText(find.byType(EditableText), 'The evening was quiet.');
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.pump();

    final List<ConfirmedMemory> lines = ConfirmedMemories(prefs).read();
    expect(lines, hasLength(1));
    expect(lines.single.id, kept!.id);
    expect(lines.single.text, 'my brother matters.');
    expect(
      prefs.getString(ConfirmedMemories.key),
      isNot(contains('my sister')),
    );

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
