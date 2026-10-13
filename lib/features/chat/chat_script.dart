/// The few words around a conversation. The model does not choose them.
abstract final class ChatScript {
  static const String door = 'Chat';

  static const String invitation = 'What would you like to talk about today?';

  static const String begin =
      "There's no right place to begin. You can start wherever today feels most real.";

  static const String hint = 'What is on your mind';

  static const String send = 'Send';

  static const String leave = "That's enough for today";

  static const String preparing = 'Preparing a reply...';

  static const String unavailable = "I couldn't respond this time.";

  static const String kept = 'Your words are still here.';

  static const String retry = 'Try again';
}
