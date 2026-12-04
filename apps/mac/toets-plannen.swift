// Toets voor de tools agenda en plan (Plannen.swift) met de echte AI van Apple op deze Mac. Schrijft niets in je agenda:
// de plankaart krijgt altijd "Niet doen", en `agenda` is hier een nepagenda. Draaien: sh toets-plannen.sh (~1 minuut).
import Foundation
import FoundationModels

nonisolated(unsafe) var agendaGevraagd = 0

/// Nepagenda: zelfde naam en argumenten als AgendaTool, vaste inhoud, leest je echte agenda niet.
struct NepAgenda: Tool {
  let name = "agenda"
  let planner: Planner
  let description = AgendaTool.beschrijving
  typealias Arguments = AgendaTool.Arguments
  func call(arguments: Arguments) async throws -> String {
    if let niet = Plannen.agendaNietNodig(await planner.vraagTekst) { return niet }  // zoals AgendaTool
    agendaGevraagd += 1
    return L("Agenda (dag 0 = vandaag).\ndag 0: bezet 09:00–17:00 Werk; vrij 17:00–22:00\ndag 1: bezet 09:00–12:00 Werk; vrij 12:00–22:00\ndag 2: bezet -; vrij 08:00–22:00",
             "Calendar (day 0 = today).\nday 0: busy 09:00–17:00 Work; free 17:00–22:00\nday 1: busy 09:00–12:00 Work; free 12:00–22:00\nday 2: busy -; free 08:00–22:00")
  }
}

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)  \(uitleg)") }
  }

  @MainActor static func main() async {
#if canImport(MLXLLM)
    await Gemma.voorToets()   // de Gemma-bouw van deze toets (gemma-toets.sh): eerst ophalen en laden, zoals de app
#endif
    // Datums: de app rekent, niet het model. Vaste dag: donderdag 22 oktober 2026, 13:00.
    let k = Calendar.current
    let nu = k.date(from: DateComponents(year: 2026, month: 10, day: 22, hour: 13))!
    func dag(_ t: String) -> String { guard let d = Plannen.dag(t, nu: nu) else { return "onbekend" }; return "\(k.component(.month, from: d))-\(k.component(.day, from: d))" }
    for (t, verwacht) in [("morgen", "10-23"), ("vrijdag", "10-23"), ("donderdag", "10-29"), ("volgende week maandag", "10-26"), ("volgende week vrijdag", "10-30"), ("next week sunday", "11-1"),
                          ("28 oktober", "10-28"), ("2026-11-03", "11-3"), ("vanmorgen", "10-22"), ("zaterdagmorgen", "10-24"),
                          ("overmorgen", "10-24"), ("tomorrow", "10-23"), ("+3", "10-25"), ("1 januari", "1-1"), ("ergens", "onbekend")] {
      check(dag(t) == verwacht, "dag \"\(t)\" → \(verwacht)", "kreeg \(dag(t))")
    }
    // De dag uit de vraag (dagInVraag): woorden wel, tijden niet, twee dagen geeft niets.
    func inVraag(_ t: String) -> String { Plannen.dagInVraag(t, nu: nu).map { "\(k.component(.month, from: $0))-\(k.component(.day, from: $0))" } ?? "nil" }
    for (t, verwacht) in [("Kun je morgenavond om 19:30 sporten inplannen?", "10-23"), ("Put the dentist in my calendar tomorrow at 10:00.", "10-23"),
                          ("Kapper op 28 oktober om 14:00", "10-28"), ("Zaterdagmorgen hardlopen", "10-24"), ("Om 19:30 sporten", "nil"),
                          ("Maandag of dinsdag tandarts", "nil")] {
      check(inVraag(t) == verwacht, "dag in vraag \"\(t)\" → \(verwacht)", "kreeg \(inVraag(t))")
    }
    // Wat de gebruiker typte gaat voor wat het model rekent (praktijktoets iPhone 29 okt). Donderdag 22 okt, 13:00.
    func uit(_ t: String) -> String {
      let g = Plannen.uitVraag(t, nu: nu)
      return (g.dag.map { "\(k.component(.month, from: $0))-\(k.component(.day, from: $0))" } ?? "nil") + " " + (g.uur.map { "\($0.0):\($0.1)" } ?? "nil") + (g.minuten.map { " \($0)m" } ?? "")
    }
    for (t, verwacht) in [("Ik moet volgende week woensdag om half 3 naar de huisarts, zet dat erin", "10-28 14:30"),
                          ("Zet over twee weken op dinsdag om 11 uur de kapper in mijn agenda", "11-3 11:0"),
                          ("Herinner me over een uur om de was eruit te halen", "10-22 14:0"),
                          ("Zet verjaardag Sanne zaterdag 7 november om 20:00 in mijn agenda", "11-7 20:0"),
                          ("Plan donderdag 12 november van 14:00 tot 15:30 overleg", "11-12 14:0 90m"),
                          ("zet dit in mijn agenda", "nil nil"), ("Maandag of dinsdag tandarts", "nil nil"),
                          ("Zet vrijdag 14 november etentje in mijn agenda", "nil nil")] {
      check(uit(t) == verwacht, "uit vraag \"\(t)\" → \(verwacht)", "kreeg \(uit(t))")
    }
    // Een tijdvak van het model is een begin en een duur (foto van een mail: "„14:00 - 15:30” is geen tijd die bestaat").
    for (t, b, m) in [("14:00 - 15:30", "14:0", 90), ("18:00-19:15", "18:0", 75), ("van 19:30 tot 23:00", "19:30", 210)] {
      let v = Vormen.dagEnTijd(t, nu: nu)
      check(v.uur.map { "\($0.0):\($0.1)" } == b && v.minuten == m, "tijdvak \"\(t)\" → \(b), \(m) min", "kreeg \(String(describing: v.uur)) \(String(describing: v.minuten))")
    }
    // Tools alleen bij plannen, een dag of een tijd.
    for g in ["Hoe gaat het met je?", "Ik voel me de laatste tijd vaak alleen.", "Wat is 12 keer 14?", "Mijn moeder is ziek."] { check(!Plannen.magTools(g), "geen tools bij \"\(g)\"") }
    for p in ["Tandarts dinsdag 15:00", "dentist on Tuesday at 3", "kapper 28 okt", "herinner me aan de melk"] { check(Plannen.magTools(p), "wel tools bij \"\(p)\"") }
    let negen = Plannen.tijd("9:30", op: nu).map { "\(k.component(.hour, from: $0)):\(k.component(.minute, from: $0))" }
    check(negen == "9:30", "tijd 9:30")
    check(Plannen.tijd("", op: nu) == nil, "geen tijd → nil")
    // Test 22 okt: ongeldige tijden werden stil aangepast.
    for t in ["10:99", "12:60", "24:00", "-1:00", "10:30:40", "25", "13pm"] { check(Plannen.tijdOngeldig(t), "tijd \"\(t)\" bestaat niet") }
    for (t, v) in [("19.30", "19:30"), ("10 uur", "10:0"), ("7pm", "19:0"), ("12am", "0:0"), ("0:05", "0:5")] {
      let u = Plannen.tijd(t, op: nu).map { "\(k.component(.hour, from: $0)):\(k.component(.minute, from: $0))" }
      check(u == v, "tijd \"\(t)\" → \(v)", "kreeg \(u ?? "nil")")
    }
    check(Plannen.plek("Tandartspraktijk Amsterdam", vraag: "Zet morgen om 10:00 een testafspraak Tandarts in mijn agenda.") == "", "geen verzonnen plek")
    check(Plannen.plek("Dam", vraag: "Morgen om 10 koffie op de Dam") == "Dam", "plek uit de vraag blijft")

    guard case .available = SystemLanguageModel.default.availability else { print("De AI van Apple is niet beschikbaar op deze Mac."); exit(1) }

    // Gesprekken: kiest het model de juiste tool, en wat komt er op de kaart?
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
      planner.nieuweVraag(t)
      let s = Sessie(tools: [NepAgenda(planner: planner), PlanTool(planner: planner), RekenTool()], instructions: Rekenen.instructies(Plannen.instructies(Chat.instructies(met: Profiel()) + Chat.kunnen)))  // zoals Chat.sessie
      do { return Chat.nagekeken(try await s.respond(to: Chat.prompt(t, Profiel()), options: Chat.opties).content, gezet: planner.gezet) }
      catch let e as LanguageModelSession.ToolCallError where e.underlyingError is MeloKlaar { return (e.underlyingError as! MeloKlaar).tekst }
      catch let k as MeloKlaar { return k.tekst }   // Gemma (Sessie.swift)
      catch { return "FOUT \(error)".replacingOccurrences(of: "\n", with: " ") }
    }
    let morgen = k.startOfDay(for: k.date(byAdding: .day, value: 1, to: Date())!)

    // Elke planvraag drie keer: het model is niet elke keer gelijk.
    var a = ""
    for (t, herinnering) in [("Zet morgen om 10:00 de tandarts in mijn agenda.", false), ("Herinner me morgen aan de vuilniszak.", true),
                             ("Kun je morgenavond om 19:30 sporten inplannen?", false)] + (Chat.nl ? [] : [
                             ("Put the dentist in my calendar tomorrow at 10:00.", false), ("Remind me tomorrow about the bin bags.", true),
                             ("Can you schedule a workout tomorrow evening at 19:30?", false)]) {
      var raak = 0, uitleg = ""
      for _ in 0..<3 {
        a = await vraag(t)
        // Goed: de eerste kaart klopt, en na "Niet doen" komt er geen tweede.
        if let p = kaart?.first, p.herinnering == herinnering, k.isDate(p.begin, inSameDayAs: morgen), kaarten == 1 { raak += 1 }
        else { uitleg += "[\(kaarten) kaart(en), eerste \(kaart.map { $0.map { "\($0.titel) \($0.begin) h=\($0.herinnering)" } } ?? []), antwoord \(a)] " }
      }
      check(raak == 3, "\"\(t)\": juiste kaart 3/3", "\(raak)/3 \(uitleg)")
    }
    a = await vraag("Wanneer heb ik de komende dagen een uur vrij om te sporten?")
    check(agendaGevraagd > 0, "sporten: agenda gelezen", "antwoord \(a)")

    for t in ["Hoe gaat het met je?", "Ik voel me de laatste tijd vaak alleen.", "Wat is 12 keer 14?"] {
      a = await vraag(t)
      check(kaart == nil && agendaGevraagd == 0, "geen tool bij \"\(t)\"", "kaart \(String(describing: kaart)), agenda \(agendaGevraagd)×")
    }
    // Nakijken: een belofte zonder `plan` wordt de eerlijke zin; met `plan` blijft het antwoord staan.
    for b in ["Oké, ik zal je morgen herinneren aan de vuilniszak.", "Ik heb de tandarts ingepland.", "I’ll remind you tomorrow about the bin bags.", "I’ve added the dentist to your calendar.",
              "Ik heb het voor je geregeld in de agenda voor dinsdag 17 november om 19:30.", "Ik zet de afspraak voor de tandarts morgen om 10:00 in je agenda."] {
      check(Chat.nagekeken(b, gezet: false) == Plannen.nietGepland, "belofte zonder Zet erin → eerlijk: \"\(b)\"")
      check(Chat.nagekeken(b, gezet: true) == b, "belofte na Zet erin blijft: \"\(b)\"")
    }
    // Een vraag die alleen je dag leest: "is gepland om 10:00" voorlezen is geen belofte (proef bouw 30).
    let dagAntwoord = "Om 10:00 is de tandarts gepland. Daarna heb je tijd."
    check(Chat.nagekeken(dagAntwoord, gezet: false, leestDag: true) == dagAntwoord, "dagvraag: voorlezen blijft staan")
    check(Chat.nagekeken(dagAntwoord, gezet: false, leestDag: false) == Plannen.nietGepland, "opdracht: belofte zonder kaart → eerlijk")
    check(Chat.nagekeken("Wat fijn dat je gaat sporten!", gezet: false) == "Wat fijn dat je gaat sporten!", "gewoon antwoord blijft")
    check(Plannen.aanwijzing("Ik voel me alleen.") == nil && Plannen.aanwijzing("Wat is 12 keer 14?") == nil, "geen aanwijzing bij gewone vragen")
    check(Plannen.aanwijzing("Ik moet om 22:00 naar mijn vriendin.") != nil && Plannen.aanwijzing("We moeten morgen naar oma.") != nil,
          "\"ik moet om 22:00 naar…\" is een planvraag (dicteer overal)")
    do {
      let k = Calendar.current, ochtend = k.date(bySettingHour: 9, minute: 0, second: 0, of: Date())!
      let nacht = k.date(bySettingHour: 23, minute: 0, second: 0, of: Date())!
      check(Plannen.eerstvolgend((22, 0), nu: ochtend) == k.startOfDay(for: ochtend)
            && Plannen.eerstvolgend((22, 0), nu: nacht) == k.startOfDay(for: k.date(byAdding: .day, value: 1, to: nacht)!),
            "alleen een tijd: vandaag, of morgen als hij voorbij is")
      check(!Plannen.noemtDag("Ik moet om 22:00 naar mijn vriendin.") && Plannen.noemtDag("Ik moet morgen om 22:00 naar mijn vriendin.")
            && Plannen.noemtDag("Zet vrijdag om 10:00 de tandarts erin.") && Plannen.noemtDag("Tandarts op 28 oktober om 9 uur"),
            "noemt de vraag zelf een dag?")
    }
    check(Plannen.aanwijzing("Ik moet morgen een presentatie geven, help me met de opening.") == nil
          && Plannen.aanwijzing("Ik moet morgen om 9 uur bij de tandarts zijn.") != nil, "\"ik moet morgen een presentatie geven\" is geen planvraag")
    do {
      // Half, kwart en het dagdeel (10 nov: "nee om half elf" na een kaart van 22:00 werd 23:30).
      let k = Calendar.current, nu = k.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!
      let u1 = Plannen.uitVraag("Om half acht 's ochtends hardlopen", nu: nu).uur, u2 = Plannen.uitVraag("Kwart voor negen vanavond bellen", nu: nu).uur
      check(u1?.0 == 7 && u1?.1 == 30 && u2?.0 == 20 && u2?.1 == 45, "half acht 's ochtends = 7:30, kwart voor negen vanavond = 20:45")
      let kaart = PlanPunt(herinnering: false, titel: "Naar vriendin", begin: k.date(bySettingHour: 22, minute: 0, second: 0, of: k.date(byAdding: .day, value: 1, to: nu)!)!, minuten: 60, plek: "")
      let na = Plannen.aangepast(kaart, door: "Nee om half elf.", nu: nu)
      check(na.map { k.component(.hour, from: $0.begin) == 22 && k.component(.minute, from: $0.begin) == 30 && k.isDate($0.begin, inSameDayAs: kaart.begin) } == true,
            "kaart morgen 22:00, \"nee om half elf\" → morgen 22:30")
      let ochtend = Plannen.aangepast(kaart, door: "Nee, om half elf 's ochtends.", nu: nu)
      check(ochtend.map { k.component(.hour, from: $0.begin) == 10 } == true && Plannen.aangepast(kaart, door: "Nee om 9:00", nu: nu).map { k.component(.hour, from: $0.begin) == 9 } == true,
            "met 's ochtends of een klok blijft het de ochtend")
      check(Plannen.isAanpassing("Nee om half elf.") && Plannen.isAanpassing("Toch morgen") && !Plannen.isAanpassing("Nee hoor") && !Plannen.isAanpassing("Nee, dank je"),
            "aanpassing herkennen")
      let middag = k.date(bySettingHour: 14, minute: 0, second: 0, of: nu)!
      check(Plannen.avondAlsVoorbij((10, 30), vraag: "om half elf naar Jan", nu: middag) == (22, 30)
            && Plannen.avondAlsVoorbij((10, 30), vraag: "om half elf 's ochtends", nu: middag) == (10, 30)
            && Plannen.avondAlsVoorbij((10, 30), vraag: "om half elf", nu: k.date(bySettingHour: 8, minute: 0, second: 0, of: nu)!) == (10, 30),
            "ochtendtijd al voorbij en de avond niet: de avond")
    }
    check(Plannen.aanwijzing("Ik moet meer sporten.") == nil && Plannen.aanwijzing("Moet ik morgen een jas aan?") == nil,
          "\"ik moet meer sporten\" en \"moet ik morgen een jas aan?\" niet")
    kijker.cancel()
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
