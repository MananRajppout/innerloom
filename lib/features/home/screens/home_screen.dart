import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../onboarding/models/onboarding_answers.dart';
import '../../onboarding/providers/onboarding_controller.dart';
import '../../evening/evening_screen.dart';
import '../../evening/evening_script.dart';
import '../day_clock.dart';
import '../home_script.dart';
import '../home_visit.dart';
import '../widgets/arrival_response.dart';
import '../widgets/arrival_selector.dart';
import '../widgets/home_greeting.dart';
import '../../../ui/minimal_button.dart';
import '../../../ui/question_input.dart';
import '../../../ui/quiet_fade.dart';
import '../../chat/chat_script.dart';
import '../../growth/growth_script.dart';
import '../../letters/letter_script.dart';
import '../../letters/letter_store.dart';
import '../../journey/journey_script.dart';
import '../../day/day_log.dart';
import '../../day/reply_paragraph.dart';
import '../../day/reply_source.dart';
import '../../morning/morning_screen.dart';
import '../../morning/morning_script.dart';

/// The first room after arrival. Words only, under the orb that is already here.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.now});

  final DateTime Function()? now;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final List<Timer> _opening = <Timer>[];
  final GlobalKey _responseKey = GlobalKey();

  Timer? _responseTimer;

  bool _opened = false;
  bool _reduce = false;
  bool _sentence = false;
  bool _question = false;
  int _shown = 0;
  Arrival? _selected;
  bool _response = false;
  bool _reflecting = false;
  bool _morning = false;
  String _words = '';
  String _more = '';
  String _notice = '';
  bool _saving = false;
  bool _saveFailed = false;
  bool _replied = false;
  String? _arrivalId;
  Object? _generated;
  int _voiceToken = 0;
  final TextEditingController _wordsField = TextEditingController();
  final TextEditingController _moreField = TextEditingController();

  DateTime _now() => widget.now?.call() ?? ref.read(clockProvider)();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    if (_opened) {
      return;
    }
    _opened = true;
    final bool returning = ref.read(homeVisitProvider);
    if (_reduce) {
      _sentence = true;
      _question = true;
      _shown = HomeScript.arrivals.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _markSeen();
        }
      });
      return;
    }
    if (returning) {
      _opening.add(
        Timer(HomeScript.returnDelay, () {
          if (!mounted) {
            return;
          }
          setState(() {
            _sentence = true;
            _question = true;
            _shown = HomeScript.arrivals.length;
          });
          _markSeen();
        }),
      );
      return;
    }
    _opening.add(
      Timer(HomeScript.sentenceDelay, () {
        if (mounted) {
          setState(() => _sentence = true);
        }
      }),
    );
    _opening.add(
      Timer(HomeScript.questionDelay, () {
        if (mounted) {
          setState(() => _question = true);
        }
      }),
    );
    for (var i = 0; i < HomeScript.arrivals.length; i++) {
      final int index = i;
      _opening.add(
        Timer(HomeScript.cardsDelay + (HomeScript.cardStagger * index), () {
          if (!mounted) {
            return;
          }
          setState(() => _shown = index + 1);
          if (index == HomeScript.arrivals.length - 1) {
            _markSeen();
          }
        }),
      );
    }
  }

  @override
  void dispose() {
    for (final Timer timer in _opening) {
      timer.cancel();
    }
    _responseTimer?.cancel();
    _wordsField.dispose();
    _moreField.dispose();
    super.dispose();
  }

  void _markSeen() {
    unawaited(ref.read(homeVisitProvider.notifier).mark());
  }

  void _choose(Arrival arrival) {
    setState(() {
      _selected = arrival;
      _words = '';
      _wordsField.text = '';
      _more = '';
      _moreField.text = '';
      _response = false;
      _replied = false;
      _notice = '';
      _saveFailed = false;
      _arrivalId = null;
    });
    _markSeen();
    if (_reduce) {
      setState(() => _response = true);
      return;
    }
    _responseTimer?.cancel();
    _responseTimer = Timer(HomeScript.responseDelay, () {
      if (!mounted) {
        return;
      }
      setState(() => _response = true);
    });
  }

  void _writeInstead() {
    setState(() {
      _selected = null;
      _wordsField.text = '';
      _moreField.text = '';
      _response = true;
      _notice = '';
      _saveFailed = false;
      _arrivalId = null;
    });
    _markSeen();
  }

  void _skipArrival() {
    _responseTimer?.cancel();
    _voiceToken += 1;
    setState(() {
      _selected = null;
      _words = '';
      _more = '';
      _wordsField.text = '';
      _moreField.text = '';
      _response = false;
      _replied = false;
      _arrivalId = null;
    });
  }

  void _toReply() {
    setState(() {
      _words = _selected == null ? _wordsField.text : _words;
      _more = _selected == null ? '' : _moreField.text;
      _replied = true;
      _generated = null;
    });
    _askArrival();
  }

  void _askArrival() {
    _voiceToken += 1;
    final int token = _voiceToken;
    final ReplySource source = ref.read(replySourceProvider);
    if (!source.configured) {
      return;
    }
    source
        .generate(
          ReplyRequest.arrival(
            card: _selected == null ? '' : HomeScript.label(_selected!),
            words: _words,
            more: _more,
          ),
        )
        .then((Object? body) {
          if (!mounted || token != _voiceToken) {
            return;
          }
          setState(() => _generated = body);
        }, onError: (Object _, StackTrace _) {});
  }

  String _arrivalLine() {
    return ReplyVoice.arrival(
      fixed: HomeScript.acknowledge(
        arrival: _selected,
        words: _words,
        more: _more,
      ),
      support: HomeScript.needsSupport('$_words $_more'),
      supportLine: HomeScript.danger,
      generated: _generated,
    );
  }

  Future<void> _saveArrival() async {
    if (_saving) {
      return;
    }
    _voiceToken += 1;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    final DateTime now = _now();
    _arrivalId ??= 'arrival-${now.microsecondsSinceEpoch}';
    final String label = _selected == null ? '' : HomeScript.label(_selected!);
    final String userText = <String>[
      if (label.isNotEmpty) label,
      if (_words.trim().isNotEmpty) _words.trim(),
      if (_more.trim().isNotEmpty) _more.trim(),
    ].join('\n');
    final DayEntry saved = await ref
        .read(dayLogProvider)
        .save(
          DayEntry(
            id: _arrivalId!,
            kind: DayKind.arrival,
            reflectionDate: DayLog.dateOf(now),
            userText: userText,
            response: _arrivalLine(),
            status: DayStatus.pending,
            createdAt: now.toUtc().toIso8601String(),
          ),
        );
    if (!mounted) {
      return;
    }
    setState(() {
      _saving = false;
      _saveFailed = saved.status == DayStatus.failed;
      _notice = saved.status == DayStatus.failed ? '' : HomeScript.saved;
      _response = false;
      _replied = false;
      _selected = null;
    });
  }

  bool _doorsOpen() => _shown == HomeScript.arrivals.length && !_response;

  void _closeEvening() {
    if (!mounted) {
      return;
    }
    setState(() => _reflecting = false);
  }

  void _openMorning() => setState(() => _morning = true);

  void _openEvening() => setState(() => _reflecting = true);

  bool _eveningClosed() {
    ref.watch(savedRecordClockProvider);
    final String today = DayLog.dateOf(_now());
    for (final DayEntry entry in ref.watch(dayLogProvider).entries()) {
      if (entry.kind == DayKind.evening &&
          entry.reflectionDate == today &&
          entry.status == DayStatus.saved) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final bool eveningClosed = _eveningClosed();
    final bool away = _morning || _reflecting;
    return PopScope(
      canPop: !away,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop || !away) {
          return;
        }
        if (_reflecting) {
          _closeEvening();
          return;
        }
        setState(() => _morning = false);
      },
      child: _morning
          ? MorningScreen(
              now: _now,
              onClose: () => setState(() => _morning = false),
              onSaved: () => setState(() => _notice = HomeScript.saved),
            )
          : _reflecting
          ? EveningScreen(
              now: _now,
              onClose: _closeEvening,
              onSaved: () => setState(() => _notice = HomeScript.saved),
            )
          : _room(context, eveningClosed),
    );
  }

  Widget _room(BuildContext context, bool eveningClosed) {
    final String name = ref.watch(
      onboardingProvider.select((OnboardingAnswers answers) => answers.name),
    );
    final TextTheme text = Theme.of(context).textTheme;
    final Arrival? selected = _selected;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (_response) {
          return _focused(text, name, selected);
        }
        final double minHeight = constraints.maxHeight.isFinite
            ? math.max(0, constraints.maxHeight - AppSpacing.lg - AppSpacing.xl)
            : 0;
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.lg,
            AppSpacing.screen,
            AppSpacing.xl,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                QuietFade(
                  child: HomeGreeting(
                    greeting: HomeScript.greeting(_now()),
                    name: name,
                  ),
                ),
                if (_sentence) ...<Widget>[
                  const SizedBox(height: AppSpacing.lg),
                  QuietFade(
                    child: Text(
                      HomeScript.presence,
                      textAlign: TextAlign.center,
                      style: text.headlineSmall,
                    ),
                  ),
                ],
                if (_question) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxl),
                  QuietFade(
                    child: Text(
                      HomeScript.question,
                      textAlign: TextAlign.center,
                      style: text.bodyLarge?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
                if (_shown > 0) ...<Widget>[
                  const SizedBox(height: AppSpacing.lg),
                  ArrivalSelector(
                    visibleCount: _shown,
                    selected: selected,
                    onSelected: _choose,
                  ),
                ],
                if (_doorsOpen()) ...<Widget>[
                  if (_notice.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      _notice,
                      textAlign: TextAlign.center,
                      style: text.bodyLarge,
                    ),
                  ],
                  if (_saveFailed) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      HomeScript.saveFailed,
                      textAlign: TextAlign.center,
                      style: text.bodyMedium?.copyWith(color: AppColors.error),
                    ),
                    TextButton(
                      onPressed: _saving ? null : _saveArrival,
                      child: const Text(HomeScript.retry),
                    ),
                  ],
                  if (ref.watch(dayLogProvider).draft().isEmpty ==
                      false) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    TextButton(
                      onPressed: _openMorning,
                      child: const Text(MorningScript.resume),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: _writeInstead,
                    child: const Text(HomeScript.writeInstead),
                  ),
                  TextButton(
                    onPressed: _saving ? null : _skipArrival,
                    child: const Text(HomeScript.skip),
                  ),
                  _door(text, HomeScript.morningDoor, _openMorning),
                  if (ref.watch(dayLogProvider).eveningDraft().isEmpty ==
                      false) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    TextButton(
                      onPressed: _openEvening,
                      child: const Text(EveningScript.resume),
                    ),
                  ],
                  if (!eveningClosed &&
                      DayClock.phase(_now()) == DayPhase.evening)
                    _door(text, HomeScript.eveningDoor, _openEvening),
                  _door(text, ChatScript.door, () => context.push('/chat')),
                  _door(
                    text,
                    JourneyScript.door,
                    () => context.push('/journey'),
                  ),
                  _door(text, GrowthScript.door, () => context.push('/growth')),
                  if (ref.watch(letterStoreProvider).invitation(_now())
                      case final Letter ready)
                    _letterReady(text, ready),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _focused(TextTheme text, String name, Arrival? selected) {
    final bool writing = selected == null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.lg,
        AppSpacing.screen,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  HomeGreeting(
                    greeting: HomeScript.greeting(_now()),
                    name: name,
                  ),
                  if (!_replied && !writing) ...<Widget>[
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      HomeScript.label(selected),
                      textAlign: TextAlign.center,
                      style: text.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      HomeScript.more,
                      textAlign: TextAlign.center,
                      style: text.bodyLarge?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    QuestionInput(
                      controller: _moreField,
                      hint: HomeScript.moreHint,
                    ),
                  ],
                  if (!_replied && writing) ...<Widget>[
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      HomeScript.ownWords,
                      textAlign: TextAlign.center,
                      style: text.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    QuestionInput(
                      controller: _wordsField,
                      hint: HomeScript.wordsHint,
                    ),
                  ],
                  if (_replied) _reply(text),
                ],
              ),
            ),
          ),
          if (!_replied) ...<Widget>[
            MinimalButton(label: HomeScript.continueLabel, onPressed: _toReply),
            if (!writing)
              TextButton(
                onPressed: () {
                  _moreField.text = '';
                  _toReply();
                },
                child: const Text(HomeScript.skip),
              ),
            TextButton(
              onPressed: () => setState(() => _response = false),
              child: const Text(HomeScript.back),
            ),
          ],
          if (_replied) ...<Widget>[
            MinimalButton(
              label: HomeScript.finish,
              onPressed: _saving ? null : _saveArrival,
            ),
            if (_saveFailed)
              Text(
                HomeScript.saveFailed,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: AppColors.error),
              ),
            _door(text, HomeScript.morningDoor, () async {
              await _saveArrival();
              if (!mounted || _saveFailed) {
                return;
              }
              _openMorning();
            }),
          ],
        ],
      ),
    );
  }

  Widget _reply(TextTheme text) {
    final String line = _arrivalLine();
    return KeyedSubtree(
      key: _responseKey,
      child: Column(
        children: <Widget>[
          const SizedBox(height: AppSpacing.xl),
          ArrivalResponse(text: line),
        ],
      ),
    );
  }

  Widget _letterReady(TextTheme text, Letter letter) {
    return Column(
      children: <Widget>[
        const SizedBox(height: AppSpacing.lg),
        Text(
          LetterScript.ready,
          textAlign: TextAlign.center,
          style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
        ),
        TextButton(
          onPressed: () => context.push('/letter/${letter.id}'),
          child: const Text(LetterScript.open),
        ),
        TextButton(
          onPressed: () async {
            await ref.read(letterStoreProvider).dismiss(letter.id);
            if (mounted) {
              setState(() {});
            }
          },
          child: const Text(LetterScript.notNow),
        ),
      ],
    );
  }

  Widget _door(TextTheme text, String label, VoidCallback onPressed) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: QuietFade(
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.textSecondary,
            textStyle: text.bodyLarge,
            minimumSize: const Size(48, 48),
          ),
          child: Text(label),
        ),
      ),
    );
  }
}
