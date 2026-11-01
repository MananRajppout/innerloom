import 'package:supabase_flutter/supabase_flutter.dart';

import 'letter_source.dart';

/// Asks the server for one sentence. Failure leaves their topic in place.
class SupabaseLetterSource implements LetterSource {
  const SupabaseLetterSource(this._client);

  final SupabaseClient _client;

  @override
  bool get configured => true;

  @override
  Future<Object?> draft(LetterRequest request) async {
    try {
      final FunctionResponse response = await _client.functions.invoke(
        'future-self-letter',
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
