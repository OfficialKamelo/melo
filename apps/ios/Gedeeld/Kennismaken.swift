// Kennismaken: een eigen naam voor Melo (28 nov 2026, Muse-functies stap 8). Drie voorstellen of je eigen naam; standaard
// "Melo". Versleuteld in muse.kamelo (MuseStand.naam). De naam staat in de zijbalk en in de statusregel boven het gesprek.
// Alleen de naam en de instelling: de schermen van de eerste start doet de ontwerp-draad. Alleen Foundation.
import Foundation

enum AssistentNaam {
  static let standaard = "Melo"
  static let voorstellen = ["Noor", "Sam", "Juno"]
  static let maxLengte = 20

  /// Een naam die kan: 1 tot 20 tekens, letters (ook é, ü), spaties, streepje of apostrof; geen link of cijfers. Nil = niet goed.
  static func schoon(_ t: String) -> String? {
    let s = t.trimmingCharacters(in: .whitespacesAndNewlines).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    guard !s.isEmpty, s.count <= maxLengte else { return nil }
    guard s.allSatisfy({ $0.isLetter || $0 == " " || $0 == "-" || $0 == "'" || $0 == "’" }) else { return nil }
    return s.prefix(1).uppercased() + s.dropFirst()
  }

  /// Wat de app toont: de gekozen naam, of Melo.
  /// Altijd met een hoofdletter (canvas v132).
  static func weergave(_ bewaard: String) -> String { let n = schoon(bewaard) ?? standaard; return n.prefix(1).uppercased() + n.dropFirst() }
}
