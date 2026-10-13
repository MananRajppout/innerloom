import 'package:flutter_test/flutter_test.dart';
import 'package:loop_break/features/day/reply_paragraph.dart';
import 'package:loop_break/features/day/reply_source.dart';
import 'package:loop_break/features/home/home_script.dart';

void main() {
  const String fixed = 'Calm can be enough for now.';

  test('a paragraph is the only generated field the screen can show', () {
    expect(
      ReplyVoice.arrival(
        fixed: fixed,
        support: false,
        supportLine: HomeScript.danger,
        generated: <String, Object>{
          'paragraph': 'Calm is here.',
          'openChat': true,
          'button': 'Finish',
        },
      ),
      'Calm is here.',
    );
  });

  test(
    'two questions, an empty body, and a failure keep the fixed sentence',
    () {
      expect(
        ReplyParagraph.accept(<String, Object>{
          'paragraph': 'Is this one question? And another?',
        }),
        isNull,
      );
      expect(
        ReplyParagraph.accept(<String, Object>{'paragraph': '  '}),
        isNull,
      );
      expect(ReplyParagraph.accept(null), isNull);
      expect(
        ReplyParagraph.accept(<String, Object>{
          'paragraph': 'One line.\nAnother line.',
        }),
        isNull,
      );
      expect(
        ReplyVoice.morning(fixed: fixed, generated: <String, Object>{}),
        fixed,
      );
    },
  );

  test('the support sentence stays even when a paragraph arrives', () {
    expect(
      ReplyVoice.arrival(
        fixed: '$fixed\n\n${HomeScript.danger}',
        support: true,
        supportLine: HomeScript.danger,
        generated: <String, Object>{'paragraph': 'Low can be named.'},
      ),
      'Low can be named.\n\n${HomeScript.danger}',
    );
  });

  test('forbidden language keeps the fixed sentence', () {
    const List<String> rejected = <String>[
      'I know this is heavy.',
      'I know why you are tired.',
      'I remember a harder week.',
      'I guarantee tomorrow is lighter.',
      'You always carry this.',
      'You never rest.',
      'You need to slow down.',
      'You should definitely stop.',
      'Trust me, this can wait.',
      'I can see how hard this is.',
      'Click here when you are ready.',
    ];
    for (final String paragraph in rejected) {
      expect(
        ReplyParagraph.accept(<String, Object>{'paragraph': paragraph}),
        isNull,
        reason: paragraph,
      );
      expect(
        ReplyVoice.morning(
          fixed: fixed,
          generated: <String, Object>{'paragraph': paragraph},
        ),
        fixed,
        reason: paragraph,
      );
    }
    expect(
      ReplyParagraph.accept(<String, Object>{
        'paragraph': "I don't know yet. That is enough.",
      }),
      "I don't know yet. That is enough.",
    );
  });

  test('certainty, diagnosis, motive, prediction, and commands fall back', () {
    const List<String> rejected = <String>[
      'Definitely this can wait.',
      'Without question, the day is full.',
      'You\u2019re depressed.',
      'You are anxious today.',
      'You have trauma from the week.',
      'You are avoiding because the list is long.',
      'You are trying to escape the noise.',
      'Deep down this is about rest.',
      'The real reason is the noise.',
      'You are actually done for today.',
      'You will be fine by evening.',
      'You will thank yourself later.',
      'Everything will work out.',
      'I promise the morning can wait.',
      'You must stop now.',
      'Go lie down.',
      'Call someone.',
      'Quit the meeting.',
      'Delete the plan.',
    ];
    for (final String paragraph in rejected) {
      expect(
        ReplyParagraph.accept(<String, Object>{'paragraph': paragraph}),
        isNull,
        reason: paragraph,
      );
    }
    expect(
      ReplyParagraph.accept(<String, Object>{
        'paragraph': 'A short walk could be enough.',
      }),
      'A short walk could be enough.',
    );
    expect(
      ReplyParagraph.accept(<String, Object>{
        'paragraph': 'There is room to go slowly.',
      }),
      'There is room to go slowly.',
    );
  });

  test('the request carries the answer, not a prompt', () {
    final ReplyRequest request = ReplyRequest.arrival(
      card: 'Tired',
      words: 'the day was long',
      more: '',
    );
    expect(request.toJson().keys, <String>['feature', 'fields']);
    expect(request.toJson().containsKey('prompt'), isFalse);
    expect(request.feature, 'arrival');
  });
}
