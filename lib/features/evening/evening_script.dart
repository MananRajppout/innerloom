/// The evening asks what remained, then lets the day be left.
abstract final class EveningScript {
  static const String title = 'Evening Reflection';

  static const String stayed = 'What stayed with you today?';

  static const String stayedHint = 'What stayed';

  static const String unfinished =
      'Is there anything that still feels unfinished?';

  static const String unfinishedHint = 'What feels unfinished';

  static const String skip = 'Skip';

  static const String back = 'Back';

  static const String continueLabel = 'Continue';

  static const String leave = 'You can leave today here.';

  static const String resume = 'Continue evening';

  /// Shown when no paragraph is accepted and nothing was named.
  static const String unnamed =
      "You don't have to find the right ending tonight. You can leave today here.";

  static String reply({required String stayed, required String unfinished}) {
    final String held = stayed.trim();
    final String open = unfinished.trim();
    if (held.isEmpty && open.isEmpty) {
      return unnamed;
    }
    if (held.isNotEmpty && open.isEmpty) {
      return 'This stayed with you: $held.';
    }
    if (held.isEmpty) {
      return 'This still feels unfinished: $open.';
    }
    return 'This stayed with you: $held. This still feels unfinished: $open.';
  }
}
