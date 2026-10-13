import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'memory_confirmation.dart';

/// The promise, once, in the conversation they returned to.
///
/// It can be taken back here. It does not announce itself again.
class MemoryPromiseNote extends StatelessWidget {
  const MemoryPromiseNote({super.key, required this.onRelease});

  final VoidCallback onRelease;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      children: <Widget>[
        const SizedBox(height: AppSpacing.lg),
        Text(
          MemoryConfirmation.promise,
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
        TextButton(
          onPressed: onRelease,
          child: const Text(MemoryConfirmation.release),
        ),
      ],
    );
  }
}
