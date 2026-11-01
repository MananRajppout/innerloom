import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/persistence/local_memory.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../ui/minimal_button.dart';
import '../../ui/question_input.dart';
import '../day/reply_paragraph.dart';
import 'vision_script.dart';
import 'vision_source.dart';
import 'vision_store.dart';

/// The current direction, written by the person. A draft is not a version.
class VisionScreen extends ConsumerStatefulWidget {
  const VisionScreen({super.key});

  @override
  ConsumerState<VisionScreen> createState() => _VisionScreenState();
}

class _VisionScreenState extends ConsumerState<VisionScreen> {
  final TextEditingController _matters = TextEditingController();
  final TextEditingController _qualities = TextEditingController();
  final TextEditingController _ordinary = TextEditingController();
  String? _baseId;
  String? _draftFor;
  String? _draft;
  bool _draftFailed = false;
  bool _busy = false;
  bool _saved = false;
  String? _pendingDelete;
  VisionConflict? _conflict;

  @override
  void initState() {
    super.initState();
    final VisionStore store = VisionStore(ref.read(sharedPreferencesProvider));
    final VisionVersion? current = store.current;
    if (current == null) {
      final SharedPreferences prefs = ref.read(sharedPreferencesProvider);
      _matters.text =
          prefs.getString('whatMatters') ??
          prefs.getString('join.matters') ??
          '';
      _qualities.text = prefs.getString('join.qualities') ?? '';
    } else {
      _load(current);
    }
  }

  @override
  void dispose() {
    _matters.dispose();
    _qualities.dispose();
    _ordinary.dispose();
    super.dispose();
  }

  void _load(VisionVersion version) {
    _baseId = version.id;
    _matters.text = version.sections.whatMatters;
    _qualities.text = version.sections.qualities;
    _ordinary.text = version.sections.ordinary;
  }

  VisionSections get _sections => VisionSections(
    whatMatters: _matters.text,
    qualities: _qualities.text,
    ordinary: _ordinary.text,
  );

  Future<void> _save({String? baseId}) async {
    final VisionSave result = await ref
        .read(visionStoreProvider)
        .save(baseId: baseId ?? _baseId, sections: _sections);
    if (!mounted) {
      return;
    }
    final VisionConflict? conflict = result.conflict;
    final VisionVersion? version = result.version;
    setState(() {
      _conflict = conflict;
      _saved = version != null && !result.unchanged;
      if (version != null) {
        _load(version);
      }
    });
  }

  Future<void> _draftForSection(String section, String words) async {
    if (_busy || words.trim().isEmpty) {
      return;
    }
    setState(() {
      _busy = true;
      _draft = null;
      _draftFor = section;
      _draftFailed = false;
      _saved = false;
    });
    final VisionSource source = ref.read(visionSourceProvider);
    Object? generated;
    if (source.configured) {
      generated = await source.draft(
        VisionRequest(section: section, words: words),
      );
    }
    if (!mounted) {
      return;
    }
    final String? paragraph = ReplyParagraph.accept(generated);
    setState(() {
      _busy = false;
      _draft = paragraph;
      _draftFailed = paragraph == null;
      _draftFor = section;
    });
  }

  void _acceptDraft() {
    final String? paragraph = _draft;
    final String? section = _draftFor;
    if (paragraph == null || section == null) {
      return;
    }
    final TextEditingController field = switch (section) {
      'qualities' => _qualities,
      'ordinary' => _ordinary,
      _ => _matters,
    };
    setState(() {
      field.text = paragraph;
      _draft = null;
      _draftFor = null;
      _draftFailed = false;
      _saved = false;
    });
  }

  Future<void> _delete(String id) async {
    await ref.read(visionStoreProvider).delete(id);
    if (!mounted) {
      return;
    }
    final VisionVersion? current = ref.read(visionStoreProvider).current;
    setState(() {
      _pendingDelete = null;
      _saved = false;
      if (current == null) {
        _baseId = null;
      } else if (_baseId == id) {
        _load(current);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final VisionStore store = ref.watch(visionStoreProvider);
    final bool informs = store.informs;
    final List<VisionVersion> history = store.versions();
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
          onPressed: () => context.go('/home'),
          child: Text(
            VisionScript.home,
            style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
          ),
        ),
        Text(
          VisionScript.device,
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          VisionScript.title,
          textAlign: TextAlign.center,
          style: text.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          VisionScript.enough,
          textAlign: TextAlign.center,
          style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          informs ? VisionScript.informsYes : VisionScript.informsNo,
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
        TextButton(
          onPressed: () async {
            await store.setInforms(!informs);
            if (mounted) {
              setState(() => _saved = false);
            }
          },
          child: Text(informs ? VisionScript.informOff : VisionScript.informOn),
        ),
        const SizedBox(height: AppSpacing.lg),
        _field(text, VisionScript.whatMatters, _matters, 'matters'),
        _field(text, VisionScript.qualities, _qualities, 'qualities'),
        _field(text, VisionScript.ordinary, _ordinary, 'ordinary'),
        if (_draft != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Text(_draft!, textAlign: TextAlign.center, style: text.bodyLarge),
          Text(
            VisionScript.unsaved,
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
          ),
          TextButton(
            onPressed: _acceptDraft,
            child: const Text(VisionScript.useDraft),
          ),
          TextButton(
            onPressed: () => setState(() {
              _draft = null;
              _draftFor = null;
            }),
            child: const Text(VisionScript.notNow),
          ),
        ],
        if (_draftFailed)
          Text(
            VisionScript.draftMissing,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
        if (_conflict case final VisionConflict conflict) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          Text(
            VisionScript.conflict,
            textAlign: TextAlign.center,
            style: text.bodyLarge,
          ),
          Text(
            VisionScript.conflictBody,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            conflict.current.sections.contextLine() ?? '',
            textAlign: TextAlign.center,
            style: text.bodyLarge,
          ),
          TextButton(
            onPressed: () => setState(() {
              _load(conflict.current);
              _conflict = null;
            }),
            child: const Text(VisionScript.keepSaved),
          ),
          TextButton(
            onPressed: () => _save(baseId: conflict.current.id),
            child: const Text(VisionScript.saveMine),
          ),
        ] else ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          MinimalButton(label: VisionScript.save, onPressed: _save),
        ],
        if (_saved)
          Text(
            VisionScript.saved,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
        const SizedBox(height: AppSpacing.xl),
        for (final VisionVersion version in history) ...<Widget>[
          Text(
            version.current ? VisionScript.current : VisionScript.earlier,
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
          ),
          Text(
            version.sections.contextLine() ?? VisionScript.enough,
            textAlign: TextAlign.center,
            style: text.bodyLarge,
          ),
          if (!version.current)
            TextButton(
              onPressed: () => setState(() {
                _matters.text = version.sections.whatMatters;
                _qualities.text = version.sections.qualities;
                _ordinary.text = version.sections.ordinary;
                _draft = null;
                _saved = false;
                _conflict = null;
              }),
              child: const Text(VisionScript.useEarlier),
            ),
          if (_pendingDelete == version.id) ...<Widget>[
            Text(
              VisionScript.deleteBody,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
            TextButton(
              onPressed: () => _delete(version.id),
              child: const Text(VisionScript.deleteConfirm),
            ),
            TextButton(
              onPressed: () => setState(() => _pendingDelete = null),
              child: const Text(VisionScript.notNow),
            ),
          ] else
            TextButton(
              onPressed: () => setState(() => _pendingDelete = version.id),
              child: const Text(VisionScript.delete),
            ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }

  Widget _field(
    TextTheme text,
    String hint,
    TextEditingController controller,
    String section,
  ) {
    final bool showingDraft = _draftFor == section && _draft != null;
    final bool showHelp = controller.text.trim().isNotEmpty && !showingDraft;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        children: <Widget>[
          QuestionInput(
            controller: controller,
            hint: hint,
            bringIntoView: false,
            onChanged: (_) => setState(() => _saved = false),
          ),
          if (showHelp)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _draftForSection(section, controller.text),
              child: const Text(VisionScript.help),
            ),
        ],
      ),
    );
  }
}
