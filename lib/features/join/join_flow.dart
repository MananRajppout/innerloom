import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../ui/conversation_page.dart';
import '../../ui/minimal_button.dart';
import '../../ui/question_input.dart';
import 'account_store.dart';
import 'join_controller.dart';
import 'join_script.dart';

class JoinFlow extends ConsumerWidget {
  const JoinFlow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final JoinState state = ref.watch(joinProvider);
    final JoinController controller = ref.read(joinProvider.notifier);
    final TextTheme text = Theme.of(context).textTheme;
    return ConversationPage(
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: <Widget>[
            Text(
              _title(state),
              textAlign: TextAlign.center,
              style: text.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              _body(state),
              textAlign: TextAlign.center,
              style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
            ),
            if (state.failure != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Text(
                _failure(state),
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: AppColors.error),
              ),
            ],
            if (state.step == JoinStep.preview)
              for (final String line in state.proposals) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                Text(line, textAlign: TextAlign.center, style: text.titleSmall),
                TextButton(
                  onPressed: state.busy
                      ? null
                      : () => controller.removeProposal(line),
                  child: const Text(JoinScript.remove),
                ),
              ],
            const SizedBox(height: AppSpacing.lg),
            _footer(context, state, controller),
          ],
        ),
      ),
    );
  }

  String _title(JoinState state) {
    return switch (state.step) {
      JoinStep.welcome => JoinScript.welcomeTitle,
      JoinStep.meet => JoinScript.meetTitle,
      JoinStep.adult => JoinScript.adultTitle,
      JoinStep.terms => JoinScript.termsTitle,
      JoinStep.memory => JoinScript.memoryTitle,
      JoinStep.register => JoinScript.registerTitle,
      JoinStep.signIn => JoinScript.signInTitle,
      JoinStep.verify => JoinScript.verifyTitle,
      JoinStep.recover || JoinStep.recoverPassword => JoinScript.recoverTitle,
      JoinStep.migrate => JoinScript.migrateTitle,
      JoinStep.name => JoinScript.nameTitle,
      JoinStep.matters => JoinScript.mattersTitle,
      JoinStep.qualities => JoinScript.qualitiesTitle,
      JoinStep.preview => JoinScript.previewTitle,
      JoinStep.closed => JoinScript.welcomeTitle,
    };
  }

  String _body(JoinState state) {
    return switch (state.step) {
      JoinStep.welcome => JoinScript.welcome,
      JoinStep.meet =>
        '${JoinScript.exampleLabel}\n\n${JoinScript.exampleYou}\n${JoinScript.exampleReply}\n\n${JoinScript.disclosure}',
      JoinStep.adult => JoinScript.adultBody,
      JoinStep.terms => JoinScript.termsBody,
      JoinStep.memory => JoinScript.memoryBody,
      JoinStep.register || JoinStep.signIn => '',
      JoinStep.verify =>
        '${JoinScript.verificationFor(state.email)}\n\n${state.sendsEmail ? JoinScript.checkMail : JoinScript.localMail}\n\n${JoinScript.timeZoneLine(state.timeZone)}',
      JoinStep.recover => JoinScript.recoverBody,
      JoinStep.recoverPassword => JoinScript.choosePassword,
      JoinStep.migrate => JoinScript.migrateBody,
      JoinStep.name || JoinStep.matters || JoinStep.qualities => '',
      JoinStep.preview =>
        state.proposals.isEmpty
            ? JoinScript.previewEmpty
            : JoinScript.previewTitle,
      JoinStep.closed => state.closedMessage,
    };
  }

  String _failure(JoinState state) {
    return switch (state.failure) {
      AccountFailure.duplicate => JoinScript.duplicate,
      AccountFailure.mismatch => JoinScript.mismatch,
      AccountFailure.email => JoinScript.emailInvalid,
      AccountFailure.passwordEmpty => JoinScript.passwordEmpty,
      AccountFailure.passwordShort => JoinScript.passwordShort,
      AccountFailure.unverified => JoinScript.notVerifiedYet,
      AccountFailure.unavailable => JoinScript.saveFailed,
      null => '',
    };
  }

  Widget _footer(
    BuildContext context,
    JoinState state,
    JoinController controller,
  ) {
    return switch (state.step) {
      JoinStep.welcome => _actions(<Widget>[
        MinimalButton(label: JoinScript.begin, onPressed: controller.begin),
        TextButton(
          onPressed: controller.toSignIn,
          child: const Text(JoinScript.signIn),
        ),
      ]),
      JoinStep.meet => _actions(<Widget>[
        MinimalButton(
          label: JoinScript.continueLabel,
          onPressed: controller.continueMeet,
        ),
        TextButton(
          onPressed: controller.back,
          child: const Text(JoinScript.back),
        ),
      ]),
      JoinStep.adult => _actions(<Widget>[
        MinimalButton(
          label: JoinScript.adultYes,
          onPressed: controller.acceptAdult,
        ),
        TextButton(
          onPressed: controller.declineAdult,
          child: const Text(JoinScript.adultNo),
        ),
        TextButton(
          onPressed: controller.back,
          child: const Text(JoinScript.back),
        ),
      ]),
      JoinStep.terms => _actions(<Widget>[
        MinimalButton(
          label: JoinScript.acceptTerms,
          onPressed: controller.acceptTerms,
        ),
        TextButton(
          onPressed: controller.declineTerms,
          child: const Text(JoinScript.declineTerms),
        ),
        TextButton(
          onPressed: controller.back,
          child: const Text(JoinScript.back),
        ),
      ]),
      JoinStep.memory => _actions(<Widget>[
        MinimalButton(
          label: JoinScript.memoryYes,
          onPressed: () => controller.chooseMemory(true),
        ),
        TextButton(
          onPressed: () => controller.chooseMemory(false),
          child: const Text(JoinScript.memoryNo),
        ),
        TextButton(
          onPressed: controller.back,
          child: const Text(JoinScript.back),
        ),
      ]),
      JoinStep.register => _Credentials(
        key: const ValueKey<String>('register'),
        state: state,
        submitLabel: JoinScript.create,
        onSubmit: controller.signUp,
        onEditEmail: controller.editEmail,
        onEditPassword: controller.editPassword,
        onBack: controller.back,
      ),
      JoinStep.signIn => _Credentials(
        key: const ValueKey<String>('sign-in'),
        state: state,
        submitLabel: JoinScript.signIn,
        onSubmit: controller.signIn,
        onEditEmail: controller.editEmail,
        onEditPassword: controller.editPassword,
        onBack: controller.back,
        onRecover: controller.toRecover,
      ),
      JoinStep.verify => _actions(<Widget>[
        MinimalButton(
          label: state.sendsEmail
              ? JoinScript.checkAgain
              : JoinScript.markVerified,
          onPressed: state.busy ? null : controller.confirmEmail,
        ),
        TextButton(
          onPressed: state.busy ? null : controller.toRegister,
          child: const Text(JoinScript.changeEmail),
        ),
        TextButton(
          onPressed: state.busy ? null : controller.signOut,
          child: const Text(JoinScript.signOut),
        ),
      ]),
      JoinStep.recover => _EmailOnly(
        key: const ValueKey<String>('recover'),
        initial: state.email,
        label: JoinScript.sendReset,
        onChanged: controller.editEmail,
        onSubmit: controller.requestReset,
        onBack: controller.back,
      ),
      JoinStep.recoverPassword => _PasswordOnly(
        key: const ValueKey<String>('recover-password'),
        initial: state.password,
        onChanged: controller.editPassword,
        onSubmit: controller.saveNewPassword,
        onBack: controller.back,
        busy: state.busy,
      ),
      JoinStep.migrate => _actions(<Widget>[
        MinimalButton(
          label: JoinScript.migrateKeep,
          onPressed: state.busy ? null : controller.bringDeviceAnswers,
        ),
        TextButton(
          onPressed: state.busy ? null : controller.leaveDeviceAnswers,
          child: const Text(JoinScript.migrateLeave),
        ),
      ]),
      JoinStep.name => _Answer(
        key: const ValueKey<String>('name'),
        hint: JoinScript.nameHint,
        initial: state.name,
        onChanged: controller.editName,
        onSubmit: controller.submitName,
        onSkip: controller.skipName,
        onBack: controller.back,
      ),
      JoinStep.matters => _Answer(
        key: const ValueKey<String>('matters'),
        hint: JoinScript.mattersHint,
        initial: state.matters,
        onChanged: controller.editMatters,
        onSubmit: controller.submitMatters,
        onSkip: controller.skipMatters,
        onBack: controller.back,
      ),
      JoinStep.qualities => _Answer(
        key: const ValueKey<String>('qualities'),
        hint: JoinScript.qualitiesHint,
        initial: state.qualities,
        onChanged: controller.editQualities,
        onSubmit: controller.submitQualities,
        onSkip: controller.skipQualities,
        onBack: controller.back,
      ),
      JoinStep.preview => _actions(<Widget>[
        if (state.memoryEnabled && state.proposals.isNotEmpty)
          MinimalButton(
            label: JoinScript.confirmMemory,
            onPressed: state.busy ? null : controller.keepMemories,
          ),
        TextButton(
          onPressed: state.busy ? null : controller.finishWithoutMemory,
          child: const Text(JoinScript.continueWithout),
        ),
        TextButton(
          onPressed: state.busy ? null : controller.back,
          child: const Text(JoinScript.back),
        ),
      ]),
      JoinStep.closed => _actions(<Widget>[
        MinimalButton(
          label: state.closedFrom == JoinStep.terms
              ? JoinScript.ready
              : JoinScript.back,
          onPressed: controller.reopen,
        ),
      ]),
    };
  }

  Widget _actions(List<Widget> children) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < children.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          children[i],
        ],
      ],
    );
  }
}

class _Answer extends StatefulWidget {
  const _Answer({
    super.key,
    required this.hint,
    required this.initial,
    required this.onChanged,
    required this.onSubmit,
    required this.onSkip,
    required this.onBack,
  });

  final String hint;
  final String initial;
  final ValueChanged<String> onChanged;
  final Future<void> Function(String value) onSubmit;
  final Future<void> Function() onSkip;
  final VoidCallback onBack;

  @override
  State<_Answer> createState() => _AnswerState();
}

class _AnswerState extends State<_Answer> {
  late final TextEditingController _text = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        QuestionInput(
          controller: _text,
          hint: widget.hint,
          onChanged: widget.onChanged,
          onSubmitted: () => widget.onSubmit(_text.text),
        ),
        const SizedBox(height: AppSpacing.sm),
        MinimalButton(
          label: JoinScript.continueLabel,
          onPressed: () => widget.onSubmit(_text.text),
        ),
        TextButton(
          onPressed: () => widget.onSkip(),
          child: const Text(JoinScript.skip),
        ),
        TextButton(
          onPressed: widget.onBack,
          child: const Text(JoinScript.back),
        ),
      ],
    );
  }
}

class _Credentials extends StatefulWidget {
  const _Credentials({
    super.key,
    required this.state,
    required this.submitLabel,
    required this.onSubmit,
    required this.onEditEmail,
    required this.onEditPassword,
    required this.onBack,
    this.onRecover,
  });

  final JoinState state;
  final String submitLabel;
  final Future<void> Function(String email, String password) onSubmit;
  final ValueChanged<String> onEditEmail;
  final ValueChanged<String> onEditPassword;
  final VoidCallback onBack;
  final VoidCallback? onRecover;

  @override
  State<_Credentials> createState() => _CredentialsState();
}

class _CredentialsState extends State<_Credentials> {
  late final TextEditingController _email = TextEditingController(
    text: widget.state.email,
  );
  late final TextEditingController _password = TextEditingController(
    text: widget.state.password,
  );
  bool _show = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String? localError = _localError();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        QuestionInput(
          controller: _email,
          hint: JoinScript.emailHint,
          keyboardType: TextInputType.emailAddress,
          textCapitalization: TextCapitalization.none,
          autofillHints: const <String>[AutofillHints.email],
          onChanged: (String value) {
            widget.onEditEmail(value);
            setState(() {});
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        QuestionInput(
          controller: _password,
          hint: JoinScript.passwordHint,
          obscureText: !_show,
          autofillHints: const <String>[AutofillHints.password],
          onChanged: (String value) {
            widget.onEditPassword(value);
            setState(() {});
          },
        ),
        TextButton(
          onPressed: () => setState(() => _show = !_show),
          child: Text(
            _show ? JoinScript.hidePassword : JoinScript.showPassword,
          ),
        ),
        if (localError != null)
          Text(
            localError,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppColors.error),
          ),
        const SizedBox(height: AppSpacing.sm),
        MinimalButton(
          label: widget.submitLabel,
          onPressed: widget.state.busy || localError != null
              ? null
              : () => widget.onSubmit(_email.text, _password.text),
        ),
        if (widget.onRecover != null)
          TextButton(
            onPressed: widget.onRecover,
            child: const Text(JoinScript.recover),
          ),
        TextButton(
          onPressed: widget.onBack,
          child: const Text(JoinScript.back),
        ),
      ],
    );
  }

  String? _localError() {
    final String email = _email.text;
    final String password = _password.text;
    if (email.isEmpty && password.isEmpty) {
      return null;
    }
    if (email.isEmpty || !_emailOk(email)) {
      return JoinScript.emailInvalid;
    }
    if (password.isEmpty) {
      return JoinScript.passwordEmpty;
    }
    if (password.length < 8) {
      return JoinScript.passwordShort;
    }
    return null;
  }

  bool _emailOk(String email) {
    final String value = email.trim();
    final int at = value.indexOf('@');
    return at > 0 && value.indexOf('.', at) > at + 1;
  }
}

class _EmailOnly extends StatefulWidget {
  const _EmailOnly({
    super.key,
    required this.initial,
    required this.label,
    required this.onChanged,
    required this.onSubmit,
    required this.onBack,
  });

  final String initial;
  final String label;
  final ValueChanged<String> onChanged;
  final Future<void> Function(String email) onSubmit;
  final VoidCallback onBack;

  @override
  State<_EmailOnly> createState() => _EmailOnlyState();
}

class _EmailOnlyState extends State<_EmailOnly> {
  late final TextEditingController _email = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        QuestionInput(
          controller: _email,
          hint: JoinScript.emailHint,
          keyboardType: TextInputType.emailAddress,
          textCapitalization: TextCapitalization.none,
          onChanged: widget.onChanged,
        ),
        const SizedBox(height: AppSpacing.sm),
        MinimalButton(
          label: widget.label,
          onPressed: () => widget.onSubmit(_email.text),
        ),
        TextButton(
          onPressed: widget.onBack,
          child: const Text(JoinScript.back),
        ),
      ],
    );
  }
}

class _PasswordOnly extends StatefulWidget {
  const _PasswordOnly({
    super.key,
    required this.initial,
    required this.onChanged,
    required this.onSubmit,
    required this.onBack,
    required this.busy,
  });

  final String initial;
  final ValueChanged<String> onChanged;
  final Future<void> Function(String password) onSubmit;
  final VoidCallback onBack;
  final bool busy;

  @override
  State<_PasswordOnly> createState() => _PasswordOnlyState();
}

class _PasswordOnlyState extends State<_PasswordOnly> {
  late final TextEditingController _password = TextEditingController(
    text: widget.initial,
  );
  bool _show = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        QuestionInput(
          controller: _password,
          hint: JoinScript.passwordHint,
          obscureText: !_show,
          onChanged: (String value) {
            widget.onChanged(value);
            setState(() {});
          },
        ),
        TextButton(
          onPressed: () => setState(() => _show = !_show),
          child: Text(
            _show ? JoinScript.hidePassword : JoinScript.showPassword,
          ),
        ),
        MinimalButton(
          label: JoinScript.savePassword,
          onPressed: widget.busy ? null : () => widget.onSubmit(_password.text),
        ),
        TextButton(
          onPressed: widget.onBack,
          child: const Text(JoinScript.back),
        ),
      ],
    );
  }
}
