import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../day/product_analytics.dart';
import '../home/day_clock.dart';
import '../morning/morning_screen.dart';
import 'journey_library.dart';
import 'journey_record.dart';
import 'journey_script.dart';
import 'journey_entry_screen.dart';

/// A chronological record. Missing days are not shown, and nothing is scored.
class JourneyScreen extends ConsumerStatefulWidget {
  const JourneyScreen({super.key});

  @override
  ConsumerState<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends ConsumerState<JourneyScreen> {
  JourneyFilter _filter = JourneyFilter.all;
  int _shown = JourneyProjection.pageSize;
  bool _opened = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opened) {
      return;
    }
    _opened = true;
    ref.read(productAnalyticsProvider).record(AnalyticsEvents.journeyOpened);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final List<JourneyRecord> records = JourneyProjection.where(
      ref.watch(journeyLibraryProvider).records(),
      _filter,
    );
    final List<JourneyRecord> visible = JourneyProjection.visible(
      records,
      _shown,
    );
    final List<JourneyMonth> months = JourneyProjection.months(visible);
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
            JourneyScript.home,
            style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
          ),
        ),
        Text(
          JourneyScript.device,
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.xs,
          children: <Widget>[
            for (final JourneyFilter filter in JourneyFilter.values)
              TextButton(
                onPressed: () => setState(() {
                  _filter = filter;
                  _shown = JourneyProjection.pageSize;
                }),
                child: Text(
                  _label(filter),
                  style: text.bodyMedium?.copyWith(
                    color: filter == _filter
                        ? AppColors.textPrimary
                        : AppColors.textTertiary,
                  ),
                ),
              ),
          ],
        ),
        if (records.isEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xxl),
          Text(
            _filter == JourneyFilter.all
                ? JourneyScript.empty
                : JourneyScript.nothingSaved,
            textAlign: TextAlign.center,
            style: text.bodyLarge,
          ),
          if (_filter == JourneyFilter.all) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            TextButton(
              onPressed: _reflect,
              child: Text(
                JourneyScript.reflect,
                style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
              ),
            ),
          ],
        ],
        for (final JourneyMonth month in months) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          Text(
            month.label,
            style: text.titleSmall?.copyWith(color: AppColors.textSecondary),
          ),
          for (final JourneyRecord record in month.records)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: TextButton(
                onPressed: () => _open(record.id),
                style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  foregroundColor: AppColors.textPrimary,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      record.featureLabel,
                      style: text.bodySmall?.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                    Text(record.title, style: text.bodyLarge),
                    if (record.reflectionDate != null)
                      Text(
                        record.reflectionDate!,
                        style: text.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
        if (visible.length < records.length)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.lg),
            child: TextButton(
              onPressed: () => setState(() {
                _shown += JourneyProjection.pageSize;
              }),
              child: Text(
                JourneyScript.earlier,
                style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
              ),
            ),
          ),
      ],
    );
  }

  String _label(JourneyFilter filter) {
    return switch (filter) {
      JourneyFilter.all => JourneyScript.all,
      JourneyFilter.reflections => JourneyScript.reflections,
      JourneyFilter.chat => JourneyScript.chat,
      JourneyFilter.perspective => JourneyScript.perspective,
      JourneyFilter.coaching => JourneyScript.coaching,
      JourneyFilter.letters => JourneyScript.letters,
    };
  }

  Future<void> _open(String id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => JourneyEntryScreen(id: id),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _reflect() async {
    final DateTime Function() now = ref.read(clockProvider);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => Scaffold(
          backgroundColor: Colors.transparent,
          body: MorningScreen(
            now: now,
            onSaved: () {},
            onClose: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }
}
