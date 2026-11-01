import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'chat_log.dart';

/// What the phone may send. The prompt stays on the server.
class ChatRequest {
  const ChatRequest(this.lines, {this.memory, this.vision, this.letter});

  static const int lineLimit = 24;
  static const int textLimit = 500;

  final List<ChatLine> lines;

  /// One confirmed sentence, or none. The store itself is never sent.
  final String? memory;

  /// The current vision, or none. Older versions are never sent.
  final String? vision;

  /// One chosen letter, or none. The letter store is never sent.
  final String? letter;

  Map<String, Object> toJson() {
    final Iterable<ChatLine> recent = lines.length <= lineLimit
        ? lines
        : lines.sublist(lines.length - lineLimit);
    final Map<String, Object> body = <String, Object>{
      'turns': recent
          .map(
            (ChatLine line) => <String, String>{
              'role': line.role,
              'text': _clip(line.text),
            },
          )
          .toList(growable: false),
    };
    final String? line = memory == null ? null : _clip(memory!);
    if (line != null && line.isNotEmpty && !line.contains('\n')) {
      body['memory'] = line;
    }
    final String? direction = vision == null ? null : _clip(vision!);
    if (direction != null &&
        direction.isNotEmpty &&
        !direction.contains('\n')) {
      body['vision'] = direction;
    }
    final String? kept = letter == null ? null : _clip(letter!);
    if (kept != null && kept.isNotEmpty && !kept.contains('\n')) {
      body['letter'] = kept;
    }
    return body;
  }

  static String _clip(String value) {
    final String trimmed = value.trim();
    if (trimmed.length <= textLimit) {
      return trimmed;
    }
    return trimmed.substring(0, textLimit);
  }
}

/// An authorised chat route. [configured] is false until that route is wired.
abstract interface class ChatSource {
  bool get configured;

  /// A map the paragraph checker understands, or null when no reply is ready.
  Future<Object?> reply(ChatRequest request);
}

/// No network call. The person's words stay, and no paragraph is invented.
class FixedChatSource implements ChatSource {
  const FixedChatSource();

  @override
  bool get configured => false;

  @override
  Future<Object?> reply(ChatRequest request) async {
    return null;
  }
}

final Provider<ChatSource> chatSourceProvider = Provider<ChatSource>((Ref ref) {
  return const FixedChatSource();
});
