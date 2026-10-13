import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:loop_break/features/day/day_log.dart';
import 'package:loop_break/features/day/product_analytics.dart';
import 'package:loop_break/features/home/home_script.dart';
import 'package:loop_break/features/morning/morning_script.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('tired asks one question, and not sure invents no cause', () {
    expect(
      HomeScript.response(Arrival.tired),
      'Tired can make everything feel like more effort. '
      'Would you prefer a short reflection or just a moment to write?',
    );
    expect(
      HomeScript.response(Arrival.unsure),
      'Not sure is a complete answer.',
    );
    expect(HomeScript.response(Arrival.unsure).contains('because'), isFalse);
    expect(
      HomeScript.acknowledge(arrival: null, words: '', more: ''),
      HomeScript.unnamed,
    );
  });

  test('a morning can finish with nothing named', () {
    expect(
      MorningScript.reply(intention: '  ', difficulty: ''),
      'Nothing was named. The morning can stay that way.',
    );
    expect(
      MorningScript.reply(intention: 'Quiet', difficulty: 'Noise'),
      'You want to make room for Quiet. You also named Noise.',
    );
  });

  test(
    'a repeated save stays one row, and a second morning is another',
    () async {
      final SharedPreferences prefs = await openMemory();
      final DayLog log = DayLog(prefs, null);
      final DayEntry first = _entry('morning-1', 'Quiet');

      final DayEntry saved = await log.save(first);
      final DayEntry again = await log.save(first);

      expect(saved.status, DayStatus.saved);
      expect(log.entries(), hasLength(1));
      expect(again.id, saved.id);

      await log.save(_entry('morning-2', 'A walk'));
      expect(log.entries(), hasLength(2));
      expect(log.entries().map((DayEntry entry) => entry.userText), <String>[
        'Quiet',
        'A walk',
      ]);
    },
  );

  test(
    'a failed save can be tried again, and does not say it is kept',
    () async {
      final SharedPreferences prefs = await openMemory();
      final DayLog log = DayLog(prefs, _Down());
      final DayEntry entry = _entry('arrival-1', 'Low');

      final DayEntry failed = await log.save(entry);
      expect(failed.status, DayStatus.failed);
      expect(log.entries().single.status, DayStatus.failed);

      final DayLog local = DayLog(prefs, null);
      final DayEntry retried = await local.save(entry);
      expect(retried.status, DayStatus.saved);
      expect(local.entries(), hasLength(1));
    },
  );

  test('analytics keeps the event name and drops anything else', () async {
    final SharedPreferences prefs = await openMemory();
    final ProductAnalytics analytics = ProductAnalytics(prefs, null);
    const String privateLine = 'I want the morning to be quiet';

    await analytics.record(AnalyticsEvents.morningFinished);
    await analytics.record(privateLine);

    final String stored = prefs.getString(ProductAnalytics.key)!;
    expect(stored.contains(privateLine), isFalse);
    expect(stored.contains('userText'), isFalse);
    final List<Object?> decoded = jsonDecode(stored) as List<Object?>;
    expect(decoded, hasLength(1));
    expect((decoded.single! as Map).cast<String, Object>().keys, <String>[
      'event',
      'occurredAt',
      'appVersion',
    ]);
  });

  test('a failed analytics send still leaves the morning recorded', () async {
    final SharedPreferences prefs = await openMemory();
    final ProductAnalytics analytics = ProductAnalytics(
      prefs,
      null,
      publish: (AnalyticsRecord record) async {
        throw StateError('down');
      },
    );

    await analytics.record(AnalyticsEvents.morningFinished);
    await Future<void>.delayed(Duration.zero);

    expect(
      prefs.getString(ProductAnalytics.key),
      contains(AnalyticsEvents.morningFinished),
    );
  });
}

DayEntry _entry(String id, String text) {
  return DayEntry(
    id: id,
    kind: DayKind.morning,
    reflectionDate: '2026-10-13',
    userText: text,
    response: 'kept',
    status: DayStatus.pending,
    createdAt: '2026-10-13T08:00:00.000Z',
  );
}

class _Down implements DayRemote {
  @override
  Future<void> upsert(DayEntry entry) {
    throw StateError('down');
  }
}
