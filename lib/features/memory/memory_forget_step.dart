import 'package:flutter/material.dart';

import '../../ui/conversation_page.dart';
import '../../ui/minimal_button.dart';
import '../../theme/app_spacing.dart';
import 'memory_edit.dart';
import 'memory_forget.dart';
import 'memory_proposal.dart';

/// The sentence, and the two ways it can leave later reflection.
///
/// The words on this step are what a destructive choice removes.
class MemoryForgetStep extends StatelessWidget {
  const MemoryForgetStep({
    super.key,
    required this.line,
    required this.canSetAside,
    required this.onAside,
    required this.onForget,
    required this.onDecline,
  });

  final String line;
  final bool canSetAside;
  final VoidCallback onAside;
  final VoidCallback onForget;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return ConversationPage(
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (canSetAside)
            TextButton(
              onPressed: onAside,
              child: const Text(MemoryForget.aside),
            ),
          MinimalButton(label: MemoryForget.forget, onPressed: onForget),
          TextButton(
            onPressed: onDecline,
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
          Text(line, textAlign: TextAlign.center, style: text.bodyLarge),
        ],
      ),
    );
  }
}
