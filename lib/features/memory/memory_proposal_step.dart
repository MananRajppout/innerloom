import 'package:flutter/material.dart';

import '../../theme/app_spacing.dart';
import '../../ui/conversation_page.dart';
import '../../ui/minimal_button.dart';
import 'memory_confirmation.dart';
import 'memory_proposal.dart';

/// The sentence by itself. Keeping it is a separate choice.
class MemoryProposalStep extends StatelessWidget {
  const MemoryProposalStep({
    super.key,
    required this.line,
    required this.onKeep,
    required this.onDecline,
  });

  final String line;
  final VoidCallback? onKeep;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return ConversationPage(
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          MinimalButton(label: MemoryConfirmation.keep, onPressed: onKeep),
          TextButton(
            onPressed: onDecline,
            child: const Text(MemoryProposal.notNow),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Text(
            MemoryProposal.onlyThis,
            textAlign: TextAlign.center,
            style: text.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(line, textAlign: TextAlign.center, style: text.bodyLarge),
        ],
      ),
    );
  }
}
