/// Static Reset words. They ship in the app and do not wait on a model.
abstract final class ResetScript {
  static const String title = 'Emergency Reset';

  static const String entry =
      'A few quiet minutes. Nothing here is saved, and nothing is sent.';

  static const String start = 'Start a Reset';
  static const String urgent = 'Urgent help';
  static const String stop = 'Stop';
  static const String continueLabel = 'Continue';
  static const String notHelping = "This isn't helping";
  static const String another = 'Another way';

  static const String notice =
      'If you can, notice the room you are in. A comfortable position is enough. You do not have to close your eyes, and your breath can stay as it is.';

  static const List<String> senses = <String>[
    'Look at one object near you.',
    'Feel one place you are supported.',
    'Notice a sound that is already here.',
  ];

  static const String close = "You can stop here whenever you're ready.";

  static const String finish = 'Finish';
  static const String talk = 'Talk with Future Self';
  static const String reach = 'Consider reaching someone';

  static const String helpLimit =
      'Innerloom cannot contact anyone for you, and no one is watching after you leave.';

  static const String genericHelp =
      'Contact your local emergency services. Innerloom does not know where you are, and it cannot place the call.';

  static const String call = 'Call emergency services';
  static const String changeCountry = 'Change country';

  static String reviewed(DateTime day) {
    const List<String> months = <String>[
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
    return 'Resources reviewed ${day.day} ${months[day.month - 1]} ${day.year}.';
  }
}
