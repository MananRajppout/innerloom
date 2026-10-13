import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/persistence/local_memory.dart';
import '../onboarding/providers/onboarding_controller.dart';
import 'account_store.dart';
import 'join_script.dart';

final NotifierProvider<JoinController, JoinState> joinProvider =
    NotifierProvider<JoinController, JoinState>(JoinController.new);

class JoinController extends Notifier<JoinState> {
  Future<void> _queued = Future<void>.value();

  @override
  JoinState build() {
    final JoinState restored = _store.restore();
    return restored.copyWith(sendsEmail: _store.sendsEmail);
  }

  AccountGateway get _store => ref.read(accountGatewayProvider);

  void begin() => _go(JoinStep.meet);

  void continueMeet() => _go(JoinStep.adult);

  void toSignIn() => _go(JoinStep.signIn, clearFailure: true);

  void toRegister() => _go(JoinStep.register, clearFailure: true);

  void toRecover() => _go(JoinStep.recover, clearFailure: true);

  Future<void> back() {
    final JoinStep? previous = switch (state.step) {
      JoinStep.meet => JoinStep.welcome,
      JoinStep.adult => JoinStep.meet,
      JoinStep.terms => JoinStep.adult,
      JoinStep.memory => JoinStep.terms,
      JoinStep.register => JoinStep.memory,
      JoinStep.signIn => JoinStep.welcome,
      JoinStep.recover => JoinStep.signIn,
      JoinStep.recoverPassword => JoinStep.recover,
      JoinStep.name => JoinStep.verify,
      JoinStep.matters => JoinStep.name,
      JoinStep.qualities => JoinStep.matters,
      JoinStep.preview => JoinStep.qualities,
      _ => null,
    };
    if (previous == null || state.busy) {
      return _queued;
    }
    _go(previous, clearFailure: true);
    return _queued;
  }

  void acceptAdult() => _go(JoinStep.terms);

  Future<void> declineAdult() {
    _go(
      JoinStep.closed,
      closedMessage: JoinScript.adultClosed,
      closedFrom: JoinStep.adult,
    );
    return _queued;
  }

  void acceptTerms() => _go(JoinStep.memory);

  Future<void> declineTerms() {
    _go(
      JoinStep.closed,
      closedMessage: JoinScript.termsClosed,
      closedFrom: JoinStep.terms,
    );
    return _queued;
  }

  /// Leaves a postponed close and returns to the question that was declined.
  Future<void> reopen() {
    _go(state.closedFrom ?? JoinStep.welcome);
    return _queued;
  }

  Future<void> editEmail(String value) {
    state = state.copyWith(email: value, clearFailure: true);
    return _remember();
  }

  void editPassword(String value) {
    state = state.copyWith(password: value, clearFailure: true);
  }

  Future<void> editName(String value) {
    state = state.copyWith(name: value, clearFailure: true);
    return _remember();
  }

  Future<void> editMatters(String value) {
    state = state.copyWith(matters: value, clearFailure: true);
    return _remember();
  }

  Future<void> editQualities(String value) {
    state = state.copyWith(qualities: value, clearFailure: true);
    return _remember();
  }

  Future<void> chooseMemory(bool enabled) {
    state = state.copyWith(
      memoryEnabled: enabled,
      memoryChosen: true,
      step: JoinStep.register,
      clearFailure: true,
    );
    return _remember();
  }

  Future<void> signUp(String email, String password) async {
    if (state.busy) {
      return;
    }
    final AccountFailure? problem = _credentials(email, password);
    if (problem != null) {
      state = state.copyWith(failure: problem);
      return;
    }
    state = state.copyWith(busy: true, clearFailure: true, email: email.trim());
    try {
      await _store.signUp(
        email: email.trim(),
        password: password,
        adult: true,
        memoryEnabled: state.memoryEnabled,
        timeZone: AccountStore.deviceTimeZone(),
      );
      state = state.copyWith(
        busy: false,
        step: JoinStep.verify,
        email: email.trim(),
        timeZone: AccountStore.deviceTimeZone(),
        verified: false,
        clearPassword: true,
      );
      await _remember();
    } on AccountFailure catch (failure) {
      state = state.copyWith(busy: false, failure: failure);
    }
  }

  Future<void> signIn(String email, String password) async {
    if (state.busy) {
      return;
    }
    final AccountFailure? problem = _credentials(email, password);
    if (problem != null) {
      state = state.copyWith(failure: problem);
      return;
    }
    state = state.copyWith(busy: true, clearFailure: true);
    try {
      await _store.signIn(email: email.trim(), password: password);
      final bool verified = _store.restore().verified;
      if (verified && _store.finished) {
        final bool opened = await ref
            .read(onboardingProvider.notifier)
            .arriveFromAccount(name: _store.preferredName);
        if (!opened) {
          state = state.copyWith(
            busy: false,
            failure: AccountFailure.unavailable,
          );
          return;
        }
        await _store.saveProfile(
          name: _store.preferredName,
          memoryEnabled: _store.memoryEnabled,
          memories: _store.memories,
        );
        state = state.copyWith(
          busy: false,
          joined: true,
          verified: true,
          clearPassword: true,
        );
        return;
      }
      state = state.copyWith(
        busy: false,
        email: email.trim(),
        verified: verified,
        step: verified ? JoinStep.name : JoinStep.verify,
        clearPassword: true,
      );
      await _remember();
    } on AccountFailure catch (failure) {
      state = state.copyWith(busy: false, failure: failure);
    }
  }

  Future<void> confirmEmail() async {
    if (state.busy) {
      return;
    }
    state = state.copyWith(busy: true, clearFailure: true);
    try {
      await _store.confirmEmail();
      final bool migrate =
          ref.read(localMemoryProvider).restore().completed && !_store.migrated;
      state = state.copyWith(
        busy: false,
        verified: true,
        step: migrate ? JoinStep.migrate : JoinStep.name,
      );
      await _remember();
    } on AccountFailure catch (failure) {
      state = state.copyWith(busy: false, failure: failure);
    }
  }

  Future<void> requestReset(String email) async {
    if (state.busy) {
      return;
    }
    if (!_emailOk(email)) {
      state = state.copyWith(failure: AccountFailure.email);
      return;
    }
    await _store.requestPasswordReset(email: email.trim());
    state = state.copyWith(
      busy: false,
      email: email.trim(),
      step: _store.sendsEmail ? JoinStep.recover : JoinStep.recoverPassword,
      clearFailure: true,
    );
    await _remember();
  }

  Future<void> saveNewPassword(String password) async {
    if (state.busy) {
      return;
    }
    if (password.isEmpty) {
      state = state.copyWith(failure: AccountFailure.passwordEmpty);
      return;
    }
    if (password.length < 8) {
      state = state.copyWith(failure: AccountFailure.passwordShort);
      return;
    }
    state = state.copyWith(busy: true, clearFailure: true);
    try {
      await _store.setPassword(email: state.email, password: password);
      state = state.copyWith(
        busy: false,
        step: JoinStep.signIn,
        clearPassword: true,
      );
      await _remember();
    } on AccountFailure catch (failure) {
      state = state.copyWith(busy: false, failure: failure);
    }
  }

  Future<void> submitName(String value) =>
      _personal(name: value.trim(), next: JoinStep.matters);

  Future<void> skipName() => _personal(name: '', next: JoinStep.matters);

  Future<void> submitMatters(String value) =>
      _personal(matters: value.trim(), next: JoinStep.qualities);

  Future<void> skipMatters() =>
      _personal(matters: '', next: JoinStep.qualities);

  Future<void> submitQualities(String value) =>
      _personal(qualities: value.trim(), next: JoinStep.preview);

  Future<void> skipQualities() =>
      _personal(qualities: '', next: JoinStep.preview);

  void removeProposal(String text) {
    final List<String> next = <String>[
      for (final String line in state.proposals)
        if (line != text) line,
    ];
    state = state.copyWith(proposals: next);
  }

  Future<void> keepMemories() => _finish(state.proposals);

  Future<void> finishWithoutMemory() => _finish(const <String>[]);

  Future<void> bringDeviceAnswers() async {
    final local = ref.read(localMemoryProvider).restore();
    await _store.markMigrated();
    state = state.copyWith(
      name: local.name,
      matters: local.whatMatters,
      qualities: local.currentLoop,
      step: state.memoryEnabled ? JoinStep.preview : JoinStep.name,
      proposals: _lines(local.whatMatters, local.currentLoop),
    );
    await _remember();
    if (!state.memoryEnabled && state.name.isEmpty) {
      await _finish(const <String>[]);
    }
  }

  Future<void> leaveDeviceAnswers() async {
    await _store.markMigrated();
    state = state.copyWith(
      name: '',
      matters: '',
      qualities: '',
      proposals: const <String>[],
      step: JoinStep.name,
    );
    await _remember();
  }

  Future<void> signOut() async {
    await _store.signOut();
    await ref.read(onboardingProvider.notifier).leaveAccount();
    state = JoinState(timeZone: AccountStore.deviceTimeZone());
  }

  Future<void> _personal({
    String? name,
    String? matters,
    String? qualities,
    required JoinStep next,
  }) async {
    final JoinState updated = state.copyWith(
      name: name,
      matters: matters,
      qualities: qualities,
      step: next,
      proposals: _lines(matters ?? state.matters, qualities ?? state.qualities),
      clearFailure: true,
    );
    state = updated;
    await _remember();
    if (next == JoinStep.preview && !state.memoryEnabled) {
      await _finish(const <String>[]);
    }
  }

  Future<void> _finish(List<String> memories) async {
    if (state.busy) {
      return;
    }
    final bool keepMemory = state.memoryEnabled && memories.isNotEmpty;
    state = state.copyWith(busy: true, clearFailure: true);
    final bool opened = await ref
        .read(onboardingProvider.notifier)
        .arriveFromAccount(name: state.name);
    if (!opened) {
      state = state.copyWith(busy: false, failure: AccountFailure.unavailable);
      return;
    }
    await _store.saveProfile(
      name: state.name,
      memoryEnabled: keepMemory,
      memories: keepMemory ? memories : const <String>[],
    );
    state = state.copyWith(
      busy: false,
      joined: true,
      memoryEnabled: keepMemory,
      proposals: keepMemory ? memories : const <String>[],
    );
  }

  void _go(
    JoinStep step, {
    bool clearFailure = true,
    String? closedMessage,
    JoinStep? closedFrom,
  }) {
    if (state.busy) {
      return;
    }
    final bool closing = step == JoinStep.closed;
    state = state.copyWith(
      step: step,
      clearFailure: clearFailure,
      closedMessage: closing ? closedMessage : '',
      closedFrom: closing ? closedFrom : null,
      clearClosed: !closing,
    );
    _remember();
  }

  /// Writes drafts one at a time, so a fast Back cannot erase the latest step.
  Future<void> _remember() {
    final JoinState snapshot = state;
    final Future<void> done = _queued.then((_) => _store.saveDraft(snapshot));
    _queued = done.catchError((Object _) {});
    return done;
  }

  List<String> _lines(String matters, String qualities) {
    return <String>[
      if (matters.trim().isNotEmpty) matters.trim(),
      if (qualities.trim().isNotEmpty) qualities.trim(),
    ];
  }

  AccountFailure? _credentials(String email, String password) {
    if (!_emailOk(email)) {
      return AccountFailure.email;
    }
    if (password.isEmpty) {
      return AccountFailure.passwordEmpty;
    }
    if (password.length < 8) {
      return AccountFailure.passwordShort;
    }
    return null;
  }

  bool _emailOk(String email) {
    final String value = email.trim();
    final int at = value.indexOf('@');
    return at > 0 && value.indexOf('.', at) > at + 1;
  }
}
