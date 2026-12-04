// Toetst TijdVoorstel.swift (18 nov 2026, dagfuncties stap 6): drie vrije tijden op drie werkdagen vanaf morgen, nooit over een
// bezet blok (15 min marge), binnen 9 tot 18; herkennen van "wanneer kun je" en "kunnen we verzetten" in NL, EN en DE, en de
// zin voor het concept in de taal van de mail. Ook wat NIET mag: vandaag, weekend, over een blok, na 18:00, reclame.
// Draai: sh toets-tijdvoorstel.sh
import Foundation

@main struct ToetsTijdVoorstel {
  static var goed = 0, fout = 0
  static func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") }
  }
  static let k: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!; return c }()
  static func t(_ m: Int, _ d: Int, _ u: Int, _ mi: Int = 0) -> Date { k.date(from: DateComponents(year: 2026, month: m, day: d, hour: u, minute: mi))! }
  static func blok(_ a: Date, _ b: Date) -> DateInterval { DateInterval(start: a, end: b) }
  static let nu = t(11, 18, 9)   // woensdag

  static func main() {
    func vs(_ bezet: [DateInterval], nu: Date = nu, min: Int = 60) -> [DateInterval] {
      TijdVoorstel.voorstellen(bezet: bezet, nu: nu, minuten: min, kalender: k)
    }
    // MARK: voorstellen
    let a = vs([blok(t(11, 19, 9), t(11, 19, 12)), blok(t(11, 20, 8, 30), t(11, 20, 9, 20))])
    zie("drie tijden", a.count == 3, "\(a)")
    zie("donderdag na het blok + marge: 12:15", a.first?.start == t(11, 19, 12, 15), "\(String(describing: a.first))")
    zie("vrijdag na 9:20 + marge, op het kwartier: 9:45", a.count > 1 && a[1].start == t(11, 20, 9, 45), "\(a)")
    zie("weekend overgeslagen: maandag 9:00", a.count > 2 && a[2].start == t(11, 23, 9), "\(a)")
    zie("drie verschillende dagen", Set(a.map { k.startOfDay(for: $0.start) }).count == 3)
    zie("nooit vandaag, ook al is vandaag vrij", !a.contains { k.isDate($0.start, inSameDayAs: nu) })
    zie("duur 60 minuten", a.allSatisfy { $0.duration == 3600 })
    let b = vs([blok(t(11, 19, 9), t(11, 19, 18))])
    zie("hele dag bezet: donderdag overgeslagen", b.first?.start == t(11, 20, 9), "\(String(describing: b.first))")
    let c = vs([blok(t(11, 19, 9), t(11, 19, 10)), blok(t(11, 19, 11), t(11, 19, 12))], min: 30)
    zie("30 min past tussen twee blokken: 10:15", c.first?.start == t(11, 19, 10, 15), "\(String(describing: c.first))")
    let d = vs([blok(t(11, 19, 9), t(11, 19, 10)), blok(t(11, 19, 11), t(11, 19, 12))])
    zie("60 min past daar niet: 12:15", d.first?.start == t(11, 19, 12, 15), "\(String(describing: d.first))")
    let e = vs([blok(t(11, 19, 9), t(11, 19, 17, 10))])
    zie("na het blok past het niet meer vóór 18:00: volgende dag", e.first?.start == t(11, 20, 9), "\(String(describing: e.first))")
    let f = vs([blok(t(11, 19, 8), t(11, 19, 8, 45))])
    zie("blok eindigt 8:45: 9:00 mag precies", f.first?.start == t(11, 19, 9), "\(String(describing: f.first))")
    let g = vs([], nu: t(11, 20, 17))
    zie("vrijdagmiddag: eerst maandag", g.first?.start == t(11, 23, 9), "\(String(describing: g.first))")
    zie("nooit over een blok (met marge)", a.allSatisfy { s in ![blok(t(11, 19, 9), t(11, 19, 12))].contains { $0.start < s.end.addingTimeInterval(900) && $0.end > s.start.addingTimeInterval(-900) } })
    zie("alles binnen 9 tot 18", (a + c + d + e).allSatisfy { k.component(.hour, from: $0.start) >= 9 && $0.end <= k.date(bySettingHour: 18, minute: 0, second: 0, of: $0.start)! })

    // MARK: herkennen
    func h(_ s: String) -> String { TijdVoorstel.herken(s).map { $0.soort.rawValue + "/" + $0.taal } ?? "nil" }
    zie("nl: wanneer kun je", h("Hoi Robin, wanneer kun je volgende week even bellen?") == "tijdVragen/nl", h("Hoi Robin, wanneer kun je volgende week even bellen?"))
    zie("nl: heb je tijd", h("Heb je donderdag of vrijdag tijd voor een kop koffie?") == "tijdVragen/nl")
    zie("en: when are you free", h("When are you free next week for a quick call?") == "tijdVragen/en")
    zie("en: your availability", h("Please let me know your availability for a demo.") == "tijdVragen/en")
    zie("de: wann hast du Zeit", h("Wann hast du nächste Woche Zeit?") == "tijdVragen/de")
    zie("nl: verzetten", h("Kunnen we de afspraak van donderdag verzetten? Wanneer kun je dan?") == "verzetten/nl")
    zie("en: reschedule", h("Something came up, could we reschedule our call?") == "verzetten/en")
    zie("de: verschieben", h("Können wir den Termin am Freitag verschieben?") == "verzetten/de")
    zie("niet: reclame", h("Wanneer heb jij tijd voor een gratis proefles? Nu 50% korting!") == "nil")
    zie("niet: gewone mededeling", h("Ter info: de meeting van donderdag staat.") == "nil")
    zie("niet: vraag over iets anders", h("Wanneer is de ouderavond precies?") == "nil")

    // MARK: zin
    let drie = [blok(t(11, 24, 9), t(11, 24, 10)), blok(t(11, 25, 10, 30), t(11, 25, 11, 30)), blok(t(11, 26, 14), t(11, 26, 15))]
    zie("zin nl", TijdVoorstel.zin(drie, soort: .tijdVragen, taal: "nl", kalender: k) == "Ik kan op dinsdag 24 november om 9:00, woensdag 25 november om 10:30 of donderdag 26 november om 14:00. Past een van deze?",
        TijdVoorstel.zin(drie, soort: .tijdVragen, taal: "nl", kalender: k) ?? "nil")
    zie("zin en verzetten", TijdVoorstel.zin(drie, soort: .verzetten, taal: "en", kalender: k) == "Happy to reschedule. I'm free on Tuesday 24 November at 9:00, Wednesday 25 November at 10:30 or Thursday 26 November at 14:00. Does one of these work for you?",
        TijdVoorstel.zin(drie, soort: .verzetten, taal: "en", kalender: k) ?? "nil")
    zie("zin de", TijdVoorstel.zin(drie, soort: .tijdVragen, taal: "de", kalender: k) == "Ich kann am Dienstag, 24. November um 9:00 Uhr, Mittwoch, 25. November um 10:30 Uhr oder Donnerstag, 26. November um 14:00 Uhr. Passt dir einer davon?",
        TijdVoorstel.zin(drie, soort: .tijdVragen, taal: "de", kalender: k) ?? "nil")
    zie("zin zonder tijden: nil", TijdVoorstel.zin([], soort: .tijdVragen, taal: "nl", kalender: k) == nil)

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
