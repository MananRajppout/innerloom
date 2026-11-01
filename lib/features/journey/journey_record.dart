import '../chat/chat_log.dart';
import '../day/day_log.dart';
import '../memory/memory_confirmation.dart';
import '../memory/memory_proposal.dart';
import 'journey_script.dart';

enum JourneyKind {
  arrival,
  morning,
  evening,
  conversation,
  perspective,
  coaching,
  letter,
}

enum JourneyFilter { all, reflections, chat, perspective, coaching, letters }

/// One line of an open record. User words and generated words stay distinct.
class JourneyTurn {
  const JourneyTurn({required this.person, required this.text});

  final bool person;
  final String text;
}

class JourneyTitle {
  const JourneyTitle({required this.title, required this.editedAt});

  final String title;
  final String editedAt;
}

/// A saved record as Journey shows it. This is not a memory.
class JourneyRecord {
  const JourneyRecord({
    required this.id,
    required this.kind,
    required this.title,
    required this.userText,
    required this.generatedText,
    required this.turns,
    this.reflectionDate,
    this.createdAt,
    this.editedAt,
  });

  static const String conversationId = 'conversation';

  final String id;
  final JourneyKind kind;
  final String title;
  final String userText;
  final String generatedText;
  final List<JourneyTurn> turns;
  final String? reflectionDate;
  final String? createdAt;
  final String? editedAt;

  String get featureLabel => switch (kind) {
    JourneyKind.arrival => JourneyScript.arrival,
    JourneyKind.morning => JourneyScript.morning,
    JourneyKind.evening => JourneyScript.evening,
    JourneyKind.conversation => JourneyScript.conversation,
    JourneyKind.perspective => JourneyScript.perspective,
    JourneyKind.coaching => JourneyScript.coaching,
    JourneyKind.letter => JourneyScript.letter,
  };

  bool get isReflection =>
      kind == JourneyKind.arrival ||
      kind == JourneyKind.morning ||
      kind == JourneyKind.evening;
}

class JourneyMonth {
  const JourneyMonth({required this.label, required this.records});

  final String label;
  final List<JourneyRecord> records;
}

/// Journey is a read projection. It does not score a life or fill empty days.
abstract final class JourneyProjection {
  static const int pageSize = 20;

  static const List<String> _months = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static List<JourneyRecord> collect({
    required List<DayEntry> entries,
    required List<ChatLine> conversation,
    required Map<String, JourneyTitle> titles,
    String? conversationCreatedAt,
    List<JourneyRecord> letters = const <JourneyRecord>[],
  }) {
    final List<JourneyRecord> records = <JourneyRecord>[];
    final Set<String> seen = <String>{};
    for (final DayEntry entry in entries) {
      if (entry.status != DayStatus.saved || !seen.add(entry.id)) {
        continue;
      }
      if (entry.kind == DayKind.arrival && entry.userText.trim().isEmpty) {
        continue;
      }
      final JourneyTitle? title = titles[entry.id];
      records.add(
        JourneyRecord(
          id: entry.id,
          kind: _kind(entry.kind),
          title:
              title?.title ??
              restrainedTitle(entry.userText, _kind(entry.kind)),
          userText: entry.userText,
          generatedText: entry.response,
          turns: <JourneyTurn>[
            if (entry.userText.trim().isNotEmpty)
              JourneyTurn(person: true, text: entry.userText),
            if (entry.response.trim().isNotEmpty)
              JourneyTurn(person: false, text: entry.response),
          ],
          reflectionDate: entry.reflectionDate,
          createdAt: entry.createdAt,
          editedAt: title?.editedAt,
        ),
      );
    }
    if (conversation.isNotEmpty && seen.add(JourneyRecord.conversationId)) {
      final JourneyTitle? title = titles[JourneyRecord.conversationId];
      final String userText = conversation
          .where((ChatLine line) => line.role == 'person')
          .map((ChatLine line) => line.text)
          .join('\n');
      final String generatedText = conversation
          .where((ChatLine line) => line.role == 'reply')
          .map((ChatLine line) => line.text)
          .join('\n');
      records.add(
        JourneyRecord(
          id: JourneyRecord.conversationId,
          kind: JourneyKind.conversation,
          title:
              title?.title ??
              restrainedTitle(userText, JourneyKind.conversation),
          userText: userText,
          generatedText: generatedText,
          turns: <JourneyTurn>[
            for (final ChatLine line in conversation)
              JourneyTurn(person: line.role == 'person', text: line.text),
          ],
          reflectionDate: _day(conversationCreatedAt),
          createdAt: conversationCreatedAt,
          editedAt: title?.editedAt,
        ),
      );
    }
    records.addAll(letters);
    records.sort(_newestFirst);
    return records;
  }

  static List<JourneyRecord> where(
    List<JourneyRecord> records,
    JourneyFilter filter,
  ) {
    return records
        .where((JourneyRecord record) {
          return switch (filter) {
            JourneyFilter.all => true,
            JourneyFilter.reflections => record.isReflection,
            JourneyFilter.chat => record.kind == JourneyKind.conversation,
            JourneyFilter.perspective => record.kind == JourneyKind.perspective,
            JourneyFilter.coaching => record.kind == JourneyKind.coaching,
            JourneyFilter.letters => record.kind == JourneyKind.letter,
          };
        })
        .toList(growable: false);
  }

  /// The newest [count] records. Raising [count] adds older ones once.
  static List<JourneyRecord> visible(List<JourneyRecord> ordered, int count) {
    if (count >= ordered.length) {
      return List<JourneyRecord>.of(ordered);
    }
    if (count <= 0) {
      return const <JourneyRecord>[];
    }
    return List<JourneyRecord>.of(ordered.take(count));
  }

  static List<JourneyMonth> months(List<JourneyRecord> records) {
    final List<JourneyMonth> groups = <JourneyMonth>[];
    for (final JourneyRecord record in records) {
      final String label = monthLabel(record);
      if (groups.isEmpty || groups.last.label != label) {
        groups.add(
          JourneyMonth(label: label, records: <JourneyRecord>[record]),
        );
      } else {
        groups.last.records.add(record);
      }
    }
    return groups;
  }

  static String monthLabel(JourneyRecord record) {
    final String? day = record.reflectionDate ?? _day(record.createdAt);
    if (day == null || day.length < 7) {
      return JourneyScript.undated;
    }
    final int? year = int.tryParse(day.substring(0, 4));
    final int? month = int.tryParse(day.substring(5, 7));
    if (year == null || month == null || month < 1 || month > 12) {
      return JourneyScript.undated;
    }
    return '${_months[month - 1]} $year';
  }

  static String restrainedTitle(String userText, JourneyKind kind) {
    final String feature = switch (kind) {
      JourneyKind.arrival => JourneyScript.arrival,
      JourneyKind.morning => JourneyScript.morning,
      JourneyKind.evening => JourneyScript.evening,
      JourneyKind.conversation => JourneyScript.conversation,
      JourneyKind.perspective => JourneyScript.perspective,
      JourneyKind.coaching => JourneyScript.coaching,
      JourneyKind.letter => JourneyScript.letter,
    };
    final String words = userText
        .split('\n')
        .first
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceFirst(RegExp(r'[.!?]+$'), '');
    if (words.isEmpty) {
      return feature;
    }
    final String source = words;
    if (source.length <= 48) {
      return source;
    }
    return '${source.substring(0, 45).trim()}…';
  }

  /// Sentences that remain in memory after this record is deleted.
  static List<String> rememberedIn(
    String text,
    List<ConfirmedMemory> memories,
  ) {
    final String plain = text.toLowerCase().replaceAll('\u2019', "'");
    final List<String> staying = <String>[];
    for (final ConfirmedMemory memory in memories) {
      final String key = MemoryProposal.wordingKey(memory.text);
      if (key.isEmpty || !plain.contains(key)) {
        continue;
      }
      staying.add(memory.text);
    }
    return staying;
  }

  static String exportText(JourneyRecord record) {
    final StringBuffer buffer = StringBuffer()
      ..writeln(record.featureLabel)
      ..writeln(
        '${JourneyScript.reflectionDate}: ${_shown(record.reflectionDate)}',
      )
      ..writeln('${JourneyScript.created}: ${_shown(record.createdAt)}')
      ..writeln('${JourneyScript.edited}: ${_shown(record.editedAt)}')
      ..writeln()
      ..writeln(record.title)
      ..writeln()
      ..writeln(JourneyScript.yourWords)
      ..writeln(record.userText.trim().isEmpty ? '—' : record.userText.trim())
      ..writeln()
      ..writeln(JourneyScript.futureSelf)
      ..writeln(
        record.generatedText.trim().isEmpty ? '—' : record.generatedText.trim(),
      );
    return buffer.toString();
  }

  static String _shown(String? value) {
    if (value == null || value.trim().isEmpty) {
      return '—';
    }
    return value;
  }

  static JourneyKind _kind(DayKind kind) {
    return switch (kind) {
      DayKind.arrival => JourneyKind.arrival,
      DayKind.morning => JourneyKind.morning,
      DayKind.evening => JourneyKind.evening,
    };
  }

  static int _newestFirst(JourneyRecord a, JourneyRecord b) {
    final String aDay = a.reflectionDate ?? _day(a.createdAt) ?? '';
    final String bDay = b.reflectionDate ?? _day(b.createdAt) ?? '';
    final int byDay = bDay.compareTo(aDay);
    if (byDay != 0) {
      return byDay;
    }
    final int byCreated = (b.createdAt ?? '').compareTo(a.createdAt ?? '');
    if (byCreated != 0) {
      return byCreated;
    }
    return a.id.compareTo(b.id);
  }

  static String? _day(String? createdAt) {
    if (createdAt == null || createdAt.length < 10) {
      return null;
    }
    final DateTime? parsed = DateTime.tryParse(createdAt);
    if (parsed == null) {
      return createdAt.substring(0, 10);
    }
    final DateTime local = parsed.toLocal();
    final String month = local.month.toString().padLeft(2, '0');
    final String day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }
}
