import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A topic and only the context the person selected. The prompt stays on the server.
class LetterRequest {
  const LetterRequest({required this.topic, this.context = const <String>[]});

  static const int fieldLimit = 500;

  final String topic;
  final List<String> context;

  Map<String, Object> toJson() {
    return <String, Object>{
      'feature': 'letter',
      'fields': <String, String>{
        'topic': _clip(topic),
        'context': _clip(context.join(' ')),
      },
    };
  }

  static String _clip(String value) {
    final String trimmed = value.trim();
    if (trimmed.length <= fieldLimit) {
      return trimmed;
    }
    return trimmed.substring(0, fieldLimit);
  }
}

/// An authorised draft route. [configured] is false until that route is wired.
abstract interface class LetterSource {
  bool get configured;

  /// A map the paragraph checker understands, or null when no draft is ready.
  Future<Object?> draft(LetterRequest request);
}

/// No network call. Their topic stays, and no letter is invented.
class FixedLetterSource implements LetterSource {
  const FixedLetterSource();

  @override
  bool get configured => false;

  @override
  Future<Object?> draft(LetterRequest request) async {
    return null;
  }
}

final Provider<LetterSource> letterSourceProvider = Provider<LetterSource>((
  Ref ref,
) {
  return const FixedLetterSource();
});
