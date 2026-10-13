import 'package:supabase_flutter/supabase_flutter.dart';

import 'chat_source.dart';

/// Asks the server for one paragraph. Failure leaves the transcript as it is.
class SupabaseChatSource implements ChatSource {
  const SupabaseChatSource(this._client);

  final SupabaseClient _client;

  @override
  bool get configured => true;

  @override
  Future<Object?> reply(ChatRequest request) async {
    try {
      final FunctionResponse response = await _client.functions.invoke(
        'future-self-chat',
        body: request.toJson(),
      );
      final Object? data = response.data;
      if (data is Map && data['unavailable'] == true) {
        return null;
      }
      return data;
    } catch (_) {
      return null;
    }
  }
}
