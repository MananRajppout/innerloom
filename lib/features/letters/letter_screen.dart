import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../ui/question_input.dart';
import 'letter_script.dart';
import 'letter_store.dart';

/// One letter. It can be read before the day, and the day is not a lock.
class LetterScreen extends ConsumerStatefulWidget {
  const LetterScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<LetterScreen> createState() => _LetterScreenState();
}

class _LetterScreenState extends ConsumerState<LetterScreen> {
  final TextEditingController _body = TextEditingController();
  bool _editing = false;
  bool _confirming = false;
  bool _marked = false;

  @override
  void initState() {
    super.initState();
    final Letter? letter = ref.read(letterStoreProvider).find(widget.id);
    _body.text = letter?.body ?? '';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_marked) {
      return;
    }
    _marked = true;
    ref.read(letterStoreProvider).markRead(widget.id);
  }

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _pickDay(Letter letter) async {
    final DateTime initial = letter.opensAt.toLocal();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(DateTime.now()) ? DateTime.now() : initial,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked == null) {
      return;
    }
    await ref
        .read(letterStoreProvider)
        .reschedule(id: letter.id, opensAt: LetterClock.startOf(picked));
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Letter? letter = ref.watch(letterStoreProvider).find(widget.id);
    if (letter == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: <Widget>[
          TextButton(
            onPressed: () => context.go('/letters'),
            child: Text(
              LetterScript.back,
              style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
            ),
          ),
          Text(
            LetterScript.empty,
            textAlign: TextAlign.center,
            style: text.bodyLarge,
          ),
        ],
      );
    }
    final bool futureSelf = letter.author == LetterAuthor.futureSelf;
    return ListView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.lg,
        AppSpacing.screen,
        AppSpacing.xl,
      ),
      children: <Widget>[
        TextButton(
          onPressed: () => context.go('/letters'),
          child: Text(
            LetterScript.back,
            style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
          ),
        ),
        Text(
          futureSelf ? LetterScript.futureSelf : LetterScript.yourWords,
          textAlign: TextAlign.center,
          style: text.headlineSmall,
        ),
        if (letter.editedDraft)
          Text(
            LetterScript.changed,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
        const SizedBox(height: AppSpacing.md),
        Text(
          LetterScript.early,
          textAlign: TextAlign.center,
          style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          LetterClock.label(letter.opensAt, DateTime.now().timeZoneOffset),
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: AppColors.textTertiary),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_editing)
          QuestionInput(
            controller: _body,
            hint: LetterScript.hint,
            bringIntoView: false,
            minLines: 3,
            maxLines: 6,
            onChanged: (_) => setState(() {}),
          )
        else
          Text(letter.body, textAlign: TextAlign.center, style: text.bodyLarge),
        const SizedBox(height: AppSpacing.lg),
        if (_editing)
          TextButton(
            onPressed: _body.text.trim().isEmpty
                ? null
                : () async {
                    await ref
                        .read(letterStoreProvider)
                        .revise(
                          id: letter.id,
                          body: _body.text,
                          editedDraft: _body.text.trim() != letter.body,
                        );
                    if (mounted) {
                      setState(() => _editing = false);
                    }
                  },
            child: const Text(LetterScript.useEdit),
          )
        else
          TextButton(
            onPressed: () => setState(() => _editing = true),
            child: const Text(LetterScript.edit),
          ),
        TextButton(
          onPressed: () => _pickDay(letter),
          child: const Text(LetterScript.changeDay),
        ),
        TextButton(
          onPressed: () => ref
              .read(letterStoreProvider)
              .setInforms(letter.id, !letter.informs)
              .then((_) {
                if (mounted) {
                  setState(() {});
                }
              }),
          child: Text(
            letter.informs ? LetterScript.informOff : LetterScript.informOn,
          ),
        ),
        if (_confirming) ...<Widget>[
          Text(
            LetterScript.deleteBody,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          TextButton(
            onPressed: () async {
              await ref.read(letterStoreProvider).delete(letter.id);
              if (!context.mounted) {
                return;
              }
              context.go('/letters');
            },
            child: const Text(LetterScript.deleteConfirm),
          ),
          TextButton(
            onPressed: () => setState(() => _confirming = false),
            child: const Text(LetterScript.notNow),
          ),
        ] else
          TextButton(
            onPressed: () => setState(() => _confirming = true),
            child: const Text(LetterScript.delete),
          ),
      ],
    );
  }
}
