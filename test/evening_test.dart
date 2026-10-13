import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_break/features/day/day_log.dart';
import 'package:loop_break/features/evening/evening_screen.dart';
import 'package:loop_break/features/evening/evening_script.dart';
import 'package:loop_break/features/evening/evening_source.dart';
import 'package:loop_break/features/home/home_script.dart';
import 'package:loop_break/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the phone sends the evening answers and no prompt', () {
    final Map<String, Object> json = const EveningRequest(
      stayed: 'A quiet talk',
      unfinished: '',
    ).toJson();
    expect(json['feature'], 'evening');
    expect(json.containsKey('prompt'), isFalse);
  });

  test('finishing twice keeps one evening', () async {
    final SharedPreferences prefs = await openMemory();
    final DayLog log = DayLog(prefs, null);
    final DayEntry entry = _entry('evening-1');

    await log.save(entry);
    await log.save(entry);

    expect(log.entries(), hasLength(1));
    expect(log.entries().single.kind, DayKind.evening);
  });

  testWidgets('skipping both questions still has a place to leave', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    await _pump(tester, prefs: prefs);

    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();
    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();

    expect(find.text(EveningScript.unnamed), findsOneWidget);
    expect(find.text(EveningScript.leave), findsOneWidget);
    expect(find.textContaining('tomorrow'), findsNothing);
    expect(find.textContaining('Great job'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a saved evening is one reflection', (WidgetTester tester) async {
    final SharedPreferences prefs = await openMemory();
    var saved = 0;
    await _pump(tester, prefs: prefs, onSaved: () => saved++);

    await tester.enterText(find.byType(EditableText), 'The walk home.');
    await tester.tap(find.text(EveningScript.continueLabel));
    await tester.pump();
    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();
    await tester.tap(find.text(EveningScript.leave));
    await tester.pump();

    expect(saved, 1);
    expect(DayLog(prefs, null).entries(), hasLength(1));
    expect(DayLog(prefs, null).entries().single.userText, 'The walk home.');
    expect(DayLog(prefs, null).eveningDraft().isEmpty, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a failed save can be tried again without a second row', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    final _Flaky remote = _Flaky();
    await _pump(tester, prefs: prefs, remote: remote);

    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();
    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();
    await tester.tap(find.text(EveningScript.leave));
    await tester.pump();

    expect(find.text(HomeScript.saveFailed), findsOneWidget);
    expect(find.text(HomeScript.retry), findsOneWidget);
    expect(DayLog(prefs, null).entries().single.status, DayStatus.failed);

    await tester.tap(find.text(HomeScript.retry));
    await tester.pump();

    expect(remote.calls, 2);
    expect(DayLog(prefs, null).entries(), hasLength(1));
    expect(DayLog(prefs, null).entries().single.status, DayStatus.saved);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('back leaves the draft to be resumed', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    var closed = 0;
    await _pump(tester, prefs: prefs, onClose: () => closed++);

    await tester.enterText(find.byType(EditableText), 'Still here.');
    await tester.pump();
    await tester.tap(find.text(EveningScript.back));
    await tester.pump();

    expect(closed, 1);
    expect(DayLog(prefs, null).eveningDraft().stayed, 'Still here.');

    await _pump(tester, prefs: prefs);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      'Still here.',
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a rejected paragraph stays the fixed sentence', (
    WidgetTester tester,
  ) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'I know why the day went that way.',
    });
    await _pump(tester, source: source);

    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();
    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();
    await tester.pump();

    expect(find.text(EveningScript.unnamed), findsOneWidget);
    expect(find.textContaining('I know why'), findsNothing);
    expect(source.calls, 1);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('one reply is shown, and it is not asked for twice', (
    WidgetTester tester,
  ) async {
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'The walk can stay as it was.',
    });
    await _pump(tester, source: source);

    await tester.enterText(find.byType(EditableText), 'The walk home.');
    await tester.tap(find.text(EveningScript.continueLabel));
    await tester.pump();
    await tester.tap(find.text(EveningScript.skip));
    await tester.pump();
    await tester.pump();

    expect(find.text('The walk can stay as it was.'), findsOneWidget);
    expect(source.calls, 1);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

DayEntry _entry(String id) {
  return DayEntry(
    id: id,
    kind: DayKind.evening,
    reflectionDate: '2026-10-13',
    userText: 'A quiet talk',
    response: 'kept',
    status: DayStatus.pending,
    createdAt: '2026-10-13T20:00:00.000Z',
  );
}

class _Scripted implements EveningSource {
  _Scripted(this.body);

  final Object? body;
  int calls = 0;

  @override
  bool get configured => true;

  @override
  Future<Object?> generate(EveningRequest request) async {
    calls++;
    return body;
  }
}

class _Flaky implements DayRemote {
  int calls = 0;

  @override
  Future<void> upsert(DayEntry entry) async {
    calls++;
    if (calls == 1) {
      throw StateError('down');
    }
  }
}

Future<void> _pump(
  WidgetTester tester, {
  SharedPreferences? prefs,
  EveningSource? source,
  DayRemote? remote,
  VoidCallback? onSaved,
  VoidCallback? onClose,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final SharedPreferences memory = prefs ?? await openMemory();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...memoryScope(memory),
        if (source != null) eveningSourceProvider.overrideWithValue(source),
        if (remote != null) dayRemoteProvider.overrideWithValue(remote),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: EveningScreen(
            now: () => DateTime(2026, 10, 13, 21),
            onClose: onClose ?? () {},
            onSaved: onSaved ?? () {},
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}
