/// A message kept for later. The day is an invitation, not a lock.
abstract final class LetterScript {
  static const String title = 'Future Letters';

  static const String empty = 'A letter you write for later will be kept here.';

  static const String write = 'Write a letter';

  static const String yours = "I'll write this";

  static const String ask = 'Ask Future Self';

  static const String yourWords = 'Your words';

  static const String futureSelf = 'Future Self';

  static const String changed = 'You changed the draft.';

  static const String topic = 'What should the letter be about?';

  static const String hint = 'The letter';

  static const String keep = 'Keep this letter';

  static const String saved = 'Kept.';

  static const String help = 'Help me say this';

  static const String draftMissing =
      "A draft isn't available. Your words are still here.";

  static const String discard = 'Discard this draft';

  static const String unsaved = 'Not kept yet.';

  static const String includeMatters = 'Include what matters';

  static const String leaveMatters = 'Leave what matters out';

  static const String includeSentence = 'Include this';

  static const String leaveSentence = 'Leave this out';

  static const String noticeOn = 'Tell me when it is ready';

  static const String noticeOff = "Don't send a notice";

  static const String noticeYes =
      'The notice will say a letter is ready. It will not contain the letter.';

  static const String noticeNo = 'No notice will be sent.';

  static const String informOn = 'Use this in replies';

  static const String informOff = 'Leave this out of replies';

  static const String informsYes = 'Replies can use this letter.';

  static const String informsNo = 'Replies leave this letter out.';

  static const String ready = 'A letter is ready.';

  static const String open = 'Read it';

  static const String notNow = 'Not now';

  static const String early =
      'You can read this whenever you want. The day is an invitation.';

  static const String changeDay = 'Change the day';

  static const String edit = 'Edit';

  static const String useEdit = 'Keep this wording';

  static const String delete = 'Delete this letter';

  static const String deleteBody = 'This letter will be removed.';

  static const String deleteConfirm = 'Delete this letter';

  static const String home = 'Home';

  static const String back = 'Back';

  static const String device = 'On this device.';

  /// The only notice copy. It never includes the letter.
  static const String noticeCopy = 'A letter is ready.';
}
