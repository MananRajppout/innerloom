import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/persistence/local_memory.dart';

import 'join_script.dart';

enum JoinStep {
  welcome,
  meet,
  adult,
  terms,
  memory,
  register,
  signIn,
  verify,
  recover,
  recoverPassword,
  migrate,
  name,
  matters,
  qualities,
  preview,
  closed,
}

enum AccountFailure {
  duplicate,
  mismatch,
  email,
  passwordEmpty,
  passwordShort,
  unverified,
  unavailable,
}

class JoinState {
  const JoinState({
    this.step = JoinStep.welcome,
    this.email = '',
    this.password = '',
    this.name = '',
    this.matters = '',
    this.qualities = '',
    this.memoryEnabled = false,
    this.memoryChosen = false,
    this.proposals = const <String>[],
    this.timeZone = 'UTC+00:00',
    this.verified = false,
    this.joined = false,
    this.sendsEmail = false,
    this.busy = false,
    this.failure,
    this.closedMessage = '',
    this.closedFrom,
  });

  final JoinStep step;
  final String email;

  /// Kept for this visit so Back can refill the field. Never written to disk.
  final String password;
  final String name;
  final String matters;
  final String qualities;
  final bool memoryEnabled;
  final bool memoryChosen;
  final List<String> proposals;
  final String timeZone;
  final bool verified;
  final bool joined;
  final bool sendsEmail;
  final bool busy;
  final AccountFailure? failure;
  final String closedMessage;
  final JoinStep? closedFrom;

  JoinState copyWith({
    JoinStep? step,
    String? email,
    String? password,
    bool clearPassword = false,
    String? name,
    String? matters,
    String? qualities,
    bool? memoryEnabled,
    bool? memoryChosen,
    List<String>? proposals,
    String? timeZone,
    bool? verified,
    bool? joined,
    bool? sendsEmail,
    bool? busy,
    AccountFailure? failure,
    bool clearFailure = false,
    String? closedMessage,
    JoinStep? closedFrom,
    bool clearClosed = false,
  }) {
    return JoinState(
      step: step ?? this.step,
      email: email ?? this.email,
      password: clearPassword ? '' : password ?? this.password,
      name: name ?? this.name,
      matters: matters ?? this.matters,
      qualities: qualities ?? this.qualities,
      memoryEnabled: memoryEnabled ?? this.memoryEnabled,
      memoryChosen: memoryChosen ?? this.memoryChosen,
      proposals: proposals ?? this.proposals,
      timeZone: timeZone ?? this.timeZone,
      verified: verified ?? this.verified,
      joined: joined ?? this.joined,
      sendsEmail: sendsEmail ?? this.sendsEmail,
      busy: busy ?? this.busy,
      failure: clearFailure ? null : failure ?? this.failure,
      closedMessage: closedMessage ?? this.closedMessage,
      closedFrom: clearClosed ? null : closedFrom ?? this.closedFrom,
    );
  }
}

abstract interface class AccountGateway {
  JoinState restore();
  bool get hasAccount;
  bool get joined;
  bool get finished;
  bool get migrated;
  bool get sendsEmail;
  String get email;
  String get preferredName;
  bool get memoryEnabled;
  List<String> get memories;
  Future<void> saveDraft(JoinState state);
  Future<void> signUp({
    required String email,
    required String password,
    required bool adult,
    required bool memoryEnabled,
    required String timeZone,
  });
  Future<void> signIn({required String email, required String password});
  Future<void> confirmEmail();
  Future<void> requestPasswordReset({required String email});
  Future<void> setPassword({required String email, required String password});
  Future<void> saveProfile({
    required String name,
    required bool memoryEnabled,
    required List<String> memories,
  });
  Future<void> markMigrated();
  Future<void> signOut();
}

/// One device account. Used when a Supabase project is not configured.
class AccountStore implements AccountGateway {
  const AccountStore(this._prefs);

  static const String userIdKey = 'account.userId';
  static const String emailKey = 'account.email';
  static const String passwordKey = 'account.passwordHash';
  static const String verifiedKey = 'account.verified';
  static const String joinedKey = 'account.joined';
  static const String finishedKey = 'account.finished';
  static const String nameKey = 'account.name';
  static const String zoneKey = 'account.timeZone';
  static const String memoryKey = 'account.memoryEnabled';
  static const String policyKey = 'account.policyVersion';
  static const String adultKey = 'account.adult';
  static const String memoriesKey = 'account.memories';
  static const String migratedKey = 'account.migrated';
  static const String stepKey = 'join.step';
  static const String draftEmailKey = 'join.email';
  static const String draftNameKey = 'join.name';
  static const String draftMattersKey = 'join.matters';
  static const String draftQualitiesKey = 'join.qualities';
  static const String draftMemoryKey = 'join.memory';
  static const String draftClosedKey = 'join.closedFrom';

  final SharedPreferences _prefs;

  @override
  bool get sendsEmail => false;

  static String hashPassword(String password) {
    return sha256.convert(utf8.encode(password)).toString();
  }

  static String deviceTimeZone([DateTime? now]) {
    final Duration offset = (now ?? DateTime.now()).timeZoneOffset;
    final String sign = offset.isNegative ? '-' : '+';
    final int hours = offset.inHours.abs();
    final int minutes = offset.inMinutes.abs() % 60;
    return 'UTC$sign${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}';
  }

  @override
  bool get hasAccount => (_prefs.getString(userIdKey) ?? '').isNotEmpty;

  @override
  bool get joined => _prefs.getBool(joinedKey) ?? false;

  @override
  bool get finished => _prefs.getBool(finishedKey) ?? false;

  @override
  String get preferredName => _prefs.getString(nameKey) ?? '';

  @override
  bool get memoryEnabled => _prefs.getBool(memoryKey) ?? false;

  @override
  List<String> get memories =>
      _prefs.getStringList(memoriesKey) ?? const <String>[];

  @override
  bool get migrated => _prefs.getBool(migratedKey) ?? false;

  @override
  String get email => _prefs.getString(emailKey) ?? '';

  @override
  JoinState restore() {
    final String? stepName = _prefs.getString(stepKey);
    final JoinStep step =
        JoinStep.values.asNameMap()[stepName] ?? JoinStep.welcome;
    final JoinStep? closedFrom = JoinStep.values
        .asNameMap()[_prefs.getString(draftClosedKey) ?? ''];
    return JoinState(
      step: joined ? JoinStep.welcome : step,
      email: _prefs.getString(draftEmailKey) ?? email,
      name: _prefs.getString(draftNameKey) ?? '',
      matters: _prefs.getString(draftMattersKey) ?? '',
      qualities: _prefs.getString(draftQualitiesKey) ?? '',
      memoryEnabled: _prefs.getBool(draftMemoryKey) ?? false,
      memoryChosen: _prefs.containsKey(draftMemoryKey),
      timeZone: _prefs.getString(zoneKey) ?? deviceTimeZone(),
      verified: _prefs.getBool(verifiedKey) ?? false,
      joined: joined,
      proposals: _prefs.getStringList(memoriesKey) ?? const <String>[],
      closedFrom: closedFrom,
      closedMessage: switch (closedFrom) {
        JoinStep.adult => JoinScript.adultClosed,
        JoinStep.terms => JoinScript.termsClosed,
        _ => '',
      },
    );
  }

  @override
  Future<void> saveDraft(JoinState state) async {
    await _prefs.setString(stepKey, state.step.name);
    await _prefs.setString(draftEmailKey, state.email);
    await _prefs.setString(draftNameKey, state.name);
    await _prefs.setString(draftMattersKey, state.matters);
    await _prefs.setString(draftQualitiesKey, state.qualities);
    if (state.memoryChosen) {
      await _prefs.setBool(draftMemoryKey, state.memoryEnabled);
    }
    if (state.step == JoinStep.closed && state.closedFrom != null) {
      await _prefs.setString(draftClosedKey, state.closedFrom!.name);
    } else {
      await _prefs.remove(draftClosedKey);
    }
  }

  @override
  Future<void> signUp({
    required String email,
    required String password,
    required bool adult,
    required bool memoryEnabled,
    required String timeZone,
  }) async {
    final String existing = (_prefs.getString(emailKey) ?? '').toLowerCase();
    if (existing.isNotEmpty && existing == email.toLowerCase()) {
      throw AccountFailure.duplicate;
    }
    await _prefs.setString(userIdKey, 'local-${email.toLowerCase()}');
    await _prefs.setString(emailKey, email);
    await _prefs.setString(passwordKey, hashPassword(password));
    await _prefs.setBool(verifiedKey, false);
    await _prefs.setBool(joinedKey, false);
    await _prefs.setBool(adultKey, adult);
    await _prefs.setBool(memoryKey, memoryEnabled);
    await _prefs.setString(policyKey, JoinScript.policyVersion);
    await _prefs.setString(zoneKey, timeZone);
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    final String stored = (_prefs.getString(emailKey) ?? '').toLowerCase();
    final String hash = _prefs.getString(passwordKey) ?? '';
    if (stored != email.toLowerCase() || hash != hashPassword(password)) {
      throw AccountFailure.mismatch;
    }
  }

  @override
  Future<void> confirmEmail() async {
    if (!hasAccount) {
      throw AccountFailure.unavailable;
    }
    await _prefs.setBool(verifiedKey, true);
  }

  @override
  Future<void> requestPasswordReset({required String email}) async {}

  @override
  Future<void> setPassword({
    required String email,
    required String password,
  }) async {
    final String stored = (_prefs.getString(emailKey) ?? '').toLowerCase();
    if (stored != email.toLowerCase()) {
      throw AccountFailure.mismatch;
    }
    await _prefs.setString(passwordKey, hashPassword(password));
  }

  @override
  Future<void> saveProfile({
    required String name,
    required bool memoryEnabled,
    required List<String> memories,
  }) async {
    await _prefs.setString(nameKey, name);
    await _prefs.setBool(memoryKey, memoryEnabled);
    await _prefs.setStringList(memoriesKey, memories);
    await _prefs.setBool(joinedKey, true);
    await _prefs.setBool(finishedKey, true);
    await _prefs.setString(policyKey, JoinScript.policyVersion);
  }

  @override
  Future<void> markMigrated() => _prefs.setBool(migratedKey, true);

  @override
  Future<void> signOut() async {
    await _prefs.setBool(joinedKey, false);
    await _prefs.remove(stepKey);
    await _prefs.remove(draftEmailKey);
    await _prefs.remove(draftNameKey);
    await _prefs.remove(draftMattersKey);
    await _prefs.remove(draftQualitiesKey);
    await _prefs.remove(draftMemoryKey);
    await _prefs.remove(draftClosedKey);
  }
}

final Provider<AccountGateway> accountGatewayProvider =
    Provider<AccountGateway>((Ref ref) {
      return AccountStore(ref.watch(sharedPreferencesProvider));
    });
