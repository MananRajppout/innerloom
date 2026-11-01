import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/persistence/local_memory.dart';

enum DayKind { arrival, morning, evening }

enum DayStatus { pending, saved, failed }

class DayEntry {
  const DayEntry({
    required this.id,
    required this.kind,
    required this.reflectionDate,
    required this.userText,
    required this.response,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final DayKind kind;
  final String reflectionDate;
  final String userText;
  final String response;
  final DayStatus status;
  final String createdAt;

  DayEntry copyWith({DayStatus? status}) {
    return DayEntry(
      id: id,
      kind: kind,
      reflectionDate: reflectionDate,
      userText: userText,
      response: response,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }

  Map<String, Object> toJson() {
    return <String, Object>{
      'id': id,
      'kind': kind.name,
      'reflectionDate': reflectionDate,
      'userText': userText,
      'response': response,
      'status': status.name,
      'createdAt': createdAt,
    };
  }

  static DayEntry fromJson(Map<String, Object?> json) {
    return DayEntry(
      id: json['id']! as String,
      kind: DayKind.values.byName(json['kind']! as String),
      reflectionDate: json['reflectionDate']! as String,
      userText: json['userText']! as String,
      response: json['response']! as String,
      status: DayStatus.values.byName(json['status']! as String),
      createdAt: json['createdAt']! as String,
    );
  }
}

class EveningDraft {
  const EveningDraft({this.stayed = '', this.unfinished = '', this.step = 0});

  final String stayed;
  final String unfinished;
  final int step;

  bool get isEmpty =>
      stayed.trim().isEmpty && unfinished.trim().isEmpty && step == 0;

  Map<String, Object> toJson() {
    return <String, Object>{
      'stayed': stayed,
      'unfinished': unfinished,
      'step': step,
    };
  }

  static EveningDraft fromJson(Map<String, Object?> json) {
    return EveningDraft(
      stayed: json['stayed'] as String? ?? '',
      unfinished: json['unfinished'] as String? ?? '',
      step: json['step'] as int? ?? 0,
    );
  }
}

class MorningDraft {
  const MorningDraft({
    this.intention = '',
    this.difficulty = '',
    this.step = 0,
  });

  final String intention;
  final String difficulty;
  final int step;

  bool get isEmpty =>
      intention.trim().isEmpty && difficulty.trim().isEmpty && step == 0;

  Map<String, Object> toJson() {
    return <String, Object>{
      'intention': intention,
      'difficulty': difficulty,
      'step': step,
    };
  }

  static MorningDraft fromJson(Map<String, Object?> json) {
    return MorningDraft(
      intention: json['intention'] as String? ?? '',
      difficulty: json['difficulty'] as String? ?? '',
      step: json['step'] as int? ?? 0,
    );
  }
}

/// A remote reflection row. Null when this build has no cloud project.
abstract interface class DayRemote {
  Future<void> upsert(DayEntry entry);
}

final Provider<DayRemote?> dayRemoteProvider = Provider<DayRemote?>((Ref ref) {
  return null;
});

/// Reflections for this device. A repeated id does not create a second row.
class DayLog {
  DayLog(this._prefs, this._remote);

  static const String entriesKey = 'day.entries';
  static const String draftKey = 'day.morningDraft';
  static const String eveningDraftKey = 'day.eveningDraft';

  final SharedPreferences _prefs;
  final DayRemote? _remote;

  List<DayEntry> entries() {
    final String raw = _prefs.getString(entriesKey) ?? '[]';
    final List<Object?> decoded = jsonDecode(raw) as List<Object?>;
    return <DayEntry>[
      for (final Object? item in decoded)
        DayEntry.fromJson((item! as Map).cast<String, Object?>()),
    ];
  }

  MorningDraft draft() {
    final String? raw = _prefs.getString(draftKey);
    if (raw == null || raw.isEmpty) {
      return const MorningDraft();
    }
    return MorningDraft.fromJson(
      (jsonDecode(raw) as Map).cast<String, Object?>(),
    );
  }

  Future<void> saveDraft(MorningDraft draft) {
    if (draft.isEmpty) {
      return _prefs.remove(draftKey);
    }
    return _prefs.setString(draftKey, jsonEncode(draft.toJson()));
  }

  Future<void> clearDraft() => _prefs.remove(draftKey);

  EveningDraft eveningDraft() {
    final String? raw = _prefs.getString(eveningDraftKey);
    if (raw == null || raw.isEmpty) {
      return const EveningDraft();
    }
    return EveningDraft.fromJson(
      (jsonDecode(raw) as Map).cast<String, Object?>(),
    );
  }

  Future<void> saveEveningDraft(EveningDraft draft) {
    if (draft.isEmpty) {
      return _prefs.remove(eveningDraftKey);
    }
    return _prefs.setString(eveningDraftKey, jsonEncode(draft.toJson()));
  }

  Future<void> clearEveningDraft() => _prefs.remove(eveningDraftKey);

  /// Removes one saved row. Drafts and other rows stay.
  Future<void> remove(String id) {
    if (id.isEmpty) {
      return Future<void>.value();
    }
    final List<DayEntry> next = entries()
        .where((DayEntry entry) => entry.id != id)
        .toList();
    return _write(next);
  }

  Future<DayEntry> save(DayEntry entry) async {
    final List<DayEntry> current = entries();
    for (final DayEntry existing in current) {
      if (existing.id == entry.id && existing.status != DayStatus.failed) {
        return existing;
      }
    }
    final DayEntry pending = entry.copyWith(status: DayStatus.pending);
    await _write(_replace(current, pending));
    if (_remote == null) {
      final DayEntry saved = pending.copyWith(status: DayStatus.saved);
      await _write(_replace(entries(), saved));
      return saved;
    }
    try {
      await _remote.upsert(pending);
    } catch (_) {
      final DayEntry failed = pending.copyWith(status: DayStatus.failed);
      await _write(_replace(entries(), failed));
      return failed;
    }
    final DayEntry synced = pending.copyWith(status: DayStatus.saved);
    await _write(_replace(entries(), synced));
    return synced;
  }

  List<DayEntry> _replace(List<DayEntry> current, DayEntry entry) {
    return <DayEntry>[
      for (final DayEntry existing in current)
        if (existing.id != entry.id) existing,
      entry,
    ];
  }

  Future<void> _write(List<DayEntry> next) {
    return _prefs.setString(
      entriesKey,
      jsonEncode(<Map<String, Object>>[
        for (final DayEntry e in next) e.toJson(),
      ]),
    );
  }

  static String dateOf(DateTime now) {
    final String month = now.month.toString().padLeft(2, '0');
    final String day = now.day.toString().padLeft(2, '0');
    return '${now.year}-$month-$day';
  }
}

/// Bumps when a saved reflection or the conversation is removed.
class SavedRecordClock extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final NotifierProvider<SavedRecordClock, int> savedRecordClockProvider =
    NotifierProvider<SavedRecordClock, int>(SavedRecordClock.new);

final Provider<DayLog> dayLogProvider = Provider<DayLog>((Ref ref) {
  return DayLog(
    ref.watch(sharedPreferencesProvider),
    ref.watch(dayRemoteProvider),
  );
});
