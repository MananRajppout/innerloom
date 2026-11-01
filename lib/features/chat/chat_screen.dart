import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/persistence/local_memory.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../ui/minimal_button.dart';
import '../../ui/question_input.dart';
import '../day/product_analytics.dart';
import '../day/reply_paragraph.dart';
import '../home/home_script.dart';
import '../memory/memory_confirmation.dart';
import '../memory/memory_edit.dart';
import '../memory/memory_edit_step.dart';
import '../memory/memory_forget.dart';
import '../memory/memory_forget_step.dart';
import '../memory/memory_promise_note.dart';
import '../memory/memory_proposal.dart';
import '../memory/memory_proposal_step.dart';
import '../memory/memory_retrieval.dart';
import '../letters/letter_store.dart';
import '../vision/vision_store.dart';
import 'chat_log.dart';
import 'chat_script.dart';
import 'chat_source.dart';

/// One conversation. History is the transcript. At most one confirmed sentence
/// may be offered with a reply. The current vision may be offered only when
/// they have allowed it. One chosen letter may be offered the same way.
/// The model does not browse the stores.
///
/// One person line is followed by one reply, stored once. A later stream may
/// change how that paragraph appears. It must not write another turn by itself.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _words = TextEditingController();
  final List<ChatLine> _lines = <ChatLine>[];
  bool _opened = false;
  bool _busy = false;
  bool _failed = false;
  int _voice = 0;
  String? _proposal;
  String? _promiseId;
  String? _editId;
  String? _forgetId;
  bool _pickingMemory = false;

  @override
  void initState() {
    super.initState();
    _lines.addAll(ref.read(chatLogProvider).read());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opened) {
      return;
    }
    _opened = true;
    ref.read(productAnalyticsProvider).record(AnalyticsEvents.chatStarted);
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _remember() {
    return ref.read(chatLogProvider).write(_lines);
  }

  List<ConfirmedMemory> _kept() {
    try {
      return ConfirmedMemories(ref.read(sharedPreferencesProvider)).read();
    } catch (_) {
      return const <ConfirmedMemory>[];
    }
  }

  Future<void> _send() async {
    final String text = _words.text.trim();
    if (_busy || text.isEmpty) {
      return;
    }
    final int voice = _voice + 1;
    setState(() {
      _lines.add(ChatLine(role: 'person', text: text));
      _words.clear();
      _failed = false;
      _busy = true;
      _voice = voice;
      _promiseId = null;
    });
    await _remember();
    if (!mounted || voice != _voice) {
      return;
    }
    _ask(voice, proposeFrom: text);
  }

  Future<void> _declineProposal() async {
    final String? line = _proposal;
    if (line != null) {
      await DeclinedProposals(ref.read(sharedPreferencesProvider))
          .remember(line);
    }
    if (!mounted) {
      return;
    }
    setState(() => _proposal = null);
  }

  Future<void> _keepProposal() async {
    final String? line = _proposal;
    if (line == null || _busy) {
      return;
    }
    setState(() => _busy = true);
    final ConfirmedMemory? memory = await ConfirmedMemories(
      ref.read(sharedPreferencesProvider),
    ).keep(line);
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _proposal = null;
      _promiseId = memory?.id;
    });
  }

  Future<void> _releasePromise() async {
    final String? id = _promiseId;
    if (id == null) {
      return;
    }
    await ConfirmedMemories(ref.read(sharedPreferencesProvider)).withdraw(id);
    if (!mounted) {
      return;
    }
    setState(() => _promiseId = null);
  }

  void _retry() {
    if (_busy || _lines.isEmpty) {
      return;
    }
    setState(() {
      _failed = false;
      _busy = true;
      _voice++;
    });
    String? lastPerson;
    for (final ChatLine line in _lines) {
      if (line.role == 'person') {
        lastPerson = line.text;
      }
    }
    _ask(_voice, proposeFrom: lastPerson);
  }

  void _ask(int voice, {String? proposeFrom}) {
    final ChatSource source = ref.read(chatSourceProvider);
    if (!source.configured) {
      if (mounted && voice == _voice) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
      return;
    }
    final SharedPreferences preferences = ref.read(sharedPreferencesProvider);
    String? sentence;
    try {
      sentence = MemoryRetrieval.fromAccount(
        preferences: preferences,
        message: _lines.isEmpty ? '' : _lines.last.text,
        conversation: _lines.map((ChatLine line) => line.text),
      );
    } catch (_) {
      sentence = null;
    }
    String? direction;
    try {
      direction = VisionStore(preferences).contextLine();
    } catch (_) {
      direction = null;
    }
    String? letter;
    try {
      letter = LetterStore(preferences).contextLine();
    } catch (_) {
      letter = null;
    }
    source
        .reply(
          ChatRequest(
            List<ChatLine>.of(_lines),
            memory: sentence,
            vision: direction,
            letter: letter,
          ),
        )
        .then(
          (Object? generated) async {
            if (!mounted || voice != _voice) {
              return;
            }
            final String? paragraph = ReplyParagraph.accept(generated);
            if (paragraph == null) {
              setState(() {
                _busy = false;
                _failed = true;
              });
              return;
            }
            _lines.add(ChatLine(role: 'reply', text: paragraph));
            _failed = false;
            if (sentence != null) {
              unawaited(
                preferences.setString(
                  MemoryRetrieval.mentionedKey,
                  MemoryProposal.wordingKey(sentence),
                ),
              );
            }
            _remember();
            final String? proposal = proposeFrom == null
                ? null
                : MemoryProposal.offer(
                    text: proposeFrom,
                    alreadyOffered: ref.read(chatLogProvider).proposalOffered,
                    declined: DeclinedProposals(
                      ref.read(sharedPreferencesProvider),
                    ).read(),
                  );
            if (proposal != null) {
              await ref.read(chatLogProvider).markProposalOffered();
              if (!mounted || voice != _voice) {
                return;
              }
              setState(() {
                _busy = false;
                _proposal = proposal;
              });
              return;
            }
            final List<ConfirmedMemory> keptLines = _kept();
            final ConfirmedMemory? correction = proposeFrom == null
                ? null
                : MemoryEdit.correction(text: proposeFrom, lines: keptLines);
            final ConfirmedMemory? forgetting = proposeFrom == null
                ? null
                : MemoryForget.request(text: proposeFrom, lines: keptLines);
            if (!mounted || voice != _voice) {
              return;
            }
            final bool both = correction != null && forgetting != null;
            setState(() {
              _busy = false;
              _editId = both ? null : correction?.id;
              _forgetId = both ? null : forgetting?.id;
            });
          },
          onError: (Object _) {
            if (!mounted || voice != _voice) {
              return;
            }
            setState(() {
              _busy = false;
              _failed = true;
            });
          },
        );
  }

  void _leave() {
    context.go('/home');
  }

  void _openKept() {
    if (_busy) {
      return;
    }
    final List<ConfirmedMemory> lines = _kept();
    if (lines.isEmpty) {
      return;
    }
    final bool straightToEditor =
        lines.length == 1 && lines.single.state == ConfirmedMemory.confirmed;
    setState(() {
      _forgetId = null;
      if (straightToEditor) {
        _editId = lines.single.id;
        _pickingMemory = false;
      } else {
        _editId = null;
        _pickingMemory = true;
      }
    });
  }

  void _closeForget() {
    setState(() => _forgetId = null);
  }

  Future<void> _setAside() async {
    final String? id = _forgetId;
    if (id == null) {
      return;
    }
    await ConfirmedMemories(ref.read(sharedPreferencesProvider)).setAside(id);
    if (!mounted) {
      return;
    }
    _closeForget();
  }

  Future<void> _forgetLine() async {
    final String? id = _forgetId;
    if (id == null) {
      return;
    }
    await ConfirmedMemories(ref.read(sharedPreferencesProvider)).forget(id);
    if (!mounted) {
      return;
    }
    _closeForget();
  }

  void _closeEdit() {
    setState(() {
      _editId = null;
      _pickingMemory = false;
    });
  }

  Future<void> _replaceMemory(String next) async {
    final String? id = _editId;
    if (id == null || next.trim().isEmpty) {
      return;
    }
    await ConfirmedMemories(ref.read(sharedPreferencesProvider))
        .revise(id, next);
    if (!mounted) {
      return;
    }
    _closeEdit();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String spoken = _lines
        .where((ChatLine line) => line.role == 'person')
        .map((ChatLine line) => line.text)
        .join(' ');
    final bool support = HomeScript.needsSupport(spoken);
    final String? proposal = _proposal;
    final List<ConfirmedMemory> kept = _kept();
    if (proposal != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (bool didPop, Object? result) {
          if (!didPop) {
            _leave();
          }
        },
        child: MemoryProposalStep(
          line: proposal,
          onKeep: _busy
              ? null
              : () {
                  _keepProposal();
                },
          onDecline: () {
            _declineProposal();
          },
        ),
      );
    }
    final String? editId = _editId;
    if (editId != null) {
      ConfirmedMemory? editing;
      for (final ConfirmedMemory line in kept) {
        if (line.id == editId) {
          editing = line;
        }
      }
      if (editing != null) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (bool didPop, Object? result) {
            if (!didPop) {
              _leave();
            }
          },
          child: MemoryEditStep(
            line: editing.text,
            onReplace: (String next) {
              _replaceMemory(next);
            },
            onDecline: _closeEdit,
          ),
        );
      }
    }
    final String? forgetId = _forgetId;
    if (forgetId != null) {
      ConfirmedMemory? forgetting;
      for (final ConfirmedMemory line in kept) {
        if (line.id == forgetId) {
          forgetting = line;
        }
      }
      if (forgetting != null) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (bool didPop, Object? result) {
            if (!didPop) {
              _leave();
            }
          },
          child: MemoryForgetStep(
            line: forgetting.text,
            canSetAside: forgetting.state == ConfirmedMemory.confirmed,
            onAside: () {
              _setAside();
            },
            onForget: () {
              _forgetLine();
            },
            onDecline: _closeForget,
          ),
        );
      }
    }
    if (_pickingMemory && kept.isNotEmpty) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (bool didPop, Object? result) {
          if (!didPop) {
            _leave();
          }
        },
        child: MemoryEditList(
          lines: kept,
          onChoose: (String id) {
            setState(() {
              _editId = id;
              _pickingMemory = false;
            });
          },
          onDecline: _closeEdit,
        ),
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          _leave();
        }
      },
      child: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.lg,
                AppSpacing.screen,
                AppSpacing.md,
              ),
              children: <Widget>[
                if (_lines.isEmpty) ...<Widget>[
                  Text(
                    ChatScript.invitation,
                    textAlign: TextAlign.center,
                    style: text.bodyLarge,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    ChatScript.begin,
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                for (final ChatLine line in _lines) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    line.text,
                    style: text.bodyLarge?.copyWith(
                      color: line.role == 'person'
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                    ),
                  ),
                ],
                if (_busy) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    ChatScript.preparing,
                    style: text.bodyMedium?.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
                if (_failed) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    ChatScript.unavailable,
                    style: text.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    ChatScript.kept,
                    style: text.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  TextButton(
                    onPressed: _retry,
                    child: const Text(ChatScript.retry),
                  ),
                ],
                if (_promiseId != null)
                  MemoryPromiseNote(
                    onRelease: () {
                      _releasePromise();
                    },
                  ),
                if (support) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Text(HomeScript.danger, style: text.bodyMedium),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                QuestionInput(
                  key: const ValueKey<String>('chat-words'),
                  controller: _words,
                  hint: ChatScript.hint,
                  onSubmitted: () {
                    _send();
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                MinimalButton(
                  label: ChatScript.send,
                  onPressed: _busy ? null : () => _send(),
                ),
                if (_promiseId == null && kept.isNotEmpty)
                  TextButton(
                    onPressed: _busy ? null : _openKept,
                    child: const Text(MemoryEdit.place),
                  ),
                TextButton(
                  onPressed: _leave,
                  child: const Text(ChatScript.leave),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
