import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A fragment the person wants help phrasing. The prompt stays on the server.
class VisionRequest {
  const VisionRequest({required this.section, required this.words});

  static const int fieldLimit = 500;

  final String section;
  final String words;

  Map<String, Object> toJson() {
    return <String, Object>{
      'feature': 'vision',
      'fields': <String, String>{'section': section, 'words': _clip(words)},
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

/// An authorised draft route. [configured] is false until that route is wired.
abstract interface class VisionSource {
  bool get configured;

  /// A map the paragraph checker understands, or null when no draft is ready.
  Future<Object?> draft(VisionRequest request);
}

/// No network call. Their words stay, and no sentence is invented.
class FixedVisionSource implements VisionSource {
  const FixedVisionSource();

  @override
  bool get configured => false;

  @override
  Future<Object?> draft(VisionRequest request) async {
    return null;
  }
}

final Provider<VisionSource> visionSourceProvider = Provider<VisionSource>((
  Ref ref,
) {
  return const FixedVisionSource();
});
