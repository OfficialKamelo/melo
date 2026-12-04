// Klantnummer en Jarig (18 nov 2026, dagfuncties stap 7).
// a) Klantnummer: uit mail van een bedrijf het klant-, contract-, polis- of lidnummer ("klantnummer: 2045 8812"), zodat Melo
//    het kan geven als je belt of een formulier invult. Het nummer staat letterlijk na het woord; de nieuwste mail telt. Niet
//    uit verdachte mail (phishing noemt ook "uw klantnummer"). Een bankrekening (IBAN) is geen klantnummer.
// b) Jarig: uit verjaardagen (dag, maand, soms jaar) wie morgen jarig is. Een leeftijd alleen als het geboortejaar bekend
//    is. Wie op 29 februari jarig is, viert het in een gewoon jaar op 28 februari.
// Alleen regels, alleen Foundation. Toets: sh toets-klantnummer.sh.
import Foundation

enum Klantnummers {
  enum Soort: String, Codable, Sendable { case klant, contract, polis, lid }

  struct Nummer: Equatable, Codable, Sendable {
    var soort: Soort
    /// Zoals in de mail: "2045 8812", "KL-778812".
    var nummer: String
    var bedrijf: String
    /// De datum van de mail waar het in stond.
    var datum: Date
  }
  struct Mail: Sendable {
    var bedrijf: String
    var adres: String
    var datum: Date
    var tekst: String
    var verdacht = false
  }

  static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static let woorden: [(Soort, String)] = [
    (.klant, #"klantnummer|klantnr\.?|klant-?id|klantcode|customer (?:number|id|no\.?|reference)|account (?:number|no\.?|id)|kundennummer|kunden-?nr\.?|kundennr\.?"#),
    (.contract, #"contractnummer|contractnr\.?|abonnementsnummer|abonneenummer|contract (?:number|no\.?)|subscription (?:number|id)|vertragsnummer|vertrags-?nr\.?"#),
    (.polis, #"polisnummer|polisnr\.?|policy (?:number|no\.?)|versicherungsnummer|policennummer|versicherungsschein-?nr\.?"#),
    (.lid, #"lidnummer|lidmaatschapsnummer|member(?:ship)? (?:number|no\.?|id)|mitgliedsnummer|mitglieds-?nr\.?"#),
  ]
  /// Het nummer: cijfers met hooguit spaties, punten of streepjes ertussen, eventueel letters ervoor ("KL-778812").
  /// Ertussen mag "is", "ist", "lautet" of een dubbele punt staan. De letters ervoor alleen als hoofdletters.
  static let waarde = #"\s*(?:[:#]|is|ist|lautet)?\s*((?-i:[A-Z]{1,4})[- ]?\d{2,}(?:[ .-]\d{2,}){0,4}|\d{2,}(?:[ .-]\d{2,}){0,4})(?!\d|[.,]\d)"#
  static let regels: [(Soort, NSRegularExpression)] = woorden.map { ($0.0, re(#"(?<![\p{L}])(?:uw |je |your |ihre? )?(?:"# + $0.1 + ")" + waarde)) }

  /// De nummers in een tekst, in volgorde, zonder dubbele.
  static func lees(_ tekst: String) -> [(soort: Soort, nummer: String)] {
    let t = tekst as NSString, alles = NSRange(location: 0, length: t.length)
    var gevonden: [(Int, Soort, String)] = []
    for (soort, rx) in regels {
      for m in rx.matches(in: tekst, range: alles) {
        let n = t.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
        // Minstens 4 cijfers; geen datum ("12-11-2026") en geen bedrag.
        guard n.filter(\.isNumber).count >= 4, BronZin.datums(in: n).isEmpty else { continue }
        if !gevonden.contains(where: { $0.2 == n }) { gevonden.append((m.range.location, soort, n)) }
      }
    }
    return gevonden.sorted { $0.0 < $1.0 }.map { ($0.1, $0.2) }
  }

  static func plat(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }

  /// Hoort deze mail bij dit bedrijf? Op naam ("Ziggo", "Ziggo Klantenservice") of op domein ("ziggo.nl").
  static func vanBedrijf(_ m: Mail, _ bedrijf: String) -> Bool {
    let b = plat(bedrijf)
    guard b.count >= 2 else { return false }
    let n = plat(m.bedrijf)
    if n == b || (b.count >= 3 && n.hasPrefix(b)) { return true }
    let domein = m.adres.split(separator: "@").last.map { Abonnementen.hoofddomein(String($0).lowercased()) } ?? ""
    return domein.split(separator: ".").first.map { plat(String($0)) == b } ?? false
  }

  /// Het nummer uit de nieuwste mail van dit bedrijf, van deze soort als die is gegeven. Nil: niet gevonden.
  static func meestRecent(_ mails: [Mail], bedrijf: String, soort: Soort? = nil) -> Nummer? {
    for m in mails.sorted(by: { $0.datum > $1.datum }) where !m.verdacht && vanBedrijf(m, bedrijf) {
      if let n = lees(m.tekst).first(where: { soort == nil || $0.soort == soort }) {
        return Nummer(soort: n.soort, nummer: n.nummer, bedrijf: m.bedrijf, datum: m.datum)
      }
    }
    return nil
  }
}

enum Jarig {
  struct Verjaardag: Equatable, Codable, Sendable {
    var naam: String
    var dag: Int
    var maand: Int
    var jaar: Int?
  }
  struct Morgen: Equatable, Sendable {
    var naam: String
    var leeftijd: Int?
  }

  /// Wie morgen jarig is, op naam. 29 februari telt in een gewoon jaar op 28 februari.
  static func morgen(_ lijst: [Verjaardag], nu: Date = Date(), kalender k: Calendar = .current) -> [Morgen] {
    guard let morgen = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: nu)) else { return [] }
    let c = k.dateComponents([.year, .month, .day], from: morgen)
    guard let j = c.year, let m = c.month, let d = c.day else { return [] }
    let schrikkel = (j % 4 == 0 && j % 100 != 0) || j % 400 == 0
    return lijst.filter { v in
      if v.maand == m && v.dag == d { return true }
      return !schrikkel && v.maand == 2 && v.dag == 29 && m == 2 && d == 28
    }
    .map { Morgen(naam: $0.naam, leeftijd: $0.jaar.flatMap { y in y <= j && y > j - 130 ? j - y : nil }) }
    .sorted { $0.naam.localizedCaseInsensitiveCompare($1.naam) == .orderedAscending }
  }

  /// "Morgen jarig: Anna (34) en Tom". Nil als niemand jarig is.
  static func zin(_ m: [Morgen], taal: String = MeloTaal.nu.rawValue) -> String? {
    guard !m.isEmpty else { return nil }
    let namen = m.map { $0.naam + ($0.leeftijd.map { " (\($0))" } ?? "") }
    let en = taal == "de" ? " und " : taal == "en" ? " and " : " en "
    let lijst = namen.count == 1 ? namen[0] : namen.dropLast().joined(separator: ", ") + en + namen.last!
    return (taal == "de" ? "Morgen hat Geburtstag: " : taal == "en" ? "Birthday tomorrow: " : "Morgen jarig: ") + lijst
  }
}
