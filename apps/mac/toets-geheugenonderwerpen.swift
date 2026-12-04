// Toets GeheugenOnderwerpen (1 dec 2026): onderwerpen in een groep van het Geheugen (GeheugenOnderwerpen.swift), los van het scherm.
// Geschreven door een aparte agent (docs/testen/TOETS-EERST.md), zonder de app-code aan te passen. Toetst het contract
// bovenaan GeheugenOnderwerpen.swift.
// - maak: elk ding precies één keer, minstens, max + Overig, Overig laatst en alleen als er iets overblijft, voorrang
//   naam > familie > woord, eerste woord van de zin is geen naam, naam minstens 3 letters en geen stopwoord, beste soort
//   telt ("lisa en LISA" is een naam), weekdagen/maanden tellen niet, hoofdletters/accenten, naam als "Ahmed" (ook uit "AHMED")
//   en bij dezelfde invoer dezelfde, ids in de volgorde van de invoer, lege invoer, een voorbeeldset.
//   Contract bijgewerkt op 1 dec 2026 na de eerste ronde van deze toets.
// - belang en top: punten per bron en leeftijd, gelijk belang → nieuwste, gelijke datum → tekst, n = 0, n te groot.
// - tal: 0, 999, 1000, 1240, 5012, 1234567, negatief, Int.min en Int.max.
// - Willekeurige invoer (vast zaad, ZAAD=… voor een ander): 5000 dingen in één keer (tijd gemeten, faalt boven 2 s) en
//   veel kleine sets naast een eigen uitwerking van het contract (los van de code geschreven).
// Compileren: toets-geheugenonderwerpen.sh (GeheugenOnderwerpen.swift + een stub voor Bron en L).
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }
func gelijk<T: Equatable>(_ a: T, _ b: T, _ naam: String) { check(a == b, "\(naam): kreeg \(a), verwacht \(b)") }

/// SplitMix64: vaste reeks per zaad, zodat een fout altijd terugkomt.
struct Zaadreeks { var s: UInt64
  mutating func volgende() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
  mutating func tot(_ n: Int) -> Int { n <= 0 ? 0 : Int(volgende() % UInt64(n)) }
  mutating func kies<T>(_ a: [T]) -> T { a[tot(a.count)] }
  mutating func kans(_ p: Int) -> Bool { tot(100) < p }
}

typealias O = GeheugenOnderwerpen
let nu = Date(timeIntervalSince1970: 1_796_000_000)
let dag: TimeInterval = 86400

func ding(_ t: String, _ bron: Bron = .gesprek, oud: TimeInterval = 100 * 86400) -> O.Ding {
  O.Ding(id: UUID(), tekst: t, datum: nu.addingTimeInterval(-oud), bron: bron)
}
func vouw(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }

/// Kort beeld van de uitkomst: [naam: posities in de invoer], Overig als "Overig*".
func beeld(_ uit: [O.Onderwerp], _ in_: [O.Ding]) -> [String] {
  uit.map { o in
    let p = o.ids.compactMap { id in in_.firstIndex { $0.id == id } }.sorted().map(String.init).joined(separator: ",")
    return "\(o.naam)\(o.overig ? "*" : ""):\(p)"
  }
}

/// De vaste eisen die voor elke uitkomst van maak gelden.
func vasteEisen(_ uit: [O.Onderwerp], _ in_: [O.Ding], max: Int, minstens: Int, _ naam: String) {
  let alle = uit.flatMap(\.ids)
  check(alle.count == in_.count && Set(alle) == Set(in_.map(\.id)), "\(naam): niet elk ding precies één keer (\(alle.count) van \(in_.count), \(Set(alle).count) uniek)")
  let gewoon = uit.filter { !$0.overig }
  check(gewoon.count <= max, "\(naam): \(gewoon.count) onderwerpen, max \(max)")
  check(uit.filter(\.overig).count <= 1, "\(naam): meer dan één Overig")
  if let i = uit.firstIndex(where: \.overig) {
    check(i == uit.count - 1, "\(naam): Overig staat niet als laatste")
    check(!uit[i].ids.isEmpty, "\(naam): lege Overig")
    gelijk(uit[i].naam, "Overig", "\(naam): naam van Overig")
  }
  for o in gewoon {
    check(o.ids.count >= minstens, "\(naam): onderwerp \(o.naam) heeft \(o.ids.count) < \(minstens)")
    check(o.naam.first?.isUppercase == true, "\(naam): naam \(o.naam.debugDescription) begint niet met een hoofdletter")
    check(o.naam != "Overig", "\(naam): gewoon onderwerp heet Overig")
    check(o.naam == o.naam.prefix(1).uppercased() + o.naam.dropFirst().lowercased(), "\(naam): naam \(o.naam.debugDescription) is niet Hoofdletter + klein")
  }
  for o in uit {
    let plek = o.ids.compactMap { id in in_.firstIndex { $0.id == id } }
    check(plek == plek.sorted(), "\(naam): ids van \(o.naam) niet in de volgorde van de invoer")
  }
}

// MARK: maak

func maakToetsen() {
  gelijk(O.maak([]), [], "lege invoer")
  gelijk(O.maak([], max: 0, minstens: 0), [], "lege invoer, max 0")

  // Voorbeeldset uit de opdracht. Volgens het contract:
  // Sanne: naam in 2 en 3, in 1 eerste woord (geen naam, wel gewoon woord van 5 letters) → dekt 1, 2, 3.
  // Daarna Kamelo (naam, 6 en 7) en Mama (familie, 4 en 5): allebei 2, naam gaat voor familie. Niets over → geen Overig.
  let v = ["Sanne is een vriendin.", "Etentje met Sanne zaterdag.", "Je ziet Sanne graag.", "Mama is jarig op 3 mei.",
           "Bel mama zondag.", "Je bouwt Kamelo.", "Lancering van Kamelo op 12 januari."].map { ding($0) }
  let uv = O.maak(v)
  gelijk(beeld(uv, v), ["Sanne:0,1,2", "Kamelo:5,6", "Mama:3,4"], "voorbeeldset")
  vasteEisen(uv, v, max: 8, minstens: 2, "voorbeeldset")

  // Eerste woord van de zin is geen naam. "Sanne fietst" twee keer: allebei gewone woorden (2-2), alfabetisch: Fietst.
  let a = [ding("Sanne fietst."), ding("Sanne fietst.")]
  gelijk(O.maak(a).map(\.naam), ["Fietst"], "Sanne vooraan is geen naam")
  // "Je ziet Sanne fietsen" twee keer: Sanne is een naam en gaat voor fietsen en ziet.
  let b = [ding("Je ziet Sanne fietsen."), ding("Je ziet Sanne fietsen.")]
  gelijk(O.maak(b).map(\.naam), ["Sanne"], "Sanne midden in de zin is een naam")
  // Een korte naam vooraan (3 letters) is geen naam en geen woord: alles naar Overig.
  let c = [ding("Bob is er."), ding("Bob is er.")]
  gelijk(beeld(O.maak(c), c), ["Overig*:0,1"], "Bob vooraan telt niet")
  let c2 = [ding("Je ziet Bob."), ding("Bel Bob.")]
  gelijk(beeld(O.maak(c2), c2), ["Bob:0,1"], "Bob midden in de zin is een naam")

  // Voorrang bij gelijk aantal: naam vóór familie vóór woord, dan alfabetisch.
  let d = [ding("Je ziet Zora en mama, koffie."), ding("Je ziet Zora en mama, koffie.")]
  gelijk(O.maak(d).map(\.naam), ["Zora"], "naam gaat voor familie en woord (ook al is Zora alfabetisch laatst)")
  let e = [ding("Bel zus over koffie."), ding("Bel zus over koffie.")]
  gelijk(O.maak(e).map(\.naam), ["Zus"], "familie gaat voor woord")
  let f = [ding("Bel koffie bakker."), ding("Bel koffie bakker.")]
  gelijk(O.maak(f).map(\.naam), ["Bakker"], "twee woorden: alfabetisch")
  let g = [ding("Je ziet Zora en Anna."), ding("Je ziet Zora en Anna.")]
  gelijk(O.maak(g).map(\.naam), ["Anna"], "twee namen: alfabetisch")
  // Meer dingen wint van voorrang: koffie in 3, Sanne in 2.
  let h = [ding("Koffie met Sanne."), ding("Koffie met Sanne."), ding("Zwarte koffie.")]
  gelijk(beeld(O.maak(h), h), ["Koffie:0,1,2"], "het meeste dekken wint van naam")
  // Een ding dat al in een onderwerp zit telt niet meer mee voor het volgende.
  let k = [ding("Koffie met Sanne."), ding("Koffie drinken."), ding("Koffie halen."), ding("Bel Sanne."), ding("Thee drinken.")]
  gelijk(beeld(O.maak(k), k), ["Koffie:0,1,2", "Overig*:3,4"], "Sanne dekt nog maar 1 ding na Koffie: naar Overig")

  // Familiewoorden, ook Engels en vooraan in de zin.
  for w in ["mama", "papa", "moeder", "vader", "broer", "zus", "oma", "opa", "nichtje", "neefje", "tante", "oom", "partner",
            "vriendin", "vriend", "mom", "dad", "mother", "father", "brother", "sister"] {
    let x = [ding("\(w.prefix(1).uppercased() + w.dropFirst()) is er."), ding("Bel \(w) op.")]
    gelijk(beeld(O.maak(x), x), ["\(w.prefix(1).uppercased() + w.dropFirst()):0,1"], "familiewoord \(w)")
  }

  // Weekdagen en maanden zijn geen naam en geen woord, met en zonder hoofdletter, ook vooraan.
  for t in ["maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag", "zondag", "januari", "februari", "maart",
            "april", "mei", "juni", "juli", "augustus", "september", "oktober", "november", "december", "monday", "tuesday",
            "wednesday", "thursday", "friday", "saturday", "sunday", "january", "february", "march", "may", "june", "july",
            "august", "october"] {
    let hoofd = t.prefix(1).uppercased() + t.dropFirst()
    let x = [ding("Op \(hoofd) ja."), ding("op \(t) ja."), ding("\(hoofd) ja."), ding("Op \(t.uppercased()) ja.")]
    gelijk(beeld(O.maak(x), x), ["Overig*:0,1,2,3"], "tijdwoord \(t)")
  }

  // Getallen zijn geen woord en geen naam.
  let gt = [ding("Op 2026 en 12345 ja."), ding("Op 2026 en 12345 ja.")]
  gelijk(beeld(O.maak(gt), gt), ["Overig*:0,1"], "getallen tellen niet")

  // Stopwoorden (vier letters of meer) tellen niet.
  let st = [ding("Je wilt altijd graag meer."), ding("Je wilt altijd graag meer.")]
  gelijk(beeld(O.maak(st), st), ["Overig*:0,1"], "stopwoorden tellen niet")
  // Woorden van drie letters tellen niet.
  let kort = [ding("Je eet kip."), ding("Je eet kip.")]
  gelijk(beeld(O.maak(kort), kort), ["Overig*:0,1"], "woorden van drie letters tellen niet")

  // Hoofdletters en accenten tellen niet.
  let ha = [ding("Je drinkt koffie."), ding("KOFFIE om acht."), ding("Een kóffie graag."), ding("Koffíe!")]
  let uha = O.maak(ha)
  gelijk(uha.count, 1, "koffie in vier schrijfwijzen: één onderwerp")
  gelijk(uha.first?.naam, "Koffie", "koffie in vier schrijfwijzen: naam")
  check(uha.first?.naam.first?.isUppercase == true, "koffie: naam begint met een hoofdletter")
  vasteEisen(uha, ha, max: 8, minstens: 2, "koffie")
  let re = [ding("Je ziet Renée."), ding("Bel RENEE."), ding("Met renee eten.")]
  let ure = O.maak(re)
  gelijk(ure.count, 1, "Renée/RENEE/renee: één onderwerp")
  gelijk(ure.first?.ids.count, 3, "Renée/RENEE/renee: alle drie")

  // Naam: minstens 3 letters en geen stopwoord, ook met hoofdletters midden in de zin.
  let sw = [ding("Je wilt ALTIJD Graag NOOIT."), ding("Je wilt ALTIJD Graag NOOIT.")]
  gelijk(beeld(O.maak(sw), sw), ["Overig*:0,1"], "stopwoord met hoofdletter is geen naam")
  let tw = [ding("Bel Om ja."), ding("Zie Op ja.")]
  gelijk(beeld(O.maak(tw), tw), ["Overig*:0,1"], "Om en Op (2 letters) zijn geen naam")
  let om = [ding("Bel OM ja."), ding("Zie Om ja.")]
  gelijk(beeld(O.maak(om), om), ["Overig*:0,1"], "OM en Om zijn geen naam")
  // Hetzelfde woord vaker in een ding: de beste soort telt.
  let li = [ding("Bel lisa, LISA, appel."), ding("Bel lisa, LISA, appel.")]
  gelijk(O.maak(li).map(\.naam), ["Lisa"], "lisa en LISA: naam gaat voor het woord appel")
  let li2 = [ding("Lisa belt, appel en Lisa."), ding("Lisa belt, appel en Lisa.")]
  gelijk(O.maak(li2).map(\.naam), ["Lisa"], "Lisa vooraan en later weer: naam")
  let ma = [ding("Mama zegt MAMA, appel."), ding("Mama zegt MAMA, appel.")]
  gelijk(O.maak(ma).map(\.naam), ["Mama"], "Mama vooraan (familie) en later als naam")
  // Naam: hoofdletter + klein, ook uit hoofdletters; zelfde invoer, zelfde naam.
  let ah = [ding("Je ziet AHMED."), ding("Bel Ahmed."), ding("Met ahmed eten.")]
  gelijk(O.maak(ah).map(\.naam), ["Ahmed"], "AHMED/Ahmed/ahmed: naam Ahmed")
  let ah2 = [ding("Je ziet AHMED."), ding("Bel AHMED.")]
  gelijk(O.maak(ah2).map(\.naam), ["Ahmed"], "alleen AHMED: naam Ahmed")
  let fi = [ding("Bel FIGMA."), ding("Open Figma."), ding("Je ziet FiGmA.")]
  for j in 0..<20 { gelijk(O.maak(fi).map(\.naam), ["Figma"], "FIGMA/Figma/FiGmA: altijd Figma (\(j))") }
  // Ids in de volgorde van de invoer, ook als het belang anders is.
  let vo = [ding("Huur oud.", .overnemen, oud: 200 * dag), ding("Huur nieuw.", .zelf, oud: 0), ding("Huur midden.", .gesprek, oud: 10 * dag)]
  gelijk(O.maak(vo).first?.ids, vo.map(\.id), "ids in de volgorde van de invoer")

  // Minstens: niemand onder de grens; met minstens 3 gaat een paar naar Overig.
  let m = [ding("Koffie drinken."), ding("Koffie halen."), ding("Koffie zetten."), ding("Huur betalen."), ding("Huur omhoog.")]
  gelijk(beeld(O.maak(m), m), ["Koffie:0,1,2", "Huur:3,4"], "minstens 2")
  gelijk(beeld(O.maak(m, minstens: 3), m), ["Koffie:0,1,2", "Overig*:3,4"], "minstens 3")
  gelijk(beeld(O.maak(m, minstens: 4), m), ["Overig*:0,1,2,3,4"], "minstens 4: alles Overig")

  // Overig alleen als er iets overblijft.
  check(!O.maak(m).contains(where: \.overig), "geen Overig als alles is ingedeeld")
  let een = [ding("Koffie drinken.")]
  gelijk(beeld(O.maak(een), een), ["Overig*:0"], "één ding: alleen Overig")

  // Hooguit max onderwerpen plus Overig: 12 namen elk twee keer.
  let namen = ["Anna", "Bram", "Cas", "Dirk", "Eva", "Fien", "Gijs", "Hugo", "Iris", "Joost", "Kees", "Lotte"]
  let veel = namen.flatMap { n in [ding("Met \(n)."), ding("Bel \(n) op.")] }
  let uveel = O.maak(veel)
  vasteEisen(uveel, veel, max: 8, minstens: 2, "12 namen")
  gelijk(uveel.map(\.naam), Array(namen.prefix(8)) + ["Overig"], "12 namen: de eerste 8 alfabetisch, dan Overig")
  gelijk(uveel.last?.ids.count, 8, "12 namen: 8 dingen in Overig")
  let u3 = O.maak(veel, max: 3)
  vasteEisen(u3, veel, max: 3, minstens: 2, "12 namen, max 3")
  gelijk(u3.map(\.naam), ["Anna", "Bram", "Cas", "Overig"], "12 namen, max 3")
  let u0 = O.maak(veel, max: 0)
  gelijk(u0.map(\.naam), ["Overig"], "max 0: alles Overig")
  vasteEisen(u0, veel, max: 0, minstens: 2, "max 0")

  // Dubbele tekst: twee dingen met dezelfde tekst zijn twee dingen.
  let dub = [ding("Huur betalen."), ding("Huur betalen.")]
  gelijk(O.maak(dub).first?.ids.count, 2, "dubbele tekst: twee dingen")
}

// MARK: belang en top

func belangToetsen() {
  gelijk(O.belang(ding("x", .zelf, oud: 100 * dag), nu: nu), 3, "zelf, oud")
  gelijk(O.belang(ding("x", .gesprek, oud: 100 * dag), nu: nu), 1, "gesprek, oud")
  gelijk(O.belang(ding("x", .overnemen, oud: 100 * dag), nu: nu), 0, "overnemen, oud")
  gelijk(O.belang(ding("x", .zelf, oud: 1 * dag), nu: nu), 5, "zelf, gisteren")
  gelijk(O.belang(ding("x", .gesprek, oud: 3 * dag), nu: nu), 3, "gesprek, 3 dagen")
  gelijk(O.belang(ding("x", .overnemen, oud: 0), nu: nu), 2, "overnemen, net")
  gelijk(O.belang(ding("x", .zelf, oud: 10 * dag), nu: nu), 4, "zelf, 10 dagen")
  gelijk(O.belang(ding("x", .gesprek, oud: 20 * dag), nu: nu), 2, "gesprek, 20 dagen")
  gelijk(O.belang(ding("x", .overnemen, oud: 29 * dag), nu: nu), 1, "overnemen, 29 dagen")
  gelijk(O.belang(ding("x", .gesprek, oud: 31 * dag), nu: nu), 1, "gesprek, 31 dagen")
  gelijk(O.belang(ding("x", .zelf, oud: 6.9 * dag), nu: nu), 5, "zelf, 6,9 dagen")
  gelijk(O.belang(ding("x", .zelf, oud: 7.1 * dag), nu: nu), 4, "zelf, 7,1 dagen")
  gelijk(O.belang(ding("x", .zelf, oud: 29.9 * dag), nu: nu), 4, "zelf, 29,9 dagen")
  gelijk(O.belang(ding("x", .zelf, oud: 30.1 * dag), nu: nu), 3, "zelf, 30,1 dagen")
  // Grens precies op 7 en 30 dagen: contract zegt "in de laatste 7/30 dagen"; we melden het, niet hard.
  let op7 = O.belang(ding("x", .zelf, oud: 7 * dag), nu: nu), op30 = O.belang(ding("x", .zelf, oud: 30 * dag), nu: nu)
  print("  (info) precies 7 dagen → \(op7), precies 30 dagen → \(op30)")
  // De standaard voor nu is nu.
  gelijk(O.belang(O.Ding(id: UUID(), tekst: "x", datum: Date(), bron: .zelf)), 5, "nu standaard: zelf, net")
}

func topToetsen() {
  let a = ding("a zelf oud", .zelf, oud: 100 * dag)        // 3
  let b = ding("b gesprek net", .gesprek, oud: 1 * dag)    // 3, nieuwer dan a
  let c = ding("c zelf net", .zelf, oud: 2 * dag)          // 5
  let d = ding("d overnemen oud", .overnemen, oud: 50 * dag) // 0
  let e = ding("e gesprek 10 d", .gesprek, oud: 10 * dag)  // 2
  let alles = [d, a, e, b, c]
  gelijk(O.top(alles, nu: nu).map(\.tekst), [c, b, a, e, d].map(\.tekst), "top: belang, gelijk belang → nieuwste")
  gelijk(O.top(alles, n: 2, nu: nu).map(\.tekst), [c, b].map(\.tekst), "top n 2")
  gelijk(O.top(alles, n: 0, nu: nu), [], "top n 0")
  gelijk(O.top(alles, n: -3, nu: nu), [], "top n negatief")
  gelijk(O.top(alles, n: 99, nu: nu).count, 5, "top n groter dan de lijst")
  gelijk(O.top([], nu: nu), [], "top van niets")
  // Standaard n = 6.
  let tien = (0..<10).map { ding("t\($0)", .gesprek, oud: Double($0) * dag) }
  gelijk(O.top(tien, nu: nu).map(\.tekst), (0..<6).map { "t\($0)" }, "top standaard 6, nieuwste eerst")
  // Gelijke datum en belang → op tekst.
  let zelfde = nu.addingTimeInterval(-3 * dag)
  let p = ["peer", "appel", "Zebra", "banaan"].map { O.Ding(id: UUID(), tekst: $0, datum: zelfde, bron: .zelf) }
  let tp = O.top(p, nu: nu).map(\.tekst)
  gelijk(tp, ["Zebra", "appel", "banaan", "peer"].sorted(), "gelijke datum → tekst")
  print("  (info) gelijke datum, volgorde op tekst: \(tp)")
  // Invoer in elke volgorde geeft dezelfde top.
  var r = Zaadreeks(s: 7)
  for i in 0..<50 {
    var x = alles + p; for j in stride(from: x.count - 1, to: 0, by: -1) { x.swapAt(j, r.tot(j + 1)) }
    gelijk(O.top(x, n: 9, nu: nu).map(\.id), O.top(alles + p, n: 9, nu: nu).map(\.id), "top hangt niet af van de volgorde (\(i))")
  }
  // top bewaart de dingen zelf.
  check(O.top(alles, nu: nu).allSatisfy(alles.contains), "top geeft alleen dingen uit de invoer")
}

// MARK: tal

func talToetsen() {
  let tal: [(Int, String)] = [(0, "0"), (7, "7"), (999, "999"), (1000, "1.000"), (1240, "1.240"), (5012, "5.012"),
                              (99999, "99.999"), (100000, "100.000"), (1234567, "1.234.567"), (1_000_000_000, "1.000.000.000"),
                              (-1, "-1"), (-999, "-999"), (-1000, "-1.000"), (-1234567, "-1.234.567"),
                              (Int.max, "9.223.372.036.854.775.807"), (Int.min, "-9.223.372.036.854.775.808"), (Int.min + 1, "-9.223.372.036.854.775.807")]
  for (n, s) in tal { gelijk(O.tal(n), s, "tal(\(n))") }
}

// MARK: willekeurig

let tijdwoorden: Set<String> = ["maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag", "zondag", "januari", "februari",
                               "maart", "april", "mei", "juni", "juli", "augustus", "september", "oktober", "november", "december",
                               "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "january", "february",
                               "march", "may", "june", "july", "august", "october"]

/// Eigen uitwerking van het contract (los van de code): kandidaten per ding als sleutel → beste soort.
func contractKandidaten(_ tekst: String) -> [String: Int] {
  let woorden = tekst.split(whereSeparator: { !($0.isLetter || $0.isNumber) }).map(String.init)
  var uit: [String: Int] = [:]
  for (i, w) in woorden.enumerated() {
    let k = vouw(w), getal = w.allSatisfy(\.isNumber)
    var s: [Int] = []
    if i > 0, w.first?.isUppercase == true, !tijdwoorden.contains(k), !getal, w.count >= 3, !O.stop.contains(k) { s.append(0) }
    if O.familie.contains(k) { s.append(1) }
    if w.count >= 4, !O.stop.contains(k), !tijdwoorden.contains(k), !getal { s.append(2) }
    if let m = s.min() { uit[k] = min(uit[k] ?? m, m) }
  }
  return uit
}
func contractMaak(_ in_: [O.Ding], max: Int, minstens: Int) -> [String] {
  let kand = in_.map { contractKandidaten($0.tekst) }
  var over = Set(in_.indices), uit: [String] = []
  while uit.count < max, !over.isEmpty {
    var tel: [String: (n: Int, s: Int)] = [:]
    for i in over { for (k, s) in kand[i] { let o = tel[k]; tel[k] = ((o?.n ?? 0) + 1, Swift.min(o?.s ?? s, s)) } }
    guard let b = tel.filter({ $0.value.n >= minstens }).min(by: { x, y in
      x.value.n != y.value.n ? x.value.n > y.value.n : x.value.s != y.value.s ? x.value.s < y.value.s : x.key < y.key }) else { break }
    let leden = over.filter { kand[$0][b.key] != nil }.sorted()
    over.subtract(leden)
    uit.append("\(b.key):" + leden.map(String.init).joined(separator: ","))
  }
  if !over.isEmpty { uit.append("Overig*:" + over.sorted().map(String.init).joined(separator: ",")) }
  return uit
}
func codeBeeld(_ uit: [O.Onderwerp], _ in_: [O.Ding]) -> [String] {
  beeld(uit, in_).map { s in s.hasPrefix("Overig*:") ? s : vouw(String(s.prefix { $0 != ":" })) + s.drop { $0 != ":" } }
}

func willekeurigToetsen() {
  let zaad = UInt64(ProcessInfo.processInfo.environment["ZAAD"] ?? "") ?? 20261201
  print("zaad: \(zaad)")
  var r = Zaadreeks(s: zaad)
  let namen = ["Sanne", "Joost", "Kamelo", "Figma", "Renée", "Daan", "Zoë", "Anouk", "Bram", "Lisa", "Ahmed", "Noor"]
  let fam = ["mama", "papa", "broer", "zus", "oma", "tante", "vriendin", "sister", "dad"]
  let gewoon = ["koffie", "huur", "fiets", "tennis", "bakker", "trein", "pizza", "school", "verjaardag", "tandarts", "sushi",
                "gitaar", "vakantie", "project", "keuken", "hardlopen", "café", "boeken", "lezen", "auto"]
  let vul = ["je", "de", "op", "is", "en", "met", "bij", "om", "naar", "graag", "altijd", "heeft", "een", "het", "wil"]
  let tijd = ["maandag", "zaterdag", "mei", "januari", "friday", "march", "december"]
  func woord() -> String {
    switch r.tot(10) {
    case 0, 1: return r.kies(namen)
    case 2: return r.kies(fam)
    case 3, 4: return r.kies(gewoon)
    case 5: return r.kies(tijd)
    case 6: return String(r.tot(5000))
    default: return r.kies(vul)
    }
  }
  func schrijf(_ w: String) -> String {
    switch r.tot(6) { case 0: return w.uppercased(); case 1: return w.lowercased(); case 2: return w.prefix(1).uppercased() + w.dropFirst(); default: return w }
  }
  func zin() -> String {
    let n = r.tot(8) + 1
    return (0..<n).map { _ in schrijf(woord()) }.joined(separator: r.kans(20) ? ", " : " ") + (r.kans(60) ? "." : "")
  }
  func dingen(_ n: Int) -> [O.Ding] {
    (0..<n).map { _ in O.Ding(id: UUID(), tekst: r.kans(3) ? "" : zin(), datum: nu.addingTimeInterval(-Double(r.tot(90)) * dag),
                               bron: r.kies(Bron.allCases)) }
  }

  // 5000 dingen in één keer, met tijd.
  let groot = dingen(5000)
  let t0 = DispatchTime.now().uptimeNanoseconds
  let ug = O.maak(groot)
  let ms = Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6
  print(String(format: "  maak(5000 dingen): %.1f ms, %d onderwerpen", ms, ug.count))
  vasteEisen(ug, groot, max: 8, minstens: 2, "5000 dingen")
  check(ug.count <= 9, "5000 dingen: \(ug.count) > max+1")
  check(ms <= 2000, String(format: "5000 dingen: %.0f ms, meer dan 2 s", ms))
  if ms > 1000 { print(String(format: "  ! 5000 dingen boven 1 s (%.0f ms)", ms)) }
  let cg = codeBeeld(ug, groot), kg = contractMaak(groot, max: 8, minstens: 2)
  check(cg == kg, "5000 dingen naast het contract: code \(cg.map { String($0.prefix(40)) }), contract \(kg.map { String($0.prefix(40)) })")
  let t1 = DispatchTime.now().uptimeNanoseconds
  let tt = O.top(groot, n: 6, nu: nu)
  print(String(format: "  top(5000 dingen): %.1f ms", Double(DispatchTime.now().uptimeNanoseconds - t1) / 1e6))
  gelijk(tt.count, 6, "top van 5000")

  // Veel kleine sets naast de eigen uitwerking van het contract.
  var afwijkend = 0, naamWissel = 0
  for i in 0..<1500 {
    let set = dingen(r.tot(25))
    let mx = r.kans(80) ? 8 : r.tot(5), mn = r.kans(80) ? 2 : r.tot(4) + 1
    let u = O.maak(set, max: mx, minstens: mn)
    vasteEisen(u, set, max: mx, minstens: mn, "willekeurig \(i)")
    let a = codeBeeld(u, set), b = contractMaak(set, max: mx, minstens: mn)
    if a != b {
      afwijkend += 1
      if afwijkend <= 5 { print("  afwijking \(i) (max \(mx), minstens \(mn)): code \(a), contract \(b)\n    teksten: \(set.map(\.tekst))") }
    }
    // Elk lid van een onderwerp bevat het woord van dat onderwerp.
    for o in u where !o.overig {
      let k = vouw(o.naam)
      for id in o.ids { if let d = set.first(where: { $0.id == id }) {
        check(contractKandidaten(d.tekst)[k] != nil || vouw(d.tekst).contains(k), "willekeurig \(i): \(d.tekst.debugDescription) zit in \(o.naam) zonder dat woord")
      } }
    }
    // Zelfde invoer → zelfde uitkomst.
    // De indeling (ids, Overig) ligt vast; de getoonde naam ook (anders wisselt "Zoë" en "ZOË" tussen twee keer tekenen).
    let u2 = O.maak(set, max: mx, minstens: mn)
    gelijk(u2.map(\.ids), u.map(\.ids), "willekeurig \(i): twee keer hetzelfde (indeling)")
    if u2.map(\.naam) != u.map(\.naam) {
      naamWissel += 1
      if naamWissel <= 3 { print("  naam wisselt \(i): \(u.map(\.naam)) en \(u2.map(\.naam))") }
    }
    if u2.map(\.naam).map(vouw) != u.map(\.naam).map(vouw) { check(false, "willekeurig \(i): ander onderwerp bij dezelfde invoer") }
  }
  check(naamWissel == 0, "\(naamWissel) van 1500 willekeurige sets: getoonde naam verschilt tussen twee aanroepen met dezelfde invoer")
  check(afwijkend == 0, "\(afwijkend) van 1500 willekeurige sets wijken af van het contract")
}

@main struct Toets {
  static func main() {
    maakToetsen()
    belangToetsen()
    topToetsen()
    talToetsen()
    willekeurigToetsen()
    print("\(goed) goed, \(fout) fout")
    if fout > 0 { exit(1) }
    print("Alles goed.")
  }
}
