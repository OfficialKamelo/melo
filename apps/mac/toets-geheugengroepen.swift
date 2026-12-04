// Toets GeheugenGroepen (1 dec 2026): de regels van het nieuwe Geheugen (GeheugenGroepen.swift), los van het scherm.
// Geschreven door een aparte agent (docs/testen/TOETS-EERST.md), zonder de app-code aan te passen. Toetst het contract
// bovenaan GeheugenGroepen.swift, niet de woordenlijsten zelf.
// - van: gewone nl- en en-zinnen per groep, hele woorden, woord* dat doorloopt, hoofdletters en accenten, tijden, de volgorde.
// - bronRegel: alle drie de bronnen, zelfde en ander jaar, maand van drie letters zonder punt, vaste kalender (Europe/Amsterdam).
// - zoek, netGeleerd, telling.
// - Willekeurige invoer (vast zaad, ZAAD=… voor een ander): van crasht nooit, zoek geeft alleen ids uit de invoer.
// Compileren: toets-geheugengroepen.sh (GeheugenGroepen.swift + een stub voor Bron en L).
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

// MARK: van

func vanToetsen() {
  let zinnen: [(String, GeheugenGroep)] = [
    // nl, één per groep
    ("Mama is jarig op 3 mei", .mensen),              // mensen gaat voor plan
    ("Je werkt het liefst in de ochtend", .werk),     // werk* loopt door, werk gaat voor zo
    ("Geen meldingen na 22:00", .zo),                  // zo gaat voor plan, ook met een tijd
    ("Afspraak maandag om 9:30", .plan),
    ("Tandarts, maandag 9:30", .mensen),               // tandarts = mensen, en mensen gaat voor plan
    ("Reis naar Lissabon in maart", .plan),
    ("Je huur is €1.250 per maand", .thuis),
    ("Je houdt van Italiaans eten", .jij),
    ("Je woont in Utrecht", .thuis),                   // woon* loopt door
    ("Je collega's heten Sanne en Joost", .werk),      // collega* loopt door
    // en
    ("Your sister lives in Lisbon", .mensen),
    ("You prefer short answers", .zo),
    ("Flight to Rome on Friday", .plan),
    ("Your cat is called Max", .thuis),
    ("Team meeting every Tuesday", .werk),             // meeting* = werk, gaat voor plan (Tuesday)
    ("You love Italian food", .jij),
    ("You work from home on Fridays", .werk),          // werk gaat voor thuis en plan
  ]
  for (z, g) in zinnen { gelijk(GeheugenGroep.van(z), g, "van(\"\(z)\")") }

  // Hele woorden: een stukje van een langer woord telt niet.
  let heel: [(String, GeheugenGroep)] = [
    ("Je draagt graag een mannequin-look", .zo),       // "mannequin" is geen "man"; "graag" wel zo
    ("Een mannequin in de etalage", .jij),
    ("Een shirt van katoen", .jij),                    // "katoen" is geen "kat"
    ("Je eet graag een hondje", .zo),
    ("Een hondje uit het asiel", .jij),                // "hondje" is geen "hond" (hond heeft geen *)
    ("Je huiswerk is af", .jij),                       // "huiswerk" begint niet met werk en is geen "huis"
    ("Je kocht een kattenbak", .jij),
    ("Mandarijnen uit Spanje", .jij),                  // geen "man"
    ("Een meisje van Maartensdijk", .jij),             // "Maartensdijk" is geen "maart"
    ("Een man uit Haarlem", .mensen),
    ("De kat heet Mies", .thuis),
  ]
  for (z, g) in heel { gelijk(GeheugenGroep.van(z), g, "heel woord: van(\"\(z)\")") }

  // Hoofdletters en accenten tellen niet.
  let letters: [(String, GeheugenGroep)] = [
    ("MAMA IS JARIG", .mensen), ("mama is jarig", .mensen), ("MaMa Is JaRiG", .mensen),
    ("DE HOND BLAFT", .thuis), ("VLUCHT NAAR ROME", .plan), ("NOOIT BELLEN", .zo), ("KANTOOR IN AMSTERDAM", .werk),
    ("Mijn zús woont in Gent", .mensen),               // ú → u: zus (mensen gaat voor thuis)
    ("De hónd is ziek", .thuis), ("Een vlúcht naar Rome", .plan), ("Een áfspraak bij de bank", .plan),
    ("Het kantóór is dicht", .werk), ("Ik wíl kort", .zo), ("Het húis is klein", .thuis),
    ("Ze is Járig", .mensen), ("KÁT op de bank", .thuis),
  ]
  for (z, g) in letters { gelijk(GeheugenGroep.van(z), g, "hoofdletters/accenten: van(\"\(z)\")") }

  // Tijden: "19:00", "9:30" en "om 9 uur" zijn plan.
  let tijden: [(String, GeheugenGroep)] = [
    ("Eten om 19:00", .plan), ("Bellen 9:30", .plan), ("Pilates om 9 uur", .plan), ("Pilates om 9", .plan),
    ("Om 9 uur bij Daan", .plan), ("OM 9 UUR bij Daan", .plan), ("Training 07:15 bij de club", .plan),
    ("Eten om 19:00 met mama", .mensen),               // mensen gaat voor plan
    ("Geen meldingen na 22:00", .zo),
    ("Eten om 19:00 thuis", .plan),                    // plan gaat voor thuis
    ("Score was 3-1", .jij),                           // geen tijd
    ("Je bent 9 jaar", .jij),
  ]
  for (z, g) in tijden { gelijk(GeheugenGroep.van(z), g, "tijd: van(\"\(z)\")") }

  // Volgorde werk, mensen, zo, plan, thuis.
  let volgorde: [(String, GeheugenGroep)] = [
    ("Vergadering op dinsdag", .werk),                 // werk + plan → werk
    ("Deadline vrijdag", .werk),
    ("Project in maart af", .werk),
    ("Lancering om 19:00", .werk),                     // werk + tijd → werk
    ("Werk thuis", .werk),                             // werk + thuis → werk
    ("Je collega is je vriend", .werk),                // werk + mensen → werk
    ("Je wilt nooit vergaderen", .werk),               // werk + zo → werk
    ("Je moeder wil liever bellen", .mensen),          // mensen + zo → mensen
    ("Je vader woont in Gent", .mensen),               // mensen + thuis → mensen
    ("Je wilt maandag vrij", .zo),                     // zo + plan → zo
    ("Je wilt een tuin", .zo),                         // zo + thuis → zo
    ("Vakantie in je huis in Frankrijk", .plan),       // plan + thuis → plan
    ("Mama werkt bij de bank", .werk),                 // volgorde in de lijst telt, niet de plek in de zin
  ]
  for (z, g) in volgorde { gelijk(GeheugenGroep.van(z), g, "volgorde: van(\"\(z)\")") }

  // Niets herkenbaar → jij.
  for z in ["", " ", "\n", "Je houdt van jazz", "🙂", "12345", "…", "Je bent linkshandig"] {
    gelijk(GeheugenGroep.van(z), .jij, "jij: van(\"\(z)\")")
  }
}

// MARK: bronRegel

func bronRegelToetsen() {
  var k = Calendar(identifier: .gregorian)
  k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
  func d(_ j: Int, _ m: Int, _ dag: Int, _ u: Int = 12, _ min: Int = 0) -> Date {
    k.date(from: DateComponents(year: j, month: m, day: dag, hour: u, minute: min))!
  }
  let nu = d(2026, 12, 1)
  gelijk(GeheugenGroep.bronRegel(.gesprek, datum: d(2026, 11, 24), nu: nu, kalender: k), "Uit je chat · 24 nov", "bronRegel gesprek")
  gelijk(GeheugenGroep.bronRegel(.zelf, datum: d(2026, 11, 24), nu: nu, kalender: k), "Je zei het zelf · 24 nov", "bronRegel zelf")
  gelijk(GeheugenGroep.bronRegel(.overnemen, datum: d(2026, 11, 24), nu: nu, kalender: k), "Uit een andere AI", "bronRegel overnemen")
  gelijk(GeheugenGroep.bronRegel(.overnemen, datum: d(2019, 3, 2), nu: nu, kalender: k), "Uit een andere AI", "bronRegel overnemen, ander jaar: geen datum")
  // Ander jaar: jaar erbij, ook een jaar later.
  gelijk(GeheugenGroep.bronRegel(.gesprek, datum: d(2025, 11, 24), nu: nu, kalender: k), "Uit je chat · 24 nov 2025", "bronRegel vorig jaar")
  gelijk(GeheugenGroep.bronRegel(.zelf, datum: d(2025, 11, 24), nu: nu, kalender: k), "Je zei het zelf · 24 nov 2025", "bronRegel zelf vorig jaar")
  gelijk(GeheugenGroep.bronRegel(.gesprek, datum: d(2027, 1, 5), nu: nu, kalender: k), "Uit je chat · 5 jan 2027", "bronRegel volgend jaar")
  // Jaargrens in de tijdzone van de kalender: 31 dec 23:30 UTC = 1 jan 00:30 in Amsterdam.
  var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
  let oud = utc.date(from: DateComponents(year: 2025, month: 12, day: 31, hour: 23, minute: 30))!
  gelijk(GeheugenGroep.bronRegel(.gesprek, datum: oud, nu: d(2026, 6, 1), kalender: k), "Uit je chat · 1 jan", "bronRegel jaargrens in Amsterdam")
  gelijk(GeheugenGroep.bronRegel(.gesprek, datum: oud, nu: d(2026, 6, 1), kalender: utc), "Uit je chat · 31 dec 2025", "bronRegel jaargrens in UTC")
  // Elke maand: drie letters, zonder punt.
  let vorm = try! NSRegularExpression(pattern: #"^Uit je chat · \d{1,2} [a-z]{3}$"#)
  for m in 1...12 {
    let r = GeheugenGroep.bronRegel(.gesprek, datum: d(2026, m, 15), nu: nu, kalender: k)
    check(vorm.firstMatch(in: r, range: NSRange(r.startIndex..., in: r)) != nil, "bronRegel maand \(m): \"\(r)\" heeft geen maand van drie letters zonder punt")
    check(!r.contains("."), "bronRegel maand \(m): punt in \"\(r)\"")
  }
  let mjahr = GeheugenGroep.bronRegel(.zelf, datum: d(2024, 9, 9), nu: nu, kalender: k)
  check(!mjahr.contains("."), "bronRegel ander jaar: punt in \"\(mjahr)\"")
  check(mjahr.hasSuffix(" 2024"), "bronRegel ander jaar: \"\(mjahr)\" eindigt niet op het jaar")
}

// MARK: zoek

func zoekToetsen() {
  let a = UUID(), b = UUID(), c = UUID(), e = UUID(), f = UUID()
  let feiten: [(id: UUID, tekst: String)] = [
    (a, "Je zus heet sanne"), (b, "Koffie bij Café de Jaren"), (c, "Sanne werkt bij een cafe"), (e, "Je hond heet Bram"), (f, "Ëén keer per week"),
  ]
  gelijk(GeheugenGroep.zoek("Sanne", in: feiten), [a, c], "zoek Sanne vindt sanne, in de volgorde van de lijst")
  gelijk(GeheugenGroep.zoek("SANNE", in: feiten), [a, c], "zoek SANNE")
  gelijk(GeheugenGroep.zoek("cafe", in: feiten), [b, c], "zoek cafe vindt café")
  gelijk(GeheugenGroep.zoek("CAFÉ", in: feiten), [b, c], "zoek CAFÉ vindt cafe")
  gelijk(GeheugenGroep.zoek("een keer", in: feiten), [f], "zoek een keer vindt Ëén keer")
  gelijk(GeheugenGroep.zoek("heet", in: feiten), [a, e], "zoek heet")
  gelijk(GeheugenGroep.zoek("e", in: feiten), [a, b, c, e, f], "zoek e: alles, in volgorde")
  gelijk(GeheugenGroep.zoek("ann", in: feiten), [a, c], "zoek midden in een woord")
  gelijk(GeheugenGroep.zoek("", in: feiten), [], "zoek leeg")
  gelijk(GeheugenGroep.zoek("   ", in: feiten), [], "zoek alleen spaties")
  gelijk(GeheugenGroep.zoek(" ", in: feiten), [], "zoek één spatie")
  gelijk(GeheugenGroep.zoek("Lissabon", in: feiten), [], "zoek niets gevonden")
  gelijk(GeheugenGroep.zoek("Sanne", in: []), [], "zoek in lege lijst")
  // Omgekeerde lijst → omgekeerde uitkomst (volgorde van de lijst, geen eigen sortering).
  gelijk(GeheugenGroep.zoek("sanne", in: feiten.reversed()), [c, a], "zoek volgt de volgorde van de lijst")
}

// MARK: netGeleerd

func netGeleerdToetsen() {
  let t0 = Date(timeIntervalSince1970: 1_790_000_000)
  let ids = (0..<5).map { _ in UUID() }
  // Door elkaar: ids[i] heeft datum t0 + i dagen.
  let feiten: [(id: UUID, datum: Date)] = [2, 0, 4, 1, 3].map { (ids[$0], t0.addingTimeInterval(Double($0) * 86_400)) }
  gelijk(GeheugenGroep.netGeleerd(feiten), [ids[4], ids[3], ids[2]], "netGeleerd standaard n = 3, nieuwste eerst")
  gelijk(GeheugenGroep.netGeleerd(feiten, n: 1), [ids[4]], "netGeleerd n = 1")
  gelijk(GeheugenGroep.netGeleerd(feiten, n: 5), [ids[4], ids[3], ids[2], ids[1], ids[0]], "netGeleerd n = lengte")
  gelijk(GeheugenGroep.netGeleerd(feiten, n: 10), [ids[4], ids[3], ids[2], ids[1], ids[0]], "netGeleerd n groter dan de lijst")
  gelijk(GeheugenGroep.netGeleerd(feiten, n: 0), [], "netGeleerd n = 0")
  gelijk(GeheugenGroep.netGeleerd([], n: 3), [], "netGeleerd lege lijst")
  gelijk(GeheugenGroep.netGeleerd(Array(feiten.prefix(2))), [ids[2], ids[0]], "netGeleerd twee feiten")
}

// MARK: telling

func tellingToetsen() {
  let t = GeheugenGroep.telling(["Mama is jarig op 3 mei", "Je broer heet Tim", "Vergadering op dinsdag", "Je houdt van jazz", "Je huur is €1.250"])
  gelijk(t, [.mensen: 2, .werk: 1, .jij: 1, .thuis: 1], "telling")
  check(t[.plan] == nil && t[.zo] == nil, "telling: lege groepen ontbreken")
  check(!t.values.contains(0), "telling: geen nullen")
  gelijk(GeheugenGroep.telling([]), [:], "telling lege lijst")
  gelijk(GeheugenGroep.telling(["Je houdt van jazz"]), [.jij: 1], "telling alleen jij")
}

// MARK: willekeurige invoer

func willekeurigToetsen() {
  let zaad = UInt64(ProcessInfo.processInfo.environment["ZAAD"] ?? "") ?? 20261201
  print("zaad: \(zaad)")
  var r = Zaadreeks(s: zaad)
  let stukjes = ["mama", "werk", "om", "9", "uur", ":", "19:00", "kat", "katoen", "man", "mannequin", "geen", "meldingen", "maart",
                 "É", "é", "ü", "ß", "İ", "ﬁ", "🙂", "👨‍👩‍👧", "\u{301}", "\u{0}", "\n", "\t", " ", "  ", "*", "-", "'", "’", ".", ",", "€",
                 "١٢:٣٠", "日本", "Ωμέγα", "om 99 uur", "99:99", "0:0", "at 9 pm", "a", "", "\u{200B}", "\u{FEFF}"]
  func tekst() -> String {
    var s = ""
    for _ in 0..<r.tot(12) {
      if r.kans(70) { s += r.kies(stukjes) } else { s += String(UnicodeScalar(UInt32(r.tot(0xD7FF) + 1))!) }
      if r.kans(50) { s += " " }
    }
    return s
  }
  let zes = Set(GeheugenGroep.allCases)
  check(zes.count == 6, "zes groepen")
  for i in 0..<3000 {
    let t = tekst()
    let g = GeheugenGroep.van(t)
    check(zes.contains(g), "willekeurig \(i): van gaf iets buiten de zes")
    // Een werkwoord vooraan of achteraan wint altijd: werk staat eerst.
    gelijk(GeheugenGroep.van("kantoor " + t), .werk, "willekeurig \(i): \"kantoor \" + \(t.debugDescription)")
    gelijk(GeheugenGroep.van(t + " kantoor"), .werk, "willekeurig \(i): \(t.debugDescription) + \" kantoor\"")
  }
  for i in 0..<800 {
    let feiten: [(id: UUID, tekst: String)] = (0..<r.tot(8)).map { _ in (UUID(), tekst()) }
    let q = r.kans(50) ? tekst() : (feiten.isEmpty ? "x" : String(r.kies(feiten).tekst.prefix(r.tot(5) + 1)))
    let uit = GeheugenGroep.zoek(q, in: feiten)
    let invoer = feiten.map(\.id)
    check(uit.allSatisfy(invoer.contains), "willekeurig zoek \(i): id buiten de invoer")
    check(Set(uit).count == uit.count, "willekeurig zoek \(i): dubbele id")
    let plek = uit.compactMap { invoer.firstIndex(of: $0) }
    check(plek == plek.sorted(), "willekeurig zoek \(i): niet in de volgorde van de lijst")
    if q.trimmingCharacters(in: .whitespaces).isEmpty { check(uit.isEmpty, "willekeurig zoek \(i): lege q gaf iets") }
  }
}

@main struct Toets {
  static func main() {
    vanToetsen()
    bronRegelToetsen()
    zoekToetsen()
    netGeleerdToetsen()
    tellingToetsen()
    willekeurigToetsen()
    print("\(goed) goed, \(fout) fout")
    if fout > 0 { exit(1) }
    print("Alles goed.")
  }
}
