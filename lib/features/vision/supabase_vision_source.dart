import 'package:supabase_flutter/supabase_flutter.dart';

import 'vision_source.dart';

/// Asks the server for one sentence. Failure leaves their words in place.
class SupabaseVisionSource implements VisionSource {
  const SupabaseVisionSource(this._client);

  final SupabaseClient _client;

  @override
  bool get configured => true;

  @override
  Future<Object?> draft(VisionRequest request) async {
    try {
      final FunctionResponse response = await _client.functions.invoke(
        'future-self-vision',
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
