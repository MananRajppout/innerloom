import 'package:supabase_flutter/supabase_flutter.dart';

import 'reply_source.dart';

/// Asks the server for one paragraph. Failure leaves the fixed sentence in place.
class SupabaseReplySource implements ReplySource {
  const SupabaseReplySource(this._client);

  final SupabaseClient _client;

  @override
  bool get configured => true;

  @override
  Future<Object?> generate(ReplyRequest request) async {
    try {
      final FunctionResponse response = await _client.functions.invoke(
        'future-self-reply',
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
