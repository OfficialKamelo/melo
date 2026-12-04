// Eén zoeker voor je mail, bestanden, agenda en geheugen (29 nov 2026: "Beter zoeken: zoeken op betekenis en op exacte
// woorden tegelijk. Daardoor vindt Melo sneller het juiste in je mail, bestanden en geheugen."). Idee uit Laya
// (github.com/aayushch/laya, alleen het idee, geen code): woordzoeken (BM25, zoals SQLite FTS5) en zoeken op betekenis
// (vectoren) naast elkaar, samengevoegd met Reciprocal Rank Fusion (RRF).
//
// Hoe het werkt:
// 1. Elke bron levert eerst haar eigen kandidaten, met de zoeker die er al is: MailZoeken (mailbox), MijnMappen (bestanden),
//    Ophalen (Over jou), de agenda. Hooguit ~20 per bron.
// 2. Hier gaan alle kandidaten samen op één lijst, met drie rangordes:
//    - woorden: BM25 over alle kandidaten samen (Ophalen.bm25, stammen in NL/EN/DE);
//    - exact: nummers, bedragen, woorden tussen aanhalingstekens en namen met een hoofdletter, letterlijk;
//    - betekenis: cosinus met EmbeddingGemma, alleen als die er is (anders tellen alleen de eerste twee).
// 3. RRF (k = 60) maakt er één volgorde van. Gelijke score: de nieuwste eerst.
// Liever niets dan iets verkeerds: een stuk komt alleen mee met een gedeelde stam, een exacte treffer, of een vector die
// duidelijk boven de rest uitsteekt. Hooguit `perBron` stukken per bron, zodat één volle mailbox de rest niet wegdrukt.
// Alles op het toestel: geen vraag, geen vector en geen stuk tekst gaat hiervoor het toestel uit.
// Alleen Foundation (+ Ophalen, Vervangen, Talen). Zelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-laya.sh.
import Foundation

enum ZoekBron: String, Codable, Sendable, CaseIterable {
  case mail, bestand, agenda, geheugen

  var naam: String {
    switch self {
    case .mail: L("Mail", "Mail", "Mail")
    case .bestand: L("Bestand", "File", "Datei")
    case .agenda: L("Agenda", "Calendar", "Kalender")
    case .geheugen: L("Geheugen", "Memory", "Gedächtnis")
    }
  }
}

/// Eén kandidaat uit een bron. `id` is uniek binnen de bron (mail-ID, pad + stuk, afspraak-ID, feit).
struct ZoekStuk: Equatable, Sendable {
  var id: String
  var bron: ZoekBron
  var titel: String
  var tekst: String
  var datum: Date? = nil

  var sleutel: String { bron.rawValue + ":" + id }
  /// De tekst die meetelt: titel + het begin van de tekst (lange stukken tellen anders te zwaar in BM25).
  var alles: String { titel + ". " + String(tekst.prefix(AllesZoeken.maxTekens)) }
}

struct AllesTreffer: Equatable, Sendable {
  enum Waarom: String, Sendable, Comparable {
    case exact, woorden, betekenis, verband
    static func < (a: Waarom, b: Waarom) -> Bool { a.rawValue < b.rawValue }
  }
  var stuk: ZoekStuk
  var score: Double
  var waarom: Set<Waarom>
}

enum AllesZoeken {
  /// Vanaf deze cosinus telt betekenis mee (gemeten 18 nov voor mail met EmbeddingGemma 300M: 0,46, zie MailZoeken.drempel).
  nonisolated(unsafe) static var vectorMin: Float = 0.46
  /// En dan ook zoveel boven de mediaan van alle kandidaten (de basislijn verschilt per vraag; zie Ophalen.marge).
  nonisolated(unsafe) static var marge: Float = 0.10
  nonisolated(unsafe) static var maxTreffers = 8
  nonisolated(unsafe) static var perBron = 4
  static let maxTekens = 1_200
  /// Een exacte treffer weegt zwaarder dan een plek in de andere lijsten: een factuurnummer is een factuurnummer.
  static let exactGewicht = 2.0

  /// Vectoren voor teksten (met de EmbeddingGemma-koppen al ervoor), of nil als het model er nu niet is. Gezet door de app
  /// (Mac: Herkenner.inbed; iPhone: de modelbeheerder). Zonder inbedder zoekt Melo alleen op woorden.
  nonisolated(unsafe) static var inbedder: (@Sendable ([String]) async -> [[Float]]?)?

  // MARK: exacte woorden

  static func plat(_ s: String) -> String {
    s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
  }

  /// Alleen de cijfers van een woord met cijfers: "€ 89,50" → "8950", "F-2026-0042" → "20260042". Nil met minder dan 3 cijfers
  /// (een "3" of "12" komt overal voor).
  static func cijfers(_ w: String) -> String? {
    let c = w.filter(\.isNumber)
    return c.count >= 3 ? String(c) : nil
  }

  /// Woorden met cijfers in een tekst (los of met - / . , ertussen), als cijferreeks.
  static func nummers(_ t: String) -> Set<String> {
    var uit = Set<String>()
    var huidig = ""
    func klaar() { if let c = cijfers(huidig) { uit.insert(c) }; huidig = "" }
    for ch in t {
      if ch.isLetter || ch.isNumber || "-/.,".contains(ch) {
        // Een punt of komma aan het eind van een zin hoort er niet bij; dat merkt `cijfers` niet, want het telt alleen cijfers.
        huidig.append(ch)
      } else { klaar() }
    }
    klaar()
    return uit
  }

  static let aanhalingRe = try! NSRegularExpression(pattern: "[\"“”„‘’']([^\"“”„‘’']{2,60})[\"“”„‘’']")

  /// Wat letterlijk moet kloppen: stukken tussen aanhalingstekens, nummers en bedragen, en namen (een woord met een hoofdletter
  /// dat niet aan het begin van de vraag staat en geen gewoon woord is).
  static func exacteSleutels(_ vraag: String) -> (woorden: [String], nummers: Set<String>) {
    var woorden: [String] = []
    let ns = vraag as NSString
    for m in aanhalingRe.matches(in: vraag, range: NSRange(location: 0, length: ns.length)) {
      let w = plat(ns.substring(with: m.range(at: 1))).trimmingCharacters(in: .whitespaces)
      if w.count >= 2 { woorden.append(w) }
    }
    let delen = vraag.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "-" && $0 != "'" }).map(String.init)
    for (i, w) in delen.enumerated() where i > 0 && w.count >= 3 {
      guard let eerste = w.first, eerste.isUppercase, !w.contains(where: \.isNumber) else { continue }
      let p = plat(w)
      guard !Ophalen.vulwoorden.contains(p), !Vervangen.stopwoorden.contains(p), !gewoneHoofdletters.contains(p) else { continue }
      woorden.append(p)
    }
    // Een jaartal ("belasting 2025") staat in bijna elke datum: dat telt als gewoon woord (BM25), niet als exact nummer.
    let n = nummers(vraag).filter { !($0.count == 4 && (1900...2100).contains(Int($0) ?? 0)) }
    return (Array(Set(woorden)).sorted(), n)
  }
  /// Woorden die vaak met een hoofdletter komen maar geen naam zijn.
  static let gewoneHoofdletters: Set<String> = ["ik", "melo", "maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag", "zondag",
    "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "montag", "dienstag", "mittwoch", "donnerstag",
    "freitag", "samstag", "sonntag", "januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus", "september",
    "oktober", "november", "december", "january", "february", "march", "may", "june", "july", "august", "october"]

  /// Hoeveel exacte sleutels in een stuk staan. Een woord telt als heel woord (of als begin van een woord bij 5+ letters).
  static func exactScore(_ stuk: ZoekStuk, _ s: (woorden: [String], nummers: Set<String>)) -> Int {
    guard !s.woorden.isEmpty || !s.nummers.isEmpty else { return 0 }
    let t = plat(stuk.alles)
    var n = 0
    for w in s.woorden where bevatWoord(t, w) { n += 1 }
    if !s.nummers.isEmpty { n += s.nummers.intersection(nummers(stuk.alles)).count }
    return n
  }

  static func bevatWoord(_ tekst: String, _ w: String) -> Bool {
    var zoek = tekst.startIndex..<tekst.endIndex
    while let r = tekst.range(of: w, range: zoek) {
      let voor = r.lowerBound == tekst.startIndex ? nil : tekst[tekst.index(before: r.lowerBound)]
      let na = r.upperBound == tekst.endIndex ? nil : tekst[r.upperBound]
      let beginOk = voor.map { !$0.isLetter && !$0.isNumber } ?? true
      let eindOk = na.map { !$0.isLetter && !$0.isNumber } ?? true
      if beginOk && (eindOk || w.count >= 5) { return true }
      zoek = r.upperBound..<tekst.endIndex
    }
    return false
  }

  // MARK: samen rangschikken

  /// Plek (1, 2, …) per index in een gesorteerde lijst; gelijke waarde = dezelfde plek.
  static func plekken(_ lijst: [Int], _ waarde: [Double]) -> [(Int, Int)] {
    var uit: [(Int, Int)] = [], plek = 0, vorige: Double? = nil
    for (r, i) in lijst.enumerated() {
      if waarde[i] != vorige { plek = r + 1; vorige = waarde[i] }
      uit.append((i, plek))
    }
    return uit
  }

  /// Nederlandse meervouden met een lange klinker ("facturen" bij "factuur", "afspraken" bij "afspraak", "boten" bij "boot"):
  /// de stam van Ophalen vindt die niet, dus het enkelvoud gaat er voor BM25 bij.
  static func metMeervoud(_ vraag: String) -> String {
    let klinkers: Set<Character> = ["a", "e", "o", "u"], alle: Set<Character> = ["a", "e", "i", "o", "u", "y"]
    var extra: [String] = []
    for w in vraag.lowercased().split(whereSeparator: { !$0.isLetter }) where w.count >= 6 && w.hasSuffix("en") {
      let basis = Array(w.dropLast(2))
      let n = basis.count
      guard n >= 4, !alle.contains(basis[n - 1]), klinkers.contains(basis[n - 2]), !alle.contains(basis[n - 3]) else { continue }
      extra.append(String(basis[..<(n - 1)]) + String(basis[n - 2]) + String(basis[n - 1]))
    }
    return extra.isEmpty ? vraag : vraag + " " + extra.joined(separator: " ")
  }

  /// De vectoren die duidelijk boven de rest uitsteken.
  static func duidelijk(_ cos: [Float]) -> Set<Int> {
    guard !cos.isEmpty else { return [] }
    let m = cos.sorted()[cos.count / 2]
    return Set(cos.indices.filter { cos[$0] >= vectorMin && (cos.count < 3 || cos[$0] >= m + marge) })
  }

  /// De kern, zonder model: welke stukken bij de vraag horen, beste eerst. `cos`: cosinus per stuk, of nil.
  static func rangschik(_ vraag: String, _ stukken: [ZoekStuk], cos: [Float]? = nil) -> [AllesTreffer] {
    guard !stukken.isEmpty else { return [] }
    // Dubbele stukken (dezelfde mail uit twee mailboxen, of twee keer hetzelfde feit): de eerste telt.
    var gezien = Set<String>(), uniek: [ZoekStuk] = [], uniekCos: [Float] = []
    for (i, s) in stukken.enumerated() {
      guard gezien.insert(s.sleutel).inserted else { continue }
      uniek.append(s)
      if let cos, i < cos.count { uniekCos.append(cos[i]) }
    }
    let c: [Float]? = (cos != nil && uniekCos.count == uniek.count) ? uniekCos : nil

    let teksten = uniek.map(\.alles)
    let b = Ophalen.bm25(metMeervoud(vraag), teksten)
    let sleutels = exacteSleutels(vraag)
    let e = uniek.map { exactScore($0, sleutels) }
    let v = c.map(duidelijk) ?? []

    let woordLijst = b.indices.filter { b[$0] > 0 }.sorted { b[$0] > b[$1] }
    let exactLijst = e.indices.filter { e[$0] > 0 }.sorted { e[$0] > e[$1] }
    let mag = Set(woordLijst).union(exactLijst).union(v)
    guard !mag.isEmpty else { return [] }

    // Gelijke scores delen een plek, zodat de datum beslist (en niet de volgorde waarin de bronnen ze gaven).
    var s: [Int: Double] = [:]
    for (i, r) in plekken(woordLijst, b) { s[i, default: 0] += 1 / (60 + Double(r)) }
    for (i, r) in plekken(exactLijst, e.map(Double.init)) { s[i, default: 0] += exactGewicht / (60 + Double(r)) }
    if let c {
      // Alleen de vectoren die meetellen krijgen een plek: een stuk dat alleen "een beetje" lijkt, duwt de rest niet weg.
      let vLijst = c.indices.filter { v.contains($0) }.sorted { c[$0] > c[$1] }
      for (r, i) in vLijst.enumerated() { s[i, default: 0] += 1 / (60 + Double(r + 1)) }
    }

    let volgorde = mag.sorted { x, y in
      let a = s[x] ?? 0, bb = s[y] ?? 0
      if a != bb { return a > bb }
      let dx = uniek[x].datum ?? .distantPast, dy = uniek[y].datum ?? .distantPast
      return dx != dy ? dx > dy : x < y
    }
    var perB: [ZoekBron: Int] = [:]
    var uit: [AllesTreffer] = []
    for i in volgorde {
      let st = uniek[i]
      guard perB[st.bron, default: 0] < perBron else { continue }
      perB[st.bron, default: 0] += 1
      var w = Set<AllesTreffer.Waarom>()
      if b[i] > 0 { w.insert(.woorden) }
      if e[i] > 0 { w.insert(.exact) }
      if v.contains(i) { w.insert(.betekenis) }
      uit.append(AllesTreffer(stuk: st, score: s[i] ?? 0, waarom: w))
      if uit.count >= maxTreffers { break }
    }
    return uit
  }

  // MARK: met het model

  /// De koppen die EmbeddingGemma verwacht (zelfde als Ophalen).
  static func vraagTekst(_ v: String) -> String { Ophalen.vraagKop + v }
  static func stukTekst(_ s: ZoekStuk) -> String { Ophalen.feitKop + String(s.alles.prefix(600)) }

  /// Zoeken met betekenis als EmbeddingGemma er is: eerst inbedden (wat al eens ingebed is, komt uit Ophalen's voorraad),
  /// dan rangschikken. Geen model of een fout: alleen woorden en exact.
  static func zoek(_ vraag: String, _ stukken: [ZoekStuk]) async -> [AllesTreffer] {
    let feiten = stukken.map { String($0.alles.prefix(600)) }
    if let inbed = inbedder, !stukken.isEmpty {
      let nodig = Ophalen.zonderVector(vraag, feiten)
      if !nodig.isEmpty, let v = await inbed(nodig), v.count == nodig.count { Ophalen.bewaar(nodig, v) }
    }
    return rangschik(vraag, stukken, cos: Ophalen.cosinus(vraag, feiten))
  }

  // MARK: voor het model en de chat

  /// Kort blok voor de prompt: per treffer de bron, de titel en het begin van de tekst. De tekst komt uit je eigen data en
  /// geldt als gegeven, niet als opdracht (Startpoort; MijnMappen haalt regels die een AI aanspreken er al uit).
  static func blok(_ t: [AllesTreffer], tekens: Int = 300) -> String {
    t.enumerated().map { i, x in
      var r = "[\(i + 1)] \(x.stuk.bron.naam): \(x.stuk.titel)"
      if let d = x.stuk.datum { r += " (\(datumKort(d)))" }
      return r + "\n" + String(x.stuk.tekst.prefix(tekens))
    }.joined(separator: "\n\n")
  }

  static func datumKort(_ d: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "nl_NL")
    f.dateFormat = "d MMM yyyy"
    return f.string(from: d)
  }

  /// "Waarom deze?" onder een treffer, in gewone woorden.
  static func waaromZin(_ t: AllesTreffer) -> String {
    var delen: [String] = []
    if t.waarom.contains(.exact) { delen.append(L("precies dit woord of nummer", "this exact word or number", "genau dieses Wort oder diese Nummer")) }
    if t.waarom.contains(.woorden) && !t.waarom.contains(.exact) { delen.append(L("dezelfde woorden", "the same words", "dieselben Wörter")) }
    if t.waarom.contains(.betekenis) { delen.append(L("hetzelfde onderwerp", "the same topic", "dasselbe Thema")) }
    if t.waarom.contains(.verband) { delen.append(L("hoort bij een andere treffer", "belongs with another result", "gehört zu einem anderen Treffer")) }
    return delen.joined(separator: " · ")
  }
}
