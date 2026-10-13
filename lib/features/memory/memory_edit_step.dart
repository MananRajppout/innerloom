import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../ui/conversation_page.dart';
import '../../ui/minimal_button.dart';
import '../../ui/question_input.dart';
import 'memory_confirmation.dart';
import 'memory_edit.dart';
import 'memory_forget.dart';
import 'memory_proposal.dart';

/// The kept sentence, and a place to replace its words.
class MemoryEditStep extends StatefulWidget {
  const MemoryEditStep({
    super.key,
    required this.line,
    required this.onReplace,
    required this.onDecline,
  });

  final String line;
  final ValueChanged<String> onReplace;
  final VoidCallback onDecline;

  @override
  State<MemoryEditStep> createState() => _MemoryEditStepState();
}

class _MemoryEditStepState extends State<MemoryEditStep> {
  final TextEditingController _words = TextEditingController();

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  void _replace() {
    final String next = _words.text.trim();
    if (next.isEmpty) {
      return;
    }
    widget.onReplace(next);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool ready = _words.text.trim().isNotEmpty;
    return ConversationPage(
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          MinimalButton(
            label: MemoryEdit.instead,
            onPressed: ready ? _replace : null,
          ),
          TextButton(
            onPressed: widget.onDecline,
            child: const Text(MemoryProposal.notNow),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Text(
            MemoryEdit.kept,
            textAlign: TextAlign.center,
            style: text.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(widget.line, textAlign: TextAlign.center, style: text.bodyLarge),
          const SizedBox(height: AppSpacing.lg),
          QuestionInput(
            controller: _words,
            hint: MemoryEdit.hint,
            bringIntoView: false,
            onChanged: (_) => setState(() {}),
            onSubmitted: _replace,
          ),
        ],
      ),
    );
  }
}

/// The sentences that were kept. Choosing one does not change it yet.
class MemoryEditList extends StatelessWidget {
  const MemoryEditList({
    super.key,
    required this.lines,
    required this.onChoose,
    required this.onDecline,
  });

  final List<ConfirmedMemory> lines;
  final ValueChanged<String> onChoose;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return ConversationPage(
      footer: TextButton(
        onPressed: onDecline,
        child: const Text(MemoryProposal.notNow),
      ),
      child: Column(
        children: <Widget>[
          Text(
            MemoryEdit.place,
            textAlign: TextAlign.center,
            style: text.headlineSmall,
          ),
          for (final ConfirmedMemory line in lines) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            TextButton(
              onPressed: () => onChoose(line.id),
              child: Column(
                children: <Widget>[
                  Text(line.text, textAlign: TextAlign.center),
                  if (line.state == ConfirmedMemory.aside)
                    Text(
                      MemoryForget.asideMark,
                      textAlign: TextAlign.center,
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
