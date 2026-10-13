import 'memory_confirmation.dart';

/// A request to take a confirmed sentence out of later reflection, or to
/// remove it.
///
/// Set aside is not Forget. A set-aside memory remains visible to the user
/// but is invisible to Future Self. Forgetting removes it. Nothing is kept
/// for later quality, and nothing is only hidden.
///
/// Saying so is not enough. The sentence stays until they use the control.
abstract final class MemoryForget {
  static const String aside = 'Set this aside';

  static const String forget = 'Forget this memory';

  static const String asideMark = 'Set aside';

  static final RegExp _ask = RegExp('forget that', caseSensitive: false);

  /// The one line they named, or null when nothing should be opened.
  ///
  /// Null is a success. Several lines and no way to tell which one means
  /// nothing is opened.
  static ConfirmedMemory? request({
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
    if (!_ask.hasMatch(plain)) {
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
