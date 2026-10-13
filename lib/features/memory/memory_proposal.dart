import 'package:shared_preferences/shared_preferences.dart';

import '../home/home_script.dart';

/// A sentence that might be kept. It is not a memory until they confirm it.
///
/// No proposal is a successful outcome. Do not treat a quiet exchange as a
/// miss, and do not tune this code toward a higher rate. A proposal is one
/// separate step after a reply is complete. One conversation offers at most
/// one. A sentence declined with "Not now" is not offered again until the
/// wording changes.
abstract final class MemoryProposal {
  static const String onlyThis = 'Only this would be kept.';

  static const String notNow = 'Not now';

  static final RegExp _request = RegExp(
    r"(?:^|[.!?]\s+)(?:please\s+remember that|remember that|i want you to remember(?:\s+that)?|keep this:)\s+(.+)$",
    caseSensitive: false,
  );

  static const List<String> _notIdentity = <String>[
    'i am a failure',
    "i'm a failure",
  ];

  /// Their own words, or null when nothing should be proposed.
  ///
  /// Null is a success. Most exchanges return null. A line is never proposed
  /// because it might make a later reply better.
  static String? consider(String text) {
    if (text.trim().isEmpty || HomeScript.needsSupport(text)) {
      return null;
    }
    String? asked;
    for (final String line in text.split('\n')) {
      final RegExpMatch? match = _request.firstMatch(line.trim());
      if (match == null) {
        continue;
      }
      final String words = (match.group(1) ?? '').trim();
      if (words.isEmpty || _refused(words)) {
        return null;
      }
      asked ??= words;
    }
    return asked;
  }

  /// One offer at most, and never a sentence they already set aside.
  static String? offer({
    required String text,
    required bool alreadyOffered,
    Iterable<String> declined = const <String>[],
  }) {
    if (alreadyOffered) {
      return null;
    }
    final String? line = consider(text);
    if (line == null) {
      return null;
    }
    for (final String prior in declined) {
      if (sameWording(prior, line)) {
        return null;
      }
    }
    return line;
  }

  /// Punctuation and capitals are not a new sentence.
  static String wordingKey(String value) {
    return value
        .toLowerCase()
        .replaceAll('\u2019', "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'[.!?]+$'), '')
        .trim();
  }

  static bool sameWording(String left, String right) {
    return wordingKey(left) == wordingKey(right);
  }

  static bool _refused(String words) {
    if (HomeScript.needsSupport(words)) {
      return true;
    }
    final String value = words
        .toLowerCase()
        .replaceAll('\u2019', "'")
        .replaceAll(RegExp(r'\s+'), ' ');
    for (final String label in _notIdentity) {
      if (value.contains(label)) {
        return true;
      }
    }
    return false;
  }
}

/// Wording they set aside. This is not durable memory and is never sent onward.
class DeclinedProposals {
  const DeclinedProposals(this._preferences);

  static const String key = 'memory.declinedProposals';

  final SharedPreferences _preferences;

  List<String> read() {
    return _preferences.getStringList(key) ?? const <String>[];
  }

  Future<void> remember(String line) {
    final String wording = MemoryProposal.wordingKey(line);
    final List<String> current = read();
    if (wording.isEmpty || current.contains(wording)) {
      return Future<void>.value();
    }
    return _preferences.setStringList(key, <String>[...current, wording]);
  }
}
