// Geld in een taak (17 nov 2026, stap 2): altijd in gehele eurocenten, nooit Double. Een bedrag uit tekst ("€ 4,95",
// "4.95", "1.234,50") gaat via Decimal naar centen. Een mandje telt producten × aantal, bezorgkosten, statiegeld en toeslagen
// op, en zegt of het binnen je grens blijft (€ 47 + € 4 bezorging = € 51: boven een grens van € 50). Het model rekent nooit.
// Alleen Foundation. Hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-tafel.sh.
import Foundation

enum Centen {
  /// "€ 4,95", "4,95", "4.95", "1.234,50", "1,234.50", "€4" → centen. Nil bij geen bedrag of meer dan twee decimalen.
  static func lees(_ tekst: String) -> Int? {
    var t = tekst.replacingOccurrences(of: "€", with: "").replacingOccurrences(of: "EUR", with: "")
      .replacingOccurrences(of: "\u{00A0}", with: "").replacingOccurrences(of: " ", with: "").trimmingCharacters(in: .whitespaces)
    let negatief = t.hasPrefix("-")
    if negatief { t.removeFirst() }
    guard !t.isEmpty, t.allSatisfy({ $0.isNumber || $0 == "," || $0 == "." }) else { return nil }
    // Het laatste scheidingsteken met één of twee cijfers erna is de komma; de rest zijn duizendtallen.
    if let i = t.lastIndex(where: { $0 == "," || $0 == "." }), t.distance(from: i, to: t.endIndex) - 1 <= 2 {
      let heel = t[..<i].filter(\.isNumber), deel = t[t.index(after: i)...]
      guard !heel.isEmpty || !deel.isEmpty else { return nil }
      t = (heel.isEmpty ? "0" : String(heel)) + "." + deel
    } else {
      // Eén scheidingsteken met precies drie cijfers erna ("4,955", "1.234") is dubbelzinnig: duizendtal of drie
      // decimalen? Dan geen bedrag; Melo vraagt het liever dan te gokken. Twee of meer ("1.234.567") zijn duizendtallen.
      if t.filter({ $0 == "," || $0 == "." }).count == 1 { return nil }
      t = t.filter(\.isNumber)
    }
    guard let d = Decimal(string: t, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
    var c = d * 100, r = Decimal()
    NSDecimalRound(&r, &c, 0, .plain)
    guard r == d * 100 else { return nil }   // meer dan twee decimalen: geen eurobedrag
    let n = NSDecimalNumber(decimal: r).intValue
    return negatief ? -n : n
  }

  /// 4950 → "€ 49,50" (Nederlandse notatie, altijd twee decimalen).
  static func tekst(_ c: Int) -> String {
    let a = abs(c)
    return (c < 0 ? "-" : "") + "€ \(a / 100),\(String(format: "%02d", a % 100))"
  }
}

struct Mandje: Equatable, Sendable, Codable {
  struct Regel: Equatable, Sendable, Codable {
    var naam: String
    var stukprijs: Int
    var aantal: Int
    /// Statiegeld per stuk (flessen, kratten).
    var statiegeld: Int = 0
    var totaal: Int { stukprijs * aantal + statiegeld * aantal }
  }
  var regels: [Regel] = []
  var bezorging = 0
  /// Toeslagen (servicekosten, kleine bestelling), elk met een naam.
  var toeslagen: [String: Int] = [:]

  var producten: Int { regels.reduce(0) { $0 + $1.stukprijs * $1.aantal } }
  var statiegeld: Int { regels.reduce(0) { $0 + $1.statiegeld * $1.aantal } }
  var totaal: Int { producten + statiegeld + bezorging + toeslagen.values.reduce(0, +) }
  /// Blijft het mandje binnen de grens (inclusief alles)? Gelijk aan de grens telt als binnen.
  func binnen(_ grens: Int) -> Bool { totaal <= grens }
}
