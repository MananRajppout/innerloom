import 'package:supabase_flutter/supabase_flutter.dart';

import 'account_store.dart';
import 'join_script.dart';

/// Cloud account. Drafts still live on the device so a closed app can resume.
class SupabaseAccountGateway implements AccountGateway {
  SupabaseAccountGateway(this._client, this._local);

  final SupabaseClient _client;
  final AccountStore _local;

  static Future<void> start({required String url, required String anonKey}) {
    return Supabase.initialize(url: url, publishableKey: anonKey);
  }

  @override
  bool get sendsEmail => true;

  @override
  bool get hasAccount => _client.auth.currentUser != null || _local.hasAccount;

  @override
  bool get joined => _local.joined;

  @override
  bool get finished => _local.finished;

  @override
  bool get migrated => _local.migrated;

  @override
  String get email => _client.auth.currentUser?.email ?? _local.email;

  @override
  String get preferredName => _local.preferredName;

  @override
  bool get memoryEnabled => _local.memoryEnabled;

  @override
  List<String> get memories => _local.memories;

  @override
  JoinState restore() {
    final JoinState local = _local.restore();
    final User? user = _client.auth.currentUser;
    return local.copyWith(
      sendsEmail: true,
      email: user?.email ?? local.email,
      verified: user?.emailConfirmedAt != null,
      joined: _local.joined && user != null,
    );
  }

  @override
  Future<void> saveDraft(JoinState state) => _local.saveDraft(state);

  @override
  Future<void> signUp({
    required String email,
    required String password,
    required bool adult,
    required bool memoryEnabled,
    required String timeZone,
  }) async {
    try {
      final AuthResponse response = await _client.auth.signUp(
        email: email,
        password: password,
      );
      if (response.user == null) {
        throw AccountFailure.unavailable;
      }
    } on AuthException catch (error) {
      final String message = error.message.toLowerCase();
      if (message.contains('already')) {
        throw AccountFailure.duplicate;
      }
      throw AccountFailure.unavailable;
    }
    await _local.signUp(
      email: email,
      password: password,
      adult: adult,
      memoryEnabled: memoryEnabled,
      timeZone: timeZone,
    );
    await _writeConsent(memoryEnabled: memoryEnabled, timeZone: timeZone);
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _client.auth.signInWithPassword(email: email, password: password);
    } on AuthException {
      throw AccountFailure.mismatch;
    }
    try {
      await _local.signIn(email: email, password: password);
    } on AccountFailure {
      try {
        await _local.signUp(
          email: email,
          password: password,
          adult: true,
          memoryEnabled: _local.memoryEnabled,
          timeZone: _local.restore().timeZone,
        );
      } on AccountFailure {
        // The cloud password was accepted. The device record already exists.
      }
    }
  }

  @override
  Future<void> confirmEmail() async {
    try {
      await _client.auth.refreshSession();
    } on AuthException {
      throw AccountFailure.unverified;
    }
    if (_client.auth.currentUser?.emailConfirmedAt == null) {
      throw AccountFailure.unverified;
    }
    await _local.confirmEmail();
  }

  @override
  Future<void> requestPasswordReset({required String email}) async {
    try {
      await _client.auth.resetPasswordForEmail(email);
    } on AuthException {
      throw AccountFailure.unavailable;
    }
  }

  @override
  Future<void> setPassword({
    required String email,
    required String password,
  }) async {
    try {
      await _client.auth.updateUser(UserAttributes(password: password));
    } on AuthException {
      throw AccountFailure.unavailable;
    }
    await _local.setPassword(email: email, password: password);
  }

  @override
  Future<void> saveProfile({
    required String name,
    required bool memoryEnabled,
    required List<String> memories,
  }) async {
    final String? userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw AccountFailure.unavailable;
    }
    final String zone = _local.restore().timeZone;
    await _client.from('profiles').upsert(<String, Object>{
      'user_id': userId,
      'preferred_name': name,
      'time_zone': zone,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
    await _client.from('settings').upsert(<String, Object>{
      'user_id': userId,
      'history_enabled': true,
      'history_ai_enabled': false,
      'memory_enabled': memoryEnabled,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
    if (memories.isNotEmpty) {
      await _client.from('memories').insert(<Map<String, Object>>[
        for (final String text in memories)
          <String, Object>{
            'user_id': userId,
            'text': text,
            'state': 'confirmed',
            'confirmed_at': DateTime.now().toUtc().toIso8601String(),
          },
      ]);
    }
    await _local.saveProfile(
      name: name,
      memoryEnabled: memoryEnabled,
      memories: memories,
    );
  }

  @override
  Future<void> markMigrated() => _local.markMigrated();

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
    await _local.signOut();
  }

  Future<void> _writeConsent({
    required bool memoryEnabled,
    required String timeZone,
  }) async {
    final String? userId = _client.auth.currentUser?.id;
    if (userId == null) {
      return;
    }
    final String now = DateTime.now().toUtc().toIso8601String();
    await _client.from('consent_events').insert(<Map<String, Object>>[
      <String, Object>{
        'user_id': userId,
        'purpose': 'terms',
        'policy_version': JoinScript.policyVersion,
        'decision': 'accepted',
        'effective_at': now,
      },
      <String, Object>{
        'user_id': userId,
        'purpose': 'adult',
        'policy_version': JoinScript.policyVersion,
        'decision': 'confirmed',
        'effective_at': now,
      },
      <String, Object>{
        'user_id': userId,
        'purpose': 'durable_memory',
        'policy_version': JoinScript.policyVersion,
        'decision': memoryEnabled ? 'accepted' : 'declined',
        'effective_at': now,
      },
    ]);
    await _client.from('profiles').upsert(<String, Object>{
      'user_id': userId,
      'preferred_name': '',
      'time_zone': timeZone,
    });
    await _client.from('settings').upsert(<String, Object>{
      'user_id': userId,
      'memory_enabled': memoryEnabled,
    });
  }
}
