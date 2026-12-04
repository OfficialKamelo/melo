// Over jou: welke feiten bij een bericht horen (14 nov 2026, idee uit MemLite, MIT, opnieuw gebouwd). Twee lijsten:
// - BM25 op woordstammen (zoals SQLite FTS5 het doet, hier in het geheugen: Over jou heeft hooguit een paar honderd feiten),
// - EmbeddingGemma (cosinus), als die geladen is,
// samengevoegd met Reciprocal Rank Fusion (RRF, k = 60). Plus de vaste woordgroepen (eten ↔ diabetes) van Geheugen.
// Liever niets dan iets verkeerds (de maker van MemLite: valse treffers vergiftigen de context): een feit komt alleen mee
// met een gedeelde stam, een woordgroep, of een vector die duidelijk boven de rest van het profiel uitsteekt.
// Alleen Foundation: zelfde bestand in melo-ios (App/) en melo-mac. Getoetst met toets-ophalen.sh.
import Foundation

enum Ophalen {
  /// Een vector telt alleen als hij minstens dit haalt én `marge` boven de mediaan van alle feiten ligt (de basislijn van
  /// het model verschilt per bericht). Gemeten 14 nov met toets-ophalen-meting (zoekvraag-kop, zie OPHALEN.md): passende
  /// feiten 0,33-0,61, de rest meestal 0,15-0,45. 0,40 + 0,15: 46/61 gevonden en 15 vals, tegen 41/61 en 15 met alleen woorden.
  nonisolated(unsafe) static var vectorMin: Float = 0.40
  nonisolated(unsafe) static var marge: Float = 0.15
  /// Hooguit zoveel feiten per bericht.
  nonisolated(unsafe) static var maxFeiten = 6

  // MARK: woorden

  /// Woorden die tellen: geen lidwoorden en dergelijke, minstens 3 tekens (of met een cijfer), gestamd.
  static func termen(_ t: String) -> [String] {
    Vervangen.tekens(t).filter { !Vervangen.stopwoorden.contains($0) && !Vervangen.ontkenningen.contains($0) && !vulwoorden.contains($0) && ($0.count >= 3 || $0.contains(where: \.isNumber)) }.map(stam)
  }
  /// Een grove stam voor NL/EN/DE: het langste bekende achtervoegsel eraf, zolang er 4 letters overblijven.
  /// "nachtdiensten" → "nachtdienst", "kinderen" → "kind", "running" → "runn", "Kinder" → "kind".
  static func stam(_ w: String) -> String {
    for a in achtervoegsels where w.hasSuffix(a) && w.count - a.count >= 4 { return String(w.dropLast(a.count)) }
    return w
  }
  static let achtervoegsels = ["eren", "tjes", "ingen", "ungen", "ing", "ung", "jes", "tje", "en", "er", "es", "je", "s", "e", "n"]
  static let vulwoorden = Set<String>(["wat", "hoe", "waarom", "wanneer", "waar", "wie", "welke", "kun", "kan", "kunnen", "mag", "moet",
    "zou", "zal", "wil", "graag", "even", "nog", "ook", "maar", "dan", "als", "wel", "dit", "deze", "die", "iets", "voor", "naar",
    "what", "how", "why", "when", "where", "who", "which", "can", "could", "should", "will", "please", "some", "this", "these", "about",
    "was", "wie", "warum", "wann", "wo", "wer", "welche", "kann", "kannst", "soll", "bitte", "noch", "auch", "aber", "dann", "etwas",
    "vandaag", "morgen", "today", "tomorrow", "heute", "goed", "good", "gut", "leuk", "nice", "schön", "doen", "do", "machen", "tips"])

  /// Gelijk, of de een zit in de ander bij lange woorden ("dienst" in "nachtdienst").
  static func lijkt(_ a: String, _ b: String) -> Bool {
    a == b || (a.count >= 5 && b.count >= 5 && (a.contains(b) || b.contains(a)))
  }

  // MARK: BM25

  /// BM25-score van elk stuk voor de vraag (k1 1,2, b 0,75). 0 = geen gedeelde stam.
  static func bm25(_ vraag: String, _ stukken: [String], k1: Double = 1.2, b: Double = 0.75) -> [Double] {
    let q = Array(Set(termen(vraag)))
    let docs = stukken.map(termen)
    guard !q.isEmpty, !docs.isEmpty else { return docs.map { _ in 0 } }
    let n = Double(docs.count)
    let gem = max(1, Double(docs.map(\.count).reduce(0, +)) / n)
    let df = Dictionary(uniqueKeysWithValues: q.map { t in (t, Double(docs.filter { d in d.contains { lijkt($0, t) } }.count)) })
    return docs.map { d in
      q.reduce(0.0) { s, t in
        let tf = Double(d.filter { lijkt($0, t) }.count)
        guard tf > 0, let f = df[t] else { return s }
        let idf = log(1 + (n - f + 0.5) / (f + 0.5))
        let lengte: Double = 1 - b + b * Double(d.count) / gem
        let teller: Double = idf * tf * (k1 + 1)
        return s + teller / (tf + k1 * lengte)
      }
    }
  }

  // MARK: samenvoegen van lijsten

  /// Reciprocal Rank Fusion: elke lijst is een rangorde (beste eerst); score = Σ 1 / (k + rang).
  static func rrf(_ lijsten: [[Int]], k: Double = 60) -> [Int: Double] {
    var s: [Int: Double] = [:]
    for l in lijsten { for (r, i) in l.enumerated() { s[i, default: 0] += 1 / (k + Double(r + 1)) } }
    return s
  }

  /// De vectoren die duidelijk boven de rest uitsteken: >= vectorMin en >= mediaan + marge.
  static func duidelijk(_ cos: [Float]) -> Set<Int> {
    guard !cos.isEmpty else { return [] }
    let m = cos.sorted()[cos.count / 2]
    return Set(cos.indices.filter { cos[$0] >= vectorMin && cos[$0] >= m + marge })
  }

  /// Welke stukken bij de vraag horen, beste eerst, hooguit `maxFeiten`. `cos`: cosinus per stuk (EmbeddingGemma), of nil.
  /// `groep`: past via een vaste woordgroep. Leeg = niets meegeven.
  static func kies(_ vraag: String, _ stukken: [String], cos: [Float]? = nil, groep: (String) -> Bool = { _ in false }) -> [Int] {
    let b = bm25(vraag, stukken)
    let g = stukken.indices.filter { groep(stukken[$0]) }
    let v = cos.map(duidelijk) ?? []
    let mag = Set(b.indices.filter { b[$0] > 0 }).union(g).union(v)
    guard !mag.isEmpty else { return [] }
    var lijsten = [b.indices.filter { b[$0] > 0 }.sorted { b[$0] > b[$1] }, g]
    if let cos { lijsten.append(cos.indices.sorted { cos[$0] > cos[$1] }) }
    let s = rrf(lijsten)
    return mag.sorted { (s[$0] ?? 0) != (s[$1] ?? 0) ? (s[$0] ?? 0) > (s[$1] ?? 0) : $0 < $1 }.prefix(maxFeiten).map { $0 }
  }

  // MARK: vectoren, vooraf berekend

  /// De koppen die EmbeddingGemma verwacht voor een zoekvraag en een stuk tekst.
  static let vraagKop = "task: search result | query: ", feitKop = "title: none | text: "
  private static let slot = NSLock()
  nonisolated(unsafe) private static var vectoren: [String: [Float]] = [:]
  /// De teksten (met kop) die nog geen vector hebben. Het bericht wordt in een async stap ingebed (Geheugen.bereidVoor),
  /// zodat `achtergrond` zelf snel en synchroon blijft.
  static func zonderVector(_ vraag: String, _ feiten: [String]) -> [String] {
    let alle = [vraagKop + vraag] + feiten.map { feitKop + $0 }
    slot.lock(); defer { slot.unlock() }
    return alle.filter { vectoren[$0] == nil }
  }
  static func bewaar(_ teksten: [String], _ v: [[Float]]) {
    guard teksten.count == v.count else { return }
    slot.lock(); defer { slot.unlock() }
    if vectoren.count > 1000 { vectoren.removeAll() }
    for (t, x) in zip(teksten, v) where !x.isEmpty { vectoren[t] = x }
  }
  /// Cosinus van het bericht met elk feit, alleen als alles al ingebed is; anders nil (dan tellen alleen woorden en groepen).
  static func cosinus(_ vraag: String, _ feiten: [String]) -> [Float]? {
    slot.lock(); defer { slot.unlock() }
    guard !feiten.isEmpty, let q = vectoren[vraagKop + vraag] else { return nil }
    var uit: [Float] = []
    for f in feiten { guard let v = vectoren[feitKop + f] else { return nil }; uit.append(Vervangen.cosinus(q, v)) }
    return uit
  }

  // MARK: kortlevend

  /// Iets wat maar een tijdje geldt ("Ik ben zwanger", "Ik zit voorlopig thuis"). Zakt snel weg (Vervangen.rang).
  static let kortRe = try! NSRegularExpression(pattern: "(?<!\\p{L})(voorlopig|tijdelijk|sinds kort|dit jaar|dit seizoen|zwanger|examen|eindexamen|herstel|verbouw|verhuis|sollicit|for now|temporar|this year|this season|pregnant|exam|recover|renovat|moving house|job hunting|vorübergehend|zurzeit|vorerst|dieses jahr|schwanger|prüfung|genese|umbau|umzug|bewerb)", options: [.caseInsensitive])
  static func kortlevend(_ t: String) -> Bool { kortRe.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
}
