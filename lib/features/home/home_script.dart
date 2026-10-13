import '../../theme/app_durations.dart';
import 'day_clock.dart';

enum Arrival { calm, hopeful, tired, overwhelmed, restless, low, unsure }

/// The few words on the first screen after arrival.
abstract final class HomeScript {
  static const String presence = "You don't have to solve everything today.";

  static const String question = 'How are you arriving today?';

  static const String writeInstead = 'Write instead';

  static const String skip = 'Skip';

  static const String back = 'Back';

  static const String continueLabel = 'Continue';

  static const String more = 'Would you like to say a little more?';

  static const String moreHint = 'A little more';

  static const String ownWords = 'In your own words';

  static const String wordsHint = 'How you are arriving';

  static const String finish = 'Finish';

  static const String morningDoor = 'Morning Reflection';

  static const String eveningDoor = 'Evening Reflection';

  static const String saved = 'Saved.';

  static const String saveFailed = "Couldn't save this. You can try again.";

  static const String retry = 'Try again';

  static const String danger =
      'If you are in immediate danger, Emergency Reset is on this screen.';

  static const List<Arrival> arrivals = <Arrival>[
    Arrival.calm,
    Arrival.hopeful,
    Arrival.tired,
    Arrival.overwhelmed,
    Arrival.restless,
    Arrival.low,
    Arrival.unsure,
  ];

  /// Greeting first. The sentence fades in, then silence, then the question.
  static Duration get sentenceDelay => AppDurations.entrance;

  static Duration get questionDelay =>
      AppDurations.entrance +
      AppDurations.fade +
      AppDurations.linePause +
      AppDurations.linePause;

  static Duration get cardsDelay =>
      questionDelay + AppDurations.fade + AppDurations.linePause;

  static Duration get cardStagger => AppDurations.beat;

  static Duration get responseDelay => AppDurations.linePause;

  /// A returning visit keeps one breath, then the room is simply there.
  static Duration get returnDelay => AppDurations.beat;

  static String greeting(DateTime now) {
    return switch (DayClock.phase(now)) {
      DayPhase.morning => 'Good morning',
      DayPhase.afternoon => 'Good afternoon',
      DayPhase.evening => 'Good evening',
    };
  }

  /// The time-appropriate door. The other door stays available beside it.
  static String reflection(DateTime now) {
    return switch (DayClock.phase(now)) {
      DayPhase.evening => eveningDoor,
      DayPhase.morning || DayPhase.afternoon => morningDoor,
    };
  }

  static String label(Arrival arrival) {
    return switch (arrival) {
      Arrival.calm => 'Calm',
      Arrival.hopeful => 'Hopeful',
      Arrival.tired => 'Tired',
      Arrival.overwhelmed => 'Overwhelmed',
      Arrival.restless => 'Restless',
      Arrival.low => 'Low',
      Arrival.unsure => 'Not Sure',
    };
  }

  static String response(Arrival arrival) {
    return switch (arrival) {
      Arrival.calm => 'Calm can be enough for now.',
      Arrival.hopeful => 'Hopeful is a place to start.',
      Arrival.tired =>
        'Tired can make everything feel like more effort. '
            'Would you prefer a short reflection or just a moment to write?',
      Arrival.overwhelmed => 'Overwhelmed is a lot to hold. You can stop here.',
      Arrival.restless => "Restless doesn't have to be solved.",
      Arrival.low => 'Low can be named without being explained.',
      Arrival.unsure => 'Not sure is a complete answer.',
    };
  }

  static const String unnamed = 'Nothing was named. That is enough.';

  static const String wrote = 'I have what you wrote.';

  static bool needsSupport(String text) {
    final String value = text.toLowerCase();
    return value.contains('kill myself') ||
        value.contains('end my life') ||
        value.contains('suicide');
  }

  static String acknowledge({
    required Arrival? arrival,
    required String words,
    required String more,
  }) {
    final String body = arrival == null
        ? (words.trim().isEmpty ? unnamed : wrote)
        : response(arrival);
    final String spoken = '$words $more';
    if (!needsSupport(spoken)) {
      return body;
    }
    return '$body\n\n$danger';
  }
}
