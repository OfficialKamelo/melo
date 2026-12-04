// Een afspraak aanpassen die al in je agenda staat (4 nov 2026: "je moet ook in melo je agenda aan kunnen passen met
// dingen die al staan"). Tot nu toe kon Melo alleen de afspraak verzetten die het zelf net had gezet (Plannen.laatstGezet).
// "verzet de tandarts naar vrijdag 15:00", "verplaats mijn afspraak met Noor van donderdag naar 16:00", "zeg de kapper af".
// Zoals het harnas (docs/melo-ios/HARNAS.md in kamelo-prive): de code leest de zin, zoekt de afspraak in Agenda en rekent de
// nieuwe tijd uit (Plannen.aangepast); het model doet niets. Je ziet de kaart met de oude tijd erbij en tikt Verzet of Zeg af;
// pas dan verandert er iets. Vindt de app niets, dan zegt Melo dat eerlijk. Toets: sh toets-bestaand.sh.
import EventKit
import Foundation

/// Wat er met een afspraak uit je agenda gebeurt, op de kaart.
enum BestaandeActie: Equatable, Sendable {
  case verzet(id: String, was: Date)
  case afzeggen(id: String)
}

/// Een afspraak uit Agenda, los van EventKit (zodat de toets zonder agenda kan).
struct AgendaItem: Equatable, Sendable {
  let id: String
  let titel: String
  let begin: Date
  let eind: Date
  let plek: String
  let heleDag: Bool
}

enum Bestaand {
  enum Soort: Equatable { case verzet, afzeggen }
  /// Wat de zin vraagt: welke afspraak (naam, eventueel de dag waarop hij nu staat) en, bij verzetten, waarheen.
  struct Vraag: Equatable { let soort: Soort; let naam: String; let van: String?; let naar: String }

  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  /// Het beleefde begin en "mijn/de afspraak met/bij" eraf: daarna staat de naam vooraan.
  static let beleefd = #"^(?:(?:nee|oké|ok|okay|hé|hey)[,.!]?\s+)?(?:kun je|kan je|kunt u|wil je|wilt u|zou je|can you|could you|please|kannst du|bitte)?\s*(?:even|eens|please|bitte|mal)?\s*"#
  /// Alleen "afspraak met/bij" valt weg; "vergadering met Noor" en "meeting with Noor" houden het soortwoord, anders
  /// werd het "Noor" en won de lunch met Noor (grote agendatoets 5 nov).
  static let lidwoord = #"(?:(?:mijn|m'n|de|het|die|my|the|meinen?|den|die|das)\s+)?(?:(?:afspraak|afspraken|appointment|termin)\s+(?:met|bij|with|at|mit|beim?)\s+)?"#
  static let verzet = rx(beleefd + #"(?:verzet|verplaats|verschuif|schuif|move|reschedule|push|verschieb\w*|verleg\w*)\s+"# + lidwoord
    + #"(.+?)(?:\s+(?:van|from|von)\s+(.+?))?\s+(?:naar|tot|to|until|auf|nach)\s+(.+?)[.!?]*$"#)
  /// "kun je de tandarts verplaatsen naar maandag", "kannst du den Zahnarzt auf Montag verschieben".
  static let verzetAchteraan = rx(beleefd + lidwoord + #"(.+?)(?:\s+(?:van|from|von)\s+(.+?))?\s+(?:verzetten|verplaatsen|verschuiven|opschuiven)\s+(?:naar|tot)\s+(.+?)[.!?]*$|"#
    + beleefd + lidwoord + #"(.+?)\s+(?:auf|nach)\s+(.+?)\s+(?:verschieben|verlegen)[.!?]*$"#)
  /// "een uur later", "half uur eerder", "2 dagen later", "a week later", "eine Stunde später".
  static let relatief = #"(?:(een half|half|anderhalf|een|één|\d+|a|an|one|two|three|einen|eine?|zwei|drei)\s+)?(uur|uren|minuten|minuut|min|kwartier|dag|dagen|week|weken|hours?|minutes?|mins?|days?|weeks?|stunden?|tage?n?|wochen?)\s+(later|eerder|vroeger|earlier|früher|später)"#
  /// "zet de tandarts een uur later", "maak de kapper een half uur eerder", "push the dentist an hour later".
  static let schuif = rx(beleefd + #"(?:verzet|verplaats|verschuif|schuif|zet|maak|move|push|verschieb\w*|leg)\s+"# + lidwoord
    + #"(.+?)(?:\s+(?:van|from|von)\s+(.+?))?\s+(?:naar\s+|to\s+|auf\s+|um\s+)?("# + relatief + #")[.!?]*$"#)
  static let relatiefRx = rx("^" + relatief + "$")
  static let afzeggen = rx(beleefd + #"(?:(?:zeg|sag)\s+"# + lidwoord + #"(.+?)(?:\s+(?:van|op|on|am|vom)\s+(.+?))?\s+(?:af|ab)|(?:annuleer|schrap|verwijder|cancel|delete|remove|lösch\w*|streich\w*)\s+"# + lidwoord
    + #"(.+?)(?:\s+(?:van|op|on|from|am|vom)\s+(.+?))?(?:\s+(?:uit mijn agenda|from my calendar|aus meinem kalender))?)[.!?]*$"#)

  /// "haal tandarts uit de agenda vrijdag", "haal de tandarts van vrijdag uit mijn agenda", "take the dentist out of my calendar
  /// on Friday", "nimm den Zahnarzt aus meinem Kalender" (8 nov: "Haal tandarts uit de agenda vrijdag" ging naar het model).
  static let uitAgenda = rx(beleefd + #"(?:haal|gooi|zet|take|remove|nimm|lösch\w*)\s+"# + lidwoord
    + #"(.+?)(?:\s+(?:van|op|on|from|am|vom)\s+(.+?))?\s+(?:uit|out of|from|aus)\s+(?:mijn|m'n|de|my|the|meinem|meinen|dem|den)\s+(?:agenda|kalender|calendar)"#
    + #"(?:\s+(?:op\s+|on\s+|am\s+|for\s+)?(.+?))?[.!?]*$"#)
  /// "kun je de lunch met Noor uit mijn agenda halen", "… van vrijdag uit de agenda verwijderen": het werkwoord achteraan.
  static let uitAgendaAchteraan = rx(beleefd + lidwoord + #"(.+?)(?:\s+(?:van|op|am|vom)\s+(.+?))?\s+(?:uit|aus)\s+(?:mijn|m'n|de|meinem|dem)\s+(?:agenda|kalender)\s+"#
    + #"(?:halen|weghalen|verwijderen|gooien|schrappen|nehmen|löschen|streichen)[.!?]*$"#)

  static let agendaWoord = rx(#"^(?:(?:mijn|m'n|de|my|the|meinem|meinen|den|dem)\s+)?(?:agenda|kalender|calendar)$"#)
  /// "kun je de oppas afzeggen", "kannst du den Arzt absagen": het werkwoord achteraan.
  static let afzeggenAchteraan = rx(beleefd + lidwoord + #"(.+?)(?:\s+(?:van|op|on|am|vom)\s+(.+?))?\s+(?:afzeggen|annuleren|schrappen|cancelen|absagen|streichen|löschen)[.!?]*$"#)
  /// Geen naam maar het begin van een zin over jezelf of een vraag ("ik moet de tandarts afzeggen", "hoe kan ik … afzeggen").
  static let geenNaamBegin: Set<String> = ["ik", "we", "wij", "jij", "je", "hij", "zij", "ze", "i", "you", "ich", "wir", "du", "hoe", "wat", "waarom",
    "wanneer", "moet", "mag", "kan", "kun", "how", "what", "why", "wie", "was", "warum", "soll", "muss"]

  /// De vraag uit een zin, of nil als het niet over een bestaande afspraak gaat.
  static func lees(_ invoer: String) -> Vraag? {
    let t = invoer.trimmingCharacters(in: .whitespacesAndNewlines)
    guard t.count >= 8, t.count <= 160, !t.contains("\n") else { return nil }
    func groep(_ m: NSTextCheckingResult, _ i: Int) -> String? {
      guard i < m.numberOfRanges, let r = Range(m.range(at: i), in: t) else { return nil }
      let s = t[r].trimmingCharacters(in: .whitespaces)
      return s.isEmpty ? nil : s
    }
    let r = NSRange(t.startIndex..., in: t)
    if let m = schuif.firstMatch(in: t, range: r), let (naam, van) = metDag(groep(m, 1), groep(m, 2)), let naar = groep(m, 3) {
      return Vraag(soort: .verzet, naam: naam, van: van, naar: naar)
    }
    if let m = verzet.firstMatch(in: t, range: r), let (naam, van) = metDag(groep(m, 1), groep(m, 2)), let naar = groep(m, 3) {
      return Vraag(soort: .verzet, naam: naam, van: van, naar: naar)
    }
    if let m = verzetAchteraan.firstMatch(in: t, range: r), let (naam, van) = metDag(groep(m, 1) ?? groep(m, 4), groep(m, 2)), let naar = groep(m, 3) ?? groep(m, 5) {
      return Vraag(soort: .verzet, naam: naam, van: van, naar: naar)
    }
    if let m = afzeggen.firstMatch(in: t, range: r), let (naam, van) = metDag(groep(m, 1) ?? groep(m, 3), groep(m, 2) ?? groep(m, 4)) {
      return Vraag(soort: .afzeggen, naam: naam, van: van, naar: "")
    }
    if let m = uitAgenda.firstMatch(in: t, range: r), let (naam, van) = metDag(groep(m, 1), groep(m, 2) ?? groep(m, 3)) {
      return Vraag(soort: .afzeggen, naam: naam, van: van, naar: "")
    }
    if let m = uitAgendaAchteraan.firstMatch(in: t, range: r), let ruw = groep(m, 1),
       let eerste = ruw.lowercased().split(separator: " ").first, !geenNaamBegin.contains(String(eerste)),
       let (naam, van) = metDag(ruw, groep(m, 2)) {
      return Vraag(soort: .afzeggen, naam: naam, van: van, naar: "")
    }
    if let m = afzeggenAchteraan.firstMatch(in: t, range: r), let ruw = groep(m, 1),
       let eerste = ruw.lowercased().split(separator: " ").first, !geenNaamBegin.contains(String(eerste)), ruw.split(separator: " ").count <= 5,
       let (naam, van) = metDag(ruw, groep(m, 2)) {
      return Vraag(soort: .afzeggen, naam: naam, van: van, naar: "")
    }
    return nil
  }

  /// "tandarts morgen", "morgen tandarts": de dag eruit, als de dag waarop hij nu staat (4 nov: "Verplaats morgen
  /// tandarts naar 17;00 op vrijdag" ging naar het model). Zonder dag erin blijft de naam zoals hij is.
  static func metDag(_ naam: String?, _ van: String?) -> (String, String?)? {
    guard var naam else { return nil }
    var van = van
    // "de verjaardag van Priya": "van Priya" is geen dag maar hoort bij de naam.
    if let v = van, Vormen.dagEnTijd(v, nu: Date()).dag == nil, !leesbaar(v) {
      // "from my calendar" is geen naam.
      if !agendaWoord.matches(in: v, range: NSRange(v.startIndex..., in: v)).isEmpty { van = nil } else { naam += " van " + v; van = nil }
    }
    if van == nil {
      let dt = Vormen.dagEnTijd(naam, nu: Date())
      let rest = dt.rest.trimmingCharacters(in: .whitespaces)
      if dt.dag != nil, !rest.isEmpty, let schoon = schoon(rest) { return (schoon, naam) }
    }
    return schoon(naam).map { ($0, van) }
  }

  /// Een naam is iets om op te zoeken, geen verwijzing ("het", "die", "hem") of een dag of tijd.
  static func schoon(_ n: String) -> String? {
    let s = n.trimmingCharacters(in: CharacterSet(charactersIn: " ,.!?"))
    guard s.count >= 2, !["het", "die", "dat", "hem", "haar", "ze", "it", "that", "this", "es", "das", "ihn", "alles", "everything"].contains(s.lowercased()) else { return nil }
    if Vormen.dagEnTijd(s, nu: Date()).dag != nil || Vormen.dagEnTijd(s, nu: Date()).uur != nil, s.split(separator: " ").count <= 2 { return nil }
    return s
  }

  /// De afspraken die bij de naam passen: de meest precieze eerst, dan de eerstvolgende. Met `van` ("van donderdag") alleen
  /// op die dag. Elk woord uit de naam (3+ letters, geen vulwoord) moet in de titel of de plek staan. Hoe precies (grote
  /// agendatoets 5 nov: "zeg de tandarts af" pakte "Tandarts controle", "zeg Noor af" pakte "Vergadering met Noortje"):
  /// 3 = dezelfde woorden als de titel, 2 = alle woorden heel in de titel, 1 = een woord als deel van een titelwoord
  /// ("tandart" in "Tandarts") of met één tikfout ("kaper"). Een Engels of Duits woord telt als het Nederlandse ("dentist").
  static func kies(_ items: [AgendaItem], voor v: Vraag, nu: Date = Date()) -> [AgendaItem] {
    let k = Calendar.current
    let eigen = woorden(v.naam)
    let dag = v.van.flatMap { Vormen.dagEnTijd($0, nu: nu).dag }
    let kandidaten = items.filter { i in
      if let dag { return k.isDate(i.begin, inSameDayAs: dag) }
      return i.eind > nu
    }
    // Alleen "mijn afspraak van zaterdag": zonder naam, maar met een dag. Alleen als er die dag precies één is.
    guard !eigen.isEmpty else {
      return dag != nil && kandidaten.count == 1 ? kandidaten : []
    }
    var scores: [String: Int] = [:]
    for i in kandidaten {
      let s = max(score(eigen, woorden(i.titel)), i.plek.isEmpty ? 0 : score(eigen, woorden(i.plek)),
                  i.plek.isEmpty ? 0 : min(399, score(eigen, woorden(i.titel + " " + i.plek))))
      if s > 0 { scores[i.id + "\u{1F}" + i.titel] = s }
    }
    func sc(_ i: AgendaItem) -> Int { scores[i.id + "\u{1F}" + i.titel] ?? 0 }
    return kandidaten.filter { sc($0) > 0 }.sorted { sc($0) != sc($1) ? sc($0) > sc($1) : $0.begin < $1.begin }
  }

  /// De woorden die tellen, kleine letters, zonder vulwoorden.
  static func woorden(_ s: String) -> [String] {
    s.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { $0.count >= 3 && !vulwoorden.contains($0) }
  }
  /// De Nederlandse vorm(en) van een woord: "dentist" → tandarts, "gym" → sport of sportschool.
  static func vormen(_ w: String) -> Set<String> {
    var uit: Set<String> = [w]
    for g in synoniemen where g.contains(w) { uit.insert(g[0]) }
    return uit
  }
  /// Hoe goed een woord uit de vraag past bij een woord uit de titel: 3 hetzelfde, 1 deel of één tikfout, 0 niet.
  static func woordScore(_ vraag: String, _ titel: String) -> Int {
    let a = vormen(vraag), b = vormen(titel)
    if !a.isDisjoint(with: b) { return 3 }
    for x in a { for y in b {
      if x.count >= 3, y.hasPrefix(x) || (x.count >= 5 && y.contains(x)) { return 1 }
      if x.count >= 5, y.count >= 5, eenFout(x, y) { return 1 }
    } }
    return 0
  }
  /// Hoe precies de naam bij de titel past, 0 = niet. Van hoog naar laag: dezelfde woorden, alle woorden heel, alle woorden
  /// maar niet heel en niets over in de titel ("tandart" bij "Tandarts"), alle woorden maar niet heel met meer in de titel
  /// ("tandart" bij "Tandarts controle"). Binnen een trede telt hoeveel woorden heel zijn ("vergadring met Noor": "Noor"
  /// heel wint van "Noortje").
  static func score(_ vraag: [String], _ titel: [String]) -> Int {
    guard !vraag.isEmpty, !titel.isEmpty else { return 0 }
    let per = vraag.map { w in titel.map { woordScore(w, $0) }.max() ?? 0 }
    guard per.allSatisfy({ $0 > 0 }) else { return 0 }
    let rest = titel.filter { t in !vraag.contains { woordScore($0, t) > 0 } }
    let trede = per.allSatisfy({ $0 == 3 }) ? (rest.isEmpty ? 4 : 3) : (rest.isEmpty ? 2 : 1)
    return trede * 100 + per.reduce(0, +)
  }
  /// Eén letter verschil: weg, erbij of anders ("kaper" en "kapper", "vergadring" en "vergadering").
  static func eenFout(_ a: String, _ b: String) -> Bool {
    let x = Array(a), y = Array(b)
    guard abs(x.count - y.count) <= 1, x != y else { return false }
    var i = 0, j = 0, fouten = 0
    while i < x.count && j < y.count {
      if x[i] == y[j] { i += 1; j += 1; continue }
      fouten += 1
      if fouten > 1 { return false }
      if x.count > y.count { i += 1 } else if y.count > x.count { j += 1 } else { i += 1; j += 1 }
    }
    return fouten + (x.count - i) + (y.count - j) <= 1
  }

  /// Gaat de vraag over deze afspraak (de woorden uit de naam staan in de titel)?
  static func past(_ v: Vraag, bij titel: String) -> Bool {
    !kies([AgendaItem(id: "", titel: titel, begin: .distantFuture, eind: .distantFuture, plek: "", heleDag: false)], voor: Vraag(soort: v.soort, naam: v.naam, van: nil, naar: v.naar)).isEmpty
  }

  static let vulwoorden: Set<String> = ["afspraak", "appointment", "termin", "met", "bij", "with", "mit", "the", "mijn", "my", "beim", "den", "der", "die", "das", "van", "von", "het"]
  /// Per groep: eerst de Nederlandse vorm, dan wat hetzelfde betekent. "sport" en "sportschool" zijn verschillende dingen.
  static let synoniemen: [[String]] = [["tandarts", "dentist", "zahnarzt"], ["kapper", "hairdresser", "haircut", "friseur"],
    ["huisarts", "dokter", "doctor", "arzt", "hausarzt"], ["fysio", "fysiotherapeut", "physio", "physiotherapist", "physiotherapeut"],
    ["vergadering", "meeting", "besprechung"], ["lunch", "mittagessen"], ["etentje", "diner", "dinner", "abendessen"],
    ["sport", "gym", "fitness"], ["sportschool", "gym"], ["oppas", "babysitter"], ["school", "schule"], ["verjaardag", "birthday", "geburtstag"]]

  /// De nieuwe tijd: "een uur later" schuift de afspraak op, "vrijdag 15:00" zet hem daar (Plannen.aangepast). Nil: niets
  /// te lezen, of hij staat er al.
  static func nieuweTijd(_ oud: PlanPunt, _ tekst: String, nu: Date = Date()) -> PlanPunt? {
    let t = tekst.trimmingCharacters(in: CharacterSet(charactersIn: " .!?")).lowercased()
    guard let m = relatiefRx.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else { return Plannen.aangepast(oud, door: tekst, nu: nu) }
    func groep(_ i: Int) -> String? { Range(m.range(at: i), in: t).map { String(t[$0]) } }
    let woord = groep(1) ?? "een", eenheid = groep(2) ?? "uur", richting = groep(3) ?? "later"
    let getal: Double = ["een half": 0.5, "half": 0.5, "anderhalf": 1.5, "een": 1, "één": 1, "a": 1, "an": 1, "one": 1, "two": 2, "three": 3,
                         "ein": 1, "eine": 1, "einen": 1, "zwei": 2, "drei": 3][woord] ?? Double(woord) ?? 1
    let minuten: Double
    if eenheid.hasPrefix("kwartier") { minuten = getal * 15 }
    else if eenheid.hasPrefix("min") { minuten = getal }
    else if eenheid.hasPrefix("da") || eenheid.hasPrefix("ta") { minuten = getal * 1440 }
    else if eenheid.hasPrefix("we") || eenheid.hasPrefix("wo") { minuten = getal * 10080 }
    else { minuten = getal * 60 }
    let eerder = ["eerder", "vroeger", "earlier", "früher"].contains(richting)
    var n = oud
    // Dagen en weken via de kalender (zomertijd), uren en minuten als tijd.
    if minuten.truncatingRemainder(dividingBy: 1440) == 0 {
      n.begin = Calendar.current.date(byAdding: .day, value: Int(minuten / 1440) * (eerder ? -1 : 1), to: oud.begin) ?? oud.begin
    } else { n.begin = oud.begin.addingTimeInterval((eerder ? -1 : 1) * minuten * 60) }
    return n == oud ? nil : n
  }

  /// Voor de afspraak die Melo net zette: "verplaats tandarts morgen naar vrijdag 15:00" leest alleen wat na "naar" staat
  /// (4 nov: Melo las "morgen" en zette hem terug op dezelfde tijd). "nee, maak er 15:00 van" leest de hele zin.
  static func wijziging(_ oud: PlanPunt, zin t: String, nu: Date = Date()) -> PlanPunt? {
    if let b = lees(t) { return nieuweTijd(oud, b.naar, nu: nu) }
    return Plannen.aangepast(oud, door: t, nu: nu)
  }

  /// Staat er een dag, tijd of verschuiving in ("vrijdag om 15:00", "een uur later")? Dan is nil van nieuweTijd: hij staat er al.
  static func leesbaar(_ naar: String) -> Bool {
    let t = naar.trimmingCharacters(in: CharacterSet(charactersIn: " .!?")).lowercased()
    if relatiefRx.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil { return true }
    let dt = Vormen.dagEnTijd(t, nu: Date())
    return dt.dag != nil || dt.uur != nil
  }
  static func staatAl(_ p: PlanPunt) -> String {
    L("\(p.titel) staat al op \(PlanKaart.wanneer(p)). Ik heb niets veranderd.", "\(p.titel) is already on \(PlanKaart.wanneer(p)). I didn’t change anything.",
      "\(p.titel) steht schon am \(PlanKaart.wanneer(p)). Ich habe nichts geändert.")
  }

  static func punt(_ i: AgendaItem) -> PlanPunt {
    PlanPunt(herinnering: false, titel: i.titel, begin: i.begin, minuten: max(5, Int(i.eind.timeIntervalSince(i.begin) / 60)), plek: i.plek, metTijd: !i.heleDag)
  }

  // MARK: Agenda (EventKit)

  /// Wat er de komende 60 dagen in je agenda staat (en wat vandaag al begon). Vraagt volledige toegang: lezen en aanpassen.
  static func agenda(nu: Date = Date()) async throws -> [AgendaItem] {
    let w = EKEventStore()
    guard await Voorvraag.mag(.agenda), try await w.requestFullAccessToEvents() else { throw Plannen.Fout.geenToegang }
    let k = Calendar.current
    let p = w.predicateForEvents(withStart: k.startOfDay(for: nu), end: k.date(byAdding: .day, value: 60, to: nu)!, calendars: nil)
    return (Droog.nep ? [] : w.events(matching: p)).compactMap { e in
      guard let id = e.eventIdentifier, e.calendar.allowsContentModifications else { return nil }
      return AgendaItem(id: id, titel: e.title ?? "", begin: e.startDate, eind: e.endDate, plek: e.location ?? "", heleDag: e.isAllDay)
    }
  }

  /// De keer van een afspraak die op `was` begint. `event(withIdentifier:)` geeft bij een terugkerende afspraak de éérste keer
  /// van de reeks (Apple-documentatie; op de Mac al opgelost in Voorstellen.vindAfspraak): verzetten of afzeggen raakte dan
  /// een keer uit het verleden in plaats van die van deze week (bugjacht 15 nov). Zonder `was`, of geen herhaling: zoals eerst.
  /// Een herhaling waarvan die keer niet meer te vinden is: nil (niet gevonden), nooit een andere keer.
  static func keer(_ id: String, was: Date?, in w: EKEventStore) -> EKEvent? {
    guard let e = w.event(withIdentifier: id) else { return nil }
    guard let was, e.hasRecurrenceRules else { return e }
    let p = w.predicateForEvents(withStart: was.addingTimeInterval(-60), end: was.addingTimeInterval(60), calendars: nil)
    return w.events(matching: p).first { $0.eventIdentifier == id && abs($0.startDate.timeIntervalSince(was)) < 60 }
  }

  /// Verzet de afspraak naar de tijd van `p` (alleen deze keer bij een afspraak die terugkomt). `was`: het begin van die keer.
  /// De vingerafdruk van verzetten: deze afspraak, deze keer (`was`), de nieuwe tijd en de titel op de kaart.
  /// `agenda` (17 nov): de id van de agenda op de kaart; leeg = de oude weg zonder agenda in de afdruk.
  static func verzetHandeling(_ id: String, naar p: PlanPunt, was: Date?, agenda: String = "") -> Handeling {
    Handeling(soort: .wijzigen, dienst: "agenda", doelen: [id + (was.map { "@\(Int($0.timeIntervalSince1970))" } ?? "")], wanneer: [p.tijdvak], actie: "verzet",
              account: agenda, inhoud: Poort.afdruk(p.titel))
  }
  static func afzegHandeling(_ id: String, was: Date?) -> Handeling {
    Handeling(soort: .verwijderen, dienst: "agenda", doelen: [id + (was.map { "@\(Int($0.timeIntervalSince1970))" } ?? "")], actie: "afzeggen")
  }

  /// Met `agenda` (17 nov, takenmotor): de afspraak moet nog in die agenda staan en nog op `was` beginnen, anders is de kaart
  /// verouderd en gebeurt er niets (Fout.veranderd).
  static func verzet(_ id: String, naar p: PlanPunt, was: Date? = nil, agenda: String = "", toestemming: Toestemming?) async throws {
    // De poort (Gedeeld/Poort.swift, 16 nov): vlak vóór het opslaan, met je regels én jouw tik op de plankaart, voor precies
    // deze keer van deze afspraak, deze tijd en deze titel.
    switch Poort.mag(verzetHandeling(id, naar: p, was: was, agenda: agenda), toestemming) {
    case .nee(let z): throw Plannen.Geweigerd(zin: z)
    case .nep: return
    case .ja: break
    }
    if !Droog.mag(.afspraak, id) { return }   // proef (14 nov): alleen een afspraak die de proef zelf maakte
    let w = EKEventStore()
    guard await Voorvraag.mag(.agenda), try await w.requestFullAccessToEvents() else { throw Plannen.Fout.geenToegang }
    guard let e = (Droog.nep ? nil : keer(id, was: was, in: w)) else { throw Plannen.Fout.nietGevonden }
    if !agenda.isEmpty {
      guard e.calendar.calendarIdentifier == agenda, let was, abs(e.startDate.timeIntervalSince(was)) < 60 else { throw Plannen.Fout.veranderd }
    }
    e.startDate = p.begin
    e.endDate = p.begin.addingTimeInterval(TimeInterval(max(5, p.minuten) * 60))
    e.title = p.titel
    try w.save(e, span: .thisEvent, commit: true)
    // "nee, maak er 16:00 van" gaat daarna over deze afspraak.
    Plannen.laatstGezet = (w, e, p, Date())
  }

  /// Haalt de afspraak uit je agenda (alleen deze keer bij een afspraak die terugkomt). `was`: het begin van die keer.
  static func zegAf(_ id: String, was: Date? = nil, toestemming: Toestemming?) async throws {
    // De poort (16 nov): vlak vóór het weghalen, met je regels ("haal nooit iets uit mijn agenda") én jouw tik, voor precies
    // deze keer van deze afspraak.
    switch Poort.mag(afzegHandeling(id, was: was), toestemming) {
    case .nee(let z): throw Plannen.Geweigerd(zin: z)
    case .nep: return
    case .ja: break
    }
    if !Droog.mag(.afspraak, id) { return }   // proef (14 nov): alleen een afspraak die de proef zelf maakte
    let w = EKEventStore()
    guard await Voorvraag.mag(.agenda), try await w.requestFullAccessToEvents() else { throw Plannen.Fout.geenToegang }
    guard let e = (Droog.nep ? nil : keer(id, was: was, in: w)) else { throw Plannen.Fout.nietGevonden }
    try w.remove(e, span: .thisEvent, commit: true)
    Plannen.laatstGezet = nil
  }

  // MARK: zinnen

  static func nietGevonden(_ v: Vraag) -> String {
    L("Ik vind geen afspraak „\(v.naam)”\(v.van.map { " op \($0)" } ?? "") in je agenda voor de komende twee maanden. Hoe heet hij in Agenda?",
      "I can’t find an event “\(v.naam)”\(v.van.map { " on \($0)" } ?? "") in your calendar for the next two months. What’s it called in Calendar?",
      "Ich finde keinen Termin „\(v.naam)“\(v.van.map { " am \($0)" } ?? "") in deinem Kalender für die nächsten zwei Monate. Wie heißt er im Kalender?")
  }
  static func waarheen(_ i: AgendaItem) -> String {
    L("Naar welke dag of tijd moet \(i.titel) (\(PlanKaart.wanneer(punt(i))))?",
      "Which day or time should \(i.titel) (\(PlanKaart.wanneer(punt(i)))) move to?",
      "Auf welchen Tag oder welche Uhrzeit soll \(i.titel) (\(PlanKaart.wanneer(punt(i)))) verschoben werden?")
  }
  static func verzet(_ p: PlanPunt) -> String {
    L("Verzet: \(p.titel), \(PlanKaart.wanneer(p)).", "Moved: \(p.titel), \(PlanKaart.wanneer(p)).", "Verschoben: \(p.titel), \(PlanKaart.wanneer(p)).")
  }
  static func afgezegd(_ p: PlanPunt) -> String {
    L("Afgezegd: \(p.titel), \(PlanKaart.wanneer(p)). Hij staat niet meer in je agenda.",
      "Cancelled: \(p.titel), \(PlanKaart.wanneer(p)). It’s no longer in your calendar.",
      "Abgesagt: \(p.titel), \(PlanKaart.wanneer(p)). Er steht nicht mehr in deinem Kalender.")
  }
  static var nietsVeranderd: String {
    L("Goed, ik heb niets veranderd in je agenda.", "Okay, I didn’t change anything in your calendar.", "Gut, ich habe nichts in deinem Kalender geändert.")
  }
  static var nietMeer: String {
    L("Ik vind die afspraak niet meer in je agenda. Staat hij er nog?", "I can’t find that event in your calendar anymore. Is it still there?",
      "Ich finde diesen Termin nicht mehr in deinem Kalender. Ist er noch da?")
  }
}
