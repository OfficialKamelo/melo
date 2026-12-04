// Kaarten in het antwoord (5 nov, na OpenIntelligentUI van CopilotKit: "doe dit"). Het patroon: Melo kiest uit een vaste
// set kaarten die we zelf bouwen, en vult de gegevens in; de app tekent de kaart (App/KaartenInChat.swift). Geen vrije HTML:
// een klein model op het toestel schrijft dat niet betrouwbaar.
// De set:
// - Verdelen: een rekening over mensen, met schuifjes voor het aantal en de fooi. Rekent de app, tot op de cent.
// - Grafiek: een tabel met getallen in het antwoord, ook als staafgrafiek. De getallen komen uit die tabel.
// - Kaart met punten: de plekken die Melo vond (Vondsten.swift), genummerd op één kaart.
// Regel, zoals bij de actiekaarten: op een kaart staan alleen gegevens die de app kan nagaan. Het model mag kiezen en
// invullen, maar elk getal moet letterlijk in de vraag staan; anders geen kaart.
import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Een rekening verdelen: het bedrag (zonder fooi), over hoeveel mensen, en de fooi in procenten.
struct VerdeelGegevens: Hashable, Codable, Sendable {
  var bedrag: Double
  var personen: Int
  var fooi: Int = 0
}

enum Kaarten {
  // MARK: verdelen

  /// Telwoorden voor het aantal mensen.
  static let telwoord: [String: Int] = ["twee": 2, "drie": 3, "vier": 4, "vijf": 5, "zes": 6, "zeven": 7, "acht": 8, "negen": 9, "tien": 10,
    "elf": 11, "twaalf": 12, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
    "eleven": 11, "twelve": 12, "zwei": 2, "drei": 3, "fünf": 5, "sechs": 6, "sieben": 7, "neun": 9, "zehn": 10, "zwölf": 12]

  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  private static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// Er gaat het om verdelen of samen betalen.
  static let verdeelWoord = rx(#"(?<!\p{L})(verdeel\p{L}*|delen|deel|splits\p{L}*|split\p{L}*|per persoon|p\.?p\.?|ieder|elk|iedereen|tikkie|samen betalen|wie betaalt|each|per person|everyone|divide\p{L}*|teil\p{L}*|pro person|jeder)(?!\p{L})"#)
  /// Een bedrag: met € of euro ervoor of erachter.
  static let bedragRx = rx(#"(?:€|eur(?:o)?\s)\s*(\d{1,3}(?:[.,\s]\d{3})*(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?)|(\d{1,3}(?:[.,]\d{3})*(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?)\s*(?:€|euro|eur)(?!\p{L})"#)
  /// Het aantal mensen: "over 6", "met z'n zessen", "6 personen", "tussen 4", "by 3".
  static let personenRx = rx(#"(?:(?:over|tussen|door|met|onder|between|among|by|for|with|durch|unter|auf|für|mit)\s+(?:z['’]n\s+|zijn\s+)?(\d{1,3}(?!\d)|\p{L}+)(?:\s+(?:mensen|personen|vrienden|man|people|persons|friends|leute|personen))?(?!\p{L})|(?<![\d.,])(\d{1,3}|\p{L}+)\s+(?:mensen|personen|vrienden|people|persons|friends|leute|man)(?!\p{L}))"#)
  /// Fooi: "10% fooi", "15 procent tip".
  static let fooiRx = rx(#"(\d{1,2})\s*(?:%|procent|percent|prozent)\s*(?:fooi|tip|trinkgeld)|(?:fooi|tip|trinkgeld)\s+(?:van\s+|of\s+|von\s+)?(\d{1,2})\s*(?:%|procent|percent|prozent)"#)

  /// "met z'n zessen", "met z'n drieën": het telwoord als groep.
  static let groep: [String: Int] = ["tweeën": 2, "drieën": 3, "vieren": 4, "vijven": 5, "zessen": 6, "zevenen": 7, "achten": 8,
    "negenen": 9, "tienen": 10, "elven": 11, "twaalven": 12]

  static func leesAantal(_ s: String) -> Int? {
    let w = s.lowercased()
    if w.allSatisfy(\.isNumber) { return Int(w) }
    return telwoord[w] ?? groep[w]
  }

  /// Bedrag als getal: "84,60", "1.250", "84.60".
  static func leesBedrag(_ s: String) -> Double? {
    var t = s.replacingOccurrences(of: " ", with: "")
    if t.contains("."), t.contains(",") {
      // Allebei: het laatste teken is de komma van de centen ("1.250,50", "1,250.50").
      let dec: Character = t.lastIndex(of: ",")! > t.lastIndex(of: ".")! ? "," : "."
      t = String(t.filter { $0 != (dec == "," ? "." : ",") }).replacingOccurrences(of: String(dec), with: ".")
      return Double(t)
    }
    // "1.250" of "1,250": duizendtallen (drie cijfers na het teken, één of meer keer).
    if t.range(of: #"^\d{1,3}([.,]\d{3})+$"#, options: .regularExpression) != nil { return Double(t.filter(\.isNumber)) }
    return Double(t.replacingOccurrences(of: ",", with: "."))
  }

  /// "Verdeel € 84,60 over 6", "we waren met z'n zessen en de rekening was 84,60 euro", "split €120 between 4 with 10% tip".
  /// Alleen als er precies één bedrag in staat, een aantal mensen tussen 2 en 50, en een woord over verdelen of samen betalen.
  static func verdeel(uit vraag: String) -> VerdeelGegevens? {
    let t = vraag.replacingOccurrences(of: "\u{00a0}", with: " ")
    let r = NSRange(t.startIndex..., in: t)
    guard treft(verdeelWoord, t) else { return nil }
    let bedragen = bedragRx.matches(in: t, range: r).compactMap { m -> Double? in
      for g in [1, 2] where m.range(at: g).location != NSNotFound { return Range(m.range(at: g), in: t).flatMap { leesBedrag(String(t[$0])) } }
      return nil
    }
    // Zonder €: "verdeel 84,60 over 6" (precies één getal met decimalen of het enige getal naast het aantal).
    var bedrag: Double? = bedragen.count == 1 ? bedragen[0] : nil
    var aantal: Int?
    for m in personenRx.matches(in: t, range: r) {
      for g in [1, 2] where m.range(at: g).location != NSNotFound {
        if let rr = Range(m.range(at: g), in: t), let n = leesAantal(String(t[rr])) { aantal = n }
      }
      if aantal != nil { break }
    }
    if bedragen.isEmpty {
      let getallen = rx(#"(?<![\d.,])\d+(?:[.,]\d{1,2})?(?![\d.,])"#).matches(in: t, range: r).compactMap { m in Range(m.range, in: t).map { String(t[$0]) } }
      let rest = getallen.filter { leesAantal($0) != aantal || $0.contains(",") || $0.contains(".") }
      if rest.count == 1 { bedrag = leesBedrag(rest[0]) }
    }
    guard bedragen.count <= 1, let b = bedrag, b > 0, b < 100_000, let n = aantal, (2...50).contains(n) else { return nil }
    var fooi = 0
    if let m = fooiRx.firstMatch(in: t, range: r) {
      for g in [1, 2] where m.range(at: g).location != NSNotFound { fooi = Range(m.range(at: g), in: t).flatMap { Int(t[$0]) } ?? 0 }
    }
    return VerdeelGegevens(bedrag: b, personen: n, fooi: min(fooi, 30))
  }

  /// Kloppen bedrag en aantal met de vraag? Voor wat het model invulde: het bedrag moet als getal in de vraag staan, het aantal
  /// als cijfer of telwoord. Zo komt er nooit een verzonnen getal op de kaart.
  static func klopt(_ v: VerdeelGegevens, met vraag: String) -> Bool {
    guard v.bedrag > 0, v.bedrag < 100_000, (2...50).contains(v.personen), (0...30).contains(v.fooi) else { return false }
    let t = vraag.lowercased()
    let getallen = rx(#"\d+(?:[.,\s]\d{3})*(?:[.,]\d{1,2})?"#).matches(in: t, range: NSRange(t.startIndex..., in: t))
      .compactMap { m in Range(m.range, in: t).flatMap { leesBedrag(String(t[$0])) } }
    let bedragStaatErin = getallen.contains { abs($0 - v.bedrag) < 0.005 }
    let woorden = t.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
    let aantalStaatErin = woorden.contains { leesAantal($0) == v.personen }
    let fooiStaatErin = v.fooi == 0 || getallen.contains { Int($0) == v.fooi }
    return bedragStaatErin && aantalStaatErin && fooiStaatErin
  }

  /// Eerlijk in centen: wie wat betaalt, samen precies het totaal (met fooi). De eersten betalen bij een rest één cent meer.
  static func delen(_ v: VerdeelGegevens) -> [Int] {
    let totaal = totaalCenten(v), n = max(v.personen, 1), q = totaal / n, r = totaal % n
    return (0..<n).map { $0 < r ? q + 1 : q }
  }
  static func totaalCenten(_ v: VerdeelGegevens) -> Int {
    let c = Int((v.bedrag * 100).rounded())
    return c + Int((Double(c) * Double(v.fooi) / 100).rounded())
  }

  // MARK: grafiek

  struct Grafiek: Equatable, Sendable {
    var kop: String
    var labels: [String]
    var waarden: [Double]
    var geld: Bool
  }

  /// Een getal uit een cel: "€ 1.250,50", "12%", "−3", "45 min". Niets als er geen getal is of er meer dan één in staat.
  static func celGetal(_ cel: String) -> Double? {
    var t = cel.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "−", with: "-").trimmingCharacters(in: .whitespaces)
    t = t.replacingOccurrences(of: #"^[€$£]\s*|\s*(€|eur|euro|%|min|uur|km|kg|x)$"#, with: "", options: [.regularExpression, .caseInsensitive])
    guard t.range(of: #"^-?\d{1,3}([.,]\d{3})*([.,]\d{1,2})?$|^-?\d+([.,]\d+)?$"#, options: .regularExpression) != nil else { return nil }
    let neg = t.hasPrefix("-")
    let v = leesBedrag(neg ? String(t.dropFirst()) : t)
    return v.map { neg ? -$0 : $0 }
  }

  /// Een staafgrafiek uit een tabel: de eerste kolom met tekst als namen, de eerste kolom waar elke regel een getal heeft als
  /// waarden. Minstens 2 en hooguit 24 regels, en geen totaalregel (die zou de rest klein maken).
  static func grafiek(uit rijen: [[String]]) -> Grafiek? {
    guard rijen.count >= 3, let kop = rijen.first else { return nil }
    var data = Array(rijen.dropFirst())
    data.removeAll { r in r.contains { $0.lowercased().replacingOccurrences(of: "*", with: "").trimmingCharacters(in: .whitespaces).range(of: #"^(totaal|total|gesamt|som|samen)\b"#, options: .regularExpression) != nil } }
    guard (2...24).contains(data.count) else { return nil }
    let breed = kop.count
    guard let labelKol = (0..<breed).first(where: { k in data.allSatisfy { k < $0.count && celGetal($0[k]) == nil && !$0[k].isEmpty } }),
          let waardeKol = (0..<breed).first(where: { k in k != labelKol && data.allSatisfy { k < $0.count && celGetal($0[k]) != nil } })
    else { return nil }
    let geld = data.contains { $0[waardeKol].contains("€") } || kop[waardeKol].contains("€")
    return Grafiek(kop: kop[waardeKol].replacingOccurrences(of: "*", with: ""),
                   labels: data.map { $0[labelKol].replacingOccurrences(of: "*", with: "") },
                   waarden: data.map { celGetal($0[waardeKol]) ?? 0 }, geld: geld)
  }

  // MARK: punten

  /// Plekken voor de kaart met punten: minstens twee met echte coördinaten (uit Kaarten van Apple, Vondsten.swift).
  static func punten(_ plekken: [Plek]) -> [Plek] {
    let goed = plekken.filter { abs($0.breedte) > 0.0001 && abs($0.lengte) > 0.0001 && abs($0.breedte) <= 90 && abs($0.lengte) <= 180 }
    return goed.count >= 2 ? Array(goed.prefix(10)) : []
  }

  // MARK: het model kiest

  /// Zit er misschien iets te verdelen in de vraag? Alleen dan vragen we het model: een bedrag en een woord over verdelen of
  /// samen betalen, maar de vaste herkenning vond niets ("we waren met zijn zessen, het kwam op 84 en een half").
  static func misschienVerdelen(_ vraag: String) -> Bool {
    verdeel(uit: vraag) == nil && treft(verdeelWoord, vraag) && vraag.rangeOfCharacter(from: .decimalDigits) != nil
  }

  /// De route voor de keuze (2 dec): de app zet hier Klusroute.lijn neer (App/AltijdKluis.swift). Met Melo Cloud of je eigen
  /// AI een lijn: dan kiest dat model, nooit het model op dit toestel; nil: het model op dit toestel (en in een extensie).
  nonisolated(unsafe) static var lijn: @Sendable () -> (@Sendable (String, String) async throws -> String)? = { nil }

  /// Via de lijn: hetzelfde, als JSON. Lukt het niet, geen kaart (nooit alsnog het toestel).
  static func kies(_ vraag: String, via lijn: @Sendable (String, String) async throws -> String) async -> VerdeelGegevens? {
    guard misschienVerdelen(vraag), let a = try? await lijn(
      "You pick a card for a chat app. Fill in only numbers that appear in the user's question. Reply with only JSON: {\"kaart\": \"verdelen\" or \"geen\", \"bedrag\": total amount of money without tip (0 if none), \"personen\": how many people share it (0 if unknown), \"fooi\": tip percentage (0 if none)}. Use \"verdelen\" only if the user wants to split an amount of money between people.",
      "Question: «\(vraag)»"),
      let b = a.firstIndex(of: "{"), let e = a.lastIndex(of: "}"), b < e,   // Gedeeld/ kent Klusroute.json niet (extensies)
      let j = (try? JSONSerialization.jsonObject(with: Data(a[b...e].utf8))) as? [String: Any], j["kaart"] as? String == "verdelen" else { return nil }
    let v = VerdeelGegevens(bedrag: (j["bedrag"] as? NSNumber)?.doubleValue ?? 0, personen: (j["personen"] as? NSNumber)?.intValue ?? 0,
                            fooi: (j["fooi"] as? NSNumber)?.intValue ?? 0)
    return klopt(v, met: vraag) ? v : nil
  }

#if canImport(FoundationModels)
  @Generable struct Keuze {
    @Guide(description: "Which card fits the user's question: 'verdelen' only if the user wants to split an amount of money between people, otherwise 'geen'")
    var kaart: Soort
    @Guide(description: "The total amount of money from the question, as a number, without tip. 0 if there is none")
    var bedrag: Double
    @Guide(description: "How many people share the amount, as a number. 0 if unknown")
    var personen: Int
    @Guide(description: "The tip as a percentage if the question mentions one, otherwise 0")
    var fooi: Int
  }
  @Generable enum Soort { case geen, verdelen }

  /// Laat het model kiezen en invullen, en houd alleen wat klopt met de vraag.
  static func kies(_ vraag: String) async -> VerdeelGegevens? {
    if let l = lijn() { return await kies(vraag, via: l) }
    guard misschienVerdelen(vraag), case .available = SystemLanguageModel.default.availability else { return nil }
    let s = LanguageModelSession(instructions: "You pick a card for a chat app. Fill in only numbers that appear in the user's question.")
    guard let k = try? await s.respond(to: "Question: «\(vraag)»", generating: Keuze.self, options: GenerationOptions(temperature: 0)).content,
          case .verdelen = k.kaart else { return nil }
    let v = VerdeelGegevens(bedrag: k.bedrag, personen: k.personen, fooi: k.fooi)
    return klopt(v, met: vraag) ? v : nil
  }
#else
  static func kies(_ vraag: String) async -> VerdeelGegevens? { if let l = lijn() { return await kies(vraag, via: l) }; return nil }
#endif
}
