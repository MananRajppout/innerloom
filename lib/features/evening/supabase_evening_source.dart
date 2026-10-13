import 'package:supabase_flutter/supabase_flutter.dart';

import 'evening_source.dart';

/// Asks the server for one paragraph. Failure leaves the fixed sentence in place.
class SupabaseEveningSource implements EveningSource {
  const SupabaseEveningSource(this._client);

  final SupabaseClient _client;

  @override
  bool get configured => true;

  @override
  Future<Object?> generate(EveningRequest request) async {
    try {
      final FunctionResponse response = await _client.functions.invoke(
        'future-self-evening',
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
