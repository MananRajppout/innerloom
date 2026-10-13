import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/persistence/local_memory.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../ui/conversation_page.dart';
import '../../ui/minimal_button.dart';
import '../../ui/question_input.dart';
import '../day/day_log.dart';
import '../day/reply_paragraph.dart';
import '../home/home_script.dart';
import '../memory/memory_confirmation.dart';
import '../memory/memory_promise_note.dart';
import '../memory/memory_proposal.dart';
import '../memory/memory_proposal_step.dart';
import 'evening_script.dart';
import 'evening_source.dart';

/// Two optional prompts, one paragraph, then the day can be left.
class EveningScreen extends ConsumerStatefulWidget {
  const EveningScreen({
    super.key,
    required this.now,
    required this.onClose,
    required this.onSaved,
  });

  final DateTime Function() now;
  final VoidCallback onClose;
  final VoidCallback onSaved;

  @override
  ConsumerState<EveningScreen> createState() => _EveningScreenState();
}

class _EveningScreenState extends ConsumerState<EveningScreen> {
  late final TextEditingController _stayed;
  late final TextEditingController _unfinished;
  int _step = 0;
  bool _busy = false;
  bool _failed = false;
  String? _id;
  bool _askedClosing = false;
  Object? _generated;
  int _voiceToken = 0;
  String? _proposal;
  String? _promiseId;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    final EveningDraft draft = _log.eveningDraft();
    _stayed = TextEditingController(text: draft.stayed);
    _unfinished = TextEditingController(text: draft.unfinished);
    _step = draft.step.clamp(0, 2);
  }

  DayLog get _log => ref.read(dayLogProvider);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_step == 2 && !_askedClosing) {
      _askedClosing = true;
      _ask();
    }
  }

  void _ask() {
    _voiceToken += 1;
    final int token = _voiceToken;
    _generated = null;
    final EveningSource source = ref.read(eveningSourceProvider);
    if (!source.configured) {
      return;
    }
    final String stayed = _stayed.text.trim();
    final String unfinished = _unfinished.text.trim();
    source
        .generate(EveningRequest(stayed: stayed, unfinished: unfinished))
        .then((Object? body) {
          if (!mounted || token != _voiceToken || _step != 2) {
            return;
          }
          if (_stayed.text.trim() != stayed ||
              _unfinished.text.trim() != unfinished) {
            return;
          }
          setState(() => _generated = body);
        }, onError: (Object _, StackTrace _) {});
  }

  String _line() {
    final String fixed = EveningScript.reply(
      stayed: _stayed.text,
      unfinished: _unfinished.text,
    );
    final String body = ReplyParagraph.accept(_generated) ?? fixed;
    final String spoken = '${_stayed.text} ${_unfinished.text}';
    if (!HomeScript.needsSupport(spoken)) {
      return body;
    }
    return '$body\n\n${HomeScript.danger}';
  }

  @override
  void dispose() {
    _stayed.dispose();
    _unfinished.dispose();
    super.dispose();
  }

  Future<void> _keepDraft() {
    return _log.saveEveningDraft(
      EveningDraft(
        stayed: _stayed.text,
        unfinished: _unfinished.text,
        step: _step,
      ),
    );
  }

  Future<void> _forward() async {
    if (_step == 0) {
      setState(() => _step = 1);
      await _keepDraft();
      return;
    }
    setState(() => _step = 2);
    _askedClosing = true;
    _ask();
    await _keepDraft();
  }

  Future<void> _back() async {
    if (_busy) {
      return;
    }
    if (_saved) {
      widget.onClose();
      return;
    }
    if (_step == 0) {
      await _keepDraft();
      widget.onClose();
      return;
    }
    setState(() {
      _step -= 1;
      _failed = false;
      _askedClosing = false;
    });
    _voiceToken += 1;
    await _keepDraft();
  }

  Future<void> _finish() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _failed = false;
    });
    _voiceToken += 1;
    final DateTime now = widget.now();
    _id ??= 'evening-${now.microsecondsSinceEpoch}';
    final String stayed = _stayed.text.trim();
    final String unfinished = _unfinished.text.trim();
    final DayEntry entry = DayEntry(
      id: _id!,
      kind: DayKind.evening,
      reflectionDate: DayLog.dateOf(now),
      userText: <String>[
        if (stayed.isNotEmpty) stayed,
        if (unfinished.isNotEmpty) unfinished,
      ].join('\n'),
      response: _line(),
      status: DayStatus.pending,
      createdAt: now.toUtc().toIso8601String(),
    );
    final DayEntry saved = await _log.save(entry);
    if (!mounted) {
      return;
    }
    if (saved.status == DayStatus.failed) {
      setState(() {
        _busy = false;
        _failed = true;
      });
      return;
    }
    await _log.clearEveningDraft();
    _saved = true;
    final String? proposal = MemoryProposal.offer(
      text: saved.userText,
      alreadyOffered: false,
      declined: DeclinedProposals(ref.read(sharedPreferencesProvider)).read(),
    );
    if (proposal != null) {
      setState(() {
        _busy = false;
        _proposal = proposal;
      });
      widget.onSaved();
      return;
    }
    widget.onSaved();
    widget.onClose();
  }

  Future<void> _declineProposal() async {
    final String? line = _proposal;
    if (line != null) {
      await DeclinedProposals(ref.read(sharedPreferencesProvider))
          .remember(line);
    }
    widget.onClose();
  }

  Future<void> _keepProposal() async {
    final String? line = _proposal;
    if (line == null || _busy) {
      return;
    }
    setState(() => _busy = true);
    final ConfirmedMemory? memory = await ConfirmedMemories(
      ref.read(sharedPreferencesProvider),
    ).keep(line);
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _proposal = null;
      _promiseId = memory?.id;
    });
  }

  Future<void> _releasePromise() async {
    final String? id = _promiseId;
    if (id == null) {
      return;
    }
    await ConfirmedMemories(ref.read(sharedPreferencesProvider)).withdraw(id);
    if (!mounted) {
      return;
    }
    setState(() => _promiseId = null);
  }

  Future<void> _skip() async {
    if (_step == 0) {
      _stayed.text = '';
    } else if (_step == 1) {
      _unfinished.text = '';
    }
    await _forward();
  }

  @override
  Widget build(BuildContext context) {
    final String? proposal = _proposal;
    if (proposal != null) {
      return MemoryProposalStep(
        line: proposal,
        onKeep: _busy
            ? null
            : () {
                _keepProposal();
              },
        onDecline: () {
          _declineProposal();
        },
      );
    }
    final TextTheme text = Theme.of(context).textTheme;
    return ConversationPage(
      footer: _step == 2
          ? MinimalButton(
              label: _failed ? HomeScript.retry : EveningScript.leave,
              onPressed: _busy
                  ? null
                  : _saved
                  ? widget.onClose
                  : _finish,
            )
          : MinimalButton(
              label: EveningScript.continueLabel,
              onPressed: _forward,
            ),
      child: Column(
        children: <Widget>[
          Text(
            _step == 0
                ? EveningScript.stayed
                : _step == 1
                ? EveningScript.unfinished
                : EveningScript.title,
            textAlign: TextAlign.center,
            style: text.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_step == 0)
            QuestionInput(
              controller: _stayed,
              hint: EveningScript.stayedHint,
              onChanged: (_) => _keepDraft(),
            ),
          if (_step == 1)
            QuestionInput(
              controller: _unfinished,
              hint: EveningScript.unfinishedHint,
              onChanged: (_) => _keepDraft(),
            ),
          if (_step == 2) ...<Widget>[
            Text(
              _line(),
              textAlign: TextAlign.center,
              style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
            ),
            if (_promiseId != null)
              MemoryPromiseNote(
                onRelease: () {
                  _releasePromise();
                },
              ),
          ],
          if (_failed) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Text(
              HomeScript.saveFailed,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: AppColors.error),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          if (_step < 2)
            TextButton(
              onPressed: _busy ? null : _skip,
              child: const Text(EveningScript.skip),
            ),
          TextButton(
            onPressed: _busy ? null : _back,
            child: const Text(EveningScript.back),
          ),
        ],
      ),
    );
  }
}
