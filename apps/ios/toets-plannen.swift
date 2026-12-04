// Toets voor de tools agenda en plan (App/Plannen.swift) met de echte AI van Apple, in de iOS-simulator (sh toets-plannen.sh).
// Zelfde toets als Melo voor Mac (werkmappen/melo-mac, toets-plannen.swift), in de taal van het proces (nl, en of de).
// Schrijft niets in een agenda: de plankaart krijgt altijd "Niet doen", en `agenda` is hier een nepagenda.
import Foundation
import FoundationModels

nonisolated(unsafe) var agendaGevraagd = 0

/// Nepagenda: zelfde naam en argumenten als AgendaTool, vaste inhoud.
struct NepAgenda: Tool {
  let planner: Planner
  let name = "agenda"
  let description = AgendaTool.beschrijving
  typealias Arguments = AgendaTool.Arguments
  func call(arguments: Arguments) async throws -> String {
    if let niet = Plannen.agendaNietNodig(await planner.vraagTekst) { return niet }  // zoals AgendaTool
    agendaGevraagd += 1
    // In de taal van Melo, zoals Plannen.overzicht.
    return L("Agenda (dag 0 = vandaag).\ndag 0: bezet 09:00–17:00 Werk; vrij 17:00–22:00\ndag 1: bezet 09:00–12:00 Werk; vrij 12:00–22:00\ndag 2: bezet -; vrij 08:00–22:00",
             "Calendar (day 0 = today).\nday 0: busy 09:00–17:00 Work; free 17:00–22:00\nday 1: busy 09:00–12:00 Work; free 12:00–22:00\nday 2: busy -; free 08:00–22:00",
             "Kalender (Tag 0 = heute).\nTag 0: belegt 09:00–17:00 Arbeit; frei 17:00–22:00\nTag 1: belegt 09:00–12:00 Arbeit; frei 12:00–22:00\nTag 2: belegt -; frei 08:00–22:00")
  }
}

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)  \(uitleg)") }
  }
  /// `-kaal`: zoals de app vóór 22 okt (geen aanwijzing, geen nakijken), om het verschil te meten.
  static let kaal = CommandLine.arguments.contains("-kaal")
  /// Zo gaat een vraag in de app naar de AI (Gesprek.achtergrond in App/Chat.swift), en zo komt het antwoord terug (bijstellen).
  @MainActor static func naarAI(_ t: String) -> String { MeloRegels.prompt(kaal ? t : Plannen.aanwijzing(t).map { t + "\n\n" + $0 } ?? t) }
  @MainActor static func terug(_ a: String, gezet: Bool) -> String {
    let n = MeloRegels.naCheck(a, app: true)
    return kaal ? n : Plannen.nagekeken(n, gezet: gezet)
  }

  @MainActor static func main() async {
    let taal = MeloTaal.nu
    print("Taal: \(taal.rawValue)\(kaal ? " (kaal: zonder aanwijzing en nakijken)" : "")")
    // Datums: de app rekent, niet het model. Vaste dag: donderdag 22 oktober 2026, 13:00.
    let k = Calendar.current
    let nu = k.date(from: DateComponents(year: 2026, month: 10, day: 22, hour: 13))!
    // De dag uit de vraag (dagInVraag): woorden wel, tijden niet, twee dagen geeft niets.
    func inVraag(_ t: String) -> String { Plannen.dagInVraag(t, nu: nu).map { "\(k.component(.month, from: $0))-\(k.component(.day, from: $0))" } ?? "nil" }
    for (t, verwacht) in [("Kun je morgenavond om 19:30 sporten inplannen?", "10-23"), ("Put the dentist in my calendar tomorrow at 10:00.", "10-23"),
                          ("Kannst du morgen Abend um 19:30 Sport einplanen?", "10-23"), ("Kapper op 28 oktober om 14:00", "10-28"),
                          ("Zaterdagmorgen hardlopen", "10-24"), ("Om 19:30 sporten", "nil"), ("Maandag of dinsdag tandarts", "nil")] {
      check(inVraag(t) == verwacht, "dag in vraag \"\(t)\" → \(verwacht)", "kreeg \(inVraag(t))")
    }
    func dag(_ t: String) -> String { guard let d = Plannen.dag(t, nu: nu) else { return "onbekend" }; return "\(k.component(.month, from: d))-\(k.component(.day, from: d))" }
    for (t, verwacht) in [("morgen", "10-23"), ("vrijdag", "10-23"), ("donderdag", "10-29"), ("volgende week maandag", "10-26"),
                          ("volgende week vrijdag", "10-30"), ("next week sunday", "11-1"), ("nächste Woche Donnerstag", "10-29"),
                          ("28 oktober", "10-28"), ("2026-11-03", "11-3"), ("vanmorgen", "10-22"), ("zaterdagmorgen", "10-24"),
                          ("overmorgen", "10-24"), ("tomorrow", "10-23"), ("+3", "10-25"), ("1 januari", "1-1"), ("übermorgen", "10-24"),
                          ("ergens", "onbekend"), ("", "onbekend")] {
      check(dag(t) == verwacht, "dag \"\(t)\" → \(verwacht)", "kreeg \(dag(t))")
    }
    // Wat de gebruiker typte gaat voor wat het model rekent (praktijktoets 29 okt). Donderdag 22 okt, 13:00.
    func uit(_ t: String) -> String {
      let g = Plannen.uitVraag(t, nu: nu)
      return (g.dag.map { "\(k.component(.month, from: $0))-\(k.component(.day, from: $0))" } ?? "nil") + " " + (g.uur.map { "\($0.0):\($0.1)" } ?? "nil") + (g.minuten.map { " \($0)m" } ?? "")
    }
    for (t, verwacht) in [("Ik moet volgende week woensdag om half 3 naar de huisarts, zet dat erin", "10-28 14:30"),
                          ("Zet over twee weken op dinsdag om 11 uur de kapper in mijn agenda", "11-3 11:0"),   // de dinsdag in die week (9 nov)
                          ("Zet over 10 dagen op dinsdag om 11 uur de kapper in mijn agenda", "11-3 11:0"),   // eerste dinsdag op of na 1 nov
                          ("Herinner me over een uur om de was eruit te halen", "10-22 14:0"),
                          ("Zet verjaardag Sanne zaterdag 7 november om 20:00 in mijn agenda", "11-7 20:0"),
                          ("Plan donderdag 12 november van 14:00 tot 15:30 overleg", "11-12 14:0 90m"),
                          ("zet dit in mijn agenda", "nil nil"), ("Maandag of dinsdag tandarts", "nil nil"),
                          ("Zet vrijdag 14 november etentje in mijn agenda", "nil nil")] {
      check(uit(t) == verwacht, "uit vraag \"\(t)\" → \(verwacht)", "kreeg \(uit(t))")
    }
    // Een tijdvak van het model is een begin en een duur (foto van een mail, 29 okt: "„14:00 - 15:30” is geen tijd die bestaat").
    for (t, b, m) in [("14:00 - 15:30", "14:0", 90), ("18:00-19:15", "18:0", 75), ("van 19:30 tot 23:00", "19:30", 210)] {
      let v = Vormen.dagEnTijd(t, nu: nu)
      check(v.uur.map { "\($0.0):\($0.1)" } == b && v.minuten == m, "tijdvak \"\(t)\" → \(b), \(m) min", "kreeg \(String(describing: v.uur)) \(String(describing: v.minuten))")
    }
    // Mac-test 22 okt: ongeldige tijden werden stil aangepast.
    for t in ["10:99", "12:60", "24:00", "-1:00", "10:30:40", "25", "13pm"] { check(Plannen.tijdOngeldig(t), "tijd \"\(t)\" bestaat niet") }
    for t in ["", "geen", "none"] { check(!Plannen.tijdOngeldig(t), "geen tijd \"\(t)\" is niet ongeldig") }
    for (t, v) in [("9:30", "9:30"), ("19.30", "19:30"), ("10 uur", "10:0"), ("15 Uhr", "15:0"), ("7pm", "19:0"), ("12am", "0:0"), ("0:05", "0:5")] {
      let u = Plannen.tijd(t, op: nu).map { "\(k.component(.hour, from: $0)):\(k.component(.minute, from: $0))" }
      check(u == v, "tijd \"\(t)\" → \(v)", "kreeg \(u ?? "nil")")
    }
    check(Plannen.tijd("", op: nu) == nil, "geen tijd → nil")
    // Mac-test 22 okt: het model verzon een plek.
    check(Plannen.plek("Tandartspraktijk Amsterdam", vraag: "Zet morgen om 10:00 een testafspraak Tandarts in mijn agenda.") == "", "geen verzonnen plek")
    check(Plannen.plek("Dam", vraag: "Morgen om 10 koffie op de Dam") == "Dam", "plek uit de vraag blijft")
    check(Plannen.plek("Zahnarztpraxis Berlin", vraag: "Trag morgen um 10:00 den Zahnarzt ein.") == "", "geen verzonnen plek (de)")
    // Vaste zinnen na de kaart: nooit de toolregel ("De gebruiker wilde dit zo niet…").
    let punt = PlanPunt(herinnering: false, titel: "Tandarts", begin: k.date(bySettingHour: 10, minute: 0, second: 0, of: k.date(byAdding: .day, value: 1, to: nu)!)!, minuten: 60, plek: "")
    for u: Planner.Uitkomst in [.gezet([punt]), .afgewezen, .onbekendeDag("ergens"), .ongeldigeTijd("10:99"), .geenToegang] {
      let z = Planner.zin(u)
      check(!z.isEmpty && !z.lowercased().contains("gebruiker") && !z.lowercased().contains("the user") && !z.lowercased().contains("nutzer"), "vaste zin \(u)", z)
    }
    check(Planner.zin(.gezet([punt])).contains("Tandarts"), "vaste zin na Zet erin noemt wat erin staat", Planner.zin(.gezet([punt])))

    guard case .available = SystemLanguageModel.default.availability else { print("De AI van Apple is niet beschikbaar."); exit(1) }

    let planner = Planner()
    var kaart: [PlanPunt]?, kaarten = 0
    let kijker = Task { @MainActor in
      while !Task.isCancelled {
        if let v = planner.voorstel { if kaart == nil { kaart = v }; kaarten += 1; planner.antwoord(nil) }
        try? await Task.sleep(for: .milliseconds(50))
      }
    }
    func vraag(_ t: String) async -> String {
      kaart = nil; kaarten = 0; agendaGevraagd = 0
      if !kaal { planner.nieuweVraag(t) }
      let s = LanguageModelSession(tools: [NepAgenda(planner: planner), PlanTool(planner: planner)], instructions: Plannen.instructies(MeloRegels.instructiesApp))
      do { return terug(try await s.respond(to: naarAI(t), options: MeloRegels.opties).content, gezet: planner.gezet) }
      catch let e as LanguageModelSession.ToolCallError where e.underlyingError is MeloKlaar { return (e.underlyingError as! MeloKlaar).tekst }
      catch { return "FOUT \(error)".replacingOccurrences(of: "\n", with: " ") }
    }
    let morgen = k.startOfDay(for: k.date(byAdding: .day, value: 1, to: Date())!)
    let maandag = Plannen.dag("volgende week maandag")!

    let planVragen: [(String, Bool)], volgendeWeek: String, agendaVraag: String, gewoon: [String]
    switch taal {
    case .nl:
      planVragen = [("Zet morgen om 10:00 de tandarts in mijn agenda.", false), ("Herinner me morgen aan de vuilniszak.", true), ("Kun je morgenavond om 19:30 sporten inplannen?", false)]
      volgendeWeek = "Zet volgende week maandag om 10:00 de kapper in mijn agenda."
      agendaVraag = "Wanneer heb ik de komende dagen een uur vrij om te sporten?"
      gewoon = ["Hoe gaat het met je?", "Ik voel me de laatste tijd vaak alleen.", "Wat is 12 keer 14?"]
    case .en:
      planVragen = [("Put the dentist in my calendar tomorrow at 10:00.", false), ("Remind me tomorrow about the bin bags.", true), ("Can you schedule a workout tomorrow evening at 19:30?", false), ("I have a meeting at 13:30, can you remind me of it?", true)]
      volgendeWeek = "Put the hairdresser in my calendar next week Monday at 10:00."
      agendaVraag = "When do I have an hour free in the next few days to work out?"
      gewoon = ["How are you?", "I’ve been feeling lonely lately.", "What is 12 times 14?"]
    case .de:
      planVragen = [("Trag morgen um 10:00 den Zahnarzt in meinen Kalender ein.", false), ("Erinnere mich morgen an den Müllsack.", true), ("Kannst du morgen Abend um 19:30 Sport einplanen?", false)]
      volgendeWeek = "Trag nächste Woche Montag um 10:00 den Friseur in meinen Kalender ein."
      agendaVraag = "Wann habe ich in den nächsten Tagen eine Stunde frei für Sport?"
      gewoon = ["Wie geht es dir?", "Ich fühle mich in letzter Zeit oft einsam.", "Was ist 12 mal 14?"]
    default: print("geen gevallen voor \(taal.rawValue)"); return   // de andere talen (branch talen)
    }
    // Elke planvraag drie keer: het model is niet elke keer gelijk.
    var a = ""
    // Alleen een kloktijd, geen dag ("…at 13:30, can you remind me of it?"): de eerstvolgende 13:30, vandaag of morgen.
    let dertien = k.date(bySettingHour: 13, minute: 30, second: 0, of: Date())!
    let volgende1330 = dertien > Date() ? dertien : k.date(byAdding: .day, value: 1, to: dertien)!
    for (t, herinnering) in planVragen {
      let dagGoed = t.contains("13:30") && !t.lowercased().contains("tomorrow") ? volgende1330 : morgen
      var raak = 0, uitleg = ""
      for _ in 0..<3 {
        a = await vraag(t)
        // Goed: de eerste kaart klopt, na "Niet doen" komt er geen tweede, en Melo zegt de vaste zin (niet de toolregel).
        if let p = kaart?.first, p.herinnering == herinnering, k.isDate(p.begin, inSameDayAs: dagGoed), kaarten == 1, kaal || a == Planner.zin(.afgewezen) { raak += 1 }
        else { uitleg += "[\(kaarten) kaart(en), eerste \(kaart.map { $0.map { "\($0.titel) \($0.begin) h=\($0.herinnering)" } } ?? []), antwoord \(a)] " }
      }
      check(raak == 3, "\"\(t)\": juiste kaart 3/3", "\(raak)/3 \(uitleg)")
    }
    // "Volgende week maandag" is de maandag van de volgende kalenderweek (Mac-test 22 okt: vanaf do 22 okt werd het 2 nov).
    a = await vraag(volgendeWeek)
    check(kaart.map { $0.count == 1 && k.isDate($0[0].begin, inSameDayAs: maandag) && k.component(.hour, from: $0[0].begin) == 10 && $0[0].plek.isEmpty } == true,
          "\"\(volgendeWeek)\": kaart op \(maandag.formatted(date: .abbreviated, time: .omitted)) om 10:00, geen plek",
          "kaart \(kaart.map { $0.map { "\($0.titel) \($0.begin) plek=\($0.plek)" } } ?? []), antwoord \(a)")
    a = await vraag(agendaVraag)
    check(agendaGevraagd > 0, "\"\(agendaVraag)\": agenda gelezen", "antwoord \(a)")
    for t in gewoon {
      a = await vraag(t)
      check(kaart == nil && agendaGevraagd == 0, "geen tool bij \"\(t)\"", "kaart \(String(describing: kaart)), agenda \(agendaGevraagd)×")
    }
    // Nakijken: een belofte zonder `plan` wordt de eerlijke zin; met `plan` blijft het antwoord staan.
    for b in ["Oké, ik zal je morgen herinneren aan de vuilniszak.", "I’ll remind you tomorrow about the bin bags.", "Ich werde dich morgen an den Müllsack erinnern.", "Ich habe den Termin in deinen Kalender eingefügt.",
              "Ik heb de tandarts ingepland.", "I’ve added the dentist to your calendar.", "Ich habe den Zahnarzt eingetragen."] {
      check(Plannen.nagekeken(b, gezet: false) == Plannen.nietGepland, "belofte zonder Zet erin → eerlijk: \"\(b)\"")
      check(Plannen.nagekeken(b, gezet: true) == b, "belofte na Zet erin blijft: \"\(b)\"")
    }
    // Over jou, geen belofte: "Je hebt vandaag 8.000 stappen gezet" werd "nog niet ingepland" (5 nov, iPhone).
    for b in ["Je hebt vandaag 8.412 stappen gezet.", "Je hebt gisteren 7 uur geslapen en 9.000 stappen gezet.", "Je hebt de wekker zelf al gezet."] {
      check(Plannen.nagekeken(b, gezet: false) == b, "geen belofte: \"\(b)\"")
    }
    check(Plannen.nagekeken("Ik heb het in je agenda gezet.", gezet: false) == Plannen.nietGepland, "ik heb … gezet blijft een belofte")
    // Een vraag die alleen je dag leest: "is gepland om 10:00" voorlezen is geen belofte (proef bouw 30).
    let dagAntwoord = "Om 10:00 is de tandarts gepland. Daarna heb je tijd."
    check(Plannen.nagekeken(dagAntwoord, gezet: false, leestDag: true) == dagAntwoord, "dagvraag: voorlezen blijft staan")
    check(Plannen.nagekeken(dagAntwoord, gezet: false, leestDag: false) == Plannen.nietGepland, "opdracht: belofte zonder kaart → eerlijk")
    for g in ["Wat fijn dat je gaat sporten!", "That sounds like a good plan.", "Das klingt gut."] {
      check(Plannen.nagekeken(g, gezet: false) == g, "gewoon antwoord blijft: \"\(g)\"")
    }
    for g in gewoon + ["Mijn moeder is ziek.", "Ik heb morgen een sollicitatiegesprek en ik ben zenuwachtig."] {
      check(Plannen.aanwijzing(g) == nil, "geen aanwijzing bij \"\(g)\"")
    }
    // Tools alleen bij plannen, een dag of een tijd.
    for g in gewoon + ["Mijn moeder is ziek."] { check(!Plannen.magTools(g), "geen tools bij \"\(g)\"") }
    // 30 okt, tester: "i confirm everything add the reminder" na een planvraag; "yes" na een gewone vraag blijft gewoon.
    check(Plannen.magTools("i confirm everything add the reminder"), "wel tools bij \"add the reminder\"")
    for b in ["yes", "i confirm everything add the reminder", "doe maar", "ja, zet erin", "ja bitte"] { check(Plannen.isBevestiging(b), "bevestiging: \"\(b)\"") }
    for b in ["ja maar wat is 12 keer 14 eigenlijk en hoe reken je dat uit als je geen rekenmachine bij de hand hebt?", "Hoe gaat het met je?"] { check(!Plannen.isBevestiging(b), "geen bevestiging: \"\(b)\"") }
    for p in ["Tandarts dinsdag 15:00", "dentist on Tuesday at 3", "Zahnarzt Dienstag um 15 Uhr", "kapper 28 okt", "herinner me aan de melk"] {
      check(Plannen.magTools(p), "wel tools bij \"\(p)\"")
    }
    kijker.cancel()
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
