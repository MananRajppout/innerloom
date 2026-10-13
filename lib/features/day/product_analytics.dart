import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/app_info.dart';
import '../../core/persistence/local_memory.dart';

/// Names that may be recorded. Nothing else is accepted, and no personal text.
abstract final class AnalyticsEvents {
  static const String completedOnboarding = 'completed_onboarding';
  static const String morningStarted = 'morning_started';
  static const String morningFinished = 'morning_finished';
  static const String chatStarted = 'chat_started';
  static const String chatFinished = 'chat_finished';
  static const String memoryAccepted = 'memory_accepted';
  static const String memoryRejected = 'memory_rejected';
  static const String journeyOpened = 'journey_opened';
  static const String mirrorOpened = 'mirror_opened';
  static const String letterCreated = 'letter_created';
  static const String resetOpened = 'reset_opened';

  static const Set<String> allowlist = <String>{
    completedOnboarding,
    morningStarted,
    morningFinished,
    chatStarted,
    chatFinished,
    memoryAccepted,
    memoryRejected,
    journeyOpened,
    mirrorOpened,
    letterCreated,
    resetOpened,
  };
}

class AnalyticsRecord {
  const AnalyticsRecord({
    required this.event,
    required this.occurredAt,
    required this.appVersion,
  });

  final String event;
  final String occurredAt;
  final String appVersion;

  Map<String, Object> toJson() {
    return <String, Object>{
      'event': event,
      'occurredAt': occurredAt,
      'appVersion': appVersion,
    };
  }
}

class ProductAnalytics {
  ProductAnalytics(
    this._prefs,
    this._client, {
    this.publish,
  });

  static const String key = 'analytics.events';

  final SharedPreferences _prefs;
  final SupabaseClient? _client;

  /// Test seam. Production sends through [_client] and ignores the result.
  final Future<void> Function(AnalyticsRecord record)? publish;

  List<AnalyticsRecord> records() {
    final String raw = _prefs.getString(key) ?? '[]';
    final List<Object?> decoded = jsonDecode(raw) as List<Object?>;
    return <AnalyticsRecord>[
      for (final Object? item in decoded)
        () {
          final Map<String, Object?> json = (item! as Map)
              .cast<String, Object?>();
          return AnalyticsRecord(
            event: json['event']! as String,
            occurredAt: json['occurredAt']! as String,
            appVersion: json['appVersion']! as String,
          );
        }(),
    ];
  }

  /// Local bookkeeping only. A cloud failure is discarded and never thrown.
  Future<void> record(String event) async {
    if (!AnalyticsEvents.allowlist.contains(event)) {
      return;
    }
    final AnalyticsRecord next = AnalyticsRecord(
      event: event,
      occurredAt: DateTime.now().toUtc().toIso8601String(),
      appVersion: AppInfo.version,
    );
    try {
      final List<AnalyticsRecord> all = <AnalyticsRecord>[...records(), next];
      await _prefs.setString(
        key,
        jsonEncode(<Map<String, Object>>[
          for (final AnalyticsRecord e in all) e.toJson(),
        ]),
      );
    } catch (_) {
      return;
    }
    unawaited(_send(next));
  }

  Future<void> _send(AnalyticsRecord next) async {
    try {
      final Future<void> Function(AnalyticsRecord record)? send = publish;
      if (send != null) {
        await send(next);
        return;
      }
      final SupabaseClient? client = _client;
      final String? userId = client?.auth.currentUser?.id;
      if (client == null || userId == null) {
        return;
      }
      await client.from('analytics_events').insert(<String, Object>{
        'user_id': userId,
        'event': next.event,
        'occurred_at': next.occurredAt,
        'app_version': next.appVersion,
      });
    } catch (_) {}
  }
}

final Provider<SupabaseClient?> analyticsClientProvider =
    Provider<SupabaseClient?>((Ref ref) => null);

final Provider<ProductAnalytics> productAnalyticsProvider =
    Provider<ProductAnalytics>((Ref ref) {
      return ProductAnalytics(
        ref.watch(sharedPreferencesProvider),
        ref.watch(analyticsClientProvider),
      );
    });
