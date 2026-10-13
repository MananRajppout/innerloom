import 'package:flutter/material.dart';

import '../../theme/app_spacing.dart';
import '../../ui/conversation_page.dart';
import '../../ui/minimal_button.dart';
import 'memory_proposal.dart';

/// The sentence by itself. Leaving it does not keep it.
class MemoryProposalStep extends StatelessWidget {
  const MemoryProposalStep({
    super.key,
    required this.line,
    required this.onDecline,
  });

  final String line;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return ConversationPage(
      footer: MinimalButton(label: MemoryProposal.notNow, onPressed: onDecline),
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
