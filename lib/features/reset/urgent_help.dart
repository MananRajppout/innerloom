/// A reviewed emergency number. Absence means generic guidance only.
class UrgentPlace {
  const UrgentPlace({required this.country, this.phone});

  final String country;

  /// Public emergency services number. Never a generated or guessed line.
  final String? phone;
}

/// Bundled urgent-help registry. Country-specific numbers are added only
/// after review. The app does not infer a country from location.
abstract final class UrgentHelp {
  static const int version = 1;
  static final DateTime reviewedOn = DateTime(2026, 10, 12);

  static const UrgentPlace generic = UrgentPlace(country: 'Somewhere else');

  static const List<UrgentPlace> places = <UrgentPlace>[
    generic,
    UrgentPlace(country: 'Australia', phone: '000'),
    UrgentPlace(country: 'European Union', phone: '112'),
    UrgentPlace(country: 'India', phone: '112'),
    UrgentPlace(country: 'United Kingdom', phone: '999'),
    UrgentPlace(country: 'United States', phone: '911'),
  ];

  static Uri telephone(String phone) => Uri(scheme: 'tel', path: phone);

  static UrgentPlace find(String country) {
    for (final UrgentPlace place in places) {
      if (place.country == country) {
        return place;
      }
    }
    return generic;
  }
}
