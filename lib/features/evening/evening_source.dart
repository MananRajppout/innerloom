import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The evening's two answers. This is data for the server, not a prompt.
class EveningRequest {
  const EveningRequest({required this.stayed, required this.unfinished});

  static const int fieldLimit = 500;

  final String stayed;
  final String unfinished;

  Map<String, Object> toJson() {
    return <String, Object>{
      'feature': 'evening',
      'fields': <String, String>{
        'stayed': _clip(stayed),
        'unfinished': _clip(unfinished),
      },
    };
  }

  static String _clip(String value) {
    final String trimmed = value.trim();
    if (trimmed.length <= fieldLimit) {
      return trimmed;
    }
    return trimmed.substring(0, fieldLimit);
  }
}

/// An authorised evening route. [configured] is false until that route is wired.
abstract interface class EveningSource {
  bool get configured;

  /// A map the paragraph checker understands, or null to keep the fixed sentence.
  Future<Object?> generate(EveningRequest request);
}

/// No network call. The fixed sentence stays.
class FixedEveningSource implements EveningSource {
  const FixedEveningSource();

  @override
  bool get configured => false;

  @override
  Future<Object?> generate(EveningRequest request) async {
    return null;
  }
}

final Provider<EveningSource> eveningSourceProvider = Provider<EveningSource>((
  Ref ref,
) {
  return const FixedEveningSource();
});
