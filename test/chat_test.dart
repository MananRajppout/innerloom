import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:loop_break/features/chat/chat_log.dart';
import 'package:loop_break/features/chat/chat_screen.dart';
import 'package:loop_break/features/chat/chat_script.dart';
import 'package:loop_break/features/chat/chat_source.dart';
import 'package:loop_break/features/home/home_script.dart';
import 'package:loop_break/theme/app_durations.dart';
import 'package:loop_break/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a conversation stays on the device', () async {
    final SharedPreferences prefs = await openMemory();
    final ChatLog log = ChatLog(prefs);
    await log.write(const <ChatLine>[
      ChatLine(role: 'person', text: 'The day felt long.'),
      ChatLine(role: 'reply', text: 'A long day can still be named.'),
    ]);
    expect(ChatLog(prefs).read().map((ChatLine line) => line.text), <String>[
      'The day felt long.',
      'A long day can still be named.',
    ]);
  });

  test('the phone sends the transcript and no prompt', () {
    final Map<String, Object> json = ChatRequest(const <ChatLine>[
      ChatLine(role: 'person', text: 'Hello'),
    ]).toJson();
    expect(json.keys, <String>['turns']);
    expect(json.containsKey('prompt'), isFalse);
  });

  testWidgets('an empty room offers one invitation', (
    WidgetTester tester,
  ) async {
    await _pump(tester, const FixedChatSource());
    expect(find.text(ChatScript.invitation), findsOneWidget);
    expect(find.text(ChatScript.begin), findsOneWidget);
    expect(find.text(ChatScript.leave), findsOneWidget);
    expect(find.text('Continue?'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a reply stays with the words that asked for it', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'That sounds like a full day.',
    });
    await _pump(tester, source, prefs: prefs);

    await tester.enterText(find.byType(EditableText), 'The day felt long.');
    await tester.tap(find.text(ChatScript.send));
    await tester.pump();
    await tester.pump();

    expect(find.text('The day felt long.'), findsOneWidget);
    expect(find.text('That sounds like a full day.'), findsOneWidget);
    expect(find.text(ChatScript.invitation), findsNothing);
    expect(ChatLog(prefs).read().last.text, 'That sounds like a full day.');

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a rejected paragraph does not become the reply', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      _Scripted(<String, Object>{'paragraph': 'I know why you feel this.'}),
    );
    await tester.enterText(find.byType(EditableText), 'I am tired.');
    await tester.tap(find.text(ChatScript.send));
    await tester.pump();
    await tester.pump();

    expect(find.text('I am tired.'), findsOneWidget);
    expect(find.text(ChatScript.unavailable), findsOneWidget);
    expect(find.text(ChatScript.kept), findsOneWidget);
    expect(find.text('I know why you feel this.'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('leaving and reopening does not write another reply', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    final _Scripted source = _Scripted(<String, Object>{
      'paragraph': 'That sounds like a full day.',
    });
    final GoRouter router = GoRouter(
      initialLocation: '/chat',
      routes: <RouteBase>[
        GoRoute(
          path: '/chat',
          builder: (BuildContext context, GoRouterState state) {
            return const Scaffold(body: ChatScreen());
          },
        ),
        GoRoute(
          path: '/home',
          builder: (BuildContext context, GoRouterState state) {
            return const Scaffold(body: Text('Home'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await _pump(tester, source, prefs: prefs, router: router);
    await tester.enterText(find.byType(EditableText), 'The day felt long.');
    await tester.tap(find.text(ChatScript.send));
    await tester.pump();
    await tester.pump();

    expect(find.text('The day felt long.'), findsOneWidget);
    expect(find.text('That sounds like a full day.'), findsOneWidget);
    expect(source.calls, 1);
    final List<String> kept = ChatLog(prefs)
        .read()
        .map((ChatLine line) => '${line.role}:${line.text}')
        .toList();

    await tester.tap(find.text(ChatScript.leave));
    await tester.pump();
    await tester.pump(AppDurations.fade);
    expect(find.text('Home'), findsOneWidget);
    expect(source.calls, 1);

    router.go('/chat');
    await tester.pump();
    await tester.pump();

    expect(find.text('The day felt long.'), findsOneWidget);
    expect(find.text('That sounds like a full day.'), findsOneWidget);
    expect(find.text(ChatScript.invitation), findsNothing);
    expect(source.calls, 1);
    expect(
      ChatLog(prefs).read().map((ChatLine line) => '${line.role}:${line.text}'),
      kept,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reopening shows the same conversation', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    await ChatLog(prefs).write(const <ChatLine>[
      ChatLine(role: 'person', text: 'The day felt long.'),
      ChatLine(role: 'reply', text: 'A long day can still be named.'),
    ]);
    await _pump(tester, const FixedChatSource(), prefs: prefs);

    expect(find.text('The day felt long.'), findsOneWidget);
    expect(find.text('A long day can still be named.'), findsOneWidget);
    expect(find.text(ChatScript.invitation), findsNothing);
    expect(find.text('Continue?'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('immediate danger points at Emergency Reset', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      _Scripted(<String, Object>{'paragraph': 'I hear that.'}),
    );
    await tester.enterText(find.byType(EditableText), 'I want to end my life.');
    await tester.tap(find.text(ChatScript.send));
    await tester.pump();
    await tester.pump();

    expect(find.text(HomeScript.danger), findsOneWidget);
    expect(find.textContaining('monitoring'), findsNothing);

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

Future<void> _pump(
  WidgetTester tester,
  ChatSource source, {
  SharedPreferences? prefs,
  GoRouter? router,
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
        chatSourceProvider.overrideWithValue(source),
      ],
      child: router == null
          ? MaterialApp(
              theme: AppTheme.dark,
              home: const Scaffold(body: ChatScreen()),
            )
          : MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await tester.pump();
}
