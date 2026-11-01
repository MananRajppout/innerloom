import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/persistence/local_memory.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../ui/minimal_button.dart';
import '../../ui/question_input.dart';
import '../day/day_log.dart';
import '../memory/memory_confirmation.dart';
import 'journey_continuation_screen.dart';
import 'journey_library.dart';
import 'journey_record.dart';
import 'journey_script.dart';

/// One saved record. Renaming, exporting, and deleting do not write a memory.
class JourneyEntryScreen extends ConsumerStatefulWidget {
  const JourneyEntryScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<JourneyEntryScreen> createState() => _JourneyEntryScreenState();
}

class _JourneyEntryScreenState extends ConsumerState<JourneyEntryScreen> {
  final TextEditingController _name = TextEditingController();
  bool _renaming = false;
  bool _deleting = false;
  bool _exporting = false;
  bool _copied = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final JourneyRecord? record = ref
        .watch(journeyLibraryProvider)
        .find(widget.id);
    return Material(
      color: Colors.transparent,
      child: record == null
          ? _missing(text)
          : _exporting
          ? _export(text, record)
          : _deleting
          ? _confirmDelete(text, record)
          : _renaming
          ? _rename(text, record)
          : _body(text, record),
    );
  }

  Widget _missing(TextTheme text) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: <Widget>[
        Text(
          JourneyScript.gone,
          textAlign: TextAlign.center,
          style: text.bodyLarge,
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(JourneyScript.back),
        ),
      ],
    );
  }

  Widget _body(TextTheme text, JourneyRecord record) {
    return ListView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.lg,
        AppSpacing.screen,
        AppSpacing.xl,
      ),
      children: <Widget>[
        Text(
          record.featureLabel,
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          record.title,
          textAlign: TextAlign.center,
          style: text.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.lg),
        _time(text, JourneyScript.reflectionDate, record.reflectionDate),
        _time(text, JourneyScript.created, record.createdAt),
        _time(text, JourneyScript.edited, record.editedAt),
        const SizedBox(height: AppSpacing.xl),
        Text(
          JourneyScript.yourWords,
          style: text.titleSmall?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(record.userText, style: text.bodyLarge),
        const SizedBox(height: AppSpacing.xl),
        Text(
          JourneyScript.futureSelf,
          style: text.titleSmall?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          record.generatedText,
          style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xl),
        TextButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext context) =>
                    JourneyContinuationScreen(sourceId: record.id),
              ),
            );
          },
          child: const Text(JourneyScript.continueChat),
        ),
        TextButton(
          onPressed: () => setState(() => _renaming = true),
          child: const Text(JourneyScript.rename),
        ),
        TextButton(
          onPressed: () => setState(() {
            _exporting = true;
            _copied = false;
          }),
          child: const Text(JourneyScript.export),
        ),
        TextButton(
          onPressed: () => setState(() => _deleting = true),
          child: const Text(JourneyScript.delete),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(JourneyScript.back),
        ),
      ],
    );
  }

  Widget _time(TextTheme text, String label, String? value) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Text(
        '$label: ${value == null || value.isEmpty ? '—' : value}',
        textAlign: TextAlign.center,
        style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
      ),
    );
  }

  Widget _rename(TextTheme text, JourneyRecord record) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: <Widget>[
        Text(
          record.featureLabel,
          textAlign: TextAlign.center,
          style: text.bodyLarge,
        ),
        const SizedBox(height: AppSpacing.lg),
        QuestionInput(
          controller: _name,
          hint: JourneyScript.renameHint,
          bringIntoView: false,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.lg),
        MinimalButton(
          label: JourneyScript.useName,
          onPressed: _name.text.trim().isEmpty
              ? null
              : () async {
                  await ref
                      .read(journeyLibraryProvider)
                      .rename(record.id, _name.text, DateTime.now());
                  if (mounted) {
                    setState(() => _renaming = false);
                  }
                },
        ),
        TextButton(
          onPressed: () => setState(() => _renaming = false),
          child: const Text(JourneyScript.notNow),
        ),
      ],
    );
  }

  Widget _export(TextTheme text, JourneyRecord record) {
    final String body = JourneyProjection.exportText(record);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: <Widget>[
        Text(
          JourneyScript.export,
          textAlign: TextAlign.center,
          style: text.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.lg),
        SelectableText(body, style: text.bodyMedium),
        if (_copied) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Text(
            JourneyScript.copied,
            textAlign: TextAlign.center,
            style: text.bodyMedium,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        MinimalButton(
          label: JourneyScript.copy,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: body));
            if (mounted) {
              setState(() => _copied = true);
            }
          },
        ),
        TextButton(
          onPressed: () => setState(() => _exporting = false),
          child: const Text(JourneyScript.back),
        ),
      ],
    );
  }

  Widget _confirmDelete(TextTheme text, JourneyRecord record) {
    List<ConfirmedMemory> memories = const <ConfirmedMemory>[];
    try {
      memories = ConfirmedMemories(ref.read(sharedPreferencesProvider)).read();
    } catch (_) {
      memories = const <ConfirmedMemory>[];
    }
    final List<String> staying = JourneyProjection.rememberedIn(
      '${record.userText}\n${record.generatedText}',
      memories,
    );
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: <Widget>[
        Text(
          JourneyScript.deleteTitle,
          textAlign: TextAlign.center,
          style: text.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          JourneyScript.deleteBody,
          textAlign: TextAlign.center,
          style: text.bodyLarge,
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          JourneyScript.memoriesStay,
          textAlign: TextAlign.center,
          style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
        ),
        if (staying.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          Text(
            JourneyScript.theseStay,
            textAlign: TextAlign.center,
            style: text.titleSmall,
          ),
          for (final String line in staying)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                line,
                textAlign: TextAlign.center,
                style: text.bodyLarge,
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.xl),
        MinimalButton(
          label: JourneyScript.deleteRecord,
          onPressed: () async {
            await ref.read(journeyLibraryProvider).delete(record);
            if (!mounted) {
              return;
            }
            ref.read(savedRecordClockProvider.notifier).bump();
            Navigator.of(context).pop();
          },
        ),
        TextButton(
          onPressed: () => setState(() => _deleting = false),
          child: const Text(JourneyScript.notNow),
        ),
      ],
    );
  }
}
