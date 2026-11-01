import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/persistence/local_memory.dart';
import 'letter_script.dart';

enum LetterAuthor { person, futureSelf }

/// The opening moment, shown in whatever zone the device is using now.
abstract final class LetterClock {
  static const List<String> _months = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static DateTime startOf(DateTime day) {
    return DateTime(day.year, day.month, day.day);
  }

  static bool due(DateTime opensAt, DateTime now) {
    return !now.isBefore(opensAt);
  }

  static String label(DateTime opensAt, Duration offset) {
    final DateTime local = opensAt.toUtc().add(offset);
    final int hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final String part = local.hour < 12 ? 'am' : 'pm';
    final String minute = local.minute.toString().padLeft(2, '0');
    return '${local.day} ${_months[local.month - 1]} ${local.year}, $hour12:$minute $part';
  }
}

class Letter {
  const Letter({
    required this.id,
    required this.author,
    required this.topic,
    required this.body,
    required this.opensAt,
    required this.createdAt,
    this.editedAt,
    this.readAt,
    this.drafted = false,
    this.editedDraft = false,
    this.informs = false,
    this.notice = false,
    this.dismissed = false,
  });

  static const int bodyLimit = 2000;

  final String id;
  final LetterAuthor author;
  final String topic;
  final String body;
  final DateTime opensAt;
  final String createdAt;
  final String? editedAt;
  final String? readAt;
  final bool drafted;
  final bool editedDraft;
  final bool informs;
  final bool notice;
  final bool dismissed;

  Map<String, Object> toJson() {
    return <String, Object>{
      'id': id,
      'author': author.name,
      'topic': topic,
      'body': body,
      'opensAt': opensAt.toUtc().toIso8601String(),
      'createdAt': createdAt,
      'editedAt': editedAt ?? '',
      'readAt': readAt ?? '',
      'drafted': drafted,
      'editedDraft': editedDraft,
      'informs': informs,
      'notice': notice,
      'dismissed': dismissed,
    };
  }

  static Letter? fromJson(Object? value) {
    if (value is! Map) {
      return null;
    }
    final Object? id = value['id'];
    final Object? body = value['body'];
    final Object? opensAt = value['opensAt'];
    final Object? createdAt = value['createdAt'];
    if (id is! String ||
        id.isEmpty ||
        body is! String ||
        body.trim().isEmpty ||
        opensAt is! String ||
        createdAt is! String) {
      return null;
    }
    final DateTime? when = DateTime.tryParse(opensAt);
    if (when == null) {
      return null;
    }
    final String author = value['author'] is String
        ? value['author'] as String
        : '';
    return Letter(
      id: id,
      author: author == LetterAuthor.futureSelf.name
          ? LetterAuthor.futureSelf
          : LetterAuthor.person,
      topic: value['topic'] is String ? (value['topic'] as String).trim() : '',
      body: _clip(body),
      opensAt: when.toUtc(),
      createdAt: createdAt,
      editedAt:
          value['editedAt'] is String &&
              (value['editedAt'] as String).isNotEmpty
          ? value['editedAt'] as String
          : null,
      readAt:
          value['readAt'] is String && (value['readAt'] as String).isNotEmpty
          ? value['readAt'] as String
          : null,
      drafted: value['drafted'] == true,
      editedDraft: value['editedDraft'] == true,
      informs: value['informs'] == true,
      notice: value['notice'] == true,
      dismissed: value['dismissed'] == true,
    );
  }

  static String _clip(String value) {
    final String trimmed = value.trim();
    if (trimmed.length <= bodyLimit) {
      return trimmed;
    }
    return trimmed.substring(0, bodyLimit);
  }

  Letter copy({
    String? body,
    DateTime? opensAt,
    String? editedAt,
    String? readAt,
    bool? editedDraft,
    bool? informs,
    bool? notice,
    bool? dismissed,
    bool clearRead = false,
  }) {
    return Letter(
      id: id,
      author: author,
      topic: topic,
      body: body ?? this.body,
      opensAt: opensAt ?? this.opensAt,
      createdAt: createdAt,
      editedAt: editedAt ?? this.editedAt,
      readAt: clearRead ? null : (readAt ?? this.readAt),
      drafted: drafted,
      editedDraft: editedDraft ?? this.editedDraft,
      informs: informs ?? this.informs,
      notice: notice ?? this.notice,
      dismissed: dismissed ?? this.dismissed,
    );
  }
}

/// Letters live on this device. A letter is not a memory and not a task.
class LetterStore {
  const LetterStore(this._prefs);

  static const String key = 'letters.items';

  static int _sequence = 0;

  final SharedPreferences _prefs;

  List<Letter> read() {
    try {
      final String raw = _prefs.getString(key) ?? '[]';
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const <Letter>[];
      }
      return <Letter>[
        for (final Object? item in decoded)
          if (Letter.fromJson(item) case final Letter letter) letter,
      ];
    } catch (_) {
      return const <Letter>[];
    }
  }

  Letter? find(String id) {
    for (final Letter letter in read()) {
      if (letter.id == id) {
        return letter;
      }
    }
    return null;
  }

  /// One chosen letter, or none. Several marked letters stay quiet.
  String? contextLine() {
    final List<Letter> marked = <Letter>[
      for (final Letter letter in read())
        if (letter.informs) letter,
    ];
    if (marked.length != 1) {
      return null;
    }
    final String text = marked.single.body
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (text.isEmpty) {
      return null;
    }
    if (text.length <= 500) {
      return text;
    }
    return text.substring(0, 500);
  }

  /// The in-app invitation. It does not depend on a notice being sent.
  Letter? invitation(DateTime now) {
    Letter? chosen;
    for (final Letter letter in read()) {
      if (letter.dismissed || letter.readAt != null) {
        continue;
      }
      if (!LetterClock.due(letter.opensAt, now)) {
        continue;
      }
      if (chosen == null || letter.opensAt.isBefore(chosen.opensAt)) {
        chosen = letter;
      }
    }
    return chosen;
  }

  /// Generic notice copy, or none. The letter itself is never included.
  String? noticeCopy() {
    for (final Letter letter in read()) {
      if (letter.notice) {
        return LetterScript.noticeCopy;
      }
    }
    return null;
  }

  Future<Letter?> schedule({
    required LetterAuthor author,
    required String topic,
    required String body,
    required DateTime opensAt,
    required bool informs,
    required bool notice,
    required bool drafted,
    required bool editedDraft,
  }) async {
    final String kept = Letter._clip(body);
    if (kept.isEmpty) {
      return null;
    }
    final Letter letter = Letter(
      id: 'l${DateTime.now().microsecondsSinceEpoch}-${_sequence++}',
      author: author,
      topic: topic.trim(),
      body: kept,
      opensAt: opensAt.toUtc(),
      createdAt: DateTime.now().toUtc().toIso8601String(),
      informs: informs,
      notice: notice,
      drafted: drafted,
      editedDraft: editedDraft,
    );
    await _write(<Letter>[letter, ...read()]);
    return letter;
  }

  Future<Letter?> revise({
    required String id,
    required String body,
    required bool editedDraft,
  }) async {
    final String kept = Letter._clip(body);
    if (kept.isEmpty) {
      return find(id);
    }
    Letter? updated;
    final List<Letter> next = <Letter>[
      for (final Letter letter in read())
        if (letter.id == id)
          updated = letter.copy(
            body: kept,
            editedAt: DateTime.now().toUtc().toIso8601String(),
            editedDraft: letter.drafted && (editedDraft || letter.editedDraft),
          )
        else
          letter,
    ];
    await _write(next);
    return updated;
  }

  Future<Letter?> reschedule({
    required String id,
    required DateTime opensAt,
  }) async {
    Letter? updated;
    final List<Letter> next = <Letter>[
      for (final Letter letter in read())
        if (letter.id == id)
          updated = letter.copy(opensAt: opensAt.toUtc())
        else
          letter,
    ];
    await _write(next);
    return updated;
  }

  Future<void> markRead(String id) async {
    final String at = DateTime.now().toUtc().toIso8601String();
    await _write(<Letter>[
      for (final Letter letter in read())
        if (letter.id == id && letter.readAt == null)
          letter.copy(readAt: at)
        else
          letter,
    ]);
  }

  Future<void> dismiss(String id) async {
    await _write(<Letter>[
      for (final Letter letter in read())
        if (letter.id == id) letter.copy(dismissed: true) else letter,
    ]);
  }

  Future<void> setInforms(String id, bool informs) async {
    await _write(<Letter>[
      for (final Letter letter in read())
        if (letter.id == id) letter.copy(informs: informs) else letter,
    ]);
  }

  Future<void> delete(String id) async {
    await _write(<Letter>[
      for (final Letter letter in read())
        if (letter.id != id) letter,
    ]);
  }

  Future<void> clear() => _prefs.remove(key);

  Future<void> _write(List<Letter> letters) {
    if (letters.isEmpty) {
      return _prefs.remove(key);
    }
    return _prefs.setString(
      key,
      jsonEncode(<Object>[
        for (final Letter letter in letters) letter.toJson(),
      ]),
    );
  }
}

final Provider<LetterStore> letterStoreProvider = Provider<LetterStore>((
  Ref ref,
) {
  return LetterStore(ref.watch(sharedPreferencesProvider));
});
