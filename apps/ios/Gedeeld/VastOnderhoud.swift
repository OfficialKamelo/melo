// Vast onderhoud (18 nov 2026, dagfuncties stap 8). Een zin als "CV-ketel elk jaar in oktober", "filter elke 6 maanden" of
// "APK elk jaar in maart" wordt een herhaling (elke N maanden, soms in een vaste maand), met de volgende datum vanaf nu.
// Regels, zonder model:
//   - de herhaling staat er letterlijk (elk jaar, elk half jaar, elke 3 maanden, every year, jedes Jahr, alle 6 Monate);
//   - een maand alleen na "in"/"im" ("in oktober"), en hij moet passen: elke 5 maanden in maart past niet, dus geen herhaling;
//   - de volgende datum: in de vaste maand (de 1e; is het die maand nu, dan vandaag), anders vanaf de laatste keer als je die
//     weet, anders N maanden vanaf vandaag. Om de 2 jaar in september zonder laatste keer: welk jaar is onzeker, dus nil.
// Alleen Foundation. Toets: sh toets-vastonderhoud.sh.
import Foundation

enum VastOnderhoud {
  struct Herhaling: Equatable, Codable, Sendable {
    /// "CV-ketel", "Filter", "Ramen laten wassen".
    var titel: String
    var elkeMaanden: Int
    /// 1...12 als de zin een maand noemt.
    var maand: Int?
  }

  static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static let getal = #"(\d{1,2}|twee|drie|vier|vijf|zes|acht|tien|twaalf|two|three|four|five|six|eight|ten|twelve|zwei|drei|vier|fünf|sechs|acht|zehn|zwölf)"#
  static let woordGetal: [String: Int] = ["twee": 2, "drie": 3, "vier": 4, "vijf": 5, "zes": 6, "acht": 8, "tien": 10, "twaalf": 12,
                                          "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "eight": 8, "ten": 10, "twelve": 12,
                                          "zwei": 2, "drei": 3, "fünf": 5, "sechs": 6, "zehn": 10, "zwölf": 12]
  /// (patroon, maanden; 0 = het getal uit groep 1 in maanden, -1 = het getal in jaren)
  static let vormen: [(NSRegularExpression, Int)] = [
    (re(#"\b(?:elke|iedere|om de|every|alle)\s+"# + getal + #"\s+(?:maanden|months|monate)\b"#), 0),
    (re(#"\b(?:elke|iedere|om de|every|alle)\s+"# + getal + #"\s+(?:jaar|jaren|years|jahre)\b"#), -1),
    (re(#"\b(?:elk|ieder) half jaar\b|\bhalfjaarlijks\b|\b(?:twee keer|2x|2 keer) per jaar\b|\bevery six months\b|\btwice a year\b|\bhalbj(?:ä|ae)hrlich\b|\bzweimal (?:im|pro) jahr\b"#), 6),
    (re(#"\b(?:elk|ieder) kwartaal\b|\bper kwartaal\b|\bevery quarter\b|\bquarterly\b|\bviertelj(?:ä|ae)hrlich\b|\bjedes quartal\b"#), 3),
    (re(#"\b(?:elk|ieder) jaar\b|\bjaarlijks\b|\b(?:één|een|1x|1 keer) (?:keer )?per jaar\b|\bevery year\b|\byearly\b|\bannually\b|\bonce a year\b|\bjedes jahr\b|\bj(?:ä|ae)hrlich\b|\beinmal (?:im|pro) jahr\b"#), 12),
    (re(#"\b(?:elke|iedere) maand\b|\bmaandelijks\b|\bevery month\b|\bmonthly\b|\bjeden monat\b|\bmonatlich\b"#), 1),
  ]
  static let maanden: [(String, Int)] = [
    ("januari", 1), ("februari", 2), ("maart", 3), ("april", 4), ("mei", 5), ("juni", 6), ("juli", 7), ("augustus", 8),
    ("september", 9), ("oktober", 10), ("november", 11), ("december", 12),
    ("january", 1), ("february", 2), ("march", 3), ("may", 5), ("june", 6), ("july", 7), ("august", 8), ("october", 10),
    ("januar", 1), ("februar", 2), ("märz", 3), ("maerz", 3), ("mai", 5), ("dezember", 12),
  ]
  static let maandRx = re(#"\b(?:in|im)\s+("# + maanden.map(\.0).joined(separator: "|") + #")\b"#)
  static let lidwoordRx = re(#"^(de|het|een|mijn|onze|the|my|our|der|die|das|mein|meine|unser|unsere)\s+"#)

  static func lees(_ tekst: String) -> Herhaling? {
    var rest = tekst as NSString
    let t = tekst as NSString
    var maandenTussen: Int? = nil
    for (rx, n) in vormen {
      guard let m = rx.firstMatch(in: tekst, range: NSRange(location: 0, length: t.length)) else { continue }
      if n > 0 { maandenTussen = n } else {
        let g = t.substring(with: m.range(at: 1)).lowercased()
        guard let x = Int(g) ?? woordGetal[g], x > 0 else { return nil }
        maandenTussen = n == 0 ? x : x * 12
      }
      rest = rest.replacingCharacters(in: m.range, with: " ") as NSString
      break
    }
    guard let elke = maandenTussen, (1...120).contains(elke) else { return nil }
    var maand: Int? = nil
    let r = rest as String
    if let m = maandRx.firstMatch(in: r, range: NSRange(location: 0, length: rest.length)) {
      let naam = rest.substring(with: m.range(at: 1)).lowercased()
      maand = maanden.first { $0.0 == naam }?.1
      rest = rest.replacingCharacters(in: m.range, with: " ") as NSString
    }
    // Een vaste maand moet passen bij de herhaling: elke 12, 6, 4, 3 of 2 maanden, of om de N jaar.
    if maand != nil, !(elke % 12 == 0 || 12 % elke == 0) || elke == 1 { return nil }
    var titel = (rest as String).replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
      .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters).subtracting(CharacterSet(charactersIn: "-")))
    if let m = lidwoordRx.firstMatch(in: titel, range: NSRange(titel.startIndex..., in: titel)), let rr = Range(m.range, in: titel) {
      titel.removeSubrange(rr)
    }
    guard titel.count >= 2 else { return nil }
    titel = titel.prefix(1).uppercased() + titel.dropFirst()
    return Herhaling(titel: titel, elkeMaanden: elke, maand: maand)
  }

  /// De volgende keer, vanaf `nu`. `laatst`: de laatste keer dat het gebeurde, als je dat weet. Nil: niet zeker.
  static func volgende(_ h: Herhaling, nu: Date = Date(), laatst: Date? = nil, kalender k: Calendar = .current) -> Date? {
    let vandaag = k.startOfDay(for: nu)
    if let laatst {
      var d = k.startOfDay(for: laatst)
      while d < vandaag { guard let x = k.date(byAdding: .month, value: h.elkeMaanden, to: d) else { return nil }; d = x }
      return d
    }
    if let maand = h.maand {
      // Om de N jaar in een maand: zonder laatste keer weet je niet welk jaar.
      guard h.elkeMaanden <= 12 else { return nil }
      let c = k.dateComponents([.year, .month], from: vandaag)
      guard let jaar = c.year, let nuMaand = c.month else { return nil }
      // De maanden in de cyclus (elk half jaar in april: april en oktober).
      let cyclus = Set((0..<(12 / h.elkeMaanden)).map { (maand - 1 + $0 * h.elkeMaanden) % 12 + 1 })
      for stap in 0..<24 {
        let m0 = nuMaand - 1 + stap, m = m0 % 12 + 1, j = jaar + m0 / 12
        guard cyclus.contains(m), let eerste = k.date(from: DateComponents(year: j, month: m, day: 1)) else { continue }
        return max(eerste, vandaag)
      }
      return nil
    }
    return k.date(byAdding: .month, value: h.elkeMaanden, to: vandaag)
  }
}
