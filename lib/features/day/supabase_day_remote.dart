import 'package:supabase_flutter/supabase_flutter.dart';

import 'day_log.dart';

/// Owner-scoped reflection rows. The payload has no analytics text.
class SupabaseDayRemote implements DayRemote {
  const SupabaseDayRemote(this._client);

  final SupabaseClient _client;

  @override
  Future<void> upsert(DayEntry entry) async {
    final String? userId = _client.auth.currentUser?.id;
    if (userId == null) {
      return;
    }
    await _client.from('reflections').upsert(<String, Object>{
      'id': entry.id,
      'user_id': userId,
      'type': entry.kind.name,
      'reflection_date': entry.reflectionDate,
      'user_text': entry.userText,
      'response': entry.response,
      'created_at': entry.createdAt,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }
}
