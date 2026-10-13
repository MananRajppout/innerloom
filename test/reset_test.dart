import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_break/app.dart';
import 'package:loop_break/features/join/join_script.dart';
import 'package:loop_break/features/reset/reset_script.dart';
import 'package:loop_break/features/reset/urgent_help.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the urgent-help registry ships only reviewed numbers', () {
    expect(UrgentHelp.generic.phone, isNull);
    expect(UrgentHelp.find('United States').phone, '911');
    expect(UrgentHelp.telephone('911'), Uri(scheme: 'tel', path: '911'));
    expect(UrgentHelp.find('Unknown').phone, isNull);
    for (final UrgentPlace place in UrgentHelp.places) {
      expect(place.phone == '', isFalse);
    }
    expect(ResetScript.close, "You can stop here whenever you're ready.");
    expect(ResetScript.helpLimit.contains('contacted'), isFalse);
  });

  testWidgets('reset opens before an account and saves nothing', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await openMemory();
    await tester.pumpWidget(
      ProviderScope(overrides: memoryScope(prefs), child: const InnerloomApp()),
    );

    expect(find.text('Emergency Reset'), findsOneWidget);
    await tester.tap(find.text('Emergency Reset'));
    await tester.pump();

    expect(find.text(ResetScript.start), findsOneWidget);
    expect(find.text(ResetScript.urgent), findsOneWidget);
    await tester.tap(find.text(ResetScript.start));
    await tester.pump();
    expect(find.text(ResetScript.notice), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);

    await tester.tap(find.text(ResetScript.continueLabel));
    await tester.pump();
    expect(find.text(ResetScript.senses.first), findsOneWidget);
    await tester.tap(find.text(ResetScript.another));
    await tester.pump();
    expect(find.text(ResetScript.senses[1]), findsOneWidget);

    await tester.tap(find.text("This isn't helping"));
    await tester.pump();
    expect(find.text(ResetScript.close), findsOneWidget);
    expect(find.textContaining('calmer'), findsNothing);

    await tester.tap(find.text(ResetScript.finish));
    await tester.pump();
    expect(find.text('Innerloom'), findsOneWidget);
    expect(prefs.getKeys(), isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('urgent help can be reached with no account', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: memoryScope(await openMemory()),
        child: const InnerloomApp(),
      ),
    );
    await tester.tap(find.text('Emergency Reset'));
    await tester.pump();
    await tester.tap(find.text(ResetScript.urgent));
    await tester.pump();

    expect(find.text(ResetScript.genericHelp), findsOneWidget);
    expect(find.text(ResetScript.call), findsNothing);
    expect(find.textContaining('contacted'), findsNothing);

    await tester.tap(find.text(ResetScript.changeCountry));
    await tester.pump();
    await tester.ensureVisible(find.text('United States'));
    await tester.pump();
    await tester.tap(find.text('United States'));
    await tester.pump();
    expect(find.text('911'), findsOneWidget);
    expect(find.text('${ResetScript.call} 911'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a finished arrival can still open reset', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(
      ProviderScope(
        overrides: memoryScope(
          await openMemory(<String, Object>{
            'completed': true,
            'mayRemember': false,
            'homeSeen': true,
          }),
        ),
        child: const InnerloomApp(),
      ),
    );
    await tester.pump();

    expect(find.text('How are you arriving today?'), findsOneWidget);
    await tester.tap(find.text('Emergency Reset'));
    await tester.pump();
    expect(find.text(ResetScript.start), findsOneWidget);
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(find.text('How are you arriving today?'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a screen reader can reach stop and a chosen number', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(
      ProviderScope(
        overrides: memoryScope(await openMemory()),
        child: const InnerloomApp(),
      ),
    );

    final List<String> welcome = _spoken();
    expect(welcome, <String>[
      'button: Emergency Reset',
      'Innerloom',
      JoinScript.welcome,
      'button: Begin',
      'button: Sign in',
    ]);

    await tester.tap(find.text('Emergency Reset'));
    await tester.pump();

    final List<String> entry = _spoken();
    expect(entry, <String>[
      'Emergency Reset',
      ResetScript.entry,
      'button: Start a Reset',
      'button: Urgent help',
      'button: Stop',
    ]);

    await tester.tap(find.text(ResetScript.urgent));
    await tester.pump();
    expect(_spoken(), contains('button: Stop'));
    expect(_spoken(), contains(ResetScript.genericHelp));

    await tester.tap(find.text(ResetScript.changeCountry));
    await tester.pump();
    await tester.ensureVisible(find.text('United States'));
    await tester.pump();
    expect(_spoken(), contains('button: United States'));

    await tester.tap(find.text('United States'));
    await tester.pump();
    final List<String> chosen = _spoken();
    expect(chosen, contains('United States, 911'));
    expect(chosen, contains('button: Call emergency services 911'));
    expect(chosen, contains('button: Stop'));

    await tester.pumpWidget(const SizedBox.shrink());
    handle.dispose();
  });
}

List<String> _spoken() {
  SemanticsNode? root;
  for (final RenderView view in RendererBinding.instance.renderViews) {
    root ??= view.debugSemantics;
  }
  final List<String> labels = <String>[];
  void visit(SemanticsNode node) {
    final String label = node.label.trim();
    if (label.isNotEmpty && node.flagsCollection.isHidden == false) {
      final String kind = node.flagsCollection.isButton ? 'button: ' : '';
      labels.add('$kind$label');
    }
    for (final SemanticsNode child in node.debugListChildrenInOrder(
      DebugSemanticsDumpOrder.traversalOrder,
    )) {
      visit(child);
    }
  }

  if (root != null) {
    visit(root);
  }
  return labels;
}
