// De echte wereld van de takenmotor op de Mac (12 nov 2026): Agenda en Herinneringen (EventKit), Contacten, een concept in
// Mail, een bericht in WhatsApp of Berichten (jij verstuurt), je Opdrachten, je Melo-map en Mee bezig. Elke schrijfactie vraagt
// eerst "Doe het" (15 nov, gelijk met de iPhone): niet hier, maar in DoeHetWereld eromheen (TaakWereld.metDoeHet()). Afspraken
// en herinneringen gaan via Meteen.neemOp, zodat Terugdraaien werkt.
// Niet in de toetsen: die gebruiken een nep-wereld (toets-afmaken.swift) en raken je agenda, contacten en mail nooit aan.
import Foundation
import AppKit
import EventKit
import Contacts

final class TaakWereld: Wereld, @unchecked Sendable {
  let winkel = EKEventStore()
  let opslag: MeeBezigOpslag
  init(opslag: MeeBezigOpslag = .standaard) { self.opslag = opslag }
  /// Wat er na "Doe het" in Agenda of Herinneringen kwam, voor de kaart met Terugdraaien in het gesprek (zoals de iPhone).
  private let slot = NSLock()
  private var _gezet: [PlanPunt] = []
  private var _terug = Meteen.Terug()
  var gezet: [PlanPunt] { slot.lock(); defer { slot.unlock() }; return _gezet }
  var terug: Meteen.Terug { slot.lock(); defer { slot.unlock() }; return _terug }
  /// De wereld voor het gesprek: elke schrijfactie eerst op de Doe het-kaart (DoeHetWereld.swift).
  func metDoeHet() -> DoeHetWereld {
    DoeHetWereld(self) { soort, waar, wat in
      let s: GoedkeuringSoort = switch soort { case .verstuur: .verstuur; case .verwijder: .verwijder; case .overschrijf: .overschrijf; case .wijzig: .wijzig }
      // Een mail- of berichtconcept: Melo zet het klaar, versturen doe jij. Dan zegt de kaart ook niet "Ja, verstuur" (23 nov).
      let concept = soort == .verstuur
      return await Goedkeuring.gedeeld.vraag(.init(soort: s, waar: waar, wat: wat, titel: concept ? L("Concept klaarzetten?", "Prepare the draft?", "Entwurf vorbereiten?") : nil,
                                                   jaTekst: concept ? L("Ja, zet klaar", "Yes, prepare it", "Ja, vorbereiten") : nil))
    }
  }
  private func zetInAgenda(_ punten: [PlanPunt]) async throws {
    // Na jouw ja op de Doe het-kaart (DoeHetWereld): in een beurt `.kaartTik`, ook als de vraag tekst van buiten had
    // (Startpoort, 21 nov). TaakWereld zonder DoeHetWereld bestaat niet in het gesprek (toets-doehet).
    let (_, t) = try await Meteen.neemOp { try await Startpoort.$beurt.withValue(.kaartTik("Doe het")) { _ = try await Plannen.zetErin(punten) } }
    slot.lock(); _gezet += punten; _terug.afspraken += t.afspraken; _terug.herinneringen += t.herinneringen; slot.unlock()
  }
  var nu: Date { Date() }

  func afspraken(van: Date, tot: Date) async -> [WereldAfspraak] {
    guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return [] }
    let p = winkel.predicateForEvents(withStart: van, end: tot, calendars: nil)
    return winkel.events(matching: p).filter { !$0.isAllDay }.map {
      WereldAfspraak(id: $0.eventIdentifier ?? "", titel: $0.title ?? "", begin: $0.startDate, eind: $0.endDate, plek: $0.location ?? "",
                     agenda: $0.calendar.calendarIdentifier, agendaNaam: $0.calendar.title)
    }
  }

  func herinneringen() async -> [WereldHerinnering] {
    guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return [] }
    let p = winkel.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
    let lijst: [EKReminder] = await withCheckedContinuation { c in winkel.fetchReminders(matching: p) { c.resume(returning: $0 ?? []) } }
    return lijst.map { r in
      let d = r.dueDateComponents
      let dag = d.flatMap { c in c.year.flatMap { j in c.month.flatMap { m in c.day.map { TaakDag(jaar: j, maand: m, dag: $0) } } } }
      let tijd = d?.hour.map { String(format: "%02d:%02d", $0, d?.minute ?? 0) }
      return WereldHerinnering(id: r.calendarItemIdentifier, titel: r.title ?? "", dag: dag, tijd: tijd)
    }
  }

  func contacten() async -> [WereldContact] {
    guard CNContactStore.authorizationStatus(for: .contacts) == .authorized else { return [] }
    return await Task.detached {
      let s = CNContactStore()
      let r = CNContactFetchRequest(keysToFetch: [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactOrganizationNameKey, CNContactNicknameKey,
                                                  CNContactEmailAddressesKey, CNContactPhoneNumbersKey] as [CNKeyDescriptor])
      var uit: [WereldContact] = []
      try? s.enumerateContacts(with: r) { c, _ in
        let naam = [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " ")
        uit.append(WereldContact(id: c.identifier, naam: naam.isEmpty ? c.organizationName : naam + (c.nickname.isEmpty ? "" : " (\(c.nickname))"),
                                 mail: c.emailAddresses.first.map { $0.value as String } ?? "",
                                 tel: c.phoneNumbers.first?.value.stringValue ?? ""))
      }
      return uit
    }.value
  }

  func opdrachten() async -> [String] {
    await Task.detached { AppleOpdracht.shortcuts(["list"], wacht: 10)?.uit.split(separator: "\n").map(String.init) ?? [] }.value
  }

  func meeBezig() async -> [BezigTaak] { opslag.lijst() }

  func zoekWeb(_ zoek: String) async -> [WereldBron] {
    // Fase 1: het web via de zoekroute van Melo (DuckDuckGo vanaf deze Mac) volgt bij het inbouwen in het gesprek.
    []
  }

  func zoekBestanden(_ zoek: String) async -> [WereldBron] {
    // Fase 1: Mijn mappen (MijnMappenChat) volgt bij het inbouwen in het gesprek.
    []
  }

  // MARK: E7: de echte namen van je lijsten en agenda's

  func lijsten() async -> EigenNamen {
    guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return EigenNamen() }
    return EigenNamen(namen: winkel.calendars(for: .reminder).filter(\.allowsContentModifications).map(\.title),
                      standaard: winkel.defaultCalendarForNewReminders()?.title)
  }
  func agendas() async -> EigenNamen {
    EigenNamen(namen: AgendaKiezer.schrijfbaar(winkel).map(\.naam), standaard: Plannen.agenda(winkel)?.title)
  }
  /// De agenda of lijst met deze naam, als AgendaKiezer.Agenda voor PlanPunt.agenda.
  private func kalender(_ naam: String?, _ soort: EKEntityType) -> AgendaKiezer.Agenda? {
    guard let naam, let k = winkel.calendars(for: soort).first(where: { $0.title == naam && $0.allowsContentModifications }) else { return nil }
    return AgendaKiezer.Agenda(id: k.calendarIdentifier, naam: k.title)
  }

  func zetAfspraak(titel: String, begin: Date, minuten: Int, plek: String) async throws {
    try await zetAfspraak(titel: titel, begin: begin, minuten: minuten, plek: plek, agenda: nil)
  }
  func zetAfspraak(titel: String, begin: Date, minuten: Int, plek: String, agenda: String?) async throws {
    var p = PlanPunt(herinnering: false, titel: titel, begin: begin, minuten: minuten, plek: plek)
    p.agenda = kalender(agenda, .event)
    try await zetInAgenda([p])
  }

  /// DoeHetWereld toonde de kaart met deze afspraak, oude tijd, nieuwe tijd en agenda, en keurde de tik (Poort.mag). Hier:
  /// staat de afspraak nog zo in je agenda? Anders niets doen (17 nov: een veranderde afspraak vraagt een nieuwe kaart).
  func verzetAfspraak(_ a: WereldAfspraak, naar begin: Date) async throws -> Bool {
    let p = winkel.predicateForEvents(withStart: a.begin.addingTimeInterval(-60), end: a.begin.addingTimeInterval(60), calendars: nil)
    guard let e = winkel.events(matching: p).first(where: { $0.eventIdentifier == a.id && abs($0.startDate.timeIntervalSince(a.begin)) < 60 })
            ?? winkel.event(withIdentifier: a.id) else { throw Plannen.Fout.nietGevonden }
    guard abs(e.startDate.timeIntervalSince(a.begin)) < 60, a.agenda.isEmpty || e.calendar.calendarIdentifier == a.agenda else { throw DoeHetWereld.Veranderd() }
    let duur = e.endDate.timeIntervalSince(e.startDate)
    guard try poort(Handeling(soort: .wijzigen, dienst: "agenda", doelen: [a.id], wanneer: [DateInterval(start: begin, duration: max(0, duur))])) else { return true }
    e.startDate = begin; e.endDate = begin.addingTimeInterval(duur)
    try winkel.save(e, span: .thisEvent)
    return true
  }

  func zetHerinnering(titel: String, dag: TaakDag?, tijd: (Int, Int)?) async throws {
    try await zetHerinnering(titel: titel, dag: dag, tijd: tijd, lijst: nil)
  }
  func zetHerinnering(titel: String, dag: TaakDag?, tijd: (Int, Int)?, lijst: String?) async throws {
    let k = Calendar.current
    let d = dag?.datum() ?? k.startOfDay(for: Date())
    let begin = tijd.flatMap { k.date(bySettingHour: $0.0, minute: $0.1, second: 0, of: d) } ?? d
    var p = PlanPunt(herinnering: true, titel: titel, begin: begin, minuten: 30, plek: "", metTijd: tijd != nil)
    p.agenda = kalender(lijst, .reminder)
    try await zetInAgenda([p])
  }

  @MainActor private func open(_ c: URLComponents) -> Bool { c.url.map { NSWorkspace.shared.open($0) } ?? false }

  /// E1: in een proef is er niets geschreven (de poort hieronder); anders echt teruglezen in Agenda, Herinneringen, Mee bezig.
  func klopt(_ n: Nagaan) async -> Bool { Poort.inProef ? true : await leesTerug(n) }

  /// Het tweede slot (15 nov, Poort.swift): de tik keurt DoeHetWereld vlak hiervoor (Poort.mag); hier kijkt de echte wereld
  /// zelf nog eens naar jouw regels en de proef, met wat alleen hij weet (de echte duur bij verzetten). False = een proef.
  private func poort(_ h: Handeling) throws -> Bool {
    if case .nee(let z) = Poort.vooraf(h) { throw DoeHetWereld.Geweigerd(zin: z) }
    return !Poort.inProef
  }

  func mailConcept(aan: String, onderwerp: String, tekst: String) async throws {
    guard try poort(Handeling(soort: .versturen, dienst: "mail", aan: [aan], uitgaand: onderwerp + "\n" + tekst)) else { return }
    var c = URLComponents(); c.scheme = "mailto"; c.path = aan
    c.queryItems = [.init(name: "subject", value: onderwerp), .init(name: "body", value: tekst)]
    // E1: ging Mail niet open, dan staat er geen concept; zeg dat, niet "staat klaar".
    guard await open(c) else { throw Taakmotor.NietGeopend(app: "Mail") }
  }

  func berichtConcept(aan: String, tekst: String) async throws {
    guard try poort(Handeling(soort: .versturen, dienst: "whatsapp", aan: [aan], uitgaand: tekst)) else { return }
    // DoeHetWereld keurde jouw ja al met de poort (Poort.mag); dat ene ja geldt ook voor het openen van WhatsApp.
    let t = Poort.naTik(BerichtAan.handeling("whatsapp", naam: "", naar: aan))
    guard await MainActor.run(body: { BerichtAan.whatsapp(tekst, naar: aan, toestemming: t) }) else { throw Taakmotor.NietGeopend(app: "WhatsApp") }
  }

  func notitie(titel: String, tekst: String, bron: String?) async throws { try await notitie(titel: titel, tekst: tekst, bron: bron, map: nil) }
  /// E7 (17 nov): in de map die je noemde (een vak of een submap van je Melo-map), anders Notities.
  func notitie(titel: String, tekst: String, bron: String?, map: String?) async throws {
    let inhoud = "# \(titel)\n\n\(tekst)\n" + (bron.map { "\nBron: \($0)\n" } ?? "")
    if map == nil { try MeloMap.bewaar(Data(inhoud.utf8), titel: titel, extensie: "md", vak: .notities) }
    else { try MeloMap.bewaar(Data(inhoud.utf8), titel: titel, extensie: "md", inMap: map) }
  }
  func mappen() async -> EigenNamen { EigenNamen(namen: MeloMap.mappen().map(\.naam), standaard: MeloMap.Vak.notities.naam(MeloMap.taal)) }

  func bewaar(_ t: BezigTaak) async throws { try opslag.voegToe(t) }

  func startOpdracht(_ naam: String) async throws {
    guard try poort(Handeling(soort: .wijzigen, dienst: "opdrachten", doelen: [naam])) else { return }
    _ = await AppleOpdracht.start(naam)
  }
}

extension Taakmotor {
  /// Staat de takenmotor aan in het gesprek? Standaard aan sinds 13 nov ("nee die moet automatisch aanstaan"); elke
  /// actie vraagt eerst "Doe het". Uit met `defaults write eu.kamelo.melo takenmotor -bool NO` of het argument -takenmotor NO.
  /// Eenmalig: een "uit" van vóór 13 nov was de oude standaard, niet jouw keuze, dus die gaat weg.
  static var aan: Bool {
    let d = UserDefaults.standard
    if !d.bool(forKey: "takenmotorStandaardAan13nov") { d.removeObject(forKey: "takenmotor"); d.set(true, forKey: "takenmotorStandaardAan13nov") }
    return d.object(forKey: "takenmotor") as? Bool ?? true
  }
}
