/// The morning asks for room, then stops.
abstract final class MorningScript {
  static const String title = 'Morning Reflection';

  static const String intention = 'What would you like to make room for today?';

  static const String intentionHint = 'What deserves room';

  static const String difficulty = 'What might make that difficult?';

  static const String difficultyHint = 'What may be difficult';

  static const String skip = 'Skip';

  static const String back = 'Back';

  static const String continueLabel = 'Continue';

  static const String finish = 'Finish';

  static const String keep = 'You can change this before it is kept.';

  static const String resume = 'Continue morning';

  static String reply({required String intention, required String difficulty}) {
    final String room = intention.trim();
    final String hard = difficulty.trim();
    if (room.isEmpty && hard.isEmpty) {
      return 'Nothing was named. The morning can stay that way.';
    }
    if (room.isNotEmpty && hard.isEmpty) {
      return 'You want to make room for $room.';
    }
    if (room.isEmpty) {
      return 'You named what may be difficult: $hard.';
    }
    return 'You want to make room for $room. You also named $hard.';
  }
}
