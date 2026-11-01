import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/persistence/local_memory.dart';

/// One approved account of direction. Older versions stay historical.
class VisionSections {
  const VisionSections({
    this.whatMatters = '',
    this.qualities = '',
    this.ordinary = '',
  });

  static const int fieldLimit = 500;

  final String whatMatters;
  final String qualities;
  final String ordinary;

  bool get isEmpty =>
      whatMatters.isEmpty && qualities.isEmpty && ordinary.isEmpty;

  static String clip(String value) {
    final String trimmed = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.length <= fieldLimit) {
      return trimmed;
    }
    return trimmed.substring(0, fieldLimit);
  }

  VisionSections clipped() {
    return VisionSections(
      whatMatters: clip(whatMatters),
      qualities: clip(qualities),
      ordinary: clip(ordinary),
    );
  }

  bool sameAs(VisionSections other) {
    final VisionSections left = clipped();
    final VisionSections right = other.clipped();
    return left.whatMatters == right.whatMatters &&
        left.qualities == right.qualities &&
        left.ordinary == right.ordinary;
  }

  /// One line for a reply, or none. Empty sections are left out.
  String? contextLine() {
    final VisionSections text = clipped();
    final List<String> parts = <String>[
      if (text.whatMatters.isNotEmpty) 'What matters: ${text.whatMatters}',
      if (text.qualities.isNotEmpty) 'Qualities: ${text.qualities}',
      if (text.ordinary.isNotEmpty) 'Ordinary life: ${text.ordinary}',
    ];
    if (parts.isEmpty) {
      return null;
    }
    return parts.join(' ');
  }

  Map<String, String> toJson() {
    return <String, String>{
      'whatMatters': whatMatters,
      'qualities': qualities,
      'ordinary': ordinary,
    };
  }

  static VisionSections fromJson(Object? value) {
    if (value is! Map) {
      return const VisionSections();
    }
    return VisionSections(
      whatMatters: value['whatMatters'] is String
          ? clip(value['whatMatters'] as String)
          : '',
      qualities: value['qualities'] is String
          ? clip(value['qualities'] as String)
          : '',
      ordinary: value['ordinary'] is String
          ? clip(value['ordinary'] as String)
          : '',
    );
  }
}

class VisionVersion {
  const VisionVersion({
    required this.id,
    required this.createdAt,
    required this.sections,
    required this.current,
  });

  final String id;
  final String createdAt;
  final VisionSections sections;
  final bool current;

  Map<String, Object> toJson() {
    return <String, Object>{
      'id': id,
      'createdAt': createdAt,
      'whatMatters': sections.whatMatters,
      'qualities': sections.qualities,
      'ordinary': sections.ordinary,
      'current': current,
    };
  }

  static VisionVersion? fromJson(Object? value) {
    if (value is! Map) {
      return null;
    }
    final Object? id = value['id'];
    final Object? createdAt = value['createdAt'];
    if (id is! String || id.isEmpty || createdAt is! String) {
      return null;
    }
    return VisionVersion(
      id: id,
      createdAt: createdAt,
      sections: VisionSections.fromJson(value),
      current: value['current'] == true,
    );
  }
}

/// A save that found a newer current version and wrote nothing.
class VisionConflict {
  const VisionConflict({required this.current, required this.offered});

  final VisionVersion current;
  final VisionSections offered;
}

class VisionSave {
  const VisionSave.saved(this.version) : conflict = null, unchanged = false;

  const VisionSave.unchanged(this.version) : conflict = null, unchanged = true;

  const VisionSave.conflict(this.conflict) : version = null, unchanged = false;

  const VisionSave.idle() : version = null, conflict = null, unchanged = true;

  final VisionVersion? version;
  final VisionConflict? conflict;
  final bool unchanged;
}

/// Versions live on this device. Saving does not create a task or a memory.
class VisionStore {
  const VisionStore(this._prefs);

  static int _sequence = 0;

  static const String versionsKey = 'vision.versions';
  static const String informsKey = 'vision.informs';

  final SharedPreferences _prefs;

  bool get informs => _prefs.getBool(informsKey) ?? false;

  Future<void> setInforms(bool value) => _prefs.setBool(informsKey, value);

  List<VisionVersion> versions() {
    try {
      final String raw = _prefs.getString(versionsKey) ?? '[]';
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const <VisionVersion>[];
      }
      return <VisionVersion>[
        for (final Object? item in decoded)
          if (VisionVersion.fromJson(item) case final VisionVersion version)
            version,
      ];
    } catch (_) {
      return const <VisionVersion>[];
    }
  }

  VisionVersion? get current {
    for (final VisionVersion version in versions()) {
      if (version.current) {
        return version;
      }
    }
    return null;
  }

  /// The current wording, when they have allowed replies to use it.
  String? contextLine() {
    if (!informs) {
      return null;
    }
    return current?.sections.contextLine();
  }

  Future<VisionSave> save({
    required String? baseId,
    required VisionSections sections,
  }) async {
    final VisionSections next = sections.clipped();
    final List<VisionVersion> stored = versions();
    final VisionVersion? live = _currentOf(stored);
    if (live != null && live.id != baseId) {
      return VisionSave.conflict(VisionConflict(current: live, offered: next));
    }
    if (live != null && live.sections.sameAs(next)) {
      return VisionSave.unchanged(live);
    }
    if (live == null && next.isEmpty) {
      return const VisionSave.idle();
    }
    final VisionVersion created = VisionVersion(
      id: 'v${DateTime.now().microsecondsSinceEpoch}-${_sequence++}',
      createdAt: DateTime.now().toUtc().toIso8601String(),
      sections: next,
      current: true,
    );
    final List<VisionVersion> written = <VisionVersion>[
      created,
      for (final VisionVersion version in stored)
        VisionVersion(
          id: version.id,
          createdAt: version.createdAt,
          sections: version.sections,
          current: false,
        ),
    ];
    await _write(written);
    return VisionSave.saved(created);
  }

  /// Removes one version. An older version does not become current.
  Future<void> delete(String id) async {
    final List<VisionVersion> stored = versions();
    await _write(<VisionVersion>[
      for (final VisionVersion version in stored)
        if (version.id != id) version,
    ]);
  }

  Future<void> _write(List<VisionVersion> stored) {
    if (stored.isEmpty) {
      return _prefs.remove(versionsKey);
    }
    return _prefs.setString(
      versionsKey,
      jsonEncode(<Object>[
        for (final VisionVersion version in stored) version.toJson(),
      ]),
    );
  }

  static VisionVersion? _currentOf(List<VisionVersion> stored) {
    for (final VisionVersion version in stored) {
      if (version.current) {
        return version;
      }
    }
    return null;
  }
}

final Provider<VisionStore> visionStoreProvider = Provider<VisionStore>((
  Ref ref,
) {
  return VisionStore(ref.watch(sharedPreferencesProvider));
});
