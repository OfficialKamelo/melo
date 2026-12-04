// Plannen in Apple Agenda en Herinneringen (22 okt: "begin met de tools op de Mac"; zoals Melo voor iPhone 1.1,
// App/Plannen.swift). Twee tools voor de AI van Apple, alles op deze Mac (EventKit), niets gaat naar een server:
// - `agenda`: wat er de komende dagen in je agenda staat, en waar je tijd hebt. macOS vraagt één keer toegang.
// - `plan`: zet afspraken en herinneringen klaar op een kaart. Pas na "Zet erin" komen ze in Agenda of Herinneringen
//   (21 okt: altijd eerst bevestigen). Buiten de app (Fn, ⌃⌥M, Opdrachten) zet Melo het meteen erin, met Terugdraaien
//   (11 nov; Meteen, onderaan dit bestand).
// Het model rekent niet met datums: het zegt de dag in woorden ("morgen", "dinsdag") en een tijd; de app maakt er een datum
// van (Plannen.dag). Plannen is gratis, ook op de iPhone (21 okt). Taken worden Melo Plus (22 okt, docs/melo-ios/TAKEN.md).
import SwiftUI
import EventKit
import FoundationModels

/// Een tool kan het antwoord netjes beëindigen met een vaste zin (Chat.send vangt dit op): geen tweede plankaart bij
/// dezelfde vraag, en na "Niet doen" een vaste zin (zoals de iPhone, Gedeeld/MeloGesprek.swift).
struct MeloKlaar: Error { let tekst: String }

struct PlanPunt: Identifiable, Equatable, Sendable {
  let id = UUID()
  var herinnering: Bool
  var titel: String
  var begin: Date
  var minuten: Int
  var plek: String
  /// Een herinnering zonder tijd ("herinner me aan de melk"): alleen een dag, geen melding op een tijdstip.
  var metTijd = true
  /// De agenda waar hij in komt (AgendaKiezer, 5 nov): Melo kiest, jij kunt hem op de kaart wisselen. Nil: de standaard.
  var agenda: AgendaKiezer.Agenda? = nil
  /// Een hele dag (Betaaldag, 18 nov): de betaaldag of termijn uit een brief, zonder tijd.
  var heleDag = false
  /// Melding zoveel seconden vóór het begin. Nil: de standaard van Agenda.
  var vooraf: TimeInterval? = nil
  /// De notitie van het agendapunt (Betaaldag): bedrag, rekening, kenmerk en de zin uit de brief.
  var notitie: String? = nil
}

extension Betaaldag {
  /// De punten voor de kaart (18 nov, gelijk met de iPhone): per datum een hele dag, met de melding de dag ervoor om 09:00.
  static func punten(_ v: Voorstel) -> [PlanPunt] {
    v.dagen.map { d in
      PlanPunt(herinnering: false, titel: v.titel, begin: d, minuten: 24 * 60, plek: "", metTijd: false, heleDag: true,
               vooraf: meldingVooraf, notitie: v.notitie)
    }
  }
}

enum Plannen {
  /// Een lijst in Herinneringen op id (E7), als die er nog is en Melo erin mag; anders de standaardlijst.
  static func lijst(_ id: String?, in w: EKEventStore) -> EKCalendar? {
    if let id, let k = w.calendar(withIdentifier: id), k.allowedEntityTypes.contains(.reminder), k.allowsContentModifications { return k }
    return w.defaultCalendarForNewReminders()
  }
  enum Fout: Error { case geenToegang, nietGevonden }
  /// De poort zei nee: een afspraak tegen jouw regel in ("Plan niets na 22:00"). De zin komt uit de code.
  struct Geweigerd: LocalizedError { let zin: String; var errorDescription: String? { zin } }

  nonisolated static var taal: Locale { MeloTaal.nu.locale }

  /// Erbij in Melo's instructies. De datum erin, zodat "morgen" en "dinsdag" kloppen; elke nieuwe sessie opnieuw.
  nonisolated static func instructies(_ basis: String) -> String {
    let d = DateFormatter(); d.locale = taal; d.dateFormat = "EEEE d MMMM yyyy, HH:mm"
    let nu = d.string(from: Date())
    return basis + " " + L(
      "Vraagt iemand iets in te plannen, een afspraak te maken of hem ergens aan te herinneren, gebruik dan de tool plan. Noemt de gebruiker zelf de dag of tijd, gebruik dan meteen plan, zonder eerst de agenda te lezen. Alleen als iemand vraagt wanneer hij tijd heeft, gebruik je eerst de tool agenda. Je kunt zelf niemand herinneren: zeg nooit dat je iets hebt ingepland of iemand zult herinneren zonder de tool plan. Plan alleen wat gevraagd is; noem de dag in woorden (morgen, dinsdag), reken zelf geen datums uit. De gebruiker ziet alles eerst en beslist zelf. Het is nu \(nu).",
      "When someone asks to schedule something, make an appointment or be reminded of something, use the tool plan. If the user gives the day or time, use plan right away, without reading the calendar first. Only when someone asks when they have time, use the tool agenda first. You can’t remind anyone yourself: never say you scheduled something or will remind someone without the tool plan. Only plan what was asked; give the day in words (tomorrow, Tuesday), don’t work out dates yourself. The user sees everything first and decides. It is now \(nu).")
  }

  /// Het kleine model gebruikt de tools niet altijd uit zichzelf (toets 22 okt: "Herinner me morgen aan de vuilniszak" gaf
  /// 3 van 3 keer "ik zal je herinneren" zonder `plan`). Herkent de app een planvraag, dan krijgt de AI een aanwijzing mee
  /// die de gebruiker niet ziet, zoals bij alarmsignalen (Chat.hint). Ook "ik moet om 22:00 naar mijn vriendin" (9 nov,
  /// dicteer overal: de maker wil dat Melo er meteen iets mee doet; zonder aanwijzing gaf Gemma een praatje).
  nonisolated static let planVraag = try! NSRegularExpression(pattern: "herinner (me|mij|ons)|remind (me|us)|(in|op) (mijn|de|m'n) (agenda|kalender)|(to|in|on) my (calendar|agenda)|in ?plannen|(?<!\\p{L})plan (een|het|dat|dit|de|me|mij|voor)|schedule|afspraak (maken|zetten|inplannen)|(maak|zet) (een )?afspraak|(make|set|book) an? (appointment|reminder)|herinnering|(?<!\\p{L})(ik|we|wij) (moet|moeten) (om \\d|(vandaag|morgen|overmorgen|vanavond|vanmiddag|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag)( [^.?!,]{0,25})? (om \\d|naar ))|(?<!\\p{L})i (have|need) to be .{1,30} at \\d", options: [.caseInsensitive])
  /// Een vraag om iets in te plannen of in de agenda te kijken: die doet de AI van Apple, ook als je in Instellingen Moeilijk
  /// redeneren of Wiskunde koos (Specialisten.opGemma). Gemma roept de tool `plan` niet aan: bij "Ik moet morgen om 22:00 naar
  /// mijn vriendin" schreef hij "**2. Plan de afspraak** - Soort: afspraak - Titel: …" als tekst en kwam er niets in Agenda
  /// (proef 11 nov, hoofdlijn).
  nonisolated static func voorApple(_ vraag: String) -> Bool {
    let t = vraag.trimmingCharacters(in: .whitespacesAndNewlines), r = NSRange(t.startIndex..., in: t)
    return planVraag.firstMatch(in: t, range: r) != nil || agendaVraag.firstMatch(in: t, range: r) != nil
  }
  nonisolated static let agendaVraag = try! NSRegularExpression(pattern: "wanneer (heb|ben) (ik|we) (tijd|vrij)|wanneer kan ik|tijd (vrij|over)|wat staat er .{0,20}(agenda|kalender|gepland)|wat heb ik .{0,20}(gepland|staan|op de planning)|when (am|are) (i|we) free|when do (i|we) have time|what'?s on my (calendar|agenda|schedule)|free time", options: [.caseInsensitive])
  /// Met Melo Cloud zijn er geen tools (2 dec, review): dan geen "gebruik de tool agenda/plan". De app zet dit bij het starten.
  nonisolated(unsafe) static var zonderTools = false
  nonisolated static func aanwijzing(_ t: String) -> String? {
    if zonderTools { return nil }
    let r = NSRange(t.startIndex..., in: t)
    if agendaVraag.firstMatch(in: t, range: r) != nil { return L("(Aanwijzing voor Melo: lees eerst de agenda met de tool agenda.)", "(Note for Melo: read the calendar first with the tool agenda.)") }
    if planVraag.firstMatch(in: t, range: r) != nil { return L("(Aanwijzing voor Melo: gebruik meteen de tool plan, zonder de agenda te lezen; de gebruiker keurt het eerst goed.)", "(Note for Melo: use the tool plan right away, without reading the calendar; the user approves it first.)") }
    return nil
  }
  /// Mogen de tools bij deze vraag iets doen? Alleen als de vraag over plannen of de agenda gaat, of een dag of tijd noemt.
  /// Zonder dat zette het model bij "What is 12 times 14?" een herinnering "12 x 14" op de kaart (toets 22 okt op de iPhone). Ruim gehouden: "tandarts dinsdag 15:00" mag, ook zonder "plan" of "agenda".
  // Een bedrag is geen tijd: "8.000 Euro Schulden" gaf op de iPhone een plankaart met vier afspraken (29 okt).
  nonisolated static let dagOfTijd = try! NSRegularExpression(pattern: "(?<!\\p{L})(vandaag|morgen|overmorgen|vanavond|vanmiddag|vannacht|today|tomorrow|tonight|heute|übermorgen|uebermorgen|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|monday|tuesday|wednesday|thursday|friday|saturday|sunday|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag|weekend|wochenende|uur|uhr|o'?clock)|(?<![\\d€$])(?<!€ )\\d{1,2}[:.]\\d{2}(?![\\d.,]|\\s?(euro|eur|€|dollar))|(?<!\\p{L})(om|at|um) \\d{1,2}(?!\\d)|\\d{1,2}\\.? ?(jan|feb|m(aa|a|ä)r|mrt|apr|mei|may|mai|jun|jul|aug|sep|o[ck]t|nov|de[cz])|(volgende|next|nächste) (week|woche)", options: [.caseInsensitive])
  /// Zoeken, een recept of wat je gaat eten: "vanavond" is dan geen afspraak (11 nov: "zoek een lekker recept voor
  /// vnv" en "wat is lekker om het eten vanavond?" in het vraagvenster; met tools kon het model er een plankaart van maken).
  nonisolated static let geenPlan = try! NSRegularExpression(pattern: "(?<!\\p{L})(zoek|zoeken|opzoeken|recept|recepten|eten|koken|kook|avondeten|lunch idee|lekker|search|look up|recipe|recipes|eat|cook|dinner ideas?|suche|rezept|rezepte|essen|kochen)(?!\\p{L})", options: [.caseInsensitive])
  nonisolated static func magTools(_ vraag: String) -> Bool {
    let r = NSRange(vraag.startIndex..., in: vraag)
    if [planVraag, agendaVraag].contains(where: { $0.firstMatch(in: vraag, range: r) != nil }) { return true }
    guard dagOfTijd.firstMatch(in: vraag, range: r) != nil else { return false }
    // Alleen een vraag of zoekopdracht: "eten bij oma zondag 17:00" blijft een afspraak.
    return geenPlan.firstMatch(in: vraag, range: r) == nil || vraagOfZoek.firstMatch(in: vraag, range: r) == nil
  }
  nonisolated static let vraagOfZoek = try! NSRegularExpression(pattern: "\\?|^\\s*(hey |hoi |hé )?(melo[, ]+)?(zoek|wat|welk|welke|hoe|heb je|weet je|search|find|look up|what|which|how|suche|was|welches)(?!\\p{L})", options: [.caseInsensitive])
  /// Wat `agenda` zegt in plaats van de agenda te lezen: niets mag (geen planvraag), of het is een gewone planvraag ("zet
  /// morgen om 10:00…"). Dan las het model eerst de agenda en weigerde het, ook met de aanwijzing (toets 22 okt). Alleen bij
  /// "wanneer heb ik tijd?" leest `agenda` echt.
  nonisolated static func agendaNietNodig(_ vraag: String) -> String? {
    guard magTools(vraag) else { return geenTool }
    let r = NSRange(vraag.startIndex..., in: vraag)
    guard agendaVraag.firstMatch(in: vraag, range: r) == nil, planVraag.firstMatch(in: vraag, range: r) != nil else { return nil }
    return L("Niet nodig: de gebruiker noemde zelf wat en wanneer. Gebruik meteen de tool plan.", "Not needed: the user said what and when. Use the tool plan right away.")
  }
  nonisolated static var geenTool: String {
    L("De gebruiker vroeg niet om iets in te plannen of de agenda te bekijken. Gebruik geen tool; beantwoord gewoon de vraag.", "The user didn’t ask to schedule anything or to check the calendar. Don’t use a tool; just answer the question.")
  }

  /// "Ik zal je herinneren", "Ik heb het ingepland", "staat in je agenda": alleen waar als `plan` echt is gebruikt.
  /// Sinds 16 nov ook "geregeld" en "ik zet … in je agenda" (review: "Ik heb het voor je geregeld in de agenda" zonder kaart). Zo niet,
  /// dan zegt Melo eerlijk dat het nog niet gebeurd is (nakijken, docs/melo-ios/TAKEN.md punt 5).
  nonisolated static let belofte = try! NSRegularExpression(pattern: "ik (zal|ga) je .{0,20}herinneren|herinner (ik )?je|ik herinner je|(heb|is) .{0,30}(ingepland|gepland|toegevoegd|gezet|genoteerd|geregeld)|staat (nu |het )?in (je|jouw) (agenda|kalender)|ik zet .{0,60}in (je|jouw) (agenda|kalender)|i('ve|’ve| have) (arranged|taken care)|i('ll|’ll| will) remind you|i('ve|’ve| have) (scheduled|added|set|put)|(is|it's) (now )?(in|on) your (calendar|agenda)", options: [.caseInsensitive])
  nonisolated static var nietGepland: String { L("Dat heb ik nog niet ingepland. Zeg het nog eens met de dag en de tijd, dan zet ik het voor je klaar.",
                                         "I haven’t scheduled that yet. Tell me again with the day and time, and I’ll set it up for you.") }

  /// Noemt de vraag zelf een dag (morgen, vrijdag, 28 oktober, over twee weken)?
  nonisolated static func noemtDag(_ vraag: String) -> Bool {
    let r = NSRange(vraag.startIndex..., in: vraag)
    return Vormen.dagUitdrukking.firstMatch(in: vraag, range: r) != nil || Vormen.vanafNu.firstMatch(in: vraag, range: r) != nil
  }

  /// De dag waarop `uur` voor het eerst nog komt: vandaag, of morgen als het al later is.
  nonisolated static func eerstvolgend(_ uur: (Int, Int), nu: Date = Date()) -> Date? {
    let k = Calendar.current
    guard let vandaag = k.date(bySettingHour: uur.0, minute: uur.1, second: 0, of: nu) else { return nil }
    return k.startOfDay(for: vandaag > nu ? nu : k.date(byAdding: .day, value: 1, to: nu) ?? nu)
  }

  /// Wanneer, zoals het model het zegt ("morgen", "dinsdag", "volgende week vrijdag", "28 oktober", "2026-10-28", "+3"),
  /// naar een dag. Het kleine model rekent slecht met datums (21 okt): de app doet het. Zelfde regels als de iPhone,
  /// ook met de Duitse woorden. Onbekend: nil. Eerst werd dat stil vandaag (test 22 okt): de aanroeper vraagt nu de dag.
  nonisolated static func dag(_ tekst: String, nu: Date = Date()) -> Date? {
    let k = Calendar.current, vandaag = k.startOfDay(for: nu)
    var t = Vormen.datumSpatie(tekst).lowercased().trimmingCharacters(in: .whitespacesAndNewlines)   // "28november" (TestFlight 58)
    func plus(_ n: Int) -> Date { k.date(byAdding: .day, value: n, to: vandaag) ?? vandaag }
    // Een getal of +N: dagen vanaf vandaag.
    if let n = Int(t.replacingOccurrences(of: "+", with: "")), (0...366).contains(n) { return plus(n) }
    // Een datum: 2026-10-28, 28-10-2026, 28/10.
    let cijfers = t.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
    if cijfers.count >= 2 {
      var c = k.dateComponents([.year], from: vandaag)
      if cijfers[0] > 31 { c.year = cijfers[0]; c.month = cijfers[1]; c.day = cijfers.count > 2 ? cijfers[2] : 1 }
      else { c.day = cijfers[0]; c.month = cijfers[1]; if cijfers.count > 2 { c.year = cijfers[2] < 100 ? 2000 + cijfers[2] : cijfers[2] } }
      // Een dag die niet bestaat ("31-02") is geen dag: eerst werd dat stil 3 maart (dagtoets 29 okt, R04).
      if (1...12).contains(c.month ?? 0), (1...31).contains(c.day ?? 0), c.isValidDate(in: k), let d = k.date(from: c) { return d < vandaag && cijfers.count == 2 ? (k.date(byAdding: .year, value: 1, to: d) ?? d) : d }
    }
    // "28 oktober", "october 28", "28. Oktober".
    let maanden = ["jan", "feb", "m(aa|a|ä)r", "apr", "(mei|may|mai)\\b", "jun", "jul", "aug", "sep", "o[ck]t", "nov", "de[cz]em"]
    for (i, m) in maanden.enumerated() where t.range(of: "(?<!\\p{L})" + m, options: .regularExpression) != nil {
      if let d = cijfers.first, (1...31).contains(d) {
        // Met een jaartal ("29 februari 2028") precies dat jaar, en een dag die niet bestaat is geen dag: eerst werd dat
        // stil ma 1 maart 2027, met "2028" in de titel (dagtoets 29 okt, R28b).
        let jaar = cijfers.dropFirst().first { (2000...2100).contains($0) }
        var c = k.dateComponents([.year], from: vandaag); c.month = i + 1; c.day = d
        if let jaar { c.year = jaar }
        guard c.isValidDate(in: k) || jaar == nil && { var s = c; s.year = (c.year ?? 0) + 1; return s.isValidDate(in: k) }() else { return nil }
        if jaar != nil, let r = k.date(from: c) { return r }
        if c.isValidDate(in: k), let r = k.date(from: c), r >= vandaag { return r }
        var volgend = c; volgend.year = (c.year ?? 0) + 1
        return volgend.isValidDate(in: k) ? k.date(from: volgend) : nil
      }
    }
    // Een weekdag: de eerstvolgende (vandaag telt niet mee). "Volgende week maandag": die dag in de week na deze week
    // (maandag tot en met zondag). Vanaf donderdag 22 okt is dat maandag 26 okt; eerst werd het 2 nov (test 22 okt).
    let dagen: [[String]] = [["zondag", "sunday", "sonntag"], ["maandag", "monday", "montag"], ["dinsdag", "tuesday", "dienstag"],
                             ["woensdag", "wednesday", "mittwoch"], ["donderdag", "thursday", "donnerstag"],
                             ["vrijdag", "friday", "freitag"], ["zaterdag", "saturday", "samstag"]]
    let volgendeWeek = ["volgende week", "next week", "nächste woche", "naechste woche"].contains { t.contains($0) }
    if volgendeWeek { for v in ["volgende week", "next week", "nächste woche", "naechste woche"] { t = t.replacingOccurrences(of: v, with: " ") } }
    for (i, namen) in dagen.enumerated() where namen.contains(where: { t.contains($0) }) {
      let nuDag = k.component(.weekday, from: vandaag) - 1   // 0 = zondag
      if volgendeWeek { return plus(7 - (nuDag + 6) % 7 + (i + 6) % 7) }
      var verschil = (i - nuDag + 7) % 7
      if verschil == 0 { verschil = 7 }
      return plus(verschil)
    }
    if volgendeWeek { return plus(7) }
    // Woorden pas na de weekdagen en alleen als los woord: "zaterdagmorgen" en "vanmorgen" zijn geen "morgen". Langste eerst.
    let woorden: [(String, Int)] = [("day after tomorrow", 2), ("overmorgen", 2), ("übermorgen", 2), ("uebermorgen", 2),
                                    ("vanmorgen", 0), ("heute morgen", 0), ("this morning", 0),
                                    ("morgenochtend", 1), ("morgenmiddag", 1), ("morgenavond", 1), ("morgen", 1), ("tomorrow", 1),
                                    ("vandaag", 0), ("vanavond", 0), ("vannacht", 0), ("today", 0), ("tonight", 0), ("heute", 0)]
    for (w, n) in woorden where t.range(of: "(?<!\\p{L})" + NSRegularExpression.escapedPattern(for: w) + "(?!\\p{L})", options: .regularExpression) != nil {
      return plus(n)
    }
    return nil
  }

  // MARK: één dag uit de agenda

  /// "Wat staat er morgen?", "Wat heb ik vandaag in mijn agenda?": dat leest de app zelf, het model niet. Het model zei 3 van 3
  /// keer "Morgen is een rustige dag" zonder in de agenda te kijken (dagtoets 29 okt, K19), zoals de iPhone (melo-ios 9d92143).
  /// Alleen een korte vraag: na het begin mag er niets anders staan dan de dag en woorden als "er", "in mijn agenda".
  nonisolated static let watStaatBegin = try! NSRegularExpression(pattern: #"^(?:en |oké,? |ok,? |hoi,? )?(?:wat (?:staat er|heb ik|is er)|welke afspraken heb ik|heb ik (?:iets|afspraken)|what'?s on|what do i have|was steht|was habe ich|welche termine habe ich)(?!\p{L})"#, options: [.caseInsensitive])
  nonisolated static let vulwoorden: Set<String> = ["er", "in", "op", "voor", "mijn", "m'n", "agenda", "kalender", "planning", "gepland", "staan", "nog",
    "allemaal", "de", "on", "my", "calendar", "schedule", "for", "planned", "im", "meinem", "kalender", "an", "für", "geplant", "steht", "staat"]
  nonisolated static func eenDag(_ vraag: String, nu: Date = Date()) -> Date? {
    let t = vraag.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " ?!.\n"))
    guard t.count <= 80, let m = watStaatBegin.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let r = Range(m.range, in: t),
          let dag = dagInVraag(t, nu: nu) else { return nil }
    var rest = String(t[r.upperBound...])
    rest = Vormen.dagUitdrukking.stringByReplacingMatches(in: rest, range: NSRange(rest.startIndex..., in: rest), withTemplate: " ")
    let over = rest.split(whereSeparator: { !$0.isLetter && $0 != "'" }).map(String.init).filter { !vulwoorden.contains($0) }
    return over.isEmpty ? dag : nil
  }
  struct DagItem: Sendable { var begin: Date; var eind: Date; var titel: String; var plek: String; var heleDag: Bool }
  /// Zo zegt de app wat er die dag staat. Zonder EventKit, zodat het te toetsen is (toets-plannen).
  nonisolated static func dagTekst(_ dag: Date, items: [DagItem], nu: Date = Date()) -> String {
    let k = Calendar.current, begin = k.startOfDay(for: dag), eind = k.date(byAdding: .day, value: 1, to: begin) ?? begin
    let uur = DateFormatter(); uur.locale = taal; uur.dateFormat = "HH:mm"
    let naam = DateFormatter(); naam.locale = taal; naam.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
    let datum = naam.string(from: dag)
    let morgen = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: nu)).map { k.isDate($0, inSameDayAs: dag) } ?? false
    let wanneer = k.isDate(dag, inSameDayAs: nu) ? L("Vandaag", "Today") + " (\(datum))" : morgen ? L("Morgen", "Tomorrow") + " (\(datum))"
      : datum.prefix(1).uppercased() + datum.dropFirst()
    guard !items.isEmpty else { return L("\(wanneer) staat er niets in je agenda.", "\(wanneer) there’s nothing in your calendar.") }
    let regels = items.sorted { ($0.heleDag ? 0 : 1, $0.begin) < ($1.heleDag ? 0 : 1, $1.begin) }.prefix(12).map { e -> String in
      let titel = (e.titel.isEmpty ? L("Afspraak", "Event") : e.titel) + (e.plek.isEmpty ? "" : " (\(e.plek))")
      if e.heleDag { return "- " + L("Hele dag", "All day") + ": " + titel }
      let vanaf = e.begin >= begin, tot = e.eind <= eind
      if vanaf && tot { return "- \(uur.string(from: e.begin))–\(uur.string(from: e.eind)) " + titel }
      if vanaf { return "- " + L("Vanaf", "From") + " \(uur.string(from: e.begin)) " + titel }
      if tot { return "- " + L("Tot", "Until") + " \(uur.string(from: e.eind)) " + titel }
      return "- " + L("Hele dag", "All day") + ": " + titel
    }
    return L("\(wanneer) staat in je agenda:", "\(wanneer) in your calendar:") + "\n" + regels.joined(separator: "\n")
  }
  nonisolated static func dagInAgenda(_ dag: Date) async throws -> String {
    let winkel = EKEventStore()
    guard try await winkel.requestFullAccessToEvents() else { throw Fout.geenToegang }
    let k = Calendar.current, begin = k.startOfDay(for: dag)
    guard let eind = k.date(byAdding: .day, value: 1, to: begin) else { return "" }
    let items = winkel.events(matching: winkel.predicateForEvents(withStart: begin, end: eind, calendars: nil)).compactMap { e -> DagItem? in
      guard let b = e.startDate, let t = e.endDate else { return nil }
      return DagItem(begin: b, eind: t, titel: e.title ?? "", plek: e.location ?? "", heleDag: e.isAllDay)
    }
    return dagTekst(dag, items: items)
  }

  // MARK: de laatste afspraak aanpassen

  /// De afspraak die Melo net in Agenda zette (typkaart of plankaart), om "nee, maak er 15:00 van" op díe afspraak te doen.
  /// Eerst werd dat een nieuwe kaart van het model, 3 van 3 keer een herinnering "Slaap" op 5 november (dagtoets 29 okt, K14).
  /// Alleen zolang de app open is en hoogstens een uur.
  nonisolated(unsafe) static var laatstGezet: (id: String, punt: PlanPunt, op: Date)?
  nonisolated static func recentGezet(nu: Date = Date()) -> (id: String, punt: PlanPunt)? {
    guard let l = laatstGezet, nu.timeIntervalSince(l.op) < 3600 else { return nil }
    return (l.id, l.punt)
  }
  /// De nieuwe dag, tijd en duur uit "nee, maak er 15:00 van", "verzet naar vrijdag", "anderhalf uur". Wat niet genoemd is, blijft.
  nonisolated static func aangepast(_ p: PlanPunt, door tekst: String, nu: Date = Date()) -> PlanPunt? {
    let dt = Vormen.dagEnTijd(tekst, nu: nu)
    guard dt.dag != nil || dt.uur != nil || dt.minuten != nil else { return nil }
    let k = Calendar.current
    var n = p
    let dag = dt.dag ?? k.startOfDay(for: p.begin)
    let was = k.component(.hour, from: p.begin)
    var (u, m) = dt.uur ?? (was, k.component(.minute, from: p.begin))
    // Hetzelfde dagdeel als de kaart: "nee, om half elf" na 22:00 is 22:30, niet 10:30 (10 nov). Behalve als je het
    // dagdeel zelf noemt ("'s ochtends", "vanavond") of een klok met cijfers ("9:00", "21.30").
    if dt.uur != nil, !noemtDagdeel(tekst) {
      let ander = (u + 12) % 24
      if abs(ander - was) < abs(u - was) { u = ander }
    }
    n.begin = k.date(bySettingHour: u, minute: m, second: 0, of: dag) ?? p.begin
    if let d = dt.minuten { n.minuten = d }
    return n == p ? nil : n
  }
  /// Noemt de tekst zelf ochtend of avond, of een klok met cijfers? Dan niet raden welk dagdeel bedoeld is.
  nonisolated static func noemtDagdeel(_ tekst: String) -> Bool {
    let t = tekst.lowercased()
    return Vormen.treft(Vormen.avond, t) || Vormen.treft(Vormen.ochtend, t) || Vormen.treft(Vormen.dagdeel, t)
      || t.range(of: #"\d{1,2}[:.]\d{2}|\d\s*(am|pm|a\.m\.|p\.m\.)"#, options: .regularExpression) != nil
  }

  /// Een aanpassing van de kaart die er net was: "nee, om half elf", "toch morgen", "liever 15:00", "maak er vrijdag van".
  /// Alleen met een dag of tijd erin; die leest de app zelf (aangepast).
  nonisolated static let aanpassing = try! NSRegularExpression(pattern: #"^\s*(?:(?:nee|nope|no|nein|toch|liever|oh|oké|ok|okay|wacht)[,.!]?\s+)+"#, options: [.caseInsensitive])
  nonisolated static func isAanpassing(_ tekst: String) -> Bool {
    let t = tekst.lowercased()
    guard Vormen.treft(aanpassing, t) || Vormen.treft(Vormen.wijzig, t) else { return false }
    let dt = Vormen.dagEnTijd(tekst, nu: Date())
    return dt.dag != nil || dt.uur != nil
  }

  /// Alleen een tijd zonder dag of dagdeel ("om half elf"), en die tijd is vandaag 's ochtends al voorbij maar 's avonds nog
  /// niet: dan de avond (10 nov). "Om 3" maakte Vormen al 15:00.
  nonisolated static func avondAlsVoorbij(_ uur: (Int, Int), vraag: String, nu: Date = Date()) -> (Int, Int) {
    guard (7...11).contains(uur.0), !noemtDagdeel(vraag), !noemtDag(vraag) else { return uur }
    let k = Calendar.current
    guard let ochtend = k.date(bySettingHour: uur.0, minute: uur.1, second: 0, of: nu),
          let avond = k.date(bySettingHour: uur.0 + 12, minute: uur.1, second: 0, of: nu), ochtend <= nu, avond > nu else { return uur }
    return (uur.0 + 12, uur.1)
  }

  nonisolated static func wijzig(_ id: String, naar p: PlanPunt) async throws {
    if Plannen.welkomProef { return }   // proef van de eerste start (-welkom): niets echt wegschrijven
    let w = EKEventStore()
    guard try await w.requestFullAccessToEvents() else { throw Fout.geenToegang }
    guard let e = w.event(withIdentifier: id) else { throw Fout.nietGevonden }
    e.startDate = p.begin
    e.endDate = p.begin.addingTimeInterval(TimeInterval(max(5, p.minuten) * 60))
    try w.save(e, span: .thisEvent, commit: true)
    laatstGezet = (id, p, Date())
  }

  /// De dag die de gebruiker zelf noemde, in woorden ("morgenavond", "dinsdag", "28 oktober"), of nil. Geen cijferdatums:
  /// in een vraag staan ook tijden ("om 19:30"). Het model rekent soms zelf en maakte van "morgenavond" "donderdag"
  /// (toets 22 okt); bij één punt op de kaart geldt daarom de dag uit de vraag.
  nonisolated static func dagInVraag(_ vraag: String, nu: Date = Date()) -> Date? {
    let t = vraag.lowercased()
    let woorden = ["vandaag", "morgen", "overmorgen", "vanavond", "vanmiddag", "vannacht", "vanmorgen", "today", "tomorrow", "tonight",
                   "heute", "übermorgen", "uebermorgen", "maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag", "zondag",
                   "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "montag", "dienstag", "mittwoch",
                   "donnerstag", "freitag", "samstag", "sonntag", "volgende week", "next week", "nächste woche"]
    let gevonden = woorden.filter { t.range(of: "(?<!\\p{L})" + $0, options: .regularExpression) != nil }
    let maand = t.range(of: "\\d{1,2}\\.? ?(januari|februari|maart|april|mei|juni|juli|augustus|september|oktober|november|december|january|february|march|may|june|july|august|october|december|januar|februar|märz|juni|juli|oktober|dezember|jan|feb|mrt|apr|aug|sep|okt|oct|nov|dec|dez)(?!\\p{L})", options: .regularExpression).map { String(t[$0]) }
    // Precies één aanwijzing (of "morgen" met een dagdeel erbij); bij twee dagen kiest de app niet.
    let delen = Set(gevonden.map { $0.hasPrefix("morgen") || $0 == "tomorrow" ? "morgen" : $0 })
    if let maand, delen.isEmpty { return dag(maand, nu: nu) }
    guard maand == nil, delen.count == 1, let eerste = gevonden.max(by: { $0.count < $1.count }) else { return nil }
    let woordStart = t.range(of: "(?<!\\p{L})" + eerste, options: .regularExpression)!
    // Het hele woord meenemen: "morgenavond", "zaterdagmorgen".
    var eind = woordStart.upperBound
    while eind < t.endIndex, t[eind].isLetter { eind = t.index(after: eind) }
    return dag(String(t[woordStart.lowerBound..<eind]), nu: nu)
  }

  /// Dag, tijd en duur die de gebruiker zelf typte, gelezen zoals de typkaart dat doet (Vormen.dagEnTijd). Voor één afspraak
  /// gaat dit voor wat het model ervan maakte: "om half 3" werd 15:30, "over twee weken op dinsdag" volgende week, "over een
  /// uur" volgende week donderdag (praktijktoets iPhone 29 okt). Twee dagen in de vraag ("maandag of dinsdag"): geen dag.
  nonisolated static func uitVraag(_ vraag: String, nu: Date = Date()) -> (dag: Date?, uur: (Int, Int)?, minuten: Int?) {
    let dt = Vormen.dagEnTijd(vraag, nu: nu)
    let r = NSRange(vraag.startIndex..., in: vraag)
    // Eén dag ("volgende week woensdag" is één uitdrukking), een datum, of "over …".
    let dagen = Vormen.dagUitdrukking.matches(in: vraag, range: r)
    let datum = dagen.contains { m in Range(m.range, in: vraag).map { vraag[$0].contains(where: \.isNumber) } ?? false }
    let eigen = dagen.count == 1 || datum || Vormen.vanafNu.firstMatch(in: vraag, range: r) != nil
    return (eigen && !dt.twijfel ? dt.dag : nil, dt.uur, dt.minuten)
  }

  /// Een dag + "UU:MM" → een moment. Ook "19.30", "10 uur", "7pm". Leeg of ongeldig: nil. Ongeldig wordt niet meer stil
  /// aangepast ("10:99" werd 10:00, "-1:00" werd 1:00, test 22 okt): `tijdOngeldig` zegt of er wel iets stond.
  nonisolated static func tijd(_ tekst: String, op dag: Date) -> Date? {
    let t = tekst.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    guard let m = tijdVorm.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else { return nil }
    func deel(_ n: Int) -> String? { Range(m.range(at: n), in: t).map { String(t[$0]) } }
    guard var u = deel(1).flatMap(Int.init) else { return nil }
    let min = deel(2).flatMap(Int.init) ?? 0
    if let ampm = deel(3) {
      guard (1...12).contains(u) else { return nil }
      u = u % 12 + (ampm.hasPrefix("p") ? 12 : 0)
    }
    guard (0...23).contains(u), (0...59).contains(min) else { return nil }
    return Calendar.current.date(bySettingHour: u, minute: min, second: 0, of: dag)
  }
  nonisolated static let tijdVorm = try! NSRegularExpression(pattern: #"^(\d{1,2})(?:[:.h](\d{2}))?\s*(?:(am|pm|a\.m\.|p\.m\.)|uur|u|h|uhr)?$"#)
  /// Stond er een tijd die niet bestaat? Leeg of "geen" telt niet.
  nonisolated static func tijdOngeldig(_ tekst: String) -> Bool {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    return t.contains(where: \.isNumber) && tijd(t, op: Date()) == nil
  }

  /// Een plek alleen als de gebruiker hem zelf noemde. Het model zette "Tandartspraktijk Amsterdam" op de kaart terwijl
  /// alleen "Tandarts" gevraagd was (na een gesprek over Amsterdam, test 22 okt). Elk woord van 3+ letters moet in de vraag staan.
  /// Noemt de gebruiker de agenda, en niet een herinnering? Dan wordt het een afspraak (zoals Melo voor iPhone).
  /// "Zet dit in mijn agenda" bij een brief, en Melo antwoordde in tekst zonder kaart (simulator 6 nov). Dan maakt de app de
  /// kaart zelf: de datum die het antwoord noemt, maar dag en tijd letterlijk uit de brief (BronZin.uitAntwoord). Een afspraak
  /// zonder tijd in de brief, of twijfel over welke datum: geen kaart (dan blijft "Dat heb ik nog niet ingepland").
  nonisolated static func kaartUitBrief(_ brief: String, vraag: String, antwoord: String, nu: Date = Date()) -> PlanPunt? {
    let eigen = Herkomst.splits(vraag).eigen
    // In elke taal (taaltoets 17 nov: "Mets ça dans mon agenda", "これを予定に入れて" en zelfs "Trag das in meinen Kalender ein"
    // met de foto van een uitnodiging kregen geen kaart; het model zei soms dat het erin stond). Ook de vraag via
    // Herkenning.naarEngels, en het woord voor agenda in elke taal.
    let engels = Herkenning.naarEngels(eigen)
    func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
    guard !brief.isEmpty, treft(planVraag, eigen) || treft(planVraag, engels) || treft(agendaWoord, eigen) || treft(herinnerWoord, eigen) else { return nil }
    var keuze = BronZin.uitAntwoord(brief, antwoord: antwoord, nu: nu)
    if case .dag = keuze {} else { keuze = BronZin.dagUitBron(brief, tijd: "", nu: nu) }
    guard case .dag(let dag, let uur, let minuut) = keuze else { return nil }
    let herinnering = (treft(herinnerWoord, eigen) || treft(herinnerWoord, engels)) && !wilAgenda(eigen) && !treft(agendaWoord, eigen)
    let k = Calendar.current
    let moment = uur.flatMap { u in k.date(bySettingHour: u, minute: minuut ?? 0, second: 0, of: dag) }
    guard moment != nil || herinnering else { return nil }
    // "17:30 tot 19:00 uur": anderhalf uur, niet het standaarduur (toets van 20 op de Mac, 11 nov).
    let duur = uur.flatMap { BronZin.minuten(vanaf: $0, minuut ?? 0, in: brief) }.map { max(5, min($0, 600)) } ?? 60
    return PlanPunt(herinnering: herinnering, titel: BronZin.titel(brief) ?? L("Afspraak", "Appointment"),
                    begin: moment ?? dag, minuten: duur, plek: "", metTijd: moment != nil)
  }

  /// Het woord voor je agenda in de 15 talen van Melo (17 nov).
  nonisolated static let agendaWoord = try! NSRegularExpression(pattern: "agenda|kalender|calendar|calendrier|calendario|calendário|takvim|予定|カレンダー|スケジュール|일정|캘린더|달력|日历|日程|行事历|(?<!\\p{L})lịch", options: [.caseInsensitive])
  /// Herinneren in de 15 talen van Melo (17 nov).
  nonisolated static let herinnerWoord = try! NSRegularExpression(pattern: "herinner|remind|erinner|rappelle|recuérdame|recuerdame|ricordami|lembr|mind mig|påminn|minn meg|hatırlat|リマインド|思い出させ|알려|提醒|nhắc", options: [.caseInsensitive])

  nonisolated static func wilAgenda(_ vraag: String) -> Bool {
    let v = vraag.lowercased()
    return v.range(of: #"agenda|kalender|calendar"#, options: .regularExpression) != nil
      && v.range(of: #"herinner|reminder|remind|erinner"#, options: .regularExpression) == nil
  }

  /// "Van 19:30 tot 23:00" werd twee afspraken (29 okt, foto van een uitnodiging op de iPhone). Afspraken met dezelfde titel
  /// op dezelfde dag worden er één, van het eerste tot het laatste tijdstip (hooguit 10 uur).
  nonisolated static func samengevoegd(_ punten: [PlanPunt]) -> [PlanPunt] {
    var uit: [PlanPunt] = []
    for p in punten {
      if !p.herinnering, let i = uit.firstIndex(where: { !$0.herinnering && $0.titel.lowercased() == p.titel.lowercased()
                                                    && Calendar.current.isDate($0.begin, inSameDayAs: p.begin) }) {
        let begin = min(uit[i].begin, p.begin), eind = max(uit[i].begin.addingTimeInterval(Double(uit[i].minuten) * 60), p.begin)
        uit[i].begin = begin; uit[i].minuten = max(5, min(Int(eind.timeIntervalSince(begin) / 60), 600))
        if uit[i].plek.isEmpty { uit[i].plek = p.plek }
      } else { uit.append(p) }
    }
    return uit
  }

  nonisolated static func plek(_ plek: String, vraag: String) -> String {
    let p = plek.trimmingCharacters(in: .whitespacesAndNewlines)
    let woorden = p.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { $0.count >= 3 }
    guard !woorden.isEmpty else { return "" }
    let v = vraag.lowercased()
    return woorden.allSatisfy { v.contains($0) } ? String(p.prefix(80)) : ""
  }

  /// Zet de goedgekeurde punten erin. Afspraken met alleen schrijftoegang; herinneringen vragen volledige toegang.
  /// Een eigen EKEventStore per keer, buiten de main actor: EventKit is niet thread-safe te delen.
  /// De agenda voor nieuwe afspraken: die je koos in Instellingen → Verbindingen (ook een Google-agenda die op deze Mac staat,
  /// 26 okt: "ik wil ook dat het werkt voor google agenda"), anders de standaard van Apple Agenda.
  nonisolated static let agendaKeuze = "agendaVoorNieuw"
  nonisolated static func agenda(_ winkel: EKEventStore) -> EKCalendar? {
    if let id = UserDefaults.standard.string(forKey: agendaKeuze), let k = winkel.calendar(withIdentifier: id), k.allowsContentModifications { return k }
    return winkel.defaultCalendarForNewEvents
  }
  /// Elke nieuwe afspraak de agenda die het best past (AgendaKiezer, 5 nov: "automatisch de goede tag"). Twijfel: de
  /// agenda uit Instellingen, anders die van Apple Agenda. Zonder leestoegang blijft het nil.
  nonisolated static func metAgenda(_ punten: [PlanPunt]) -> [PlanPunt] {
    guard AgendaKiezer.magLezen else { return punten }
    let w = EKEventStore()
#if DEBUG
    // Proef (-proefAgenda): de kaart noemt de kalender "Melo proef", waar het ook echt in komt (zetErin).
    if let k = Taken.proefKalender(w) {
      return punten.map { var p = $0; if !p.herinnering { p.agenda = AgendaKiezer.Agenda(id: k.calendarIdentifier, naam: k.title) }; return p }
    }
#endif
    return punten.map { p in
      var p = p
      if !p.herinnering, p.agenda == nil { p.agenda = AgendaKiezer.voor(titel: p.titel, plek: p.plek, winkel: w, anders: agenda(w)) }
      return p
    }
  }
  /// Proef van de eerste start (-welkom, alleen Debug, EersteStart.swift): niets echt in Agenda of Herinneringen. Hier en niet
  /// in EersteStart.swift, zodat de losse toetsen (swiftc met Plannen.swift en Vorm.swift) blijven bouwen.
  nonisolated static var welkomProef: Bool {
#if DEBUG
    ProcessInfo.processInfo.arguments.contains("-welkom")
#else
    false
#endif
  }
  nonisolated static func zetErin(_ punten: [PlanPunt]) async throws -> Int {
    // De poort (Poort.swift), vóór alles: elke afspraak die Melo maakt (plankaart, Meteen, de takenmotor) komt hierlangs, dus
    // "Plan niets na 22:00" geldt overal. Plannen vraagt geen tik. Een proef (-droog, een toets): niets in Agenda, doen alsof.
    // Een hele dag telt niet mee voor een tijdregel als "niets na 22:00" (zoals op de iPhone).
    let h = Handeling(soort: .plannen, dienst: "agenda", wanneer: punten.filter { !$0.herinnering && !$0.heleDag }.map { DateInterval(start: $0.begin, duration: TimeInterval(max(5, $0.minuten) * 60)) })
    switch Poort.mag(h, nil) {
    case .nee(let z): throw Geweigerd(zin: z)
    case .nep: return punten.count
    case .ja: break
    }
    // Proef van de eerste start (-welkom, alleen Debug, EersteStart.swift): niets in je echte Agenda of Herinneringen; de
    // klaar-kaart en "Gelukt." komen wel.
    if Plannen.welkomProef { return punten.count }
    let winkel = EKEventStore()
    var n = 0
    let afspraken = punten.filter { !$0.herinnering }, herinneringen = punten.filter(\.herinnering)
    if !afspraken.isEmpty {
      guard try await winkel.requestWriteOnlyAccessToEvents() else { throw Fout.geenToegang }
      var gezet: [EKEvent] = []
      for p in afspraken {
        let e = EKEvent(eventStore: winkel)
        e.title = p.titel
        if p.heleDag {
          e.isAllDay = true
          e.startDate = Calendar.current.startOfDay(for: p.begin)
          e.endDate = Calendar.current.startOfDay(for: p.begin)
        } else {
          e.startDate = p.begin
          e.endDate = p.begin.addingTimeInterval(TimeInterval(max(5, p.minuten) * 60))
        }
        if !p.plek.isEmpty { e.location = p.plek }
        if let v = p.vooraf { e.alarms = [EKAlarm(relativeOffset: -v)] }
        if let n = p.notitie, !n.isEmpty { e.notes = n }
        e.calendar = AgendaKiezer.kalender(p.agenda?.id, in: winkel, anders: Plannen.agenda(winkel))
#if DEBUG
        if let k = Taken.proefKalender(winkel) { e.calendar = k }   // proef: nooit je eigen agenda
#endif
        try winkel.save(e, span: .thisEvent, commit: false)
        gezet.append(e); n += 1
      }
      try winkel.commit()
      // Na commit heeft de afspraak een ID: dat onthouden voor "nee, maak er 15:00 van".
      if afspraken.count == 1, let id = gezet.first?.eventIdentifier { laatstGezet = (id, afspraken[0], Date()) }
      for e in gezet { Meteen.opname?.afspraak(e.eventIdentifier) }
    }
    if !herinneringen.isEmpty {
#if DEBUG
      // Proef (-proefAgenda): Herinneringen heeft geen proeflijst, dus daar zet een proef niets in.
      if CommandLine.arguments.contains("-proefAgenda") { throw Fout.geenToegang }
#endif
      guard try await winkel.requestFullAccessToReminders() else { throw Fout.geenToegang }
      var gezet: [EKReminder] = []
      for p in herinneringen {
        let r = EKReminder(eventStore: winkel)
        r.title = p.titel
        // De lijst die jij noemde (E7, 17 nov; p.agenda is dan een lijst in Herinneringen), anders de standaardlijst.
        r.calendar = Plannen.lijst(p.agenda?.id, in: winkel)
        if p.metTijd {
          r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: p.begin)
          r.addAlarm(EKAlarm(absoluteDate: p.begin))
        } else {
          r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day], from: p.begin)
        }
        try winkel.save(r, commit: false)
        gezet.append(r)
        n += 1
      }
      try winkel.commit()
      for r in gezet { Meteen.opname?.herinnering(r.calendarItemIdentifier) }
    }
    return n
  }

  /// Wat er de komende `dagen` dagen in de agenda staat, en de vrije blokken van minstens `minuten` tussen 8:00 en 22:00.
  /// Kort, want het model ziet maar ~4.000 tokens.
  nonisolated static func overzicht(dagen: Int, minuten: Int, nu: Date = Date()) async throws -> String {
    let winkel = EKEventStore()
    guard try await winkel.requestFullAccessToEvents() else { throw Fout.geenToegang }
    let k = Calendar.current, aantal = max(1, min(dagen, 14)), duur = TimeInterval(max(15, min(minuten, 480)) * 60)
    let dagNaam = DateFormatter(); dagNaam.locale = taal; dagNaam.dateFormat = "EEEE d MMM"
    let uur = DateFormatter(); uur.locale = taal; uur.dateFormat = "HH:mm"
    var regels: [String] = []
    for d in 0..<aantal {
      guard let dag = k.date(byAdding: .day, value: d, to: k.startOfDay(for: nu)),
            let van = k.date(bySettingHour: 8, minute: 0, second: 0, of: dag),
            let tot = k.date(bySettingHour: 22, minute: 0, second: 0, of: dag) else { continue }
      let begin = max(van, d == 0 ? nu : van)
      let alles = winkel.events(matching: winkel.predicateForEvents(withStart: k.startOfDay(for: dag), end: k.date(byAdding: .day, value: 1, to: dag) ?? tot, calendars: nil))
      let items = alles.filter { !$0.isAllDay && $0.startDate != nil && $0.endDate != nil }.sorted { $0.startDate! < $1.startDate! }
      let heleDag = alles.filter { $0.isAllDay }.compactMap { $0.title }
      var bezet = items.map { "\(uur.string(from: $0.startDate!))–\(uur.string(from: $0.endDate!)) \($0.title ?? "")" }
      bezet += heleDag.map { L("hele dag: ", "all day: ") + $0 }
      // Vrije blokken: de gaten tussen de afspraken, binnen 8:00–22:00.
      var vrij: [String] = [], vanaf = begin
      for e in items {
        let s: Date = e.startDate!, einde: Date = e.endDate!
        guard einde > vanaf else { continue }
        if s.timeIntervalSince(vanaf) >= duur, s <= tot { vrij.append("\(uur.string(from: vanaf))–\(uur.string(from: min(s, tot)))") }
        vanaf = max(vanaf, einde)
      }
      if tot.timeIntervalSince(vanaf) >= duur { vrij.append("\(uur.string(from: vanaf))–\(uur.string(from: tot))") }
      regels.append(L("dag \(d) (\(dagNaam.string(from: dag))): ", "day \(d) (\(dagNaam.string(from: dag))): ")
        + L("bezet ", "busy ") + (bezet.isEmpty ? "-" : bezet.prefix(8).joined(separator: ", "))
        + L("; vrij ", "; free ") + (vrij.isEmpty ? "-" : vrij.prefix(4).joined(separator: ", ")))
    }
    return L("Agenda (dag 0 = vandaag). Gebruik dit om een tijd te kiezen; noem geen afspraken die niet nodig zijn.\n",
             "Calendar (day 0 = today). Use this to pick a time; don’t mention appointments that aren’t needed.\n")
      + regels.joined(separator: "\n")
  }
}

/// De kaart en het wachten. De tool `plan` wacht hier op "Zet erin" of "Niet doen". Eén per gesprek.
@MainActor final class Planner: ObservableObject {
  @Published var voorstel: [PlanPunt]?
  /// Betaaldag (18 nov): de brief noemt meer datums. De kaart laat jou eerst de dag kiezen; Melo kiest niet zelf.
  @Published var kiesDag = false
  /// Na Zet erin de klaar-kaart met Zet terug, ook in de app: bij een kaart uit een brief of rekening (Betaaldag, 18 nov).
  var metTerug = false
  /// Jij koos een dag op de kaart: dan de gewone kaart met alleen die dag, en Zet erin.
  func kies(_ i: Int) {
    guard let v = voorstel, v.indices.contains(i) else { return }
    withAnimation(Beweging.groei) { kiesDag = false; voorstel = [v[i]] }
  }
  @Published private(set) var bezig = false
  /// De tool agenda kijkt nu in je agenda (de tekst naast de puntjes, Chat.status).
  @Published var kijkt = false
  /// Per vraag van de gebruiker (Chat.send zet de teller): kwam er iets in de agenda, en zei de gebruiker al "Niet doen"?
  /// Zo kijkt het gesprek na of een belofte ("ik zal je herinneren") klopt, en komt de kaart na "Niet doen" niet steeds terug
  /// (toets 22 okt op de iPhone: in het Engels tot 30 kaarten achter elkaar, tot het gesprek vol was).
  /// Eén kaart per vraag: het model negeerde "roep plan niet opnieuw aan" en vroeg tot 20+ keer hetzelfde (toets 22 okt).
  private var gelukt = 0, nee = 0, neeBijVraag = 0, geluktBijVraag = 0, kaarten = 0, kaartenBijVraag = 0
  /// De vraag van nu: mogen de tools er iets mee (Plannen.magTools)?
  private(set) var vraagTekst = ""
  /// De vraag van nu, ook voor de plek: die komt alleen op de kaart als hij in de vraag staat. Wist de vorige uitkomst.
  /// Een vraag uit het menu "Melo, doe hier iets mee" (extensie): daar hoort één afspraak of herinnering bij (26 okt:
  /// "dit moet gwn 1 ding zijn"). App.ontvang zet de tekst van die vraag; PlanTool houdt dan alleen het eerste punt.
  var eenPuntVoor: String?
  /// Wat de Mac in een foto of document bij de vraag las (29 okt, zoals Melo voor iPhone: een foto met "zet dit in mijn
  /// agenda", de gegevens staan in de foto). Alleen voor de plek, die in de vraag óf in de foto moet staan.
  private(set) var bronTekst = ""
  /// De brief, PDF of foto zelf, letterlijk zoals de Mac hem las (6 nov): de kaart zet de zin met de gekozen datum en tijd
  /// ernaast (BronZin). Leeg: geen bijlage bij deze vraag.
  private(set) var origineel = ""
  func nieuweVraag(_ t: String, bron: String? = nil, origineel o: String? = nil) { metTerug = false; kiesDag = false; vraagTekst = t; bronTekst = bron ?? ""; origineel = o ?? ""; uitkomst = nil; neeBijVraag = nee; geluktBijVraag = gelukt; kaartenBijVraag = kaarten; laatsteTerug = nil; botsingen = [:] }

  /// Buiten de app (Meteen, 11 nov): geen kaart, Melo zet het meteen in Agenda of Herinneringen. Het vraagvenster (Fn,
  /// ⌃⌥M, Opdrachten) zet dit aan; in het hoofdvenster staat het uit. Alleen bij je eigen woorden: met een brief, foto of
  /// tekst uit een andere app erbij komt de datum niet van jou, en blijft de kaart om hem na te kijken.
  var meteen = false
  var doetMeteen: Bool { meteen && bronTekst.isEmpty && origineel.isEmpty }
  /// Na meteen doen: de id om terug te draaien (Meteen.bewaar), en per punt wat er dan al staat ("Je hebt dan al …").
  private(set) var laatsteTerug: String?
  private(set) var botsingen: [UUID: String] = [:]
  /// Het laatste punt dat meteen erin ging, met wat er toen in kwam: "nee, om half elf" verzet dat, in plaats van een tweede.
  private var meteenGezet: (punt: UUID, terug: Meteen.Terug)?
  func meteenGezet(voor p: PlanPunt) -> Meteen.Terug? {
    guard let m = meteenGezet, m.punt == p.id, Date().timeIntervalSince(m.terug.op) < 3600 else { return nil }
    return m.terug
  }
  var gezet: Bool { gelukt > geluktBijVraag }
  var alNee: Bool { nee > neeBijVraag }
  var alKaart: Bool { kaarten > kaartenBijVraag }
  var magTools: Bool { Plannen.magTools(vraagTekst) }
  private var wacht: CheckedContinuation<[PlanPunt]?, Never>?

  /// Hoe het plannen bij deze vraag afliep. Chat zet dan een vaste zin neer in plaats van wat het model ervan maakt: na
  /// "Niet doen" schreef het model de toolregel letterlijk over ("De gebruiker wilde dit zo niet inplannen. Vraag in één
  /// zin wat er anders moet.", test 22 okt).
  enum Uitkomst: Equatable { case gezet([PlanPunt]), afgewezen, onbekendeDag(String), ongeldigeTijd(String), geenToegang }
  var uitkomst: Uitkomst?
  func noteer(_ u: Uitkomst) { uitkomst = u }
  /// De vaste zin bij een uitkomst.
  static func zin(_ u: Uitkomst) -> String {
    switch u {
    case .gezet(let punten):
      let lijst = punten.map { "\($0.titel), \(PlanKaart.wanneer($0))" }.joined(separator: "; ")
      return L("Staat erin: \(lijst).", "Added: \(lijst).")
    case .afgewezen:
      return L("Goed, ik heb niets ingepland. Wat moet er anders: de dag, de tijd of iets anders?",
               "Okay, I didn’t schedule anything. What should change: the day, the time or something else?")
    case .onbekendeDag(let d):
      let wat = d.trimmingCharacters(in: .whitespacesAndNewlines)
      return L("Welke dag bedoel je\(wat.isEmpty ? "" : " met „\(wat)”")? Zeg het bijvoorbeeld als morgen, vrijdag of 28 oktober, dan zet ik het klaar.",
               "Which day do you mean\(wat.isEmpty ? "" : " by “\(wat)”")? Say it like tomorrow, Friday or 28 October, and I’ll set it up.")
    case .ongeldigeTijd(let t):
      return L("„\(t.trimmingCharacters(in: .whitespaces))” is geen tijd die bestaat. Hoe laat moet het zijn?",
               "“\(t.trimmingCharacters(in: .whitespaces))” isn’t a real time. What time should it be?")
    case .geenToegang:
      return L("Ik mag nog niet in je agenda. Zet het aan in Systeeminstellingen › Privacy en beveiliging › Agenda's (en Herinneringen), dan probeer ik het opnieuw.",
               "I’m not allowed into your calendar yet. Turn it on in System Settings › Privacy & Security › Calendars (and Reminders), then I’ll try again.")
    }
  }

  /// Laat de kaart zien en wacht. Geeft de goedgekeurde punten terug, of nil (ook als het gesprek stopt).
  /// De laatste kaart met één punt in dit gesprek, ook na "Niet doen": een aanpassing ("nee, om half elf") gaat daarvan uit.
  private(set) var vorige: (punt: PlanPunt, op: Date)?
  var vorigeKaart: PlanPunt? { vorige.flatMap { Date().timeIntervalSince($0.op) < 3600 ? $0.punt : nil } }

  func vraag(_ punten: [PlanPunt]) async -> [PlanPunt]? {
    guard !punten.isEmpty else { return nil }
    kaarten += 1
    if punten.count == 1 { vorige = (punten[0], Date()) }
    // Meteen nooit in een beurt met tekst van buiten (Startpoort, 21 nov): dan altijd de kaart, en pas na jouw tik.
    if doetMeteen, Startpoort.beurt?.heeftBuiten != true {
      naTik = false
      // Geen kaart: meteen goedgekeurd. Wel eerst kijken wat er dan al staat, vóór Melo het erin zet (anders botst het
      // nieuwe punt met zichzelf). Hele dagen en lange blokken tellen niet mee (Meteen.telt).
      let blokken = await Task.detached {
        punten.map { p in p.herinnering || p.minuten >= Meteen.langBlok ? nil : Vormen.botsing(p.begin, minuten: p.minuten, met: Vormen.bezet(p.begin, minuten: p.minuten)) }
      }.value
      botsingen = [:]
      for (p, b) in zip(punten, blokken) { if let b { botsingen[p.id] = Vormen.botsingTekst(b) } }
      return punten
    }
    let ja: [PlanPunt]? = await withTaskCancellationHandler {
      await withCheckedContinuation { c in
        wacht?.resume(returning: nil)
        if Task.isCancelled { c.resume(returning: nil); return }
        wacht = c
        withAnimation(Beweging.groei) { voorstel = punten }
      }
    } onCancel: {
      Task { @MainActor in self.antwoord(nil) }
    }
    naTik = ja != nil
    return ja
  }

  /// Jij koos op de kaart een andere agenda: op de kaart zetten en onthouden voor de volgende keer.
  func kiesAgenda(_ a: AgendaKiezer.Agenda, voor i: Int) {
    guard var v = voorstel, v.indices.contains(i) else { return }
    v[i].agenda = a
    voorstel = v
    AgendaKiezer.onthoud(titel: v[i].titel, agenda: a.id)
  }

  func antwoord(_ punten: [PlanPunt]?) {
    let c = wacht
    wacht = nil
    if c != nil && punten == nil { nee += 1 }
    withAnimation(Beweging.groei) { voorstel = nil; kiesDag = false }
    c?.resume(returning: punten)
  }

  /// Kwamen de punten van de laatste `vraag` uit jouw tik op de kaart (Zet erin)? Dan zet zetErin ze in een beurt `.kaartTik`:
  /// ook als de vraag tekst van buiten had, mag het dan, want jij tikte (Startpoort, 21 nov). Meteen: false.
  private var naTik = false

  func zetErin(_ punten: [PlanPunt]) async throws -> Int {
    let getikt = naTik
    naTik = false
    bezig = true
    defer { bezig = false }
    let (n, terug) = try await Meteen.neemOp {
      if getikt { return try await Startpoort.$beurt.withValue(.kaartTik("Zet erin")) { try await Plannen.zetErin(punten) } }
      return try await Plannen.zetErin(punten)
    }
    if doetMeteen || metTerug {
      laatsteTerug = Meteen.bewaar(terug)
      meteenGezet = punten.count == 1 ? (punten[0].id, terug) : nil
    }
    gelukt += 1
    return n
  }
}

// MARK: - Meteen

/// Buiten de app doet Melo het meteen (11 nov: "dit moet sws gebeuren eigenlijk... behalve als je in de app werkt").
/// Fn-dicteren, het vraagvenster (⌃⌥M), Opdrachten, een taak op de achtergrond, "Melo let voor je op" en Remote control
/// zetten afspraken en herinneringen meteen in Agenda of Herinneringen, met Terugdraaien. In de app blijft de kaart met
/// "Zet erin". Een bericht aan iemand anders, iets verwijderen of betalen vraagt altijd eerst ja (klikvraag 11 nov), net als
/// een botsing tussen twee afspraken die er al staan (11 nov: dan een melding "je hebt dan dit al").
enum Meteen {
  /// Wat er bij één keer meteen doen in Agenda en Herinneringen kwam: genoeg om het terug te draaien. Alleen id's, geen titels.
  struct Terug: Codable, Equatable, Sendable {
    var afspraken: [String] = []
    var herinneringen: [String] = []
    var op = Date()
    var leeg: Bool { afspraken.isEmpty && herinneringen.isEmpty }
  }

  /// Verzamelt wat Plannen.zetErin, Vormen.zetLijst, Vormen.zetHerhaling en Voorstellen bewaren, zolang `neemOp` loopt.
  final class Opname: @unchecked Sendable {
    private let slot = NSLock()
    private var t = Terug()
    func afspraak(_ id: String?) { guard let id, !id.isEmpty else { return }; slot.lock(); t.afspraken.append(id); slot.unlock() }
    func herinnering(_ id: String) { guard !id.isEmpty else { return }; slot.lock(); t.herinneringen.append(id); slot.unlock() }
    var terug: Terug { slot.lock(); defer { slot.unlock() }; return t }
  }
  @TaskLocal static var opname: Opname?

  /// Doe `werk` en geef ook terug wat erin kwam.
  static func neemOp<T>(_ werk: () async throws -> T) async rethrows -> (T, Terug) {
    let o = Opname()
    let uit = try await $opname.withValue(o) { try await werk() }
    return (uit, o.terug)
  }

  /// Een afspraak van zo lang of langer is achtergrond (vakantie, een dag op kantoor), geen afspraak waar iets mee botst.
  static let langBlok = 8 * 60
  /// Telt deze afspraak bij "Je hebt dan al …" en bij botsingen? Niet: de hele dag, vrij, afgezegd, of een blok van 8 uur of
  /// meer (11 nov: "ik zet vaak iets in mijn agenda voor een hele dag … op vakantie voor een week. maar dan moet ik nog
  /// wel een deadline kunnen invoegen"). Ook een week vakantie die met tijden in je agenda staat, telt dus niet.
  nonisolated static func telt(_ e: EKEvent) -> Bool {
    guard !e.isAllDay, e.status != .canceled, e.availability != .free, let s = e.startDate, let eind = e.endDate else { return false }
    return eind.timeIntervalSince(s) < TimeInterval(langBlok * 60)
  }

  /// Bewaard per id, alleen id's (UserDefaults "meteenTerug"), hooguit 30 en een week: zo werkt Terugdraaien ook vanuit een
  /// melding na een herstart, en "terug" in WhatsApp.
  private static let sleutel = "meteenTerug", laatsteSleutel = "meteenLaatste"
  @MainActor static func bewaar(_ t: Terug) -> String? {
    guard !t.leeg else { return nil }
    let id = UUID().uuidString
    var alles = lijst()
    alles[id] = t
    let week = Date().addingTimeInterval(-7 * 24 * 3600)
    alles = alles.filter { $0.value.op > week }
    for k in alles.sorted(by: { $0.value.op > $1.value.op }).dropFirst(30).map(\.key) { alles[k] = nil }
    schrijf(alles)
    UserDefaults.standard.set(id, forKey: laatsteSleutel)
    return id
  }
  private static func lijst() -> [String: Terug] {
    UserDefaults.standard.data(forKey: sleutel).flatMap { try? JSONDecoder().decode([String: Terug].self, from: $0) } ?? [:]
  }
  private static func schrijf(_ alles: [String: Terug]) {
    if let d = try? JSONEncoder().encode(alles) { UserDefaults.standard.set(d, forKey: sleutel) }
  }
  /// Kan dit nog terug (niet al teruggedraaid, niet ouder dan een week)?
  @MainActor static func kan(_ id: String) -> Bool { lijst()[id] != nil }
  /// Het laatste dat meteen gebeurde, voor "terug" in WhatsApp: hooguit 6 uur oud.
  @MainActor static func laatste(nu: Date = Date()) -> String? {
    guard let id = UserDefaults.standard.string(forKey: laatsteSleutel), let t = lijst()[id], nu.timeIntervalSince(t.op) < 6 * 3600 else { return nil }
    return id
  }
  /// Vergeet alles (Gegevens wissen, Vergeet alles).
  static func vergeet() { for k in [sleutel, laatsteSleutel] { UserDefaults.standard.removeObject(forKey: k) } }

  /// Haalt weg wat Melo meteen zette. Een herhaling helemaal: Melo zette de hele reeks. Nil als het al teruggedraaid was of
  /// te oud is; anders hoeveel er weg is.
  @MainActor static func draaiTerug(_ id: String) async -> Int? {
    var alles = lijst()
    guard let t = alles[id] else { return nil }
    alles[id] = nil
    schrijf(alles)
    return await haalWeg(t)
  }
  nonisolated static func haalWeg(_ t: Terug) async -> Int {
    let w = EKEventStore()
    var n = 0
    if !t.afspraken.isEmpty, (try? await w.requestFullAccessToEvents()) == true {
      for id in t.afspraken { if let e = w.event(withIdentifier: id), (try? w.remove(e, span: .futureEvents, commit: false)) != nil { n += 1 } }
    }
    if !t.herinneringen.isEmpty, (try? await w.requestFullAccessToReminders()) == true {
      for id in t.herinneringen { if let r = w.calendarItem(withIdentifier: id) as? EKReminder, (try? w.remove(r, commit: false)) != nil { n += 1 } }
    }
    try? w.commit()
    return n
  }

  /// "terug" in WhatsApp: alleen het hele bericht, zodat "ik kom terug" of "terug naar huis" niets terugdraait.
  static func wilTerug(_ tekst: String) -> Bool {
    let t = tekst.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " .!↩️"))
    return ["terug", "terugdraaien", "draai terug", "draai het terug", "zet terug", "ongedaan maken", "maak ongedaan", "undo", "rückgängig", "annuler", "deshacer"].contains(t)
      || Opdrachtwoord.isTerug(tekst)   // het woord in alle 15 talen (17 nov)
  }

  /// Na Terugdraaien, in een melding of in WhatsApp.
  static func teruggedraaid(_ n: Int?) -> String {
    guard let n else { return L("Dat kan niet meer terug: het is al teruggedraaid of te lang geleden.", "That can’t be undone anymore: it was already undone or too long ago.", "Das lässt sich nicht mehr rückgängig machen: schon rückgängig gemacht oder zu lange her.") }
    return n == 0 ? L("Ik vind het niet meer in je agenda of herinneringen. Misschien heb je het al weggehaald.", "I can’t find it in your calendar or reminders anymore. Maybe you already removed it.", "Ich finde es nicht mehr in deinem Kalender oder deinen Erinnerungen. Vielleicht hast du es schon entfernt.")
      : L("↩️ Teruggedraaid: het staat er niet meer in.", "↩️ Undone: it’s no longer in there.", "↩️ Rückgängig gemacht: es ist nicht mehr eingetragen.")
  }
}

/// `agenda`: wat er staat en waar tijd is. Alleen lezen, op deze Mac.
/// De @Guide-teksten van de tools zijn Engels (22 okt): met Nederlandse voorbeelden ("morgen, dinsdag") schreef het model op
/// de iPhone in het Engels "maandag" voor "tomorrow", en kwam de afspraak op de verkeerde dag.
struct AgendaTool: Tool {
  let name = "agenda"
  let planner: Planner
  let description = AgendaTool.beschrijving
  static var beschrijving: String { L("Laat zien wat er de komende dagen in de agenda van de gebruiker staat en wanneer hij tijd heeft. Alleen als de gebruiker vraagt wanneer hij tijd heeft of wat er gepland staat. Niet gebruiken als de gebruiker zelf een dag of tijd noemt: gebruik dan plan.",
                      "Shows what is in the user’s calendar in the coming days and when they have time. Only when the user asks when they have time or what is planned. Don’t use it when the user gives a day or time: use plan.") }

  @Generable struct Arguments {
    @Guide(description: "How many days ahead to look, 1 to 14", .range(1...14))
    var dagen: Int
    @Guide(description: "How many free minutes are needed, for example 60", .range(15...480))
    var minuten: Int
  }

  func call(arguments: Arguments) async throws -> String {
    if let niet = Plannen.agendaNietNodig(await planner.vraagTekst) { return niet }
    await MainActor.run { planner.kijkt = true }
    defer { Task { @MainActor in planner.kijkt = false } }
    do {
      return try await Plannen.overzicht(dagen: arguments.dagen, minuten: arguments.minuten)
    } catch {
      return L("Melo mag de agenda niet lezen. Zeg dat de gebruiker dit kan aanzetten in Systeeminstellingen › Privacy en beveiliging › Agenda's, of vraag zelf een tijd.",
               "Melo isn’t allowed to read the calendar. Say the user can turn this on in System Settings › Privacy & Security › Calendars, or ask for a time.")
    }
  }
}

/// `plan`: afspraken en herinneringen klaarzetten. De gebruiker keurt ze eerst goed (Planner).
struct PlanTool: Tool {
  let name = "plan"
  let description = L("Zet afspraken of herinneringen klaar in Apple Agenda of Herinneringen. De gebruiker ziet ze eerst en keurt ze goed.",
                      "Prepares events or reminders in Apple Calendar or Reminders. The user sees them first and approves.")
  let planner: Planner

  @Generable enum Soort { case afspraak, herinnering }

  @Generable struct Punt {
    @Guide(description: "afspraak = an event in the calendar, herinnering = a reminder")
    var soort: Soort
    @Guide(description: "Short title in the user’s language, like Dentist or Tandarts")
    var titel: String
    @Guide(description: "When, in the words the user used or as a date: today, tomorrow, Tuesday, next week Friday, 28 October (also morgen, dinsdag)")
    var dag: String
    @Guide(description: "Start time as HH:MM in 24 hours, like 19:30, or empty if there is no time")
    var tijd: String
    // Begrensd (22 okt): het model schreef eens "1000…0" minuten, en dan liep het antwoord vast (decodingFailure).
    @Guide(description: "Duration in minutes, for example 60", .range(5...600))
    var minuten: Int
    @Guide(description: "Place, or empty")
    var plek: String
  }

  @Generable struct Arguments {
    @Guide(description: "The events or reminders, at most 10")
    var punten: [Punt]
  }

  func call(arguments: Arguments) async throws -> String {
    guard await planner.magTools else { return Plannen.geenTool }
    let vraag = await planner.vraagTekst, bron = await planner.bronTekst
    // "Zet dit in mijn agenda" is een afspraak, ook als het model een herinnering koos (29 okt: "ik zeg agenda en hij
    // maakt een herinnering").
    let wilAgenda = Plannen.wilAgenda(vraag)
    // Eén punt: wat de gebruiker zelf typte gaat voor wat het model rekende (praktijktoets iPhone 29 okt).
    let enkel = arguments.punten.count == 1
    var getypt = enkel ? Plannen.uitVraag(vraag) : (dag: nil, uur: nil, minuten: nil)
    getypt.uur = getypt.uur.map { Plannen.avondAlsVoorbij($0, vraag: vraag) }
    // Een foto of document erbij, en het model gaf een dag die de app niet kent ("do" bij "Tandarts do 5/11 14.30"): de dag
    // en tijd uit die tekst, gelezen zoals de typkaart. Alleen bij één afspraak.
    // Noemt de brief meer datums ("afspraak gewijzigd": de oude en de nieuwe), dan niet de eerste nemen: de datum waar de tijd
    // van het model bij staat, of anders vragen welke dag (BronZin.dagUitBron, 6 nov). Uit de brief zelf, niet de samenvatting.
    let origineel = await planner.origineel
    let brief = origineel.isEmpty ? (Beeld.gelezen(uit: bron) ?? bron) : origineel
    let uitBron: (dag: Date?, uur: (Int, Int)?)? = {
      guard enkel, !bron.isEmpty else { return nil }
      switch BronZin.dagUitBron(brief, tijd: arguments.punten.first?.tijd ?? "") {
      case .geenDatum: let v = Vormen.dagEnTijd(brief, nu: Date()); return (v.dag, v.uur)
      case .twijfel: return nil
      case .dag(let d, let u, let m): return (d, u.flatMap { u in m.map { (u, $0) } })
      }
    }()
    var punten: [PlanPunt] = []
    for p in arguments.punten.prefix(10) {
      let t = p.titel.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !t.isEmpty else { continue }
      // Een dag die de app niet kent of een tijd die niet bestaat: niet gokken, maar vragen (test 22 okt: onbekend werd
      // vandaag, 10:99 werd 10:00). Chat zet de vraag neer (Planner.Uitkomst).
      // Een weekdag van het model bij een brief met één datum op die weekdag: die datum (BronZin.datumOpWeekdag).
      let vanModel = Plannen.dag(p.dag).map { d in bron.isEmpty ? d : BronZin.datumOpWeekdag(brief, zoals: d, woord: p.dag) ?? d }
      // Alleen een tijd en geen dag ("ik moet om 22:00 naar mijn vriendin", 9 nov): vandaag, of morgen als die tijd al
      // voorbij is. Zo zegt iedereen het; vragen "welke dag?" voelde als een formulier. Gaat ook voor de dag van het model:
      // Gemma vulde op maandag "maandag" in, en dat werd maandag over een week.
      // Alleen als het model geen dag gaf, een dag die al voorbij is (vandaag 22:00 om 23:00), of een dag over een week of
      // meer: anders wint de dag van het model, want die kent het gesprek ("morgen om 22:00" en dan "nee, om half elf",
      // of "dit weekend om 10"; review 9 nov).
      let alleenTijd: Date? = enkel && bron.isEmpty && !Plannen.noemtDag(vraag) ? getypt.uur.flatMap { Plannen.eerstvolgend($0) }
        .flatMap { t in vanModel.map { $0 < t || $0 >= Calendar.current.date(byAdding: .day, value: 6, to: t)! } ?? true ? t : nil } : nil
      guard let dag = getypt.dag ?? alleenTijd ?? vanModel ?? uitBron?.dag else { await planner.noteer(.onbekendeDag(p.dag)); return L("Vraag welke dag.", "Ask which day.") }
      // Een tijdvak van het model ("14:00 - 15:30", foto van een mail) is een begin en een duur, geen tijd die niet bestaat.
      let vak = Vormen.dagEnTijd(p.tijd, nu: dag)
      let tijdvak = vak.minuten != nil ? vak.uur : nil
      if getypt.uur == nil, tijdvak == nil, Plannen.tijdOngeldig(p.tijd) { await planner.noteer(.ongeldigeTijd(p.tijd)); return L("Vraag hoe laat.", "Ask what time.") }
      let k = Calendar.current
      let herinnering = p.soort == .herinnering && !wilAgenda
      let vanBron = vanModel == nil && p.tijd.isEmpty ? uitBron?.uur : nil
      let moment = (getypt.uur ?? tijdvak ?? vanBron).flatMap { k.date(bySettingHour: $0.0, minute: $0.1, second: 0, of: dag) } ?? Plannen.tijd(p.tijd, op: dag)
      let begin = moment ?? k.date(bySettingHour: 9, minute: 0, second: 0, of: dag) ?? dag
      // Een plek die alleen de titel herhaalt ("Tandarts" bij Tandarts) zegt niets.
      let plek = Plannen.plek(p.plek, vraag: vraag + "\n" + bron)
      punten.append(PlanPunt(herinnering: herinnering, titel: String(t.prefix(80)), begin: begin,
                             minuten: max(5, min(getypt.minuten ?? (tijdvak != nil ? vak.minuten : nil) ?? p.minuten, 600)),
                             plek: plek.isEmpty || t.lowercased().contains(plek.lowercased()) ? "" : plek,   // ook "Testafspraak Tandarts" met plek "Tandarts": geen plek (16 nov)
                             metTijd: !herinnering || moment != nil))
    }
    // Twee keer hetzelfde (proef 26 okt: twee keer "Paspoort verlengen" op één dag): één keer.
    var gezien = Set<String>()
    punten = punten.filter { gezien.insert($0.titel.lowercased() + "|" + String(Calendar.current.startOfDay(for: $0.begin).timeIntervalSince1970)).inserted }
    if await planner.eenPuntVoor == vraag { punten = Array(punten.prefix(1)) }
    // Eén punt en de gebruiker noemde zelf één dag: die dag, met de tijd van het model ("morgenavond" werd "donderdag").
    punten = Plannen.samengevoegd(punten)
    if punten.count == 1, getypt.dag == nil, let d = Plannen.dagInVraag(await planner.vraagTekst), !Calendar.current.isDate(punten[0].begin, inSameDayAs: d) {
      let uur = Calendar.current.dateComponents([.hour, .minute], from: punten[0].begin)
      punten[0].begin = Calendar.current.date(bySettingHour: uur.hour ?? 9, minute: uur.minute ?? 0, second: 0, of: d) ?? d
    }
    guard !punten.isEmpty else {
      return L("Er was niets om in te plannen. Vraag kort wat en wanneer.", "There was nothing to schedule. Briefly ask what and when.")
    }
    // Eén kaart per vraag. Een tweede aanroep stopt het antwoord met een vaste, ware zin (Chat.send vangt MeloKlaar op):
    // anders kwam de kaart na "Niet doen" steeds terug, of na "Zet erin" nog eens (dubbel in je agenda).
    if await planner.alKaart {
      throw MeloKlaar(tekst: await planner.gezet ? L("Gedaan, het staat erin.", "Done, it’s in.")
        : await planner.alNee ? await Planner.zin(.afgewezen)
        : L("Dat heb ik nog niet ingepland. Zeg het nog eens met de dag en de tijd.", "I haven’t scheduled that yet. Tell me again with the day and time."))
    }
    // De agenda per afspraak, op deze Mac gekozen; staat op de kaart.
    punten = Plannen.metAgenda(punten)
    // "Niet doen": een vaste zin. Het model herhaalde anders de instructie letterlijk ("De gebruiker wilde dit zo niet…").
    guard let goed = await planner.vraag(punten) else {
      await planner.noteer(.afgewezen)
      throw MeloKlaar(tekst: await Planner.zin(.afgewezen))
    }
    do {
      let n = try await planner.zetErin(goed)
      await planner.noteer(.gezet(goed))
      return L(n == 1 ? "Het staat in je agenda." : "\(n) dingen staan in je agenda.", n == 1 ? "It’s in your calendar." : "\(n) things are in your calendar.")
    } catch {
      await planner.noteer(.geenToegang)
      return L("Geen toegang tot de agenda.", "No access to the calendar.")
    }
  }
}

/// De kaart boven het invoerveld: wat Melo wil inplannen, als dezelfde kaart als bij typen. Pas na "Zet erin" komt het in je agenda.
struct PlanKaart: View {
  @ObservedObject var planner: Planner

  static func wanneer(_ p: PlanPunt) -> String {
    let d = DateFormatter(); d.locale = Plannen.taal; d.dateFormat = p.metTijd ? "EEE d MMM, HH:mm" : "EEE d MMM"
    let wanneer = d.string(from: p.begin)
    if p.herinnering { return wanneer }
    let duur = p.minuten % 60 == 0 ? "\(p.minuten / 60) " + L("uur", "h") : "\(p.minuten) min"
    return wanneer + " · " + duur + (p.plek.isEmpty ? "" : " · " + p.plek)
  }

  var body: some View {
    if planner.kiesDag, let punten = planner.voorstel, punten.count > 1 {
      DagKiesKaart(planner: planner, punten: punten)
    } else if let punten = planner.voorstel {
      // Dezelfde kaart als bij typen (Vorm.swift): wat erin komt, met dag, tijd en plek; één zwarte knop.
      // Kaal (1 nov: "veeeeel cleaner", daarna "needs to be more clean"): alleen wat erin komt en twee knoppen ernaast.
      // Geen label, geen icoon, geen ↵-teken; een zachte schaduw in plaats van een rand.
      let vormen = punten.map(Vorm.init)
      HStack(alignment: .bottom, spacing: 16) {
        VStack(alignment: .leading, spacing: 12) {
          ForEach(Array(vormen.enumerated()), id: \.offset) { i, v in
            VormInhoud(vorm: v, kiesAgenda: { planner.kiesAgenda($0, voor: i) })
            // Uit een brief, PDF of foto: de zin waar deze datum en tijd in staan, letterlijk, met de waarden vet (6 nov).
            if !planner.origineel.isEmpty {
              BriefZinRegel(gevonden: BronZin.voorAfspraak(planner.origineel, begin: punten[i].begin, metTijd: punten[i].metTijd))
            }
          }
        }
        Spacer(minLength: 0)
        HStack(spacing: 4) {
          Button { planner.antwoord(nil) } label: {
            Text(L("Niet doen", "Don’t")).font(.system(size: 13)).foregroundStyle(.secondary)
              .padding(.horizontal, 10).frame(minHeight: 30).contentShape(Rectangle())
          }
          .keyboardShortcut(.cancelAction)
          Button { planner.antwoord(punten) } label: {
            Text(L("Zet erin", "Add")).font(.system(size: 13, weight: .medium)).foregroundStyle(.background)
              .padding(.horizontal, 14).frame(height: 30)
              .background(Capsule().fill(.primary))  // zwart in licht, wit in donker
              .contentShape(Capsule())
          }
          .keyboardShortcut(.defaultAction)
        }
        .buttonStyle(.plain)
      }
      .padding(16)
      .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(nsColor: .textBackgroundColor))
        .shadow(color: .black.opacity(0.07), radius: 12, y: 2))
      .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
      .frame(maxWidth: 720).padding(.horizontal, 20).padding(.bottom, 8)
      .transition(Beweging.kaart)
    } else if planner.bezig {
      Label(L("Melo plant…", "Melo is scheduling…"), systemImage: "calendar")
        .font(.system(size: 12)).foregroundStyle(.secondary)
        .frame(maxWidth: 720, alignment: .leading).padding(.horizontal, 28).padding(.bottom, 6)
    }
  }
}

/// De zin uit de brief onder een kaart (6 nov 2026, BronZin; zoals App/Plannen.swift op de iPhone): letterlijk, tussen
/// aanhalingstekens, de gekozen datum en tijd vet. Staat de waarde niet letterlijk in de brief, dan het verzoek om het na te kijken.
struct BriefZinRegel: View {
  let gevonden: BronZin.Gevonden?

  static func tekst(_ g: BronZin.Gevonden) -> AttributedString {
    let u = Array(g.zin.utf16)
    func stuk(_ r: Range<Int>) -> String { BronZin.opEenRegel(String(decoding: u[r], as: UTF16.self)) }
    var a = AttributedString(L("„", "“")), i = 0
    for r in g.nadruk where r.lowerBound >= i && r.upperBound <= u.count {
      a += AttributedString(stuk(i..<r.lowerBound))
      var vet = AttributedString(stuk(r))
      vet.font = .system(size: 12, weight: .semibold); vet.foregroundColor = .primary
      a += vet; i = r.upperBound
    }
    return a + AttributedString(stuk(i..<u.count) + "”")
  }

  var body: some View {
    Group {
      if let g = gevonden {
        Text(BriefZinRegel.tekst(g)).textSelection(.enabled)
          .accessibilityLabel(L("Uit de brief: ", "From the letter: ") + BronZin.opEenRegel(g.zin))
      } else {
        Text(L("Deze datum staat niet letterlijk in de brief. Kijk hem even na.", "This date isn’t in the letter word for word. Please check it."))
      }
    }
    .font(.system(size: 12)).foregroundStyle(.secondary)
    .fixedSize(horizontal: false, vertical: true)
    .frame(maxWidth: 520, alignment: .leading)
  }
}

/// De brief noemt meer datums (Betaaldag, 18 nov, gelijk met de iPhone): Melo kiest niet zelf. Een klik op een dag geeft de
/// gewone kaart met alleen die dag; pas daar zet Zet erin hem in je agenda.
struct DagKiesKaart: View {
  @ObservedObject var planner: Planner
  let punten: [PlanPunt]

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text(L("Welke dag?", "Which day?")).font(.system(size: 13)).foregroundStyle(.secondary)
        Spacer(minLength: 0)
        Button { planner.antwoord(nil) } label: {
          Text(L("Niet doen", "Don’t")).font(.system(size: 13)).foregroundStyle(.secondary)
            .padding(.horizontal, 10).frame(minHeight: 30).contentShape(Rectangle())
        }
        .buttonStyle(.plain).keyboardShortcut(.cancelAction)
      }
      Text(punten[0].titel).font(.system(size: 15, weight: .semibold))
      ForEach(Array(punten.enumerated()), id: \.offset) { i, p in
        Button { planner.kies(i) } label: {
          Text(Vormen.dagTekst(p.begin)).font(.system(size: 13)).monospacedDigit()
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading).padding(.horizontal, 12)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.primary.opacity(0.12)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
      }
      if !planner.origineel.isEmpty { BriefZinRegel(gevonden: BronZin.teDoen(planner.origineel)) }
    }
    .padding(16)
    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(nsColor: .textBackgroundColor))
      .shadow(color: .black.opacity(0.07), radius: 12, y: 2))
    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
    .frame(maxWidth: 720).padding(.horizontal, 20).padding(.bottom, 8)
  }
}
