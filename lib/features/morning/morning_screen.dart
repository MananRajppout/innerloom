import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/persistence/local_memory.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../ui/conversation_page.dart';
import '../../ui/minimal_button.dart';
import '../../ui/question_input.dart';
import '../day/day_log.dart';
import '../day/product_analytics.dart';
import '../day/reply_paragraph.dart';
import '../day/reply_source.dart';
import '../home/home_script.dart';
import '../memory/memory_confirmation.dart';
import '../memory/memory_promise_note.dart';
import '../memory/memory_proposal.dart';
import '../memory/memory_proposal_step.dart';
import 'morning_script.dart';

/// Two optional prompts, one static reply, then home.
class MorningScreen extends ConsumerStatefulWidget {
  const MorningScreen({
    super.key,
    required this.now,
    required this.onClose,
    required this.onSaved,
  });

  final DateTime Function() now;
  final VoidCallback onClose;
  final VoidCallback onSaved;

  @override
  ConsumerState<MorningScreen> createState() => _MorningScreenState();
}

class _MorningScreenState extends ConsumerState<MorningScreen> {
  late final TextEditingController _intention;
  late final TextEditingController _difficulty;
  int _step = 0;
  bool _busy = false;
  bool _failed = false;
  String? _id;
  bool _started = false;
  bool _askedClosing = false;
  Object? _generated;
  int _voiceToken = 0;
  String? _proposal;
  String? _promiseId;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    final MorningDraft draft = _log.draft();
    _intention = TextEditingController(text: draft.intention);
    _difficulty = TextEditingController(text: draft.difficulty);
    _step = draft.step.clamp(0, 2);
  }

  DayLog get _log => ref.read(dayLogProvider);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    ref.read(productAnalyticsProvider).record(AnalyticsEvents.morningStarted);
    if (_step == 2 && !_askedClosing) {
      _askedClosing = true;
      _askMorning();
    }
  }

  void _askMorning() {
    _voiceToken += 1;
    final int token = _voiceToken;
    _generated = null;
    final ReplySource source = ref.read(replySourceProvider);
    if (!source.configured) {
      return;
    }
    final String intention = _intention.text.trim();
    final String difficulty = _difficulty.text.trim();
    source
        .generate(
          ReplyRequest.morning(intention: intention, difficulty: difficulty),
        )
        .then((Object? body) {
          if (!mounted || token != _voiceToken || _step != 2) {
            return;
          }
          if (_intention.text.trim() != intention ||
              _difficulty.text.trim() != difficulty) {
            return;
          }
          setState(() => _generated = body);
        }, onError: (Object _, StackTrace _) {});
  }

  String _morningLine() {
    return ReplyVoice.morning(
      fixed: MorningScript.reply(
        intention: _intention.text,
        difficulty: _difficulty.text,
      ),
      generated: _generated,
    );
  }

  @override
  void dispose() {
    _intention.dispose();
    _difficulty.dispose();
    super.dispose();
  }

  Future<void> _keepDraft() {
    return _log.saveDraft(
      MorningDraft(
        intention: _intention.text,
        difficulty: _difficulty.text,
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
    _askMorning();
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
    });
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
    _id ??= 'morning-${now.microsecondsSinceEpoch}';
    final String intention = _intention.text.trim();
    final String difficulty = _difficulty.text.trim();
    final DayEntry entry = DayEntry(
      id: _id!,
      kind: DayKind.morning,
      reflectionDate: DayLog.dateOf(now),
      userText: <String>[
        if (intention.isNotEmpty) intention,
        if (difficulty.isNotEmpty) difficulty,
      ].join('\n'),
      response: _morningLine(),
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
    await _log.clearDraft();
    _saved = true;
    ref.read(productAnalyticsProvider).record(AnalyticsEvents.morningFinished);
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
      _intention.text = '';
    } else if (_step == 1) {
      _difficulty.text = '';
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
    final String intention = _intention.text.trim();
    return ConversationPage(
      footer: _step == 2
          ? MinimalButton(
              label: _failed ? HomeScript.retry : MorningScript.finish,
              onPressed: _busy
                  ? null
                  : _saved
                  ? widget.onClose
                  : _finish,
            )
          : MinimalButton(
              label: MorningScript.continueLabel,
              onPressed: _forward,
            ),
      child: Column(
        children: <Widget>[
          Text(
            _step == 0
                ? MorningScript.intention
                : _step == 1
                ? MorningScript.difficulty
                : MorningScript.title,
            textAlign: TextAlign.center,
            style: text.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_step == 0)
            QuestionInput(
              controller: _intention,
              hint: MorningScript.intentionHint,
              onChanged: (_) => _keepDraft(),
            ),
          if (_step == 1)
            QuestionInput(
              controller: _difficulty,
              hint: MorningScript.difficultyHint,
              onChanged: (_) => _keepDraft(),
            ),
          if (_step == 2) ...<Widget>[
            Text(
              _morningLine(),
              textAlign: TextAlign.center,
              style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
            ),
            if (_promiseId != null)
              MemoryPromiseNote(
                onRelease: () {
                  _releasePromise();
                },
              ),
            if (!_saved && intention.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              Text(
                MorningScript.keep,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              QuestionInput(
                controller: _intention,
                hint: MorningScript.intentionHint,
                onChanged: (_) {
                  _voiceToken += 1;
                  _generated = null;
                  setState(() {});
                },
              ),
            ],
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
              child: const Text(MorningScript.skip),
            ),
          TextButton(
            onPressed: _busy ? null : _back,
            child: const Text(MorningScript.back),
          ),
        ],
      ),
    );
  }
}
