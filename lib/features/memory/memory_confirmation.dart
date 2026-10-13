import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'memory_proposal.dart';

/// One sentence Future Self has promised to remember.
///
/// The conversation around it is not stored here.
class ConfirmedMemory {
  const ConfirmedMemory({
    required this.id,
    required this.text,
    required this.confirmedAt,
    this.state = confirmed,
  });

  static const String confirmed = 'confirmed';

  static const String aside = 'aside';

  final String id;
  final String text;
  final String confirmedAt;

  /// [confirmed] may be considered later. [aside] stays visible and is not.
  final String state;
}

/// Confirmation is the moment Future Self accepts responsibility for remembering.
///
/// A confirmed memory belongs to the user. Future Self never changes it
/// implicitly. Only Edit and Forget may modify confirmed memory. Never
/// retrieval, never the model, and never inference.
///
/// Before this, Future Self is only asking. After it, Future Self has made a
/// promise. Only the sentence they confirmed is written. The transcript is not
/// a memory, and nothing here is spoken back. The promise stays "I'll remember
/// this." It does not become a promise to remember forever.
///
/// "Actually, no." in that same moment removes the line, so nothing remains to
/// retrieve. The moment ends when they continue. This is not the later Forget
/// control.
///
/// ```text
/// Conversation
/// ↓
/// Proposal
/// ↓
/// Not now
///       ↘
///       Done
/// ↓
/// Keep
/// ↓
/// Undo available
/// ↓
/// Actually, no.
///       ↘
///       None
/// ↓
/// Undo expires
/// ↓
/// Confirmed memory
/// ```
class ConfirmedMemories {
  const ConfirmedMemories(this._preferences);

  static const String key = 'memory.confirmed';

  final SharedPreferences _preferences;

  List<ConfirmedMemory> read() {
    final String? raw = _preferences.getString(key);
    if (raw == null || raw.isEmpty) {
      return const <ConfirmedMemory>[];
    }
    final Object? decoded = jsonDecode(raw);
    if (decoded is! List) {
      return const <ConfirmedMemory>[];
    }
    final List<ConfirmedMemory> lines = <ConfirmedMemory>[];
    for (final Object? item in decoded) {
      if (item is! Map) {
        continue;
      }
      final Object? id = item['id'];
      final Object? text = item['text'];
      final Object? confirmedAt = item['confirmedAt'];
      if (id is! String || text is! String || confirmedAt is! String) {
        continue;
      }
      if (id.isEmpty || text.trim().isEmpty) {
        continue;
      }
      final Object? state = item['state'];
      lines.add(
        ConfirmedMemory(
          id: id,
          text: text,
          confirmedAt: confirmedAt,
          state: state == ConfirmedMemory.aside
              ? ConfirmedMemory.aside
              : ConfirmedMemory.confirmed,
        ),
      );
    }
    return lines;
  }

  /// Lines a later reply may consider. This is not retrieval.
  ///
  /// A line set aside is absent here. A forgotten line is absent everywhere.
  /// Silence is still the usual choice for anything that remains.
  List<ConfirmedMemory> forLaterReflection() {
    return read()
        .where(
          (ConfirmedMemory line) => line.state == ConfirmedMemory.confirmed,
        )
        .toList();
  }

  /// Writes [text] and nothing else. The same wording is not stored twice.
  Future<ConfirmedMemory?> keep(String text, {DateTime? now}) async {
    final String sentence = text.trim();
    if (sentence.isEmpty) {
      return null;
    }
    final List<ConfirmedMemory> current = read();
    for (final ConfirmedMemory existing in current) {
      if (!MemoryProposal.sameWording(existing.text, sentence)) {
        continue;
      }
      if (existing.state == ConfirmedMemory.aside) {
        final ConfirmedMemory restored = ConfirmedMemory(
          id: existing.id,
          text: existing.text,
          confirmedAt: existing.confirmedAt,
        );
        final int index = current.indexWhere(
          (ConfirmedMemory line) => line.id == existing.id,
        );
        current[index] = restored;
        await _write(current);
        return restored;
      }
      return existing;
    }
    final DateTime stamp = (now ?? DateTime.now()).toUtc();
    final ConfirmedMemory memory = ConfirmedMemory(
      id: 'memory-${stamp.microsecondsSinceEpoch}',
      text: sentence,
      confirmedAt: stamp.toIso8601String(),
    );
    await _write(<ConfirmedMemory>[...read(), memory]);
    return memory;
  }

  /// Replaces the wording of one confirmed line.
  ///
  /// Editing replaces the previous memory. Future Self does not preserve hidden
  /// copies or combine old and new wording. The earlier words are not kept
  /// beside the new ones, and nothing outside this line is rewritten. An empty
  /// sentence does not remove it.
  Future<ConfirmedMemory?> revise(String id, String text) async {
    final String sentence = text.trim();
    if (sentence.isEmpty || id.isEmpty) {
      return null;
    }
    final List<ConfirmedMemory> lines = read();
    final int index = lines.indexWhere((ConfirmedMemory line) => line.id == id);
    if (index < 0) {
      return null;
    }
    final ConfirmedMemory current = lines[index];
    if (MemoryProposal.sameWording(current.text, sentence)) {
      return current;
    }
    final ConfirmedMemory next = ConfirmedMemory(
      id: current.id,
      text: sentence,
      confirmedAt: current.confirmedAt,
      state: current.state,
    );
    lines[index] = next;
    await _write(lines);
    return next;
  }

  /// Set aside is not Forget.
  ///
  /// A set-aside memory remains visible to the user but is invisible to
  /// Future Self. The sentence stays in the record. It is not available to a
  /// later reply.
  Future<ConfirmedMemory?> setAside(String id) async {
    final List<ConfirmedMemory> lines = read();
    final int index = lines.indexWhere((ConfirmedMemory line) => line.id == id);
    if (index < 0) {
      return null;
    }
    final ConfirmedMemory current = lines[index];
    if (current.state == ConfirmedMemory.aside) {
      return current;
    }
    final ConfirmedMemory next = ConfirmedMemory(
      id: current.id,
      text: current.text,
      confirmedAt: current.confirmedAt,
      state: ConfirmedMemory.aside,
    );
    lines[index] = next;
    await _write(lines);
    return next;
  }

  /// Removes the sentence. It is not kept in any form, including after a restart.
  Future<void> forget(String id) async {
    if (id.isEmpty) {
      return;
    }
    final List<ConfirmedMemory> next = read()
        .where((ConfirmedMemory line) => line.id != id)
        .toList();
    await _write(next);
  }

  /// Takes the promise back. The line is gone.
  Future<void> withdraw(String id) async {
    final List<ConfirmedMemory> next = read()
        .where((ConfirmedMemory line) => line.id != id)
        .toList();
    await _write(next);
  }

  Future<void> _write(List<ConfirmedMemory> lines) {
    if (lines.isEmpty) {
      return _preferences.remove(key);
    }
    return _preferences.setString(
      key,
      jsonEncode(<Map<String, String>>[
        for (final ConfirmedMemory line in lines)
          <String, String>{
            'id': line.id,
            'text': line.text,
            'confirmedAt': line.confirmedAt,
            'state': line.state,
          },
      ]),
    );
  }
}

/// The words of the promise. No saved banner, and no celebration.
abstract final class MemoryConfirmation {
  static const String keep = 'Keep';

  static const String promise = "I'll remember this.";

  static const String release = 'Actually, no.';
}
