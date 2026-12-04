// Toets voor Melo-taken (Taken.swift) met de echte AI van Apple op deze Mac (sh toets-taken.sh). Zelfde toets als op de
// iPhone (melo-ios, branch taken), zelfde verwachtingen.
// In de taal van het proces (nl, en of de). Schrijft niets in een agenda: de agenda is hier nep.
// 1. Herkennen: is het een taak, welke soort, hoe vaak, hoe laat, hoeveel keer (de app, zonder model).
// 2. Van doel naar taak met het model (Taken.maak): de activiteit en de vaste vraag.
// 3. Vrije tijd kiezen (Taken.kies) op een nepagenda: verspreid, nooit over een afspraak heen.
// 4. Samenvatten en nakijken (Taken.vat, Taken.klopt): geen verzonnen tijden.
import Foundation
import FoundationModels

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)  \(uitleg)") }
  }

  struct Geval { let doel: String; let soort: TaakSoort?; let herhaling: Herhaling; let tijd: (Int, Int)?; let aantal: Int }

  static func gevallen(_ t: MeloTaal) -> [Geval] {
    switch t {
    case .nl: return [
      Geval(doel: "Elke ochtend om 7:30: wat staat er vandaag in mijn agenda?", soort: .overzicht, herhaling: .dagelijks, tijd: (7, 30), aantal: 1),
      Geval(doel: "geef me elke ochtend om 8 een dagoverzicht", soort: .overzicht, herhaling: .dagelijks, tijd: (8, 0), aantal: 1),
      Geval(doel: "Plan deze week drie keer sporten waar ik tijd heb", soort: .inplannen, herhaling: .eenmalig, tijd: nil, aantal: 3),
      Geval(doel: "Zoek volgende week twee keer een half uur om te lezen in mijn vrije tijd", soort: .inplannen, herhaling: .eenmalig, tijd: nil, aantal: 2),
      Geval(doel: "Elke zondagavond: wat heb ik de komende week gepland?", soort: .terugblik, herhaling: .wekelijks, tijd: (19, 0), aantal: 1),
      Geval(doel: "Geef me elke avond om 22 uur een tip om beter te slapen", soort: .vraag, herhaling: .dagelijks, tijd: (22, 0), aantal: 1),
      Geval(doel: "Iedere maandag om 8:15 een korte motiverende zin voor de week", soort: .vraag, herhaling: .wekelijks, tijd: (8, 15), aantal: 1),
      Geval(doel: "Plan elke week 3x hardlopen waar ik tijd heb", soort: .inplannen, herhaling: .wekelijks, tijd: nil, aantal: 3),
      // Geen taak: gewone vragen en gewoon plannen (gratis, de tool plan).
      Geval(doel: "Wat staat er vandaag in mijn agenda?", soort: nil, herhaling: .eenmalig, tijd: nil, aantal: 1),
      Geval(doel: "Herinner me morgen om 9 uur aan de tandarts", soort: nil, herhaling: .eenmalig, tijd: nil, aantal: 1),
      Geval(doel: "Hoe kan ik beter slapen?", soort: nil, herhaling: .eenmalig, tijd: nil, aantal: 1),
    ]
    case .en: return [
      Geval(doel: "Every morning at 7:30: what's on my calendar today?", soort: .overzicht, herhaling: .dagelijks, tijd: (7, 30), aantal: 1),
      Geval(doel: "Give me a daily overview every morning at 8", soort: .overzicht, herhaling: .dagelijks, tijd: (8, 0), aantal: 1),
      Geval(doel: "Schedule three workouts this week when I have time", soort: .inplannen, herhaling: .eenmalig, tijd: nil, aantal: 3),
      Geval(doel: "Find two times next week in my free time to read for half an hour", soort: .inplannen, herhaling: .eenmalig, tijd: nil, aantal: 2),
      Geval(doel: "Every Sunday evening: what have I planned for the week ahead?", soort: .terugblik, herhaling: .wekelijks, tijd: (19, 0), aantal: 1),
      Geval(doel: "Every evening at 10 pm give me a tip to sleep better", soort: .vraag, herhaling: .dagelijks, tijd: (22, 0), aantal: 1),
      Geval(doel: "Every Monday at 8:15 a short motivating line for the week", soort: .vraag, herhaling: .wekelijks, tijd: (8, 15), aantal: 1),
      Geval(doel: "Every week plan 3x running when I'm free", soort: .inplannen, herhaling: .wekelijks, tijd: nil, aantal: 3),
      Geval(doel: "What's on my calendar today?", soort: nil, herhaling: .eenmalig, tijd: nil, aantal: 1),
      Geval(doel: "Remind me tomorrow at 9 about the dentist", soort: nil, herhaling: .eenmalig, tijd: nil, aantal: 1),
      Geval(doel: "How can I sleep better?", soort: nil, herhaling: .eenmalig, tijd: nil, aantal: 1),
    ]
    case .de: return [
      Geval(doel: "Jeden Morgen um 7:30: was steht heute in meinem Kalender?", soort: .overzicht, herhaling: .dagelijks, tijd: (7, 30), aantal: 1),
      Geval(doel: "Gib mir jeden Morgen um 8 einen Tagesüberblick", soort: .overzicht, herhaling: .dagelijks, tijd: (8, 0), aantal: 1),
      Geval(doel: "Plane diese Woche dreimal Sport, wenn ich Zeit habe", soort: .inplannen, herhaling: .eenmalig, tijd: nil, aantal: 3),
      Geval(doel: "Such nächste Woche zweimal eine halbe Stunde zum Lesen in meiner Freizeit", soort: .inplannen, herhaling: .eenmalig, tijd: nil, aantal: 2),
      Geval(doel: "Jeden Sonntagabend: was habe ich für die kommende Woche geplant?", soort: .terugblik, herhaling: .wekelijks, tijd: (19, 0), aantal: 1),
      Geval(doel: "Gib mir jeden Abend um 22 Uhr einen Tipp, um besser zu schlafen", soort: .vraag, herhaling: .dagelijks, tijd: (22, 0), aantal: 1),
      Geval(doel: "Jeden Montag um 8:15 ein kurzer motivierender Satz für die Woche", soort: .vraag, herhaling: .wekelijks, tijd: (8, 15), aantal: 1),
      Geval(doel: "Plane jede Woche 3x Laufen, wenn ich Zeit habe", soort: .inplannen, herhaling: .wekelijks, tijd: nil, aantal: 3),
      Geval(doel: "Was steht heute in meinem Kalender?", soort: nil, herhaling: .eenmalig, tijd: nil, aantal: 1),
      Geval(doel: "Erinnere mich morgen um 9 an den Zahnarzt", soort: nil, herhaling: .eenmalig, tijd: nil, aantal: 1),
      Geval(doel: "Wie kann ich besser schlafen?", soort: nil, herhaling: .eenmalig, tijd: nil, aantal: 1),
    ]
    default: return []   // de andere talen (branch talen): nog geen gevallen
    }
  }

  /// Woensdag 22 oktober 2026, 10:00.
  static let nu: Date = { var c = DateComponents(); c.year = 2026; c.month = 10; c.day = 22; c.hour = 10; return Calendar.current.date(from: c)! }()
  static func op(_ dag: Int, _ u: Int, _ m: Int = 0) -> Date {
    let d = Calendar.current.date(byAdding: .day, value: dag, to: Calendar.current.startOfDay(for: nu))!
    return Calendar.current.date(bySettingHour: u, minute: m, second: 0, of: d)!
  }
  /// Nepagenda van vijf dagen: werk overdag, op dag 1 's avonds bezet, dag 3 helemaal vol tot 22:00.
  static var nepAgenda: [AgendaDag] {
    let k = Calendar.current
    let afspraken: [[Afspraak]] = [
      [Afspraak(begin: op(0, 9), eind: op(0, 17), titel: "Werk"), Afspraak(begin: op(0, 18, 30), eind: op(0, 19, 30), titel: "Etentje")],
      [Afspraak(begin: op(1, 9), eind: op(1, 17), titel: "Werk"), Afspraak(begin: op(1, 17, 30), eind: op(1, 22), titel: "Verjaardag")],
      [Afspraak(begin: op(2, 13), eind: op(2, 14), titel: "Tandarts")],
      [Afspraak(begin: op(3, 8), eind: op(3, 22), titel: "Uitje")],
      [],
    ]
    return afspraken.enumerated().map { i, a in
      let dag = k.date(byAdding: .day, value: i, to: k.startOfDay(for: nu))!
      return AgendaDag(dag: dag, afspraken: a, vrij: Taken.vrij(a, dag: dag, nu: nu))
    }
  }

  @MainActor static func main() async {
    let taal = MeloTaal.nu
    print("== Melo-taken, taal \(taal.rawValue), model \(SystemLanguageModel.default.availability)")

    print("\n-- 1. Herkennen (de app)")
    // "Mijn taken" opent de lijst (ChatView.facturen); een vraag over taken voor iets anders gaat naar Melo.
    for v in ["mijn taken", "Toon mijn taken", "welke taken heb ik?", "show my tasks", "meine Aufgaben"] { check(Taken.isLijstVraag(v), "lijst: \(v)") }
    for v in ["welke taken moet ik doen voor de verhuizing?", "maak een takenlijst voor de verhuizing", "what tasks should I do first?"] { check(!Taken.isLijstVraag(v), "geen lijst: \(v)", "opende de lijst") }
    for g in gevallen(taal) {
      let isTaak = Taken.isTaak(g.doel)
      guard let soort = g.soort else { check(!isTaak, "geen taak: \(g.doel)", "werd een taak"); continue }
      check(isTaak, "taak: \(g.doel)")
      check(Taken.soort(g.doel) == soort, "  soort \(soort.rawValue)", "kreeg \(Taken.soort(g.doel).rawValue)")
      check(Taken.herhaling(g.doel) == g.herhaling, "  herhaling \(g.herhaling.rawValue)", "kreeg \(Taken.herhaling(g.doel).rawValue)")
      if let t = g.tijd { let w = Taken.tijd(g.doel, soort: soort); check(w == t, "  tijd \(t.0):\(t.1)", "kreeg \(w.0):\(w.1)") }
      if soort == .inplannen { check(Taken.aantal(g.doel) == g.aantal, "  aantal \(g.aantal)", "kreeg \(Taken.aantal(g.doel))") }
    }

    print("\n-- 2. Van doel naar taak (met het model)")
    for g in gevallen(taal) where g.soort == .inplannen || g.soort == .vraag {
      let begin = Date()
      let t = await Taken.maak(g.doel)
      let s = String(format: "%.1f", Date().timeIntervalSince(begin))
      if g.soort == .inplannen {
        check(!t.activiteit.isEmpty && t.activiteit.count <= 30, "inplannen \"\(g.doel)\" → \(t.activiteit) (\(t.minuten) min, \(t.aantal)x, \(s) s)")
      } else {
        check(!t.vraag.isEmpty && t.vraag.count <= 200, "vraag \"\(g.doel)\" → \(t.titel): \(t.vraag) (\(s) s)")
      }
      check(t.herhaling == .eenmalig ? t.volgende == nil : (t.volgende.map { $0 > Date() } ?? false), "  volgende: \(t.volgende.map { "\($0)" } ?? "meteen")")
    }

    print("\n-- 3. Vrije tijd kiezen (nepagenda, woensdag 10:00)")
    let agenda = nepAgenda
    for (n, minuten, verwacht) in [(3, 60, 3), (2, 30, 2), (5, 60, 4), (5, 90, 3)] {
      let gekozen = Taken.kies(aantal: n, minuten: minuten, uit: agenda)
      let dagen = Set(gekozen.map { Calendar.current.startOfDay(for: $0) })
      let botst = gekozen.contains { s in
        let e = s.addingTimeInterval(TimeInterval(minuten * 60))
        return agenda.flatMap(\.afspraken).contains { $0.begin < e && $0.eind > s }
      }
      let binnen = gekozen.allSatisfy { s in
        let u = Calendar.current.component(.hour, from: s)
        return u >= 8 && s.addingTimeInterval(TimeInterval(minuten * 60)) <= Calendar.current.date(bySettingHour: 22, minute: 0, second: 0, of: s)! && s >= nu
      }
      let f = DateFormatter(); f.dateFormat = "EEE HH:mm"
      check(!botst && binnen && dagen.count == gekozen.count && gekozen.count == verwacht,
            "\(n)x \(minuten) min → \(gekozen.map { f.string(from: $0) }.joined(separator: ", "))", "botst=\(botst) binnen=\(binnen)")
    }

    print("\n-- 4. Nakijken")
    check(!Taken.klopt("Je hebt om 11:00 een afspraak met Sanne.", met: [agenda[0]]), "verzonnen tijd 11:00 wordt gevangen")
    check(Taken.klopt("Je werkt van 09:00 tot 17:00 en eet om 18:30.", met: [agenda[0]]), "echte tijden komen erdoor")
    check(!Taken.klopt("Vandaag werk ik van 09:00 tot 17:00.", met: [agenda[0]]), "ik-vorm wordt gevangen")
    check(!Taken.klopt("You have dinner at 6 PM.", met: [agenda[0]]), "6 PM (18:00) staat er niet: gevangen")
    let vrijFout = L("Je hebt vrijdag een hele dag vrij, want je verjaardag is.", "On Friday you are free all day.", "Am Sonntag und Montag bist du frei.")
    check(!Taken.klopt(vrijFout, met: agenda), "een volle dag 'vrij' noemen wordt gevangen")
    let vrijGoed = L("Maandag heb je niets gepland.", "On Monday you have nothing planned.", "Am Montag hast du nichts geplant.")
    check(Taken.klopt(vrijGoed, met: agenda), "een lege dag 'vrij' noemen komt erdoor")
    check(!Taken.klopt(L("Dinsdag is rustig.", "Tuesday is quiet.", "Dienstag ist ruhig."), met: agenda), "een dag buiten de week wordt gevangen")
    check(Taken.klopt("You have dinner at 6:30 PM.", met: [agenda[0]]), "6:30 PM (18:30) komt erdoor")
    for (v, w) in [("Geef me elke avond om 22 uur een tip om beter te slapen", "Geef me een tip om beter te slapen"),
                   ("Every evening at 10 pm give me a tip to sleep better", "Give me a tip to sleep better"),
                   ("Gib mir jeden Abend um 22 Uhr einen Tipp, um besser zu schlafen", "Gib mir einen Tipp, um besser zu schlafen")] {
      check(Taken.zonderMoment(v) == w, "zonder moment: \(Taken.zonderMoment(v))", "verwacht \(w)")
    }
    check(!Taken.klopt("Om 9:00 begint je dag.", met: [agenda[4]]), "lege dag met een tijd wordt gevangen")
    var eigen = 0
    for i in 0..<3 {
      let (tekst, zelf) = await Taken.vat([agenda[0]], soort: .overzicht)
      if zelf { eigen += 1; print("   afgekeurd: \(Taken.afgekeurd ?? "-")") }
      check(Taken.klopt(tekst, met: [agenda[0]]), "overzicht \(i + 1)\(zelf ? " (door de app)" : ""): \(tekst)")
    }
    let (week, weekZelf) = await Taken.vat(agenda, soort: .terugblik)
    if weekZelf { print("   afgekeurd: \(Taken.afgekeurd ?? "-")") }
    check(Taken.klopt(week, met: agenda), "terugblik\(weekZelf ? " (door de app)" : ""): \(week)")
    print("   model-samenvatting afgekeurd: \(eigen) van 3")

    print("\n== \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
