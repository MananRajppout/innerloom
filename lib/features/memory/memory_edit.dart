import 'memory_confirmation.dart';

/// A correction of a sentence they already confirmed.
///
/// Editing replaces the previous memory. Future Self does not preserve hidden
/// copies or combine old and new wording. The new words replace the old ones.
/// Future Self does not defend the earlier line. The transcript stays as it
/// was written.
abstract final class MemoryEdit {
  static const String place = 'What was kept';

  static const String kept = 'This was kept.';

  static const String instead = 'Use this instead';

  static const String hint = 'What it should say';

  static final RegExp _wrong = RegExp(
    r"that isn'?t what i meant|that is not what i meant|that'?s not what i meant",
    caseSensitive: false,
  );

  /// The one line they are correcting, or null when it should not be offered.
  ///
  /// Null is a success. Several lines and no way to tell which one means
  /// nothing is opened.
  static ConfirmedMemory? correction({
    required String text,
    required List<ConfirmedMemory> lines,
  }) {
    if (lines.isEmpty || text.trim().isEmpty) {
      return null;
    }
    final String plain = text
        .toLowerCase()
        .replaceAll('\u2019', "'")
        .replaceAll(RegExp(r'\s+'), ' ');
    if (!_wrong.hasMatch(plain)) {
      return null;
    }
    if (lines.length == 1) {
      return lines.single;
    }
    final List<ConfirmedMemory> named = lines
        .where(
          (ConfirmedMemory line) => plain.contains(line.text.toLowerCase()),
        )
        .toList();
    if (named.length == 1) {
      return named.single;
    }
    return null;
  }
}
