import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/persistence/local_memory.dart';

/// One line in the only conversation.
class ChatLine {
  const ChatLine({required this.role, required this.text});

  /// `person` or `reply`. System notices stay on the screen and are not stored.
  final String role;
  final String text;

  Map<String, String> toJson() {
    return <String, String>{'role': role, 'text': text};
  }

  static ChatLine? fromJson(Object? value) {
    if (value is! Map) {
      return null;
    }
    final Object? role = value['role'];
    final Object? text = value['text'];
    if (role is! String || (role != 'person' && role != 'reply')) {
      return null;
    }
    if (text is! String || text.trim().isEmpty) {
      return null;
    }
    return ChatLine(role: role, text: text);
  }
}

/// The transcript of one conversation. This is not durable memory.
class ChatLog {
  ChatLog(this._preferences);

  static const String key = 'chat.lines';
  static const String proposalOfferedKey = 'chat.proposalOffered';

  final SharedPreferences _preferences;

  List<ChatLine> read() {
    final String? raw = _preferences.getString(key);
    if (raw == null || raw.isEmpty) {
      return const <ChatLine>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const <ChatLine>[];
      }
      return decoded
          .map(ChatLine.fromJson)
          .whereType<ChatLine>()
          .toList(growable: false);
    } catch (_) {
      return const <ChatLine>[];
    }
  }

  bool get proposalOffered => _preferences.getBool(proposalOfferedKey) ?? false;

  Future<void> markProposalOffered() {
    return _preferences.setBool(proposalOfferedKey, true);
  }

  Future<void> write(List<ChatLine> lines) {
    return _preferences.setString(
      key,
      jsonEncode(lines.map((ChatLine line) => line.toJson()).toList()),
    );
  }

  /// Removes the transcript. This does not touch confirmed memory.
  Future<void> clear() async {
    await _preferences.remove(key);
    await _preferences.remove(proposalOfferedKey);
  }
}

final Provider<ChatLog> chatLogProvider = Provider<ChatLog>((Ref ref) {
  return ChatLog(ref.watch(sharedPreferencesProvider));
});
