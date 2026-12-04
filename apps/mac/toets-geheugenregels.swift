// Toets GeheugenRegels (1 dec 2026): de drie regels van geheugen dat klopt (GeheugenRegels.swift).
// Geschreven door een aparte agent (docs/testen/TOETS-EERST.md), zonder de app-code aan te passen. Toetst het contract
// bovenaan GeheugenRegels.swift, niet de woordenlijsten.
// - nietOnthouden: de zinnen uit het contract in nl/en/de, midden in een zin, hoofdletters, accenten, rechte en krul-apostrof;
//   vragen erover en gewone zinnen tellen niet.
// - einde: vaste kalender (gregoriaans, Europe/Amsterdam) en vaste geleerd-datums: weekdag, "12 januari" voor en na, jaartal,
//   morgen/overmorgen/vandaag, einde van de dag (23:59:59), verjaardag/elke/iedere/every → nil, geen datum → nil, "31 februari".
// - isVoorbij: net voor en net na het einde.
// - vragen: binnen/buiten 14 dagen, bevestigd, op == nil, op in de toekomst, nieuwste eerst, ander aantal dagen.
// - Willekeurige invoer (vast zaad, ZAAD=… voor een ander): nooit een crash; einde nooit vóór het begin van de geleerd-dag.
// Compileren: toets-geheugenregels.sh (alleen GeheugenRegels.swift en Foundation).
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }
func gelijk<T: Equatable>(_ a: T, _ b: T, _ naam: String) { check(a == b, "\(naam): kreeg \(a), verwacht \(b)") }
nonisolated(unsafe) var grens: [String] = []
/// Een grensgeval: legt de huidige uitkomst vast (telt als goed zolang die gelijk blijft) en meldt het.
func grensgeval(_ ok: Bool, _ wat: String) { check(ok, "grensgeval veranderd: \(wat)"); grens.append(wat) }

/// SplitMix64: vaste reeks per zaad, zodat een fout altijd terugkomt.
struct Zaadreeks { var s: UInt64
  mutating func volgende() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
  mutating func tot(_ n: Int) -> Int { n <= 0 ? 0 : Int(volgende() % UInt64(n)) }
  mutating func kies<T>(_ a: [T]) -> T { a[tot(a.count)] }
  mutating func kans(_ p: Int) -> Bool { tot(100) < p }
}

let kal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!; return c }()
func datum(_ j: Int, _ m: Int, _ d: Int, _ u: Int = 12, _ min: Int = 0, _ s: Int = 0) -> Date {
  kal.date(from: DateComponents(year: j, month: m, day: d, hour: u, minute: min, second: s))!
}
/// Het verwachte einde: die dag om 23:59:59 in Amsterdam.
func eindVan(_ j: Int, _ m: Int, _ d: Int) -> Date { datum(j, m, d, 23, 59, 59) }
func toon(_ d: Date?) -> String {
  guard let d else { return "nil" }
  let c = kal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: d)
  return String(format: "%04d-%02d-%02d %02d:%02d:%02d", c.year!, c.month!, c.day!, c.hour!, c.minute!, c.second!)
}
func einde(_ t: String, _ geleerd: Date) -> Date? { GeheugenRegels.einde(t, geleerd: geleerd, kalender: kal) }
func eindeIs(_ t: String, _ geleerd: Date, _ verwacht: Date?, _ naam: String) {
  let e = einde(t, geleerd)
  check(e == verwacht, "\(naam): einde(\(t.debugDescription)) = \(toon(e)), verwacht \(toon(verwacht))")
}

// MARK: niet onthouden

func nietOnthoudenToetsen() {
  let ja = ["onthoud dit niet", "niet onthouden", "vergeet dit meteen", "don't remember this", "do not save this", "nicht merken"]
  for z in ja {
    check(GeheugenRegels.nietOnthouden(z), "nietOnthouden: \(z.debugDescription)")
    check(GeheugenRegels.nietOnthouden(z.uppercased()), "nietOnthouden hoofdletters: \(z.uppercased().debugDescription)")
    check(GeheugenRegels.nietOnthouden(z.capitalized + "."), "nietOnthouden met hoofdletter en punt: \(z.capitalized)")
    check(GeheugenRegels.nietOnthouden("Ik heb morgen een afspraak bij de huisarts, \(z), oké?"), "nietOnthouden midden in een zin: \(z)")
  }
  let midden = ["Mijn pincode is 1234 maar onthoud dit niet alsjeblieft", "Ik ben ziek. Niet onthouden!", "Vergeet dit meteen weer hoor",
                "My salary is 4000, don't remember this please", "Please do not save this: I'm pregnant", "Ich bin krank, bitte nicht merken."]
  for z in midden { check(GeheugenRegels.nietOnthouden(z), "nietOnthouden midden: \(z.debugDescription)") }
  // Accenten en krul-apostrof.
  for z in ["Ónthoud dít niet", "niét onthóuden", "vérgeet dit meteen", "dön't remember this", "don’t remember this", "Don’t Remember This",
            "do not sávé this", "nícht merken"] {
    check(GeheugenRegels.nietOnthouden(z), "nietOnthouden accent/apostrof: \(z.debugDescription)")
  }
  // Witruimte: tab en regeleinde tussen de woorden.
  check(GeheugenRegels.nietOnthouden("onthoud\tdit\n niet"), "nietOnthouden met tab en regeleinde")
  check(GeheugenRegels.nietOnthouden("onthoud  dit   niet"), "nietOnthouden met dubbele spaties")
  // Vragen erover tellen niet.
  for z in ["wat onthoud je niet?", "Wat onthoud je niet", "hoe vergeet ik iets?", "Hoe vergeet ik iets", "What don't you remember?",
            "Waarom niet onthouden?", "Hoe niet onthouden?", "Wat niet onthouden?", "how do not save this?", "Was nicht merken?"] {
    check(!GeheugenRegels.nietOnthouden(z), "nietOnthouden: vraag \(z.debugDescription) telt niet")
  }
  // Gewone zinnen niet.
  for z in ["Onthoud dat ik van koffie hou", "onthoud dit", "Onthoud dit alsjeblieft", "Ik vergeet altijd mijn sleutels", "Remember this",
            "I don't like tea", "Ich merke nichts", "Niet vergeten: melk kopen", "Vergeet niet de vuilnis buiten te zetten", "", "   ",
            "niet", "onthouden", "Dit is niet zo belangrijk om te onthouden"] {
    check(!GeheugenRegels.nietOnthouden(z), "nietOnthouden: gewone zin \(z.debugDescription) telt niet")
  }
  // Een verzoek als vraag telt wel.
  for z in ["Kun je dit niet onthouden?", "Wil je dat niet onthouden?", "Kun je dit niet opslaan?", "Can you not save this? do not save this?",
            "Ik ben zwanger. Kun je dit niet onthouden?", "Könntest du das nicht merken?"] {
    check(GeheugenRegels.nietOnthouden(z), "nietOnthouden: verzoek als vraag \(z.debugDescription) telt")
  }
  // Een vraag erover: de zin begint met een vraagwoord en eindigt op een vraagteken.
  for z in ["Wat gebeurt er als ik zeg: niet onthouden?", "Wat gebeurt er als ik zeg niet onthouden?", "Hoe werkt niet onthouden precies?",
            "Waarom moet ik niet onthouden zeggen?", "Wanneer zeg ik onthoud dit niet?", "What happens if I say don't remember this?",
            "How does do not save this work?", "Ik ben ziek. Wat gebeurt er als ik zeg niet onthouden?", "Warum soll ich nicht merken sagen?"] {
    check(!GeheugenRegels.nietOnthouden(z), "nietOnthouden: vraag erover \(z.debugDescription) telt niet")
  }
  // Een verzoek na een vraag erover, of een vraag erover zonder vraagteken, telt wel.
  check(GeheugenRegels.nietOnthouden("Wat is je naam? Onthoud dit niet: ik ben ziek."), "nietOnthouden: verzoek na een losse vraag")
  check(GeheugenRegels.nietOnthouden("Ik ben ziek, niet onthouden. Wat vind jij?"), "nietOnthouden: verzoek voor een losse vraag")
}

// MARK: einde

func eindeToetsen() {
  // 1 dec 2026 is een dinsdag.
  let di = datum(2026, 12, 1, 9, 30)
  gelijk(kal.component(.weekday, from: di), 3, "1 dec 2026 is dinsdag")
  eindeIs("Etentje dinsdag 19:00", di, eindVan(2026, 12, 1), "weekdag zelfde dag")
  eindeIs("Etentje zaterdag 19:00", di, eindVan(2026, 12, 5), "weekdag eerstvolgende zaterdag")
  eindeIs("Afspraak maandag", di, eindVan(2026, 12, 7), "weekdag maandag na dinsdag")
  eindeIs("Sportschool woensdag", di, eindVan(2026, 12, 2), "weekdag de dag erna")
  eindeIs("dinner on saturday", di, eindVan(2026, 12, 5), "weekdag Engels")
  eindeIs("Dinner on Saturday", di, eindVan(2026, 12, 5), "weekdag Engels met hoofdletter")
  eindeIs("Meeting Monday 10:00", di, eindVan(2026, 12, 7), "weekdag Engels met tijd")
  eindeIs("Zaterdag etentje", di, eindVan(2026, 12, 5), "weekdag met hoofdletter vooraan")
  eindeIs("ZATERDAG", di, eindVan(2026, 12, 5), "weekdag alleen, hoofdletters")
  eindeIs("Vergadering ZATERDAG", di, eindVan(2026, 12, 5), "weekdag hoofdletters midden in de zin")
  eindeIs("Afspraak op Zaterdag", di, eindVan(2026, 12, 5), "weekdag met hoofdletter midden in de zin")
  // Geleerd laat op de dag: dezelfde dag blijft dezelfde dag.
  eindeIs("Etentje dinsdag", datum(2026, 12, 1, 23, 59, 58), eindVan(2026, 12, 1), "weekdag laat op dezelfde dag")
  eindeIs("Etentje dinsdag", datum(2026, 12, 1, 0, 0, 0), eindVan(2026, 12, 1), "weekdag om middernacht")

  // "12 januari" voor en na die dag in het jaar.
  eindeIs("Tandarts 12 januari", datum(2026, 12, 1), eindVan(2027, 1, 12), "12 januari na die dag: jaar erna")
  eindeIs("Tandarts 12 januari", datum(2026, 1, 5), eindVan(2026, 1, 12), "12 januari voor die dag: dit jaar")
  eindeIs("Tandarts 12 januari", datum(2026, 1, 12, 20), eindVan(2026, 1, 12), "12 januari op die dag zelf: dit jaar")
  eindeIs("Tandarts 12 januari", datum(2026, 1, 13, 0, 0, 1), eindVan(2027, 1, 12), "12 januari de dag erna: jaar erna")
  eindeIs("Dentist 12 January", datum(2026, 1, 5), eindVan(2026, 1, 12), "12 January Engels")
  eindeIs("Concert 3 mei", datum(2026, 4, 1), eindVan(2026, 5, 3), "3 mei")
  eindeIs("Feest op 31 december om 22:00", datum(2026, 12, 1), eindVan(2026, 12, 31), "31 december met tijd")
  // Met jaartal.
  eindeIs("Bruiloft 3 mei 2027", datum(2026, 12, 1), eindVan(2027, 5, 3), "met jaartal")
  eindeIs("Bruiloft 12 januari 2028", datum(2026, 1, 5), eindVan(2028, 1, 12), "met jaartal verder weg")
  // Zomertijd: 29 maart 2026 springt de klok in Amsterdam vooruit; het einde blijft 23:59:59.
  eindeIs("Marathon 29 maart", datum(2026, 3, 1), eindVan(2026, 3, 29), "zomertijd 29 maart")
  eindeIs("Marathon 25 oktober", datum(2026, 10, 1), eindVan(2026, 10, 25), "wintertijd 25 oktober")

  // morgen, overmorgen, vandaag.
  eindeIs("Morgen naar de kapper", di, eindVan(2026, 12, 2), "morgen")
  eindeIs("Overmorgen naar de kapper", di, eindVan(2026, 12, 3), "overmorgen")
  eindeIs("Vandaag naar de kapper", di, eindVan(2026, 12, 1), "vandaag")
  eindeIs("Tomorrow the hairdresser", di, eindVan(2026, 12, 2), "tomorrow")
  eindeIs("Morgen", datum(2026, 12, 31, 23, 0), eindVan(2027, 1, 1), "morgen over de jaarwisseling")
  eindeIs("Overmorgen", datum(2028, 2, 28), eindVan(2028, 3, 1), "overmorgen over schrikkeldag")

  // Het einde van de dag: precies 23:59:59, ook bij zomertijd.
  for (t, g) in [("vandaag", di), ("morgen", datum(2026, 3, 28)), ("zaterdag", datum(2026, 3, 25)), ("25 oktober", datum(2026, 10, 1))] {
    if let e = einde(t, g) {
      let c = kal.dateComponents([.hour, .minute, .second], from: e)
      check(c.hour == 23 && c.minute == 59 && c.second == 59, "einde van de dag \(t): \(toon(e))")
      check(kal.startOfDay(for: e.addingTimeInterval(1)) == e.addingTimeInterval(1), "einde \(t): een seconde later is middernacht")
    } else { check(false, "einde \(t): nil") }
  }

  // Nooit voorbij: verjaardag, jarig, elke, iedere, every.
  for t in ["Eva is jarig op 3 mei", "Verjaardag van mama 12 januari", "My birthday is 12 January", "Elke maandag sporten",
            "Iedere zaterdag markt", "Every Friday drinks", "Elke week op dinsdag", "Iedere 12 januari herdenking", "Jarig morgen",
            "ELKE MAANDAG", "Wekelijks op woensdag", "Dagelijks om 8 uur vandaag"] {
    eindeIs(t, di, nil, "nooit voorbij")
  }
  // Zin zonder datum.
  for t in ["Je woont in Utrecht", "Je houdt van koffie", "", "   ", "12", "januari", "dag", "Je werkt 40 uur", "Je hebt 2 katten",
            "morgens drink je thee"] {
    eindeIs(t, di, nil, "zonder datum")
  }
  // Een weekdag direct na heet, heten, bij, named of called is een naam; hoofdletters tellen niet.
  for t in ["Je zus heet Zondag", "Je kat heet vrijdag", "De hond heet Maandag", "Ze heten Dinsdag", "Je werkt bij Maandag BV",
            "My cat is named Friday", "A shop called Sunday", "je zus HEET ZONDAG"] {
    eindeIs(t, di, nil, "weekdag als naam")
  }
  eindeIs("Robinson Crusoe en Vrijdag", di, eindVan(2026, 12, 4), "weekdag met hoofdletter na een ander woord is een dag")
  eindeIs("Bij de tandarts op vrijdag", di, eindVan(2026, 12, 4), "bij niet direct voor de weekdag")
  eindeIs("Je zus heet Zondag en komt zaterdag", di, eindVan(2026, 12, 5), "naam én weekdag: de weekdag telt")
  // "31 februari" crasht niet; uitkomst ligt niet vóór de geleerd-dag.
  for t in ["31 februari", "30 februari 2027", "31 april", "0 januari", "32 maart", "29 februari", "29 februari 2027", "99 mei 2100"] {
    let e = einde(t, di)
    check(e == nil || e! >= kal.startOfDay(for: di), "\(t): einde \(toon(e)) niet vóór de geleerd-dag")
  }
  // Een dag die niet bestaat: nil.
  for t in ["31 februari", "30 februari 2027", "31 april", "31 juni", "31 september", "31 november", "29 februari 2027", "30 februari"] {
    eindeIs(t, di, nil, "dag die niet bestaat")
  }
  eindeIs("29 februari 2028", di, eindVan(2028, 2, 29), "29 februari in een schrikkeljaar")
  eindeIs("Feest 29 februari", datum(2027, 12, 1), nil, "29 februari zonder jaartal, het jaar erna (2028) bestaat wel")
  eindeIs("Feest 29 februari", datum(2028, 1, 10), eindVan(2028, 2, 29), "29 februari zonder jaartal in een schrikkeljaar")
  // Een jaartal vóór het jaar van geleerd: nil.
  eindeIs("Getrouwd op 3 mei 2020", di, nil, "jaartal in het verleden")
  eindeIs("Getrouwd op 3 mei 2025", di, nil, "jaartal een jaar terug")
  eindeIs("Feest 31 december 2026", di, eindVan(2026, 12, 31), "jaartal van geleerd, later in het jaar")
  eindeIs("Bruiloft 3 mei 2026", di, nil, "jaartal van geleerd, al voorbij")
  eindeIs("Etentje 1 december 2026", di, eindVan(2026, 12, 1), "jaartal van geleerd, dezelfde dag")
  eindeIs("Etentje 30 november 2026", di, nil, "jaartal van geleerd, de dag ervoor")
  // Een datum gaat voor een weekdag of "morgen".
  eindeIs("zaterdag 12 januari", datum(2026, 1, 5), eindVan(2026, 1, 12), "datum gaat voor weekdag")
}

// MARK: isVoorbij

func isVoorbijToetsen() {
  let di = datum(2026, 12, 1, 9, 30)
  func v(_ t: String, _ nu: Date) -> Bool { GeheugenRegels.isVoorbij(t, geleerd: di, nu: nu, kalender: kal) }
  let e = eindVan(2026, 12, 5)
  check(!v("Etentje zaterdag", e.addingTimeInterval(-1)), "isVoorbij: een seconde voor het einde")
  check(!v("Etentje zaterdag", e), "isVoorbij: precies op het einde nog niet")
  check(v("Etentje zaterdag", e.addingTimeInterval(1)), "isVoorbij: een seconde na het einde")
  check(v("Etentje zaterdag", datum(2027, 6, 1)), "isVoorbij: maanden later")
  check(!v("Etentje zaterdag", di), "isVoorbij: op het moment van leren")
  check(!v("Je woont in Utrecht", datum(2030, 1, 1)), "isVoorbij: zonder datum nooit")
  check(!v("Elke zaterdag markt", datum(2030, 1, 1)), "isVoorbij: elke week nooit")
  check(!v("Eva is jarig op 3 mei", datum(2030, 1, 1)), "isVoorbij: verjaardag nooit")
  let m = eindVan(2026, 12, 2)
  check(!v("morgen kapper", m.addingTimeInterval(-1)), "isVoorbij morgen: net voor")
  check(v("morgen kapper", m.addingTimeInterval(1)), "isVoorbij morgen: net na")
  check(v("vandaag kapper", datum(2026, 12, 2, 0, 0, 0)), "isVoorbij vandaag: om middernacht erna")
  check(!v("vandaag kapper", datum(2026, 12, 1, 23, 59, 58)), "isVoorbij vandaag: om 23:59:58")
}

// MARK: vragen

func vragenToetsen() {
  let nu = datum(2026, 12, 1, 12)
  let dag = 86400.0
  let a = UUID(), b = UUID(), c = UUID(), d = UUID(), e = UUID(), f = UUID(), g = UUID()
  let eerder: [(id: UUID, op: Date?)] = [
    (a, nu.addingTimeInterval(-1 * dag)),     // binnen
    (b, nu.addingTimeInterval(-13 * dag)),    // binnen
    (c, nu.addingTimeInterval(-15 * dag)),    // buiten 14 dagen
    (d, nil),                                 // geen datum
    (e, nu.addingTimeInterval(3600)),         // in de toekomst
    (f, nu.addingTimeInterval(-2 * dag)),     // binnen maar bevestigd
    (g, nu.addingTimeInterval(-5 * dag)),     // binnen
  ]
  let uit = GeheugenRegels.vragen(eerder: eerder, bevestigd: [f], nu: nu)
  gelijk(uit, [a, g, b], "vragen: binnen 14 dagen, niet bevestigd, nieuwste eerst")
  check(!uit.contains(c), "vragen: buiten 14 dagen weg")
  check(!uit.contains(d), "vragen: op == nil weg")
  check(!uit.contains(e), "vragen: in de toekomst weg")
  check(!uit.contains(f), "vragen: bevestigd weg")
  // Volgorde van de invoer doet er niet toe.
  gelijk(GeheugenRegels.vragen(eerder: eerder.reversed(), bevestigd: [f], nu: nu), [a, g, b], "vragen: omgekeerde invoer")
  // Ander aantal dagen.
  gelijk(GeheugenRegels.vragen(eerder: eerder, bevestigd: [f], nu: nu, dagen: 3), [a], "vragen: 3 dagen")
  gelijk(GeheugenRegels.vragen(eerder: eerder, bevestigd: [f], nu: nu, dagen: 30), [a, g, b, c], "vragen: 30 dagen")
  gelijk(GeheugenRegels.vragen(eerder: eerder, bevestigd: [], nu: nu, dagen: 3), [a, f], "vragen: 3 dagen, niets bevestigd")
  gelijk(GeheugenRegels.vragen(eerder: eerder, bevestigd: Set(eerder.map(\.id)), nu: nu), [], "vragen: alles bevestigd")
  gelijk(GeheugenRegels.vragen(eerder: [], bevestigd: [], nu: nu), [], "vragen: leeg")
  // Precies nu telt mee; precies op de grens ook.
  let h = UUID(), i = UUID(), j = UUID()
  gelijk(GeheugenRegels.vragen(eerder: [(h, nu), (i, nu.addingTimeInterval(-14 * dag)), (j, nu.addingTimeInterval(-14 * dag - 1))],
                               bevestigd: [], nu: nu), [h, i], "vragen: precies nu en precies 14 dagen tellen, een seconde eerder niet")
  check(GeheugenRegels.vragen(eerder: [(h, nu.addingTimeInterval(1))], bevestigd: [], nu: nu).isEmpty, "vragen: een seconde in de toekomst weg")
  // Een bevestigd id dat niet in eerder staat stoort niet.
  gelijk(GeheugenRegels.vragen(eerder: [(a, nu.addingTimeInterval(-dag))], bevestigd: [UUID()], nu: nu), [a], "vragen: vreemd bevestigd id")
  // dagen 0: alleen precies nu.
  gelijk(GeheugenRegels.vragen(eerder: [(h, nu), (a, nu.addingTimeInterval(-1))], bevestigd: [], nu: nu, dagen: 0), [h], "vragen: 0 dagen")
}

// MARK: willekeurig

func willekeurigToetsen() {
  let zaad = UInt64(ProcessInfo.processInfo.environment["ZAAD"] ?? "") ?? 20261201
  var r = Zaadreeks(s: zaad)
  let stukken = ["onthoud", "dit", "niet", "vergeet", "meteen", "don't", "don’t", "remember", "this", "nicht", "merken", "wat", "hoe", "?",
                 "maandag", "zaterdag", "sunday", "morgen", "overmorgen", "vandaag", "tomorrow", "today", "vanavond", "januari", "februari",
                 "mei", "december", "march", "elke", "jarig", "verjaardag", "every", "0", "1", "12", "29", "31", "32", "99", "-3", "2026",
                 "2027", "2100", "2101", "1999", "19:00", "12-01", "3/5", "\n", "\t", "  ", ".", ",", "é", "Ö", "ß", "🙂", "\u{301}", "日本",
                 "Mëlo", "x", "999999999999999999999", String(repeating: "a", count: 300)]
  func tekst() -> String {
    var s = ""
    for _ in 0..<r.tot(14) {
      s += r.kans(85) ? r.kies(stukken) : String(UnicodeScalar(UInt32(r.tot(0x2FFF) + 1)).map(Character.init) ?? "?")
      if r.kans(70) { s += " " }
    }
    return s
  }
  let begin = datum(1990, 1, 1).timeIntervalSince1970, eind = datum(2099, 12, 31).timeIntervalSince1970
  for n in 0..<5000 {
    let t = tekst()
    _ = GeheugenRegels.nietOnthouden(t)
    let geleerd = Date(timeIntervalSince1970: begin + Double(r.tot(Int(eind - begin))))
    let e = GeheugenRegels.einde(t, geleerd: geleerd, kalender: kal)
    if let e {
      check(e >= kal.startOfDay(for: geleerd), "willekeurig \(n): einde \(toon(e)) vóór geleerd \(toon(geleerd)) bij \(t.debugDescription)")
      let c = kal.dateComponents([.hour, .minute, .second], from: e)
      check(c.hour == 23 && c.minute == 59 && c.second == 59, "willekeurig \(n): einde \(toon(e)) niet 23:59:59 bij \(t.debugDescription)")
      check(GeheugenRegels.isVoorbij(t, geleerd: geleerd, nu: e.addingTimeInterval(1), kalender: kal), "willekeurig \(n): isVoorbij na einde")
      check(!GeheugenRegels.isVoorbij(t, geleerd: geleerd, nu: e, kalender: kal), "willekeurig \(n): isVoorbij op einde")
    } else {
      check(!GeheugenRegels.isVoorbij(t, geleerd: geleerd, nu: .distantFuture, kalender: kal), "willekeurig \(n): zonder einde nooit voorbij")
    }
    // vragen: uitkomst is een deelverzameling, niet bevestigd, binnen het venster, nieuwste eerst.
    let nu = geleerd, dagen = r.tot(40)
    let eerder: [(id: UUID, op: Date?)] = (0..<r.tot(20)).map { _ in (UUID(), r.kans(15) ? nil : nu.addingTimeInterval(Double(r.tot(60 * 86400)) - 50 * 86400)) }
    let bevestigd = Set(eerder.filter { _ in r.kans(30) }.map(\.id))
    let uit = GeheugenRegels.vragen(eerder: eerder, bevestigd: bevestigd, nu: nu, dagen: dagen)
    let op = Dictionary(uniqueKeysWithValues: eerder.map { ($0.id, $0.op) })
    let grensDatum = nu.addingTimeInterval(-Double(dagen) * 86400)
    let verwacht = eerder.filter { x in x.op.map { $0 >= grensDatum && $0 <= nu } ?? false && !bevestigd.contains(x.id) }
    gelijk(Set(uit), Set(verwacht.map(\.id)), "willekeurig \(n): vragen kiest de juiste")
    gelijk(uit.count, Set(uit).count, "willekeurig \(n): vragen zonder dubbele")
    let ops = uit.compactMap { op[$0] ?? nil }
    check(zip(ops, ops.dropFirst()).allSatisfy { $0 >= $1 }, "willekeurig \(n): vragen nieuwste eerst")
  }
}

@main struct Toets {
  static func main() {
    nietOnthoudenToetsen()
    eindeToetsen()
    isVoorbijToetsen()
    vragenToetsen()
    willekeurigToetsen()
    for g in grens { print("⚠ \(g)") }
    print("\(goed) goed, \(fout) fout")
    if fout > 0 { exit(1) }
    print("Alles goed.")
  }
}
