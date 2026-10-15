import 'package:shared_preferences/shared_preferences.dart';

import '../join/account_store.dart';
import 'memory_confirmation.dart';
import 'memory_proposal.dart';

/// Chooses one confirmed sentence, or none, before a reply is written.
///
/// Silence is a successful outcome. The model never sees the store. A set-aside
/// or forgotten line cannot be chosen. Date is not a way to break a tie.
abstract final class MemoryRetrieval {
  static const String mentionedKey = 'memory.lastMentioned';

  static final RegExp _conflict = RegExp(
    r"\b(?:do not|don't|dont|no longer|not anymore|never wanted)\b",
  );

  static final RegExp _askAgain = RegExp(
    r"what do you remember|what was remembered|tell me again|remind me",
  );

  static const Set<String> _skip = <String>{
    'about',
    'again',
    'always',
    'anything',
    'become',
    'been',
    'being',
    'could',
    'does',
    'doing',
    'everything',
    'feeling',
    'from',
    'going',
    'have',
    'here',
    'important',
    'just',
    'keep',
    'keeping',
    'life',
    'matter',
    'matters',
    'more',
    'much',
    'never',
    'only',
    'people',
    'please',
    'really',
    'realized',
    'remember',
    'something',
    'still',
    'that',
    'their',
    'them',
    'then',
    'there',
    'they',
    'thing',
    'things',
    'thinking',
    'this',
    'time',
    'today',
    'very',
    'want',
    'wanted',
    'what',
    'when',
    'with',
    'would',
    'your',
  };

  /// This account's store only. A failure yields silence, not a blocked reply.
  static String? fromAccount({
    required SharedPreferences preferences,
    required String message,
    required Iterable<String> conversation,
  }) {
    try {
      return safely(
        read: () => ConfirmedMemories(preferences).forLaterReflection(),
        message: message,
        conversation: conversation,
        memoryEnabled: preferences.getBool(AccountStore.memoryKey) ?? false,
        lastMentioned: preferences.getString(mentionedKey),
      );
    } catch (_) {
      return null;
    }
  }

  /// [read] is attempted once. If it throws, the reply continues without memory.
  static String? safely({
    required List<ConfirmedMemory> Function() read,
    required String message,
    required Iterable<String> conversation,
    bool memoryEnabled = true,
    String? lastMentioned,
  }) {
    try {
      return select(
        memories: read(),
        message: message,
        conversation: conversation,
        memoryEnabled: memoryEnabled,
        lastMentioned: lastMentioned,
      );
    } catch (_) {
      return null;
    }
  }

  static String? select({
    required List<ConfirmedMemory> memories,
    required String message,
    Iterable<String> conversation = const <String>[],
    bool memoryEnabled = true,
    String? lastMentioned,
  }) {
    if (!memoryEnabled || message.trim().isEmpty) {
      return null;
    }
    final bool asked = _askAgain.hasMatch(_plain(message));
    final List<_Fit> fits = <_Fit>[];
    for (final ConfirmedMemory memory in memories) {
      if (memory.state != ConfirmedMemory.confirmed) {
        continue;
      }
      final String sentence = memory.text.trim();
      if (sentence.isEmpty || _discussed(sentence, conversation)) {
        continue;
      }
      if (!asked &&
          lastMentioned != null &&
          MemoryProposal.sameWording(lastMentioned, sentence)) {
        continue;
      }
      final Set<String> words = _words(sentence);
      final Set<String> shared = words.intersection(_words(message));
      if (words.isEmpty || shared.isEmpty || shared.length * 2 < words.length) {
        continue;
      }
      if (_contradicts(message, shared)) {
        continue;
      }
      fits.add(_Fit(sentence, shared.length));
    }
    if (fits.isEmpty) {
      return null;
    }
    fits.sort((_Fit a, _Fit b) => b.score.compareTo(a.score));
    if (fits.length > 1 && fits[0].score == fits[1].score) {
      return null;
    }
    return fits.first.sentence;
  }

  static bool _contradicts(String message, Set<String> shared) {
    final String plain = _plain(message);
    if (!_conflict.hasMatch(plain)) {
      return false;
    }
    final List<String> clauses = plain.split(
      RegExp(r'[.!?]|,\s*but\b|\bbut\b|\balthough\b'),
    );
    for (final String clause in clauses) {
      if (!_conflict.hasMatch(clause)) {
        continue;
      }
      for (final String word in shared) {
        if (RegExp('\\b${RegExp.escape(word)}\\b').hasMatch(clause)) {
          return true;
        }
      }
    }
    return false;
  }

  static bool _discussed(String sentence, Iterable<String> conversation) {
    final String key = MemoryProposal.wordingKey(sentence);
    if (key.isEmpty) {
      return false;
    }
    for (final String turn in conversation) {
      if (MemoryProposal.wordingKey(turn).contains(key)) {
        return true;
      }
    }
    return false;
  }

  static String _plain(String value) {
    return value
        .toLowerCase()
        .replaceAll('\u2019', "'")
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static Set<String> _words(String value) {
    final String plain = _plain(value).replaceAll(RegExp(r"[^a-z0-9'\s]"), ' ');
    final Set<String> words = <String>{};
    for (final String raw in plain.split(' ')) {
      final String word = raw.replaceAll("'", '');
      if (word.length < 5 || _skip.contains(word)) {
        continue;
      }
      words.add(word);
    }
    return words;
  }
}

class _Fit {
  const _Fit(this.sentence, this.score);

  final String sentence;
  final int score;
}
