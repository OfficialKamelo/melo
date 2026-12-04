// MeloRegio.swift — het land van Melo (17 nov 2026: taalknop op het welkomscherm "ja"). Standaard het land van het
// apparaat; zelf kiezen kan op het welkomscherm en in Instellingen › Taal en land. Zoeken (DuckDuckGo), recepten,
// openingstijden en welke connectors er staan (NS alleen in Nederland) volgen dit land.
import Foundation

enum MeloRegio {
  static let sleutel = "meloRegio"

  /// "NL", "BE", "DE"…: zelf gekozen, anders het land van het apparaat, anders Nederland.
  static var code: String {
    UserDefaults.standard.string(forKey: sleutel) ?? Locale.current.region?.identifier ?? "NL"
  }
  static var gekozen: Bool { UserDefaults.standard.string(forKey: sleutel) != nil }
  static func kies(_ c: String?) {
    if let c { UserDefaults.standard.set(c, forKey: sleutel) } else { UserDefaults.standard.removeObject(forKey: sleutel) }
  }

  /// De landen in de kiezer: waar Melo's talen gesproken worden, en het land van het apparaat als dat er niet bij staat.
  static var lijst: [String] {
    var l = ["NL", "BE", "DE", "AT", "CH", "LU", "FR", "GB", "IE", "US", "CA", "AU", "ES", "PT", "BR", "IT", "DK", "SE", "NO",
             "FI", "TR", "JP", "KR", "CN", "VN"]
    if let eigen = Locale.current.region?.identifier, !l.contains(eigen) { l.insert(eigen, at: 0) }
    return l.sorted { naam($0).localizedCompare(naam($1)) == .orderedAscending }
  }

  /// De naam van een land in de taal van Melo ("Nederland", "Germany").
  static func naam(_ c: String) -> String { MeloTaal.nu.locale.localizedString(forRegionCode: c) ?? c }
}
