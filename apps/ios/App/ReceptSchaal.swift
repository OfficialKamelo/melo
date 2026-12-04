// Een recept omrekenen naar het aantal personen dat je vroeg (testerfeedback 17 nov 2026: "Give me one recipe for tonight
// for 2 people" gaf een recept voor 4 met "for 2 people, adjust the amounts"). Alleen het getal vooraan een ingrediëntregel;
// vage hoeveelheden (snufje, scheutje, naar smaak) blijven staan. Los van de rest van de app: sh toets-receptschaal.sh.
import Foundation

enum ReceptSchaal {
  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// Woorden voor een hoeveelheid die je niet omrekent: een snufje blijft een snufje.
  static let vaag = rx(#"(?<!\p{L})(?:snuf|snufje|snufjes|scheut|scheutje|scheutjes|handje|handjevol|beetje|klontje|naar smaak|takje|takjes|pinch|dash|splash|handful|to taste|sprig|sprigs|prise|schuss|handvoll|nach geschmack|zweig)(?!\p{L})"#)
  /// "300 gr pasta" × 0,5 → "150 gr pasta"; "1 ui" → "½ ui"; "2-3 teentjes" → "1-1½ teentjes"; "1 snufje zout" blijft.
  static func schaal(_ regel: String, _ f: Double) -> String {
    guard f > 0, f != 1, !treft(vaag, regel) else { return regel }
    let ns = regel as NSString
    let getal = #"(\d+\s*[½¼¾⅓⅔]|\d+\s+\d+/\d+|\d+/\d+|\d+(?:[.,]\d+)?|[½¼¾⅓⅔])"#
    guard let m = try? NSRegularExpression(pattern: #"^(\s*)"# + getal + #"(?:(\s*[-–]\s*)"# + getal + ")?")
            .firstMatch(in: regel, range: NSRange(location: 0, length: ns.length)),
          let a = waarde(ns.substring(with: m.range(at: 2))) else { return elders(regel, f) }
    var uit = ns.substring(with: m.range(at: 1)) + mooi(a * f, regel: regel)
    if m.range(at: 4).location != NSNotFound, let b = waarde(ns.substring(with: m.range(at: 4))) {
      uit += ns.substring(with: m.range(at: 3)) + mooi(b * f, regel: regel)
    }
    return uit + ns.substring(from: m.range.location + m.range.length)
  }
  /// Het getal staat niet vooraan ("Kipfilet, 400 g", "Bloem (250 gram)"): het eerste getal met een eenheid erachter.
  static let metEenheid = rx(#"(\d+(?:[.,]\d+)?)(\s*)(?=(?:g|gr|gram|grams|kg|ml|l|dl|cl|el|tl|eetlepels?|theelepels?|tbsp|tsp|cups?|oz|lb|lbs|stuks?|pieces?|EL|TL|Stück)(?!\p{L}))"#)
  static func elders(_ regel: String, _ f: Double) -> String {
    let ns = regel as NSString
    guard let m = metEenheid.firstMatch(in: regel, range: NSRange(location: 0, length: ns.length)),
          let a = waarde(ns.substring(with: m.range(at: 1))) else { return regel }
    return ns.replacingCharacters(in: m.range(at: 1), with: mooi(a * f, regel: regel))
  }
  static func waarde(_ t: String) -> Double? {
    let breuk: [Character: Double] = ["½": 0.5, "¼": 0.25, "¾": 0.75, "⅓": 1.0 / 3, "⅔": 2.0 / 3]
    let s = t.trimmingCharacters(in: .whitespaces)
    if let l = s.last, let b = breuk[l] { return (Double(s.dropLast().trimmingCharacters(in: .whitespaces)) ?? 0) + b }
    let delen = s.split(separator: " ")
    if delen.count == 2, let h = Double(delen[0]), let b = waarde(String(delen[1])) { return h + b }
    if s.contains("/") {
      let d = s.split(separator: "/").map { Double($0.trimmingCharacters(in: .whitespaces)) }
      guard d.count == 2, let x = d[0], let y = d[1], y > 0 else { return nil }
      return x / y
    }
    return Double(s.replacingOccurrences(of: ",", with: "."))
  }
  /// Een omgerekende hoeveelheid zoals een mens hem schrijft: grammen en milliliters rond, stuks in halven en kwarten.
  static func mooi(_ v: Double, regel: String) -> String {
    if v >= 50 { return String(Int((v / 5).rounded() * 5)) }
    if v >= 10 { return String(Int(v.rounded())) }
    let kwart = max((v * 4).rounded() / 4, 0.25)
    let heel = Int(kwart), rest = kwart - Double(heel)
    let teken = rest == 0.25 ? "¼" : rest == 0.5 ? "½" : rest == 0.75 ? "¾" : ""
    return heel == 0 ? teken : String(heel) + teken
  }
}
