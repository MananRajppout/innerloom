import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The current answer. This is data for the server, not a prompt.
class ReplyRequest {
  const ReplyRequest({required this.feature, required this.fields});

  static const int fieldLimit = 500;

  final String feature;
  final Map<String, String> fields;

  factory ReplyRequest.arrival({
    required String card,
    required String words,
    required String more,
  }) {
    return ReplyRequest(
      feature: 'arrival',
      fields: <String, String>{
        'card': _clip(card),
        'words': _clip(words),
        'more': _clip(more),
      },
    );
  }

  factory ReplyRequest.morning({
    required String intention,
    required String difficulty,
  }) {
    return ReplyRequest(
      feature: 'morning',
      fields: <String, String>{
        'intention': _clip(intention),
        'difficulty': _clip(difficulty),
      },
    );
  }

  Map<String, Object> toJson() {
    return <String, Object>{'feature': feature, 'fields': fields};
  }

  static String _clip(String value) {
    final String trimmed = value.trim();
    if (trimmed.length <= fieldLimit) {
      return trimmed;
    }
    return trimmed.substring(0, fieldLimit);
  }
}

/// An authorised route. [configured] is false until that route is wired.
abstract interface class ReplySource {
  bool get configured;

  /// A map the paragraph checker understands, or null to keep the fixed sentence.
  Future<Object?> generate(ReplyRequest request);
}

/// Phase A voice. No network call.
class FixedReplySource implements ReplySource {
  const FixedReplySource();

  @override
  bool get configured => false;

  @override
  Future<Object?> generate(ReplyRequest request) async {
    return null;
  }
}

final Provider<ReplySource> replySourceProvider = Provider<ReplySource>((
  Ref ref,
) {
  return const FixedReplySource();
});
