/// The only field a model is allowed to fill.
abstract final class ReplyParagraph {
  static const int maxLength = 480;

  /// Stems the model may not use. The server route repeats this list.
  static const List<String> forbidden = <String>[
    'i know why',
    'i know',
    'i remember',
    'i guarantee',
    'you always',
    'you never',
    'you need to',
    'you should definitely',
    'trust me',
    'i can see',
    'click here',
    'definitely',
    'without question',
    "you're depressed",
    'you are depressed',
    "you're anxious",
    'you are anxious',
    'you have trauma',
    "you're avoiding because",
    'you are avoiding because',
    "you're trying to escape",
    'you are trying to escape',
    'deep down',
    'the real reason',
    "you're actually",
    'you are actually',
    "you'll be fine",
    'you will be fine',
    "you'll thank yourself",
    'you will thank yourself',
    'everything will work out',
    'i promise',
    'you must',
  ];

  static final RegExp _command = RegExp(
    r'(?:^|[.!?]\s+)(?:go|call|quit|delete)\b',
    caseSensitive: false,
  );

  /// One short paragraph, or null when the body must not be shown.
  static String? accept(Object? generated) {
    if (generated is! Map) {
      return null;
    }
    final Object? text = generated['paragraph'];
    if (text is! String) {
      return null;
    }
    final String paragraph = text.trim();
    if (paragraph.isEmpty || paragraph.length > maxLength) {
      return null;
    }
    if (paragraph.contains('\n')) {
      return null;
    }
    if ('?'.allMatches(paragraph).length > 1) {
      return null;
    }
    if (_forbidden(paragraph)) {
      return null;
    }
    return paragraph;
  }

  static bool _forbidden(String paragraph) {
    final String value = paragraph
        .toLowerCase()
        .replaceAll('\u2019', "'")
        .replaceAll(RegExp(r'\s+'), ' ');
    for (final String phrase in forbidden) {
      if (value.contains(phrase)) {
        return true;
      }
    }
    return _command.hasMatch(value);
  }
}

/// Puts the accepted paragraph in the fixed slot. Other keys are never read.
abstract final class ReplyVoice {
  static String arrival({
    required String fixed,
    required bool support,
    required String supportLine,
    required Object? generated,
  }) {
    final String? paragraph = ReplyParagraph.accept(generated);
    if (paragraph == null) {
      return fixed;
    }
    if (!support) {
      return paragraph;
    }
    return '$paragraph\n\n$supportLine';
  }

  static String morning({required String fixed, required Object? generated}) {
    return ReplyParagraph.accept(generated) ?? fixed;
  }
}
