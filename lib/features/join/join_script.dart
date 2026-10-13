/// The words for joining. They explain the relationship before an account exists.
abstract final class JoinScript {
  static const String policyVersion = '1.0';

  static const String welcomeTitle = 'Innerloom';
  static const String welcome =
      'A quiet place to talk with a future self. You can begin, or sign in.';
  static const String begin = 'Begin';
  static const String signIn = 'Sign in';

  static const String meetTitle = 'Meet Future Self';
  static const String exampleLabel = 'An example. This is not a memory of you.';
  static const String exampleYou = 'You: I keep saying yes too quickly.';
  static const String exampleReply =
      'Future Self: You want a moment before you agree.';
  static const String disclosure =
      'Future Self is an imagined perspective, written with AI. It is not a person who has lived your day, and it is not care.';

  static const String adultTitle = 'Innerloom is for adults.';
  static const String adultBody =
      'Personal reflections are for people 18 or older.';
  static const String adultYes = 'I am 18 or older';
  static const String adultNo = "I'm not";
  static const String adultClosed =
      'Personal reflections stay closed. Emergency Reset remains available.';

  static const String termsTitle = 'Before an account';
  static const String termsBody =
      'Innerloom is not medical care. An account holds what you choose to save. These are terms version $policyVersion.';
  static const String acceptTerms = 'Accept';
  static const String declineTerms = 'Not now';
  static const String termsClosed =
      'Setup stops here. Emergency Reset remains available.';

  static const String memoryTitle = 'Durable memory is separate.';
  static const String memoryBody =
      'It stays off unless you turn it on. You can join either way.';
  static const String memoryYes = 'Keep a durable memory';
  static const String memoryNo = 'Not now';

  static const String registerTitle = 'Create an account';
  static const String signInTitle = 'Sign in';
  static const String emailHint = 'Email';
  static const String passwordHint = 'Password';
  static const String showPassword = 'Show password';
  static const String hidePassword = 'Hide password';
  static const String create = 'Create account';
  static const String recover = 'Forgot password';
  static const String emailInvalid = 'Enter an email address.';
  static const String passwordEmpty = 'Enter a password.';
  static const String passwordShort = 'Use at least 8 characters.';
  static const String ready = "I'm ready";
  static const String duplicate =
      'That email already has an account. You can sign in.';
  static const String mismatch = 'That email or password did not match.';
  static const String saveFailed = "Couldn't save this. You can try again.";

  static const String verifyTitle = 'Confirm your email';
  static const String resend = 'Resend';
  static const String changeEmail = 'Use a different email';
  static const String signOut = 'Sign out';
  static const String markVerified = 'Mark this email verified';
  static const String localMail =
      'This build cannot send mail. Confirming here marks the email verified.';
  static const String checkMail =
      'Open the message from Innerloom, then return here.';
  static const String checkAgain = 'Check again';
  static const String notVerifiedYet = "The confirmation hasn't arrived yet.";

  static const String recoverTitle = 'Reset your password';
  static const String recoverBody =
      'If an account exists for that email, the next step is a new password.';
  static const String sendReset = 'Send the next step';
  static const String choosePassword = 'Choose a new password';
  static const String savePassword = 'Save password';
  static const String resetFailed =
      "That didn't work. Check the email and try again.";

  static const String nameTitle = 'What should I call you?';
  static const String nameHint = 'Your name';
  static const String mattersTitle = 'What matters to you now?';
  static const String mattersHint = 'What matters';
  static const String qualitiesTitle = 'What qualities do you hope to develop?';
  static const String qualitiesHint = 'A quality';
  static const String skip = 'Skip';
  static const String continueLabel = 'Continue';
  static const String back = 'Back';

  static const String previewTitle = 'Only these would be kept.';
  static const String previewEmpty = 'Nothing here would be kept as memory.';
  static const String confirmMemory = 'Keep these';
  static const String continueWithout = 'Continue without memory';
  static const String remove = 'Remove';

  static const String migrateTitle = 'This device already kept a few answers.';
  static const String migrateBody =
      'You can bring them into this account, or leave them on this device.';
  static const String migrateKeep = 'Bring them in';
  static const String migrateLeave = 'Leave them here';

  static const String done = "You're in. Nothing else is asked of you.";

  static String verificationFor(String email) {
    return 'A confirmation is waiting for $email.';
  }

  static String timeZoneLine(String zone) {
    return 'Times will follow $zone.';
  }
}
