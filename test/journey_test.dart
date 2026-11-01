import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_break/app.dart';
import 'package:loop_break/features/chat/chat_log.dart';
import 'package:loop_break/features/chat/chat_script.dart';
import 'package:loop_break/features/chat/chat_source.dart';
import 'package:loop_break/features/day/day_log.dart';
import 'package:loop_break/features/day/product_analytics.dart';
import 'package:loop_break/features/home/home_script.dart';
import 'package:loop_break/features/home/screens/home_screen.dart';
import 'package:loop_break/features/journey/journey_continuation_screen.dart';
import 'package:loop_break/features/journey/journey_library.dart';
import 'package:loop_break/features/journey/journey_record.dart';
import 'package:loop_break/features/journey/journey_screen.dart';
import 'package:loop_break/features/journey/journey_script.dart';
import 'package:loop_break/features/memory/memory_confirmation.dart';
import 'package:loop_break/features/morning/morning_script.dart';
import 'package:loop_break/routing/app_router.dart';
import 'package:loop_break/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a title keeps the words before a trailing stop', () {
    expect(
      JourneyProjection.restrainedTitle(
        'I saw Dr. Ama today.',
        JourneyKind.morning,
      ),
      'I saw Dr. Ama today',
    );
  });

  test('a blank arrival is not a record', () async {
    final SharedPreferences prefs = await openMemory();
    await _entry(
      prefs,
      id: 'arrival-empty',
      kind: DayKind.arrival,
      date: '2026-10-01',
      user: '',
      response: 'Nothing was named. That is enough.',
      createdAt: '2026-10-01T08:00:00.000Z',
    );
    expect(JourneyLibrary(prefs).records(), isEmpty);
  });

  test('months skip empty days and nothing is scored', () async {
    final SharedPreferences prefs = await openMemory();
    await _entry(
      prefs,
      id: 'morning-jan',
      kind: DayKind.morning,
      date: '2026-01-02',
      user: 'The year started quietly.',
      response: 'A quiet start can still be named.',
      createdAt: '2026-01-02T08:00:00.000Z',
    );
    await _entry(
      prefs,
      id: 'evening-mar',
      kind: DayKind.evening,
      date: '2026-03-04',
      user: 'The evening was long.',
      response: 'A long evening can still be left.',
      createdAt: '2026-03-04T18:00:00.000Z',
    );
    final List<JourneyRecord> records = JourneyLibrary(prefs).records();
    final List<JourneyMonth> months = JourneyProjection.months(records);
    expect(months.map((JourneyMonth month) => month.label), <String>[
      'March 2026',
      'January 2026',
    ]);
    expect(
      months.any((JourneyMonth month) => month.label.contains('February')),
      isFalse,
    );
    final String export = JourneyProjection.exportText(records.first);
    expect(export, contains('The evening was long.'));
    expect(export, contains('A long evening can still be left.'));
    expect(export, contains(JourneyScript.yourWords));
    expect(export, contains(JourneyScript.futureSelf));
    expect(export.toLowerCase(), isNot(contains('score')));
    expect(export.toLowerCase(), isNot(contains('streak')));
  });

  test('pages add older records once, without duplicates', () {
    final List<JourneyRecord> ordered = <JourneyRecord>[
      for (int index = 0; index < 21; index++)
        JourneyRecord(
          id: 'row-$index',
          kind: JourneyKind.morning,
          title: 'Row $index',
          userText: 'Row $index',
          generatedText: 'Reply $index',
          turns: const <JourneyTurn>[],
          reflectionDate: '2026-05-${(index + 1).toString().padLeft(2, '0')}',
        ),
    ];
    final List<JourneyRecord> first = JourneyProjection.visible(
      ordered,
      JourneyProjection.pageSize,
    );
    final List<JourneyRecord> rest = JourneyProjection.visible(ordered, 40);
    expect(first, hasLength(20));
    expect(rest, hasLength(21));
    expect(
      first.map((JourneyRecord record) => record.id).toSet(),
      hasLength(20),
    );
    expect(
      rest.map((JourneyRecord record) => record.id).toSet(),
      hasLength(21),
    );
    expect(
      rest.map((JourneyRecord record) => record.id),
      containsAll(first.map((JourneyRecord record) => record.id)),
    );
  });

  test('another account is not in this record', () {
    final JourneyRecord own = _sample('own', 'My sister matters.');
    final JourneyRecord other = _sample('other', 'My brother matters.');
    final List<JourneyRecord> accountA = JourneyProjection.collect(
      entries: <DayEntry>[_day(own)],
      conversation: const <ChatLine>[],
      titles: const <String, JourneyTitle>{},
    );
    final List<JourneyRecord> accountB = JourneyProjection.collect(
      entries: <DayEntry>[_day(other)],
      conversation: const <ChatLine>[],
      titles: const <String, JourneyTitle>{},
    );
    expect(accountA.single.userText, 'My sister matters.');
    expect(accountB.single.userText, 'My brother matters.');
    expect(accountA.single.userText, isNot(contains('brother')));
  });

  test('filters keep reflections and chat apart', () {
    final List<JourneyRecord> records = <JourneyRecord>[
      _sample('morning-1', 'Room for a walk.'),
      JourneyRecord(
        id: JourneyRecord.conversationId,
        kind: JourneyKind.conversation,
        title: 'A long day',
        userText: 'The day felt long.',
        generatedText: 'A long day can still be named.',
        turns: const <JourneyTurn>[],
      ),
    ];
    expect(
      JourneyProjection.where(records, JourneyFilter.reflections).single.id,
      'morning-1',
    );
    expect(
      JourneyProjection.where(records, JourneyFilter.chat).single.kind,
      JourneyKind.conversation,
    );
    expect(
      JourneyProjection.where(records, JourneyFilter.perspective),
      isEmpty,
    );
    expect(JourneyProjection.where(records, JourneyFilter.coaching), isEmpty);
    expect(JourneyProjection.where(records, JourneyFilter.letters), isEmpty);
  });

  test('a renamed title does not rewrite the reflection', () async {
    final SharedPreferences prefs = await openMemory();
    await _entry(
      prefs,
      id: 'morning-1',
      kind: DayKind.morning,
      date: '2026-10-01',
      user: 'Room for a walk.',
      response: 'A walk can be enough.',
      createdAt: '2026-10-01T08:00:00.000Z',
    );
    final JourneyLibrary library = JourneyLibrary(prefs);
    await library.rename('morning-1', 'The walk', DateTime.utc(2026, 10, 2));
    final JourneyRecord record = library.find('morning-1')!;
    expect(record.title, 'The walk');
    expect(record.userText, 'Room for a walk.');
    expect(record.generatedText, 'A walk can be enough.');
    expect(record.reflectionDate, '2026-10-01');
    expect(record.createdAt, '2026-10-01T08:00:00.000Z');
    expect(record.editedAt, '2026-10-02T00:00:00.000Z');
    expect(prefs.getString(DayLog.entriesKey), contains('Room for a walk.'));
    expect(prefs.getString(ConfirmedMemories.key), isNull);
  });

  test('deleting a record leaves remembered sentences', () async {
    final SharedPreferences prefs = await openMemory();
    await _entry(
      prefs,
      id: 'morning-1',
      kind: DayKind.morning,
      date: '2026-10-01',
      user: 'My sister matters.',
      response: 'That can stay with you.',
      createdAt: '2026-10-01T08:00:00.000Z',
    );
    final ConfirmedMemories memories = ConfirmedMemories(prefs);
    await memories.keep('My sister matters.');
    final ConfirmedMemory? aside = await memories.keep('The garden was quiet.');
    await memories.setAside(aside!.id);
    final ConfirmedMemory? forgotten = await memories.keep('The old sentence.');
    await memories.forget(forgotten!.id);
    final JourneyRecord record = JourneyLibrary(prefs).find('morning-1')!;
    expect(
      JourneyProjection.rememberedIn(
        '${record.userText}\n${record.generatedText}',
        memories.read(),
      ),
      <String>['My sister matters.'],
    );
    await JourneyLibrary(prefs).delete(record);
    expect(JourneyLibrary(prefs).find('morning-1'), isNull);
    expect(memories.read().map((ConfirmedMemory line) => line.text), <String>[
      'My sister matters.',
      'The garden was quiet.',
    ]);
  });

  test('memories are not journey entries', () async {
    final SharedPreferences prefs = await openMemory();
    final ConfirmedMemories memories = ConfirmedMemories(prefs);
    await memories.keep('My sister matters.');
    final ConfirmedMemory? aside = await memories.keep('The garden was quiet.');
    await memories.setAside(aside!.id);
    final ConfirmedMemory? forgotten = await memories.keep('The old sentence.');
    await memories.forget(forgotten!.id);
    expect(JourneyLibrary(prefs).records(), isEmpty);
  });

  testWidgets('skipping the check-in does not save an arrival', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final SharedPreferences prefs = await openMemory(<String, Object>{
      'homeSeen': true,
    });
    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(prefs),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: HomeScreen(now: () => DateTime(2026, 10, 15, 9)),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.scrollUntilVisible(find.text(HomeScript.skip), 200);
    await tester.tap(find.text(HomeScript.skip));
    await tester.pump();
    expect(find.text(HomeScript.saved), findsNothing);
    expect(DayLog(prefs, null).entries(), isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('deleting today\'s evening opens the door again', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final DateTime now = DateTime(2026, 10, 15, 18);
    final SharedPreferences prefs = await openMemory(<String, Object>{
      'homeSeen': true,
    });
    await _entry(
      prefs,
      id: 'evening-1',
      kind: DayKind.evening,
      date: '2026-10-15',
      user: 'The evening was long.',
      response: 'A long evening can still be left.',
      createdAt: '2026-10-15T13:00:00.000Z',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(prefs),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(body: HomeScreen(now: () => now)),
        ),
      ),
    );
    await tester.pump();
    expect(find.text(HomeScript.eveningDoor), findsNothing);

    await DayLog(prefs, null).remove('evening-1');
    container.read(savedRecordClockProvider.notifier).bump();
    await tester.pump();
    await tester.scrollUntilVisible(find.text(HomeScript.eveningDoor), 200);
    expect(find.text(HomeScript.eveningDoor), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an empty journey explains itself and offers morning', (
    WidgetTester tester,
  ) async {
    await _pump(tester, await openMemory());
    expect(find.text(JourneyScript.empty), findsOneWidget);
    expect(find.text(JourneyScript.device), findsOneWidget);
    expect(find.textContaining('streak'), findsNothing);
    expect(find.textContaining('score'), findsNothing);

    await tester.tap(find.text(JourneyScript.reflect));
    await tester.pump();
    await tester.pump();
    expect(find.text(MorningScript.intention), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a record keeps user words apart from the reply', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    await _entry(
      prefs,
      id: 'morning-1',
      kind: DayKind.morning,
      date: '2026-10-01',
      user: 'Room for a walk.',
      response: 'A walk can be enough.',
      createdAt: '2026-10-01T08:00:00.000Z',
    );
    await ChatLog(prefs).write(const <ChatLine>[
      ChatLine(role: 'person', text: 'The day felt long.'),
      ChatLine(role: 'reply', text: 'A long day can still be named.'),
    ]);
    await _pump(tester, prefs);

    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('Room for a walk'), findsOneWidget);
    expect(find.textContaining('February'), findsNothing);
    await tester.tap(find.text('Chat'));
    await tester.pump();
    expect(find.text('Room for a walk'), findsNothing);
    expect(find.text('The day felt long'), findsOneWidget);
    await tester.tap(find.text('Perspective'));
    await tester.pump();
    expect(find.text(JourneyScript.nothingSaved), findsOneWidget);
    expect(find.textContaining('missed'), findsNothing);
    await tester.tap(find.text('Chat'));
    await tester.pump();
    await tester.tap(find.text('The day felt long'));
    await tester.pump();
    await tester.pump();
    expect(find.text('The day felt long.'), findsOneWidget);
    expect(find.text('A long day can still be named.'), findsOneWidget);
    expect(find.text(JourneyScript.yourWords), findsOneWidget);
    expect(find.text(JourneyScript.futureSelf), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('opening journey does not copy the record into analytics', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    await _entry(
      prefs,
      id: 'morning-1',
      kind: DayKind.morning,
      date: '2026-10-01',
      user: 'The garden was quiet.',
      response: 'A quiet garden can be enough.',
      createdAt: '2026-10-01T08:00:00.000Z',
    );
    await _pump(tester, prefs);
    final String raw = prefs.getString(ProductAnalytics.key) ?? '';
    expect(raw, contains(AnalyticsEvents.journeyOpened));
    expect(raw, isNot(contains('garden')));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('delete explains the sentence that stays remembered', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    await _entry(
      prefs,
      id: 'morning-1',
      kind: DayKind.morning,
      date: '2026-10-01',
      user: 'My sister matters.',
      response: 'That can stay with you.',
      createdAt: '2026-10-01T08:00:00.000Z',
    );
    await ConfirmedMemories(prefs).keep('My sister matters.');
    await _pump(tester, prefs);
    await tester.tap(find.text('My sister matters'));
    await tester.pump();
    await tester.pump();
    expect(find.text(JourneyScript.yourWords), findsWidgets);
    expect(find.text(JourneyScript.futureSelf), findsOneWidget);
    await tester.tap(find.text(JourneyScript.delete));
    await tester.pump();
    expect(find.text(JourneyScript.memoriesStay), findsOneWidget);
    expect(find.text(JourneyScript.theseStay), findsOneWidget);
    expect(find.text('My sister matters.'), findsWidgets);
    await tester.tap(find.text(JourneyScript.deleteRecord));
    await tester.pump();
    await tester.pump();
    expect(find.text(JourneyScript.empty), findsOneWidget);
    expect(ConfirmedMemories(prefs).read().single.text, 'My sister matters.');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('continue in chat leaves the source unchanged', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    await _entry(
      prefs,
      id: 'morning-1',
      kind: DayKind.morning,
      date: '2026-10-01',
      user: 'Room for a walk.',
      response: 'A walk can be enough.',
      createdAt: '2026-10-01T08:00:00.000Z',
    );
    await ConfirmedMemories(prefs).keep('My sister matters.');
    final _Recording source = _Recording(<String, Object>{
      'paragraph': 'The walk can stay a small thing.',
    });
    await _pump(
      tester,
      prefs,
      home: JourneyContinuationScreen(sourceId: 'morning-1'),
      source: source,
    );
    await tester.enterText(find.byType(EditableText), 'I did walk.');
    await tester.pump();
    await tester.tap(find.text(ChatScript.send));
    await tester.pump();
    await tester.pump();

    expect(source.memory, isNull);
    expect(
      source.turns.map((ChatLine line) => line.text),
      containsAll(<String>[
        'Room for a walk.',
        'A walk can be enough.',
        'I did walk.',
      ]),
    );
    expect(DayLog(prefs, null).entries().single.userText, 'Room for a walk.');
    expect(ChatLog(prefs).read(), isEmpty);
    expect(ConfirmedMemories(prefs).read().single.text, 'My sister matters.');
    expect(find.text('The walk can stay a small thing.'), findsOneWidget);
    expect(
      prefs.getString(JourneyLibrary.continuationsKey),
      contains('I did walk.'),
    );
    expect(
      prefs.getString(JourneyLibrary.continuationsKey),
      isNot(contains('Room for a walk.')),
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a deleted source stays named as missing', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    await _entry(
      prefs,
      id: 'morning-1',
      kind: DayKind.morning,
      date: '2026-10-01',
      user: 'Room for a walk.',
      response: 'A walk can be enough.',
      createdAt: '2026-10-01T08:00:00.000Z',
    );
    await JourneyLibrary(prefs).writeContinuation('morning-1', const <ChatLine>[
      ChatLine(role: 'person', text: 'I did walk.'),
    ]);
    await DayLog(prefs, null).remove('morning-1');
    await _pump(
      tester,
      prefs,
      home: const JourneyContinuationScreen(sourceId: 'morning-1'),
    );
    expect(find.text(JourneyScript.sourceGone), findsOneWidget);
    expect(find.text('I did walk.'), findsOneWidget);
    expect(find.text('Room for a walk.'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('journey stays closed until arrival is finished', (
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
    container.read(routerProvider).go('/journey');
    await tester.pump();
    expect(container.read(routerProvider).state.uri.path, '/');
    expect(find.text(JourneyScript.empty), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('home can open the record', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final SharedPreferences prefs = await openMemory(<String, Object>{
      'completed': true,
      'homeSeen': true,
    });
    final ProviderContainer container = ProviderContainer(
      overrides: memoryScope(prefs),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const InnerloomApp(),
      ),
    );
    await tester.pump(HomeScript.returnDelay);
    await tester.scrollUntilVisible(find.text(JourneyScript.door), 200);
    await tester.tap(find.text(JourneyScript.door));
    await tester.pump();
    await tester.pump();
    expect(find.text(JourneyScript.empty), findsOneWidget);
    expect(find.textContaining('streak'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

JourneyRecord _sample(String id, String user) {
  return JourneyRecord(
    id: id,
    kind: JourneyKind.morning,
    title: user,
    userText: user,
    generatedText: 'A quiet reply.',
    turns: const <JourneyTurn>[],
    reflectionDate: '2026-10-01',
    createdAt: '2026-10-01T08:00:00.000Z',
  );
}

DayEntry _day(JourneyRecord record) {
  return DayEntry(
    id: record.id,
    kind: DayKind.morning,
    reflectionDate: record.reflectionDate!,
    userText: record.userText,
    response: record.generatedText,
    status: DayStatus.saved,
    createdAt: record.createdAt!,
  );
}

Future<void> _entry(
  SharedPreferences prefs, {
  required String id,
  required DayKind kind,
  required String date,
  required String user,
  required String response,
  required String createdAt,
}) {
  return DayLog(prefs, null).save(
    DayEntry(
      id: id,
      kind: kind,
      reflectionDate: date,
      userText: user,
      response: response,
      status: DayStatus.saved,
      createdAt: createdAt,
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  SharedPreferences prefs, {
  Widget? home,
  ChatSource? source,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...memoryScope(prefs),
        if (source != null) chatSourceProvider.overrideWithValue(source),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(body: home ?? const JourneyScreen()),
      ),
    ),
  );
  await tester.pump();
}

class _Recording implements ChatSource {
  _Recording(this.body);

  final Object? body;
  String? memory;
  List<ChatLine> turns = const <ChatLine>[];

  @override
  bool get configured => true;

  @override
  Future<Object?> reply(ChatRequest request) async {
    memory = request.memory;
    turns = request.lines;
    return body;
  }
}
