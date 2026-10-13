import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/persistence/local_memory.dart';
import '../models/onboarding_answers.dart';

/// Arrival for this launch. A finished arrival is restored before the first frame.
final NotifierProvider<OnboardingController, OnboardingAnswers>
onboardingProvider = NotifierProvider<OnboardingController, OnboardingAnswers>(
  OnboardingController.new,
);

class OnboardingController extends Notifier<OnboardingAnswers> {
  @override
  OnboardingAnswers build() => ref.read(localMemoryProvider).restore();

  void advance() {
    final OnboardingStep? next = switch (state.step) {
      OnboardingStep.arrival => OnboardingStep.introduction,
      OnboardingStep.introduction => OnboardingStep.name,
      OnboardingStep.promise => OnboardingStep.permission,
      _ => null,
    };
    if (next == null) {
      return;
    }
    state = state.copyWith(step: next);
  }

  void back() {
    final OnboardingStep? previous = switch (state.step) {
      OnboardingStep.introduction => OnboardingStep.arrival,
      OnboardingStep.name => OnboardingStep.introduction,
      OnboardingStep.whatMatters => OnboardingStep.name,
      OnboardingStep.currentLoop => OnboardingStep.whatMatters,
      OnboardingStep.promise => OnboardingStep.currentLoop,
      OnboardingStep.permission => OnboardingStep.promise,
      OnboardingStep.complete => OnboardingStep.permission,
      OnboardingStep.arrival => null,
    };
    if (previous == null) {
      return;
    }
    state = state.copyWith(step: previous);
  }

  void submitName(String name) {
    if (state.step != OnboardingStep.name) {
      return;
    }
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      return;
    }
    state = state.copyWith(name: trimmed, step: OnboardingStep.whatMatters);
  }

  void submitWhatMatters(String value) {
    if (state.step != OnboardingStep.whatMatters) {
      return;
    }
    final String trimmed = value.trim();
    if (trimmed.isEmpty) {
      return;
    }
    state = state.copyWith(
      whatMatters: trimmed,
      step: OnboardingStep.currentLoop,
    );
  }

  void submitCurrentLoop(String value) {
    if (state.step != OnboardingStep.currentLoop) {
      return;
    }
    final String trimmed = value.trim();
    if (trimmed.isEmpty) {
      return;
    }
    state = state.copyWith(currentLoop: trimmed, step: OnboardingStep.promise);
  }

  void chooseMemory(bool allowed) {
    if (state.step != OnboardingStep.permission) {
      return;
    }
    state = state.copyWith(
      mayRemember: allowed,
      updateMemory: true,
      step: OnboardingStep.complete,
    );
  }

  void hear(OnboardingStep step) {
    if (state.heard.contains(step)) {
      return;
    }
    state = state.copyWith(heard: <OnboardingStep>{...state.heard, step});
  }

  /// Drops the account-specific local record. The device returns to join.
  Future<void> leaveAccount() async {
    const OnboardingAnswers empty = OnboardingAnswers();
    await ref.read(localMemoryProvider).remember(empty);
    state = empty;
  }

  /// Opens the current home from an account, without walking the old arrival.
  ///
  /// A preferred name is kept for the greeting. Statements that belong to
  /// durable memory are not written here.
  Future<bool> arriveFromAccount({required String name}) async {
    final OnboardingAnswers finished = OnboardingAnswers(
      step: OnboardingStep.complete,
      name: name.trim(),
      mayRemember: name.trim().isNotEmpty,
      completed: true,
      heard: const <OnboardingStep>{OnboardingStep.complete},
    );
    try {
      await ref.read(localMemoryProvider).remember(finished);
    } catch (_) {
      return false;
    }
    state = finished;
    return true;
  }

  /// Records the end of arrival. False when this step cannot finish yet,
  /// or when the write does not land.
  Future<bool> beginToday() async {
    if (state.step != OnboardingStep.complete) {
      return false;
    }
    final OnboardingAnswers finished = state.completed
        ? state
        : state.copyWith(completed: true);
    try {
      await ref.read(localMemoryProvider).remember(finished);
    } catch (_) {
      return false;
    }
    if (!state.completed) {
      state = finished;
    }
    return true;
  }
}
