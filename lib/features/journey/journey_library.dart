import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/persistence/local_memory.dart';
import '../chat/chat_log.dart';
import '../letters/letter_store.dart';
import '../day/day_log.dart';
import '../day/product_analytics.dart';
import 'journey_record.dart';

/// Titles and linked discussions for this device. Sources stay where they are.
class JourneyLibrary {
  JourneyLibrary(this._preferences);

  static const String titlesKey = 'journey.titles';
  static const String continuationsKey = 'journey.continuations';

  final SharedPreferences _preferences;

  List<JourneyRecord> records() {
    try {
      final Map<String, JourneyTitle> named = titles();
      return JourneyProjection.collect(
        entries: DayLog(_preferences, null).entries(),
        conversation: ChatLog(_preferences).read(),
        titles: named,
        conversationCreatedAt: _conversationCreatedAt(),
        letters: _letters(named),
      );
    } catch (_) {
      return const <JourneyRecord>[];
    }
  }

  JourneyRecord? find(String id) {
    for (final JourneyRecord record in records()) {
      if (record.id == id) {
        return record;
      }
    }
    return null;
  }

  Map<String, JourneyTitle> titles() {
    final String? raw = _preferences.getString(titlesKey);
    if (raw == null || raw.isEmpty) {
      return <String, JourneyTitle>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return <String, JourneyTitle>{};
      }
      final Map<String, JourneyTitle> titles = <String, JourneyTitle>{};
      for (final MapEntry<Object?, Object?> entry in decoded.entries) {
        final Object? key = entry.key;
        final Object? value = entry.value;
        if (key is! String || value is! Map) {
          continue;
        }
        final Object? title = value['title'];
        final Object? editedAt = value['editedAt'];
        if (title is! String || title.trim().isEmpty || editedAt is! String) {
          continue;
        }
        titles[key] = JourneyTitle(title: title.trim(), editedAt: editedAt);
      }
      return titles;
    } catch (_) {
      return <String, JourneyTitle>{};
    }
  }

  Future<void> rename(String id, String title, DateTime now) async {
    final String next = title.trim();
    if (id.isEmpty || next.isEmpty) {
      return;
    }
    final Map<String, JourneyTitle> current = titles();
    current[id] = JourneyTitle(
      title: next,
      editedAt: now.toUtc().toIso8601String(),
    );
    await _writeTitles(current);
  }

  List<ChatLine> continuation(String sourceId) {
    final Object? value = _continuations()[sourceId];
    if (value is! List) {
      return const <ChatLine>[];
    }
    return value.map(ChatLine.fromJson).whereType<ChatLine>().toList();
  }

  Future<void> writeContinuation(String sourceId, List<ChatLine> lines) async {
    if (sourceId.isEmpty) {
      return;
    }
    final Map<String, Object?> current = _continuations();
    current[sourceId] = lines.map((ChatLine line) => line.toJson()).toList();
    await _preferences.setString(continuationsKey, jsonEncode(current));
  }

  /// Removes the source record. Confirmed memory is left untouched.
  Future<void> delete(JourneyRecord record) async {
    if (record.kind == JourneyKind.conversation) {
      await ChatLog(_preferences).clear();
    } else if (record.kind == JourneyKind.letter) {
      await LetterStore(_preferences).delete(record.id);
    } else {
      await DayLog(_preferences, null).remove(record.id);
    }
    final Map<String, JourneyTitle> current = titles();
    current.remove(record.id);
    await _writeTitles(current);
  }

  List<JourneyRecord> _letters(Map<String, JourneyTitle> titles) {
    return <JourneyRecord>[
      for (final Letter letter in LetterStore(_preferences).read())
        JourneyRecord(
          id: letter.id,
          kind: JourneyKind.letter,
          title:
              titles[letter.id]?.title ??
              JourneyProjection.restrainedTitle(
                letter.body,
                JourneyKind.letter,
              ),
          userText: letter.author == LetterAuthor.person
              ? letter.body
              : letter.topic,
          generatedText: letter.author == LetterAuthor.futureSelf
              ? letter.body
              : '',
          turns: <JourneyTurn>[
            if (letter.topic.trim().isNotEmpty &&
                letter.author == LetterAuthor.futureSelf)
              JourneyTurn(person: true, text: letter.topic),
            JourneyTurn(
              person: letter.author == LetterAuthor.person,
              text: letter.body,
            ),
          ],
          reflectionDate: _openingDay(letter.opensAt),
          createdAt: letter.createdAt,
          editedAt: letter.editedAt ?? titles[letter.id]?.editedAt,
        ),
    ];
  }

  static String _openingDay(DateTime opensAt) {
    final DateTime local = opensAt.toLocal();
    final String month = local.month.toString().padLeft(2, '0');
    final String day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  Map<String, Object?> _continuations() {
    final String? raw = _preferences.getString(continuationsKey);
    if (raw == null || raw.isEmpty) {
      return <String, Object?>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return <String, Object?>{};
      }
      return decoded.cast<String, Object?>();
    } catch (_) {
      return <String, Object?>{};
    }
  }

  String? _conversationCreatedAt() {
    final String? raw = _preferences.getString(ProductAnalytics.key);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return null;
      }
      String? earliest;
      for (final Object? item in decoded) {
        if (item is! Map) {
          continue;
        }
        if (item['event'] != AnalyticsEvents.chatStarted) {
          continue;
        }
        final Object? at = item['occurredAt'];
        if (at is! String || at.isEmpty) {
          continue;
        }
        if (earliest == null || at.compareTo(earliest) < 0) {
          earliest = at;
        }
      }
      return earliest;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeTitles(Map<String, JourneyTitle> titles) {
    if (titles.isEmpty) {
      return _preferences.remove(titlesKey);
    }
    return _preferences.setString(
      titlesKey,
      jsonEncode(<String, Map<String, String>>{
        for (final MapEntry<String, JourneyTitle> entry in titles.entries)
          entry.key: <String, String>{
            'title': entry.value.title,
            'editedAt': entry.value.editedAt,
          },
      }),
    );
  }
}

final Provider<JourneyLibrary> journeyLibraryProvider =
    Provider<JourneyLibrary>((Ref ref) {
      return JourneyLibrary(ref.watch(sharedPreferencesProvider));
    });
