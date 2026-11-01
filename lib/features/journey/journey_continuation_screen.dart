import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../ui/minimal_button.dart';
import '../../ui/question_input.dart';
import '../chat/chat_log.dart';
import '../chat/chat_script.dart';
import '../chat/chat_source.dart';
import '../day/reply_paragraph.dart';
import 'journey_library.dart';
import 'journey_record.dart';
import 'journey_script.dart';

/// A new discussion linked to a record. The source itself is not rewritten.
class JourneyContinuationScreen extends ConsumerStatefulWidget {
  const JourneyContinuationScreen({super.key, required this.sourceId});

  final String sourceId;

  @override
  ConsumerState<JourneyContinuationScreen> createState() =>
      _JourneyContinuationScreenState();
}

class _JourneyContinuationScreenState
    extends ConsumerState<JourneyContinuationScreen> {
  final TextEditingController _words = TextEditingController();
  final List<ChatLine> _lines = <ChatLine>[];
  bool _busy = false;
  bool _failed = false;
  int _voice = 0;

  @override
  void initState() {
    super.initState();
    _lines.addAll(
      ref.read(journeyLibraryProvider).continuation(widget.sourceId),
    );
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final JourneyRecord? source = ref
        .watch(journeyLibraryProvider)
        .find(widget.sourceId);
    return Material(
      color: Colors.transparent,
      child: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.lg,
                AppSpacing.screen,
                AppSpacing.md,
              ),
              children: <Widget>[
                Text(
                  JourneyScript.newConversation,
                  textAlign: TextAlign.center,
                  style: text.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.lg),
                if (source == null)
                  Text(
                    JourneyScript.sourceGone,
                    textAlign: TextAlign.center,
                    style: text.bodyLarge?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  )
                else ...<Widget>[
                  Text(
                    JourneyScript.fromRecord,
                    textAlign: TextAlign.center,
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    JourneyScript.yourWords,
                    style: text.titleSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(source.userText, style: text.bodyLarge),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    JourneyScript.futureSelf,
                    style: text.titleSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    source.generatedText,
                    style: text.bodyLarge?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                for (final ChatLine line in _lines) ...<Widget>[
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    line.role == 'person'
                        ? JourneyScript.yourWords
                        : JourneyScript.futureSelf,
                    style: text.titleSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(line.text, style: text.bodyLarge),
                ],
                if (_failed) ...<Widget>[
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    ChatScript.unavailable,
                    textAlign: TextAlign.center,
                    style: text.bodyLarge,
                  ),
                  Text(
                    ChatScript.kept,
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.lg,
            ),
            child: Column(
              children: <Widget>[
                QuestionInput(
                  controller: _words,
                  hint: ChatScript.hint,
                  bringIntoView: false,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: AppSpacing.sm),
                MinimalButton(
                  label: _busy ? ChatScript.preparing : ChatScript.send,
                  onPressed: _busy || _words.text.trim().isEmpty ? null : _send,
                ),
                TextButton(
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  child: const Text(JourneyScript.back),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _send() async {
    final String text = _words.text.trim();
    if (_busy || text.isEmpty) {
      return;
    }
    final int voice = _voice + 1;
    final JourneyRecord? source = ref
        .read(journeyLibraryProvider)
        .find(widget.sourceId);
    setState(() {
      _lines.add(ChatLine(role: 'person', text: text));
      _words.clear();
      _failed = false;
      _busy = true;
      _voice = voice;
    });
    await ref
        .read(journeyLibraryProvider)
        .writeContinuation(widget.sourceId, List<ChatLine>.of(_lines));
    final ChatSource chat = ref.read(chatSourceProvider);
    if (!chat.configured) {
      if (mounted && voice == _voice) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
      return;
    }
    final List<ChatLine> turns = <ChatLine>[
      if (source != null)
        for (final JourneyTurn turn in source.turns)
          ChatLine(role: turn.person ? 'person' : 'reply', text: turn.text),
      ..._lines,
    ];
    final Object? generated = await chat.reply(ChatRequest(turns));
    if (!mounted || voice != _voice) {
      return;
    }
    final String? paragraph = ReplyParagraph.accept(generated);
    if (paragraph == null) {
      setState(() {
        _busy = false;
        _failed = true;
      });
      return;
    }
    setState(() {
      _lines.add(ChatLine(role: 'reply', text: paragraph));
      _busy = false;
      _failed = false;
    });
    await ref
        .read(journeyLibraryProvider)
        .writeContinuation(widget.sourceId, List<ChatLine>.of(_lines));
  }
}
