// Toets voor Datumfeiten (Vorm.swift) en Denklek (Sessie.swift), 12 nov 2026. Zonder model, zonder netwerk, schrijft niets
// in een agenda. "Nu" staat vast op donderdag 12 november 2026, 10:00. Draaien: sh toets-datums.sh (Nederlands).
import Foundation

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  static let nu = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 12, hour: 10))!
  static func op(_ j: Int, _ m: Int, _ d: Int) -> Date { Calendar.current.date(from: DateComponents(year: j, month: m, day: d, hour: 10))! }

  /// De vraag moet precies deze uitdrukkingen met deze betekenis opleveren.
  @MainActor static func feit(_ vraag: String, _ verwacht: [(String, String)], nu: Date = nu) {
    let f = Datumfeiten.feiten(vraag, nu: nu)
    let ok = f.count == verwacht.count && zip(f, verwacht).allSatisfy { $0.woorden.lowercased() == $1.0.lowercased() && $0.betekent == $1.1 }
    check(ok, vraag, f.map { "\($0.woorden) → \($0.betekent)" }.joined(separator: " | "))
  }
  @MainActor static func lek(_ ruw: String, _ antwoord: String, lek: Bool, open: Bool = false) {
    let u = Denklek.scheid(ruw)
    check(u == Denklek.Uitslag(antwoord: antwoord, lek: lek, open: open), String(ruw.prefix(50)).debugDescription, "\(u)")
  }

  @MainActor static func main() {
    // Datums: wat een Nederlander bedoelt.
    feit("Wat moet ik maandag doen?", [("maandag", "maandag 16 november 2026")])
    feit("Welke datum is het over drie dagen?", [("over drie dagen", "zondag 15 november 2026")])
    feit("Ik heb om half drie een afspraak bij de tandarts", [("om half drie", "14:30")])
    feit("kwart voor vijf bij de bakker", [("kwart voor vijf", "16:45")])
    feit("Morgen om kwart over 9 's ochtends", [("Morgen", "vrijdag 13 november 2026"), ("om kwart over 9", "09:15")])
    feit("Kun je volgende week vrijdag?", [("volgende week vrijdag", "vrijdag 20 november 2026")])
    feit("Wat doen we volgende week?", [("volgende week", "the week from maandag 16 november 2026 to zondag 22 november 2026")])
    feit("Herinner me over een uur", [("over een uur", "donderdag 12 november 2026 at 11:00")])
    feit("Overmorgen om 8 uur", [("Overmorgen", "zaterdag 14 november 2026"), ("om 8 uur", "08:00")])
    feit("Hoeveel dagen is het nog tot 25 december?", [("25 december", "vrijdag 25 december 2026")])
    feit("Aanstaande maandag om half drie", [("Aanstaande maandag", "maandag 16 november 2026"), ("om half drie", "14:30")])
    feit("Half acht vanavond eten bij Noor", [("vanavond", "donderdag 12 november 2026"), ("Half acht", "19:30")])
    // "Volgende week woensdag" = woensdag in de kalenderweek na deze (maandag tot en met zondag), ook achterstevoren
    // (meting Melo Licht 16 nov: op maandag werd "woensdag volgende week" de woensdag van deze week).
    let ma16 = op(2026, 11, 16), wo18 = op(2026, 11, 18), zo22 = op(2026, 11, 22)
    for (n, wo) in [(nu, "woensdag 18 november 2026"), (ma16, "woensdag 25 november 2026"), (wo18, "woensdag 25 november 2026"), (zo22, "woensdag 25 november 2026")] {
      feit("Ik moet volgende week woensdag om half drie naar de huisarts", [("volgende week woensdag", wo), ("om half drie", "14:30")], nu: n)
      feit("woensdag volgende week om 09:00 de tandarts", [("woensdag volgende week", wo)], nu: n)
    }
    feit("volgende week zaterdag om 23:30 het feest", [("volgende week zaterdag", "zaterdag 28 november 2026")], nu: ma16)
    feit("Zaterdag volgende week om 23:30 het feest", [("Zaterdag volgende week", "zaterdag 28 november 2026")], nu: ma16)
    // "A.s.", "deze", "aanstaande": de eerstvolgende (vandaag telt niet mee).
    feit("a.s. woensdag om 15:00 de kapper", [("woensdag", "woensdag 18 november 2026")], nu: ma16)
    feit("deze woensdag om 15:00 de kapper", [("deze woensdag", "woensdag 18 november 2026")], nu: ma16)
    feit("aanstaande woensdag om 15:00 de kapper", [("aanstaande woensdag", "woensdag 18 november 2026")], nu: ma16)
    // Een datum met weekdag blijft die datum, ook als de vraag later in de week komt.
    feit("Zet zaterdag 21 november om 15:00 de verjaardag van oma erin, duurt drie uur", [("zaterdag 21 november", "zaterdag 21 november 2026")], nu: ma16)
    // Zomer- en wintertijd (25 okt 2026, 28 mrt 2027) en de jaargrens.
    feit("volgende week zondag om 09:00", [("volgende week zondag", "zondag 1 november 2026")], nu: op(2026, 10, 21))
    feit("woensdag volgende week", [("woensdag volgende week", "woensdag 31 maart 2027")], nu: op(2027, 3, 26))
    feit("volgende week woensdag", [("volgende week woensdag", "woensdag 6 januari 2027")], nu: op(2026, 12, 30))
    feit("maandag volgende week", [("maandag volgende week", "maandag 4 januari 2027")], nu: op(2026, 12, 31))
    feit("zaterdag 2 januari om half vier", [("zaterdag 2 januari", "zaterdag 2 januari 2027"), ("om half vier", "15:30")], nu: op(2026, 12, 28))

    // Niets uit te rekenen.
    feit("Wat is de hoofdstad van Frankrijk?", [])
    feit("Ik ga om een boodschap te doen naar de stad", [])
    feit("Ik werk vandaag 3 uur", [])
    feit("Om 14:30 heb ik een meeting", [])
    let a = Datumfeiten.aanwijzing("Wat moet ik maandag doen?", nu: nu) ?? ""
    check(a.hasPrefix("(Note for Melo") && a.contains("Today is donderdag 12 november 2026.") && a.contains("\"maandag\" is maandag 16 november 2026."), "aanwijzing", a)
    check(Datumfeiten.aanwijzing("Hoi Melo!", nu: nu) == nil, "geen aanwijzing zonder dag")

    // Denklek: de gedachte eruit, en wanneer opnieuw.
    lek("<|channel>thought\nHere's a thinking process to arrive at the answer:\n\n1. **Analyze", "", lek: true, open: true)
    lek("<|channel>thought\nDe gebruiker vraagt iets.<channel|>Het is maandag 16 november.", "Het is maandag 16 november.", lek: true)
    lek("Thinking Process:\n1. Analyze the request.\n2. Draft.\n\n**Final Answer:**\nOm 14:30.", "Om 14:30.", lek: true)
    lek("Thinking Process:\n1. Analyze the request: user wants", "", lek: true, open: true)
    lek("Here's a thinking process:\n1. x", "", lek: true, open: true)
    lek("<think>even nadenken</think>Ja, dat kan.", "Ja, dat kan.", lek: true)
    lek("De gebruiker vraagt iets.<channel|>Prima, morgen om 9 uur.", "Prima, morgen om 9 uur.", lek: true)
    lek("Hallo! Hoe gaat het?", "Hallo! Hoe gaat het?", lek: false)
    lek("Thought experiments zijn leuk.\nAntwoord:\nja", "Thought experiments zijn leuk.\nAntwoord:\nja", lek: false)
    lek("Het antwoord is 42.<turn|>", "Het antwoord is 42.", lek: false)
    check(Denklek.zichtbaar("<|chan") == "", "zichtbaar: half teken")
    check(Denklek.zichtbaar("Thinking") == "", "zichtbaar: begin van Thinking Process")
    check(Denklek.zichtbaar("The") == "The", "zichtbaar: gewoon begin", Denklek.zichtbaar("The"))
    check(Denklek.zichtbaar("Hoi") == "Hoi", "zichtbaar: hoi")
    check(Denklek.zichtbaar("<|channel>thought\nHmm") == "", "zichtbaar: open gedachte")
    check(Denklek.afbreken("<|channel>thought\n" + String(repeating: "a", count: 1600)), "afbreken: lange open gedachte")
    check(!Denklek.afbreken(String(repeating: "Gewoon antwoord. ", count: 120)), "niet afbreken: gewoon lang antwoord")
    check(Denklek.opnieuw("<|channel>thought\nHere's a thinking process"), "opnieuw: alleen gedachte")
    check(!Denklek.opnieuw("<|channel>thought\nx<channel|>Ja."), "niet opnieuw: wel antwoord")
    check(!Denklek.opnieuw(""), "niet opnieuw: leeg zonder gedachte")

    print("toets-datums: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
