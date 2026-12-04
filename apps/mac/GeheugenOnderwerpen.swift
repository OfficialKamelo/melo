// Onderwerpen in een groep, voor de geheugenkaart (canvas v185, 1 dec 2026: "oke zet erop op mac en iphone").
// Melo deelt de dingen van één groep zelf in onderwerpen in, zonder model: een naam (Sanne, Kamelo, Figma), een familiewoord
// (Mama, Broer) of een woord dat in meerdere dingen terugkomt (Koffie, Huur). Hooguit 8 onderwerpen; de rest heet Overig.
// De belangrijkste kiest top(). Alleen Foundation: dezelfde code op de Mac, de iPhone en in de toets.
//
// Contract:
// - maak(_ feiten:, max: 8, minstens: 2): onderwerpen voor deze dingen. Elk ding komt in precies één onderwerp. Een onderwerp
//   heeft een naam en minstens `minstens` dingen, behalve Overig. Kandidaten per ding: namen (een woord van minstens 3 letters met
//   een hoofdletter dat niet het eerste woord van de zin is, geen weekdag, maand of stopwoord; komt hetzelfde woord vaker voor,
//   dan telt de beste soort), familiewoorden (mama, papa, moeder, vader, broer, zus, oma,
//   opa, nichtje, neefje, tante, oom, partner, vriendin, vriend; en mom, dad, mother, father, brother, sister) en gewone
//   woorden van minstens 4 letters die geen stopwoord zijn. Melo kiest steeds de kandidaat die de meeste nog niet ingedeelde
//   dingen dekt (bij gelijk: naam vóór familiewoord vóór gewoon woord, dan alfabetisch). Wat overblijft gaat naar Overig
//   (alleen als er iets overblijft), en Overig staat altijd als laatste. De naam begint met een hoofdletter.
//   Hoofdletters en accenten tellen niet bij het vergelijken. De naam is altijd: eerste letter hoofdletter, de rest klein ("Ahmed",
//   ook uit "AHMED"), en bij dezelfde invoer altijd dezelfde. De ids staan in de volgorde van de invoer (sorteren doet top).
// - belang(_ feit:, nu:): hoe belangrijk een ding is: "zelf" telt 3, "gesprek" 1, "overnemen" 0, plus 2 als het in de laatste
//   7 dagen is geleerd en 1 als in de laatste 30 dagen.
// - top(_ feiten:, n: 6, nu:): de n belangrijkste, bij gelijk belang de nieuwste eerst, en bij gelijke datum op tekst.
// - tal(_ n): een aantal met een punt per duizend: 1240 → "1.240", 5012 → "5.012", 999 → "999".
import Foundation

enum GeheugenOnderwerpen {
  struct Ding: Equatable, Sendable { let id: UUID; let tekst: String; let datum: Date; let bron: Bron }
  struct Onderwerp: Equatable, Sendable { let naam: String; let ids: [UUID]; var overig: Bool = false }

  static let familie: Set<String> = ["mama", "papa", "moeder", "vader", "broer", "zus", "oma", "opa", "nichtje", "neefje", "tante", "oom",
                                     "partner", "vriendin", "vriend", "mom", "dad", "mother", "father", "brother", "sister"]
  static let stop: Set<String> = ["heeft", "hebben", "wordt", "worden", "houdt", "graag", "niet", "maar", "voor", "naar", "over", "zijn", "deze",
                                  "die", "dat", "een", "het", "van", "met", "jouw", "jij", "wil", "wilt", "liever", "liefst", "altijd", "nooit",
                                  "elke", "iedere", "eerst", "meteen", "goed", "veel", "weinig", "meer", "minder", "ook", "nog", "werkt", "woont",
                                  "gebruikt", "staat", "komt", "gaat", "maakt", "doet", "zegt", "vindt", "wel", "geen", "keer", "per", "uur",
                                  "with", "from", "have", "likes", "your", "about", "when", "always", "never", "uses", "works", "lives",
                                  "maand", "week", "dagen", "jaar"]
  private static let tijdwoorden: Set<String> = ["maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag", "zondag",
                                                 "januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus", "september", "oktober",
                                                 "november", "december", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
                                                 "january", "february", "march", "may", "june", "july", "august", "october"]

  private static func vouw(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }

  /// (sleutel, soort: 0 = naam, 1 = familie, 2 = woord, weergave)
  static func kandidaten(_ tekst: String) -> [(String, Int, String)] {
    let woorden = tekst.split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "'" || $0 == "’") }).map(String.init)
    // Per woord de beste soort over de hele zin (toets-geheugenonderwerpen: "lisa en LISA" moest een naam zijn).
    var beste: [String: (soort: Int, naam: String, plek: Int)] = [:]
    for (i, w0) in woorden.enumerated() {
      let w = w0.trimmingCharacters(in: CharacterSet(charactersIn: "'’"))
      let k = vouw(w)
      guard !k.isEmpty, !w.allSatisfy(\.isNumber), !tijdwoorden.contains(k) else { continue }
      let soort: Int, naam: String
      if i > 0, w.first?.isUppercase == true, w.count >= 3, !stop.contains(k) {
        soort = 0; naam = w.prefix(1).uppercased() + w.dropFirst().lowercased()
      } else if familie.contains(k) {
        soort = 1; naam = w.prefix(1).uppercased() + w.dropFirst().lowercased()
      } else if w.count >= 4, !stop.contains(k) {
        soort = 2; naam = w.prefix(1).uppercased() + w.dropFirst().lowercased()
      } else { continue }
      if let b = beste[k], b.soort <= soort { continue }
      beste[k] = (soort, naam, beste[k]?.plek ?? i)
    }
    return beste.sorted { $0.value.plek < $1.value.plek }.map { ($0.key, $0.value.soort, $0.value.naam) }
  }

  static func maak(_ feiten: [Ding], max: Int = 8, minstens: Int = 2) -> [Onderwerp] {
    guard !feiten.isEmpty else { return [] }
    let kand = feiten.map { kandidaten($0.tekst) }
    var over = Set(feiten.indices)
    var onderwerpen: [Onderwerp] = []
    while onderwerpen.count < max, !over.isEmpty {
      // Tel per kandidaat hoeveel nog niet ingedeelde dingen hij dekt.
      var tel: [String: (n: Int, soort: Int, naam: String)] = [:]
      // In vaste volgorde, zodat de naam bij dezelfde invoer altijd dezelfde is (toets: "AHMED" of "Ahmed").
      for i in over.sorted() { for (k, s, w) in kand[i] {
        let oud = tel[k]
        let beter = oud.map { s < $0.soort } ?? true
        tel[k] = (n: (oud?.n ?? 0) + 1, soort: min(oud?.soort ?? s, s), naam: beter ? w : oud!.naam)
      } }
      guard let beste = tel.filter({ $0.value.n >= minstens }).min(by: { a, b in
        a.value.n != b.value.n ? a.value.n > b.value.n : a.value.soort != b.value.soort ? a.value.soort < b.value.soort : a.key < b.key
      }) else { break }
      let leden = over.filter { kand[$0].contains { $0.0 == beste.key } }.sorted()
      over.subtract(leden)
      let naam = beste.value.naam.prefix(1).uppercased() + beste.value.naam.dropFirst()
      onderwerpen.append(Onderwerp(naam: naam, ids: leden.map { feiten[$0].id }))
    }
    if !over.isEmpty {
      onderwerpen.append(Onderwerp(naam: L("Overig", "Other"), ids: over.sorted().map { feiten[$0].id }, overig: true))
    }
    return onderwerpen
  }

  static func belang(_ f: Ding, nu: Date = Date()) -> Int {
    let b = f.bron == .zelf ? 3 : f.bron == .gesprek ? 1 : 0
    let oud = nu.timeIntervalSince(f.datum)
    return b + (oud <= 7 * 86400 ? 2 : oud <= 30 * 86400 ? 1 : 0)
  }

  static func top(_ feiten: [Ding], n: Int = 6, nu: Date = Date()) -> [Ding] {
    Array(feiten.sorted { a, b in
      let x = belang(a, nu: nu), y = belang(b, nu: nu)
      return x != y ? x > y : a.datum != b.datum ? a.datum > b.datum : a.tekst < b.tekst
    }.prefix(max(0, n)))
  }

  static func tal(_ n: Int) -> String {
    let s = String(n.magnitude)   // ook Int.min
    var uit = ""
    for (i, c) in s.reversed().enumerated() { if i > 0 && i % 3 == 0 { uit.append(".") }; uit.append(c) }
    return (n < 0 ? "-" : "") + String(uit.reversed())
  }
}
