import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/persistence/local_memory.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../ui/minimal_button.dart';
import '../../ui/question_input.dart';
import '../day/product_analytics.dart';
import '../day/reply_paragraph.dart';
import '../memory/memory_confirmation.dart';
import '../vision/vision_store.dart';
import 'letter_script.dart';
import 'letter_source.dart';
import 'letter_store.dart';

/// Letters kept for later. A draft is not a letter until it is kept.
class LettersScreen extends ConsumerStatefulWidget {
  const LettersScreen({super.key});

  @override
  ConsumerState<LettersScreen> createState() => _LettersScreenState();
}

class _LettersScreenState extends ConsumerState<LettersScreen> {
  final TextEditingController _body = TextEditingController();
  final TextEditingController _topic = TextEditingController();
  bool _writing = false;
  bool _ask = false;
  bool _previewed = false;
  bool _busy = false;
  bool _failed = false;
  bool _notice = false;
  bool _informs = false;
  bool _includeMatters = false;
  bool _saved = false;
  String? _draft;
  final Set<String> _included = <String>{};
  late DateTime _opensAt;

  @override
  void initState() {
    super.initState();
    final DateTime tomorrow = DateTime.now().add(const Duration(days: 1));
    _opensAt = LetterClock.startOf(tomorrow);
  }

  @override
  void dispose() {
    _body.dispose();
    _topic.dispose();
    super.dispose();
  }

  Future<void> _draftLetter() async {
    if (_busy || _topic.text.trim().isEmpty) {
      return;
    }
    setState(() {
      _busy = true;
      _failed = false;
      _draft = null;
      _previewed = false;
      _saved = false;
    });
    final LetterSource source = ref.read(letterSourceProvider);
    Object? generated;
    if (source.configured) {
      generated = await source.draft(
        LetterRequest(topic: _topic.text, context: _context()),
      );
    }
    if (!mounted) {
      return;
    }
    final String? paragraph = ReplyParagraph.accept(generated);
    setState(() {
      _busy = false;
      _draft = paragraph;
      _failed = paragraph == null;
      if (paragraph != null) {
        _body.text = paragraph;
        _previewed = true;
      }
    });
  }

  List<String> _context() {
    final List<String> lines = <String>[];
    if (_includeMatters) {
      final String? direction = ref
          .read(visionStoreProvider)
          .current
          ?.sections
          .contextLine();
      if (direction != null) {
        lines.add(direction);
      }
    }
    final List<ConfirmedMemory> memories = ConfirmedMemories(
      ref.read(sharedPreferencesProvider),
    ).forLaterReflection();
    for (final ConfirmedMemory memory in memories) {
      if (_included.contains(memory.id)) {
        lines.add(memory.text);
      }
    }
    return lines;
  }

  Future<void> _keep() async {
    if (_ask && !_previewed) {
      return;
    }
    final Letter? letter = await ref
        .read(letterStoreProvider)
        .schedule(
          author: _ask ? LetterAuthor.futureSelf : LetterAuthor.person,
          topic: _topic.text,
          body: _body.text,
          opensAt: _opensAt,
          informs: _informs,
          notice: _notice,
          drafted: _ask,
          editedDraft: _ask && _body.text.trim() != (_draft ?? ''),
        );
    if (!mounted || letter == null) {
      return;
    }
    ref.read(productAnalyticsProvider).record(AnalyticsEvents.letterCreated);
    setState(() {
      _writing = false;
      _saved = true;
      _previewed = false;
      _draft = null;
      _body.clear();
      _topic.clear();
      _included.clear();
      _includeMatters = false;
      _informs = false;
      _notice = false;
      _ask = false;
    });
  }

  Future<void> _pickDay() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _opensAt,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() => _opensAt = LetterClock.startOf(picked));
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final LetterStore store = ref.watch(letterStoreProvider);
    final List<Letter> letters = store.read();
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
          onPressed: () {
            if (_writing) {
              setState(() => _writing = false);
              return;
            }
            context.go('/home');
          },
          child: Text(
            _writing ? LetterScript.back : LetterScript.home,
            style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
          ),
        ),
        Text(
          LetterScript.device,
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          LetterScript.title,
          textAlign: TextAlign.center,
          style: text.headlineSmall,
        ),
        if (!_writing) ...<Widget>[
          if (letters.isEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xxl),
            Text(
              LetterScript.empty,
              textAlign: TextAlign.center,
              style: text.bodyLarge,
            ),
          ],
          for (final Letter letter in letters) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            TextButton(
              onPressed: () => context.push('/letter/${letter.id}'),
              child: Text(
                letter.author == LetterAuthor.person
                    ? LetterScript.yourWords
                    : LetterScript.futureSelf,
                style: text.bodyLarge,
              ),
            ),
            Text(
              LetterClock.label(letter.opensAt, DateTime.now().timeZoneOffset),
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          TextButton(
            onPressed: () => setState(() {
              _writing = true;
              _saved = false;
            }),
            child: const Text(LetterScript.write),
          ),
        ] else
          ..._compose(text),
      ],
    );
  }

  List<Widget> _compose(TextTheme text) {
    final VisionSections? direction = ref
        .watch(visionStoreProvider)
        .current
        ?.sections;
    final List<ConfirmedMemory> memories = ConfirmedMemories(
      ref.read(sharedPreferencesProvider),
    ).forLaterReflection();
    final bool canKeep = _body.text.trim().isNotEmpty && (!_ask || _previewed);
    return <Widget>[
      const SizedBox(height: AppSpacing.lg),
      TextButton(
        onPressed: () => setState(() {
          _ask = false;
          _previewed = false;
          _draft = null;
        }),
        child: Text(
          LetterScript.yours,
          style: text.bodyLarge?.copyWith(
            color: _ask ? AppColors.textTertiary : AppColors.textPrimary,
          ),
        ),
      ),
      TextButton(
        onPressed: () => setState(() => _ask = true),
        child: Text(
          LetterScript.ask,
          style: text.bodyLarge?.copyWith(
            color: _ask ? AppColors.textPrimary : AppColors.textTertiary,
          ),
        ),
      ),
      if (_ask) ...<Widget>[
        QuestionInput(
          controller: _topic,
          hint: LetterScript.topic,
          bringIntoView: false,
          onChanged: (_) => setState(() {}),
        ),
        if (direction != null && !direction.isEmpty)
          TextButton(
            onPressed: () => setState(() => _includeMatters = !_includeMatters),
            child: Text(
              _includeMatters
                  ? LetterScript.leaveMatters
                  : LetterScript.includeMatters,
            ),
          ),
        for (final ConfirmedMemory memory in memories)
          TextButton(
            onPressed: () => setState(() {
              if (_included.contains(memory.id)) {
                _included.remove(memory.id);
              } else {
                _included.add(memory.id);
              }
            }),
            child: Text(
              _included.contains(memory.id)
                  ? LetterScript.leaveSentence
                  : LetterScript.includeSentence,
            ),
          ),
        if (_topic.text.trim().isNotEmpty)
          TextButton(
            onPressed: _busy ? null : _draftLetter,
            child: const Text(LetterScript.help),
          ),
        if (_failed)
          Text(
            LetterScript.draftMissing,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
      ],
      const SizedBox(height: AppSpacing.md),
      if (_ask && _previewed)
        Text(
          LetterScript.futureSelf,
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
        ),
      if (!_ask || _previewed)
        QuestionInput(
          controller: _body,
          hint: LetterScript.hint,
          bringIntoView: false,
          minLines: 3,
          maxLines: 6,
          onChanged: (_) => setState(() => _saved = false),
        ),
      if (_previewed) ...<Widget>[
        Text(
          LetterScript.unsaved,
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
        ),
        TextButton(
          onPressed: () => setState(() {
            _body.clear();
            _draft = null;
            _previewed = false;
          }),
          child: const Text(LetterScript.discard),
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      Text(
        LetterClock.label(_opensAt, DateTime.now().timeZoneOffset),
        textAlign: TextAlign.center,
        style: text.bodyLarge,
      ),
      TextButton(
        onPressed: _pickDay,
        child: const Text(LetterScript.changeDay),
      ),
      Text(
        _notice ? LetterScript.noticeYes : LetterScript.noticeNo,
        textAlign: TextAlign.center,
        style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
      ),
      TextButton(
        onPressed: () => setState(() => _notice = !_notice),
        child: Text(_notice ? LetterScript.noticeOff : LetterScript.noticeOn),
      ),
      Text(
        _informs ? LetterScript.informsYes : LetterScript.informsNo,
        textAlign: TextAlign.center,
        style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
      ),
      TextButton(
        onPressed: () => setState(() => _informs = !_informs),
        child: Text(_informs ? LetterScript.informOff : LetterScript.informOn),
      ),
      const SizedBox(height: AppSpacing.lg),
      MinimalButton(
        label: LetterScript.keep,
        onPressed: canKeep ? _keep : null,
      ),
      if (_saved)
        Text(
          LetterScript.saved,
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
    ];
  }
}
