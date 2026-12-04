// De takenmotor op de iPhone (12 nov 2026, de maker koos "a": de motor naar de iPhone, achter een schakelaar, met een Doe het-kaart
// voor elke actie). Gedeeld/Taakmotor.swift is hetzelfde bestand als op de Mac; hier staat wat alleen de iPhone heeft:
// - TaakWereld: de echte bouwstenen. Afspraak nieuw (Plannen.zetErin), verzetten (Bestaand.verzet), herinnering en lijst
//   (Plannen.zetErin, Vormen.zetLijst), concept in Mail (mailto) en WhatsApp (wa.me), Opdrachten (shortcuts://run-shortcut via
//   AppleOpdracht.start), Mee bezig (JSON, MeeBezigOpslag). ELKE actie komt eerst op de Doe het-kaart (Goedkeuring) met wat er
//   precies gebeurt, en gebeurt pas na een tik. Afspraken en herinneringen gaan via Meteen.neemOp: Terugdraaien werkt.
// - TaakmotorIPhone: het model (KleinModel, Gemma 4 E4B), de herkenner (EmbeddingGemma) en de schakelaars.
// - TaakLog: elke vraag met de gekozen taak, alleen op dit toestel en alleen als je dat aanzet (voor een meetset met echte zinnen).
// Toetsen en proefbouwen raken je echte agenda, contacten en meldingen nooit: met MELO_TAAK_NEP=1 (of -taakNep) is de wereld een
// lege nep-wereld die alleen opschrijft wat er zou gebeuren.
import Foundation
import SwiftUI
import UIKit
import EventKit
import Contacts
#if canImport(MLXLLM)
import MLXLLM
import MLXLMCommon
#endif
#if canImport(MLXGuidedGeneration)
import MLXGuidedGeneration
#endif

// MARK: - De echte wereld

final class TaakWereld: Wereld, @unchecked Sendable {
  let opslag: MeeBezigOpslag
  /// Wat er na "Doe het" in Agenda of Herinneringen kwam, voor de kaart met Terugdraaien in het gesprek.
  private let slot = NSLock()
  private var _gezet: [PlanPunt] = []
  private var _terug = Meteen.Terug()
  var gezet: [PlanPunt] { slot.lock(); defer { slot.unlock() }; return _gezet }
  var terug: Meteen.Terug { slot.lock(); defer { slot.unlock() }; return _terug }

  init(opslag: MeeBezigOpslag = .standaard) { self.opslag = opslag }
  var nu: Date { Date() }

  // MARK: lezen (alleen met toestemming die er al is: de motor vraagt zelf nooit om toegang)

  func afspraken(van: Date, tot: Date) async -> [WereldAfspraak] {
    guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return [] }
    let w = EKEventStore()
    return (Droog.nep ? [] : w.events(matching: w.predicateForEvents(withStart: van, end: tot, calendars: nil))).filter { !$0.isAllDay }.compactMap { e in
      guard let id = e.eventIdentifier, e.calendar.allowsContentModifications else { return nil }
      return WereldAfspraak(id: Self.keerID(id, e.hasRecurrenceRules ? e.startDate : nil), titel: e.title ?? "", begin: e.startDate, eind: e.endDate, plek: e.location ?? "",
                            agenda: e.calendar.calendarIdentifier, agendaNaam: e.calendar.title)
    }
  }

  /// Een terugkerende afspraak heeft voor elke keer hetzelfde eventIdentifier, en event(withIdentifier:) geeft de éérste keer
  /// van de reeks (bugjacht 15 nov). Daarom krijgt de motor per keer een eigen id met het begin erin, en zoekt verzetten
  /// precies die keer terug (Bestaand.keer).
  static func keerID(_ id: String, _ begin: Date?) -> String { begin.map { id + "|keer:" + String(Int($0.timeIntervalSince1970)) } ?? id }
  static func losKeerID(_ s: String) -> (id: String, was: Date?) {
    guard let r = s.range(of: "|keer:"), let t = Double(s[r.upperBound...]) else { return (s, nil) }
    return (String(s[..<r.lowerBound]), Date(timeIntervalSince1970: t))
  }

  func herinneringen() async -> [WereldHerinnering] {
    if Droog.nep { return [] }   // proef (-droog, 14 nov): geen echte afspraken of herinneringen in de uitslag op de Mac
    guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return [] }
    let w = EKEventStore()
    let p = w.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
    // Omzetten in de callback (zoals Proactief): EKReminder mag niet over de grens van de continuation (Swift 6).
    return await withCheckedContinuation { c in
      w.fetchReminders(matching: p) { r in
        c.resume(returning: (r ?? []).map { r in
          let d = r.dueDateComponents
          let dag = d.flatMap { c in c.year.flatMap { j in c.month.flatMap { m in c.day.map { TaakDag(jaar: j, maand: m, dag: $0) } } } }
          return WereldHerinnering(id: r.calendarItemIdentifier, titel: r.title ?? "", dag: dag, tijd: d?.hour.map { String(format: "%02d:%02d", $0, d?.minute ?? 0) })
        })
      }
    }
  }

  func contacten() async -> [WereldContact] {
    if Droog.nep { return Koppelingen.NepContacten.personen.enumerated().map { WereldContact(id: "proef-\($0.offset)", naam: $0.element.naam, mail: $0.element.mail.first ?? "", tel: $0.element.telefoon.first ?? "") } }   // proef (-droog, 14 nov): geen echte namen naar de Mac
    guard CNContactStore.authorizationStatus(for: .contacts) == .authorized else { return [] }
    return await Task.detached {
      let r = CNContactFetchRequest(keysToFetch: [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactOrganizationNameKey, CNContactNicknameKey,
                                                  CNContactEmailAddressesKey, CNContactPhoneNumbersKey] as [CNKeyDescriptor])
      var uit: [WereldContact] = []
      try? CNContactStore().enumerateContacts(with: r) { c, _ in
        let naam = [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " ")
        uit.append(WereldContact(id: c.identifier, naam: naam.isEmpty ? c.organizationName : naam + (c.nickname.isEmpty ? "" : " (\(c.nickname))"),
                                 mail: c.emailAddresses.first.map { $0.value as String } ?? "", tel: c.phoneNumbers.first?.value.stringValue ?? ""))
      }
      return uit
    }.value
  }

  /// Opdrachten: iOS geeft geen lijst van je Opdrachten. De motor kent de namen die je hier zelf eerder liet starten
  /// (TaakmotorIPhone.opdrachten); een nieuwe naam start Melo pas als hij letterlijk in je vraag staat en jij Doe het tikt.
  func opdrachten() async -> [String] { TaakmotorIPhone.opdrachten }
  func meeBezig() async -> [BezigTaak] { opslag.lijst() }

  /// Fase 1 op de iPhone: nog niet zelf op het web of in je mappen zoeken (de motor stelt dan één vraag terug).
  func zoekWeb(_ zoek: String) async -> [WereldBron] { [] }
  func zoekBestanden(_ zoek: String) async -> [WereldBron] { [] }

  // MARK: de poort (Gedeeld/Poort.swift): elke actie na de kaart, met jouw tik

  struct Nee: LocalizedError, GeenOpnieuw { var errorDescription: String? { L("Niet gedaan: je zei nee.", "Not done: you said no.", "Nicht gemacht: Du hast Nein gesagt.") } }
  /// De poort zei nee (een regel, of geen tik): de zin van de poort.
  struct Geweigerd: LocalizedError, GeenOpnieuw { let zin: String; var errorDescription: String? { zin } }

  /// De Doe het-kaart met de handeling erbij. Botst het met een regel, dan geen kaart maar Geweigerd; Annuleer: Nee.
  /// Maken vroeg op de iPhone eerst geen kaart; voor de motor wel (12 nov: elke actie eerst op de kaart).
  func doeHet(_ s: GoedkeuringSoort, waar: String, wat: String, _ h: Handeling, titel: String? = nil, ja: String? = nil) async throws -> Toestemming {
    if case .nee(let z) = Poort.vooraf(h) { throw Geweigerd(zin: z) }
    guard let t = await Goedkeuring.gedeeld.vraagMetTik(.init(soort: s, waar: waar, wat: wat, titel: titel, handeling: h, jaTekst: ja)) else { throw Nee() }
    return t
  }
  /// Een concept: Melo zet het klaar, versturen doe jij. Dan zegt de kaart ook niet "Versturen?" (23 nov).
  static var klaarVraag: String { L("Concept klaarzetten?", "Prepare the draft?", "Entwurf vorbereiten?") }
  static var klaarJa: String { L("Ja, zet klaar", "Yes, prepare it", "Ja, vorbereiten") }
  /// Vlak voor het echte verzoek: true = echt doen, false = een proef (doen alsof), en anders Geweigerd.
  func poort(_ h: Handeling, _ t: Toestemming?) throws -> Bool {
    switch Poort.mag(h, t) {
    case .nee(let z): throw Geweigerd(zin: z)
    case .nep: return false
    case .ja: return true
    }
  }

  /// E1 (17 nov): na elke schrijfactie terugzien wat er staat. In een proef (-droog, de poort zegt nep) is niets echt
  /// geschreven; dan klopt het vanzelf. Met -opruimen schrijft Melo echt en leest hij ook echt terug.
  func klopt(_ n: Nagaan) async -> Bool { Droog.nep || Poort.inProef ? true : await leesTerug(n) }

  // MARK: klaarzetten, elk na "Doe het"

  private func zetInAgenda(_ punten: [PlanPunt], lijst: Vorm? = nil) async throws {
    // Na jouw tik op Doe het (doeHet): in een beurt `.kaartTik`, ook als de vraag tekst van buiten had (Startpoort, 21 nov).
    let (_, t) = try await Meteen.neemOp {
      try await Startpoort.$beurt.withValue(.kaartTik("Doe het")) {
        if let lijst { _ = try await Vormen.zetLijst(lijst) } else { _ = try await Plannen.zetErin(punten) }
      }
    }
    slot.withLock { _gezet += punten; _terug.voeg(t) }
  }

  // MARK: E7: de echte namen van je lijsten en agenda's (alleen lezen, met toestemming die er al is)

  func lijsten() async -> EigenNamen {
    guard !Droog.nep, EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return EigenNamen() }
    let w = EKEventStore()
    return EigenNamen(namen: w.calendars(for: .reminder).filter(\.allowsContentModifications).map(\.title), standaard: w.defaultCalendarForNewReminders()?.title)
  }
  func agendas() async -> EigenNamen {
    guard !Droog.nep else { return EigenNamen() }
    let w = EKEventStore()
    return EigenNamen(namen: AgendaKiezer.schrijfbaar(w).map(\.naam), standaard: w.defaultCalendarForNewEvents?.title)
  }
  /// De agenda of lijst met deze naam, als AgendaKiezer.Agenda voor PlanPunt.agenda.
  private func kalender(_ naam: String?, _ soort: EKEntityType) -> AgendaKiezer.Agenda? {
    guard let naam, let k = EKEventStore().calendars(for: soort).first(where: { $0.title == naam && $0.allowsContentModifications }) else { return nil }
    return AgendaKiezer.Agenda(id: k.calendarIdentifier, naam: k.title)
  }

  func zetAfspraak(titel: String, begin: Date, minuten: Int, plek: String) async throws {
    try await zetAfspraak(titel: titel, begin: begin, minuten: minuten, plek: plek, agenda: nil)
  }
  func zetAfspraak(titel: String, begin: Date, minuten: Int, plek: String, agenda: String?) async throws {
    let h = Handeling(soort: .plannen, dienst: "agenda", wanneer: [DateInterval(start: begin, duration: Double(max(1, minuten)) * 60)])
    let t = try await doeHet(.wijzig, waar: agenda.map { "Agenda › \($0)" } ?? "Agenda", wat: "\(titel) in je agenda\(agenda.map { " \($0)" } ?? ""): \(Taakmotor.kort(begin)) om \(Taakmotor.uurTekst(begin))", h)
    // Een proef (.nep) gaat ook door: Plannen.zetErin doet zelf alsof (-droog) of schrijft het journaal (-opruimen).
    _ = try poort(h, t)
    var p = PlanPunt(herinnering: false, titel: titel, begin: begin, minuten: minuten, plek: plek)
    p.agenda = kalender(agenda, .event)
    try await zetInAgenda([p])
  }

  /// Eén kaart voor precies deze afspraak (17 nov): titel, oude tijd, nieuwe tijd en agenda staan op de kaart, en de tik geldt
  /// alleen voor die vingerafdruk (Bestaand.verzetHandeling met de agenda erin). Vroeger vroeg de motor eerst een algemene
  /// agendatik en maakte deze functie daarna zelf een precieze toestemming (Poort.naTik): die omweg is weg.
  func verzetAfspraak(_ a: WereldAfspraak, naar begin: Date) async throws -> Bool {
    let (id, was) = Self.losKeerID(a.id)
    let duur = max(5, Int(a.eind.timeIntervalSince(a.begin) / 60))
    let punt = PlanPunt(herinnering: false, titel: a.titel, begin: begin, minuten: duur, plek: a.plek)
    let h = Bestaand.verzetHandeling(id, naar: punt, was: was ?? a.begin, agenda: a.agenda)
    let waar = a.agendaNaam.isEmpty ? "Agenda" : "Agenda · \(a.agendaNaam)"
    let wat = "\(a.titel): van \(Taakmotor.kort(a.begin)) om \(Taakmotor.uurTekst(a.begin)) naar \(Taakmotor.kort(begin)) om \(Taakmotor.uurTekst(begin))"
    let t: Toestemming
    do { t = try await doeHet(.wijzig, waar: waar, wat: wat, h) } catch is Nee { return false }
    // Bestaand.verzet vraagt de poort met dezelfde vingerafdruk en controleert dat de afspraak nog op de oude tijd in dezelfde
    // agenda staat. Anders: niet gedaan, en een nieuwe vraag geeft een nieuwe kaart.
    try await Bestaand.verzet(id, naar: punt, was: was ?? a.begin, agenda: a.agenda, toestemming: t)
    return true
  }

  func zetHerinnering(titel: String, dag: TaakDag?, tijd: (Int, Int)?) async throws {
    try await zetHerinnering(titel: titel, dag: dag, tijd: tijd, lijst: nil)
  }
  func zetHerinnering(titel: String, dag: TaakDag?, tijd: (Int, Int)?, lijst: String?) async throws {
    let k = Calendar.current
    let d = dag?.datum()
    let wanneer = (d.map { " op \(Taakmotor.kort($0))" } ?? "") + (tijd.map { String(format: " om %02d:%02d", $0.0, $0.1) } ?? "")
    let h = Handeling(soort: .plannen, dienst: "herinneringen")
    let t = try await doeHet(.wijzig, waar: lijst.map { "Herinneringen › \($0)" } ?? "Herinneringen", wat: "Herinnering \(titel)\(wanneer)", h)
    _ = try poort(h, t)   // een proef gaat door: Plannen.zetErin en Vormen.zetLijst doen zelf alsof
    if d == nil, tijd == nil {
      // Geen dag: een punt op je lijst (de lijst die je noemde, anders de standaard), zonder melding.
      var v = Vorm(soort: .lijst); v.titel = lijst ?? ""; v.items = [titel]
      try await zetInAgenda([], lijst: v)
      return
    }
    let dag0 = d ?? k.startOfDay(for: Date())
    let begin = tijd.flatMap { k.date(bySettingHour: $0.0, minute: $0.1, second: 0, of: dag0) } ?? dag0
    var p = PlanPunt(herinnering: true, titel: titel, begin: begin, minuten: 30, plek: "", metTijd: tijd != nil)
    p.agenda = kalender(lijst, .reminder)
    try await zetInAgenda([p])
  }

  @MainActor private func open(_ u: URL?) async -> Bool {
    guard let u else { return false }
    return await withCheckedContinuation { c in UIApplication.shared.open(u, options: [:]) { c.resume(returning: $0) } }
  }

  func mailConcept(aan: String, onderwerp: String, tekst: String) async throws {
    let h = Handeling(soort: .versturen, dienst: "mail", aan: [aan], uitgaand: onderwerp + "\n" + tekst)
    let t = try await doeHet(.verstuur, waar: "Mail", wat: "Concept aan \(aan): \(tekst.prefix(120))", h, titel: Self.klaarVraag, ja: Self.klaarJa)
    guard try poort(h, t) else { return }
    var c = URLComponents(); c.scheme = "mailto"; c.path = aan
    c.queryItems = [.init(name: "subject", value: onderwerp), .init(name: "body", value: tekst)]
    // E1: ging Mail niet open, dan staat er geen concept; zeg dat, niet "staat klaar".
    guard await open(c.url) else { throw Taakmotor.NietGeopend(app: "Mail") }
  }

  func berichtConcept(aan: String, tekst: String) async throws {
    let h = Handeling(soort: .versturen, dienst: "whatsapp", aan: [aan], uitgaand: tekst)
    let t = try await doeHet(.verstuur, waar: "WhatsApp", wat: "Bericht aan \(aan): \(tekst.prefix(120))", h, titel: Self.klaarVraag, ja: Self.klaarJa)
    guard try poort(h, t) else { return }
    var nummer = aan.filter(\.isNumber)
    if aan.trimmingCharacters(in: .whitespaces).hasPrefix("00") { nummer = String(nummer.dropFirst(2)) } else if nummer.hasPrefix("0") { nummer = "31" + nummer.dropFirst() }
    var c = URLComponents(string: "https://wa.me/" + nummer)!
    c.queryItems = [.init(name: "text", value: tekst)]
    guard await open(c.url) else { throw Taakmotor.NietGeopend(app: "WhatsApp") }
  }

  func notitie(titel: String, tekst: String, bron: String?) async throws { try await notitie(titel: titel, tekst: tekst, bron: bron, map: nil) }
  /// E7 (17 nov): noem je een map in je Melo-map ("in de map Belastingdienst"), dan daar; anders waar jij je notities wilt.
  func notitie(titel: String, tekst: String, bron: String?, map: String?) async throws {
    // Via Notities (13 nov): waar jij je notities wilt (Melo-map, eigen map of Apple Notities), na Doe het zoals altijd.
    let h = Handeling(soort: .wijzigen, dienst: "notities")
    let waar = map.map { L("je map \($0) in je Melo-map", "your folder \($0) in your Melo folder", "deinen Ordner \($0) im Melo-Ordner") } ?? Notities.waar
    let t = try await doeHet(.wijzig, waar: waar, wat: "Notitie \(titel)", h)
    _ = try poort(h, t)   // een proef gaat door: Notities.bewaar schrijft dan in Caches (Droog.map)
    let inhoud = tekst + (bron.map { "\n\nBron: \($0)" } ?? "")
    if let map { try MeloMap.bewaar(Data("# \(titel)\n\n\(inhoud)\n".utf8), titel: titel, extensie: "md", inMap: map) }
    else { _ = try await Notities.bewaar(titel: titel, tekst: inhoud) }
  }
  /// E7: de mappen van je Melo-map, alleen als je notities daar staan (niet bij een eigen map of Apple Notities).
  func mappen() async -> EigenNamen {
    guard !Droog.nep, Notities.bestemming == .meloMap else { return EigenNamen() }
    return EigenNamen(namen: MeloMap.mappen().map(\.naam), standaard: MeloMap.Vak.notities.naam(MeloMap.taal))
  }

  func bewaar(_ t: BezigTaak) async throws {
    // Mee bezig staat in Melo zelf (niets daarbuiten): wel de kaart, geen poort.
    guard await Goedkeuring.gedeeld.vraag(.init(soort: .wijzig, waar: "Mee bezig", wat: "\(t.titel)\(t.termijn.map { ", uiterlijk \(Taakmotor.kort($0.datum()))" } ?? "")\(t.bedrag.map { ", \($0)" } ?? "")")) else { throw Nee() }
    try opslag.voegToe(t)
  }

  /// Een Opdracht kan alles, en Melo ziet niet wat erin staat (17 nov, review bouw 54). Daarom: de kaart zegt dat eerlijk,
  /// de tik geldt alleen voor deze naam (actie "start", afdruk van de naam), en gevoelige vragen (versturen, betalen, wissen)
  /// komen hier niet: de motor weigert ze vooraf (TaakRegels.gevoeligVoorOpdracht).
  static func opdrachtHandeling(_ naam: String) -> Handeling {
    Handeling(soort: .wijzigen, dienst: "opdrachten", doelen: [naam], actie: "start", inhoud: Poort.afdruk(naam))
  }
  struct OpenenMislukt: LocalizedError { var errorDescription: String? { L("Openen mislukt: het concept ging niet open.", "Opening failed: the draft didn't open.", "Öffnen fehlgeschlagen: Der Entwurf ging nicht auf.") } }
  struct NietGeopend: LocalizedError { var errorDescription: String? { L("Opdrachten ging niet open.", "Shortcuts didn't open.", "Kurzbefehle ließ sich nicht öffnen.") } }

  func startOpdracht(_ naam: String) async throws {
    let h = Self.opdrachtHandeling(naam)
    let t = try await doeHet(.wijzig, waar: "Opdrachten",
                             wat: L("Opdracht „\(naam)” starten. Wat die Opdracht doet, staat in de app Opdrachten; Melo ziet dat niet.",
                                    "Run the shortcut “\(naam)”. What it does is set in the Shortcuts app; Melo can't see that.",
                                    "Kurzbefehl „\(naam)“ starten. Was er tut, steht in der App Kurzbefehle; Melo sieht das nicht."), h)
    // Een Opdracht kan alles; in een proef nooit (vroeger: if Droog.aan).
    guard try poort(h, t), !Droog.aan else { return }
    // Zelf openen (zoals AppleOpdracht.start, via x-callback-url): ging Opdrachten niet open, dan een fout en geen "gestart".
    guard await open(OpdrachtTerug.adres(naam, invoer: nil)) else { throw NietGeopend() }
    TaakmotorIPhone.onthoudOpdracht(naam)
  }
}

// MARK: - Nep-wereld voor proefbouwen (raakt niets echts)

/// MELO_TAAK_NEP=1 of -taakNep: geen agenda, contacten, herinneringen of meldingen; elke actie wordt alleen opgeschreven.
final class TaakNepWereld: Wereld, @unchecked Sendable {
  var nu: Date { Date() }
  private let slot = NSLock()
  private(set) var log: [String] = []
  private func leg(_ s: String) { slot.lock(); log.append(s); slot.unlock() }
  func afspraken(van: Date, tot: Date) async -> [WereldAfspraak] { [] }
  func herinneringen() async -> [WereldHerinnering] { [] }
  func contacten() async -> [WereldContact] { [] }
  func opdrachten() async -> [String] { [] }
  func meeBezig() async -> [BezigTaak] { [] }
  func zoekWeb(_ zoek: String) async -> [WereldBron] { [] }
  func zoekBestanden(_ zoek: String) async -> [WereldBron] { [] }
  func zetAfspraak(titel: String, begin: Date, minuten: Int, plek: String) async throws { leg("afspraak \(titel) \(begin)") }
  func verzetAfspraak(_ a: WereldAfspraak, naar begin: Date) async throws -> Bool { leg("verzet \(a.id) \(a.begin) -> \(begin)"); return true }
  func zetHerinnering(titel: String, dag: TaakDag?, tijd: (Int, Int)?) async throws { leg("herinnering \(titel) \(dag?.tekst ?? "-")") }
  func mailConcept(aan: String, onderwerp: String, tekst: String) async throws { leg("mail \(aan)") }
  func berichtConcept(aan: String, tekst: String) async throws { leg("bericht \(aan)") }
  func notitie(titel: String, tekst: String, bron: String?) async throws { leg("notitie \(titel)") }
  func bewaar(_ t: BezigTaak) async throws { leg("mee bezig \(t.titel)") }
  func startOpdracht(_ naam: String) async throws { leg("opdracht \(naam)") }
  /// Schrijft niets echt; teruglezen zou altijd "niet gelukt" geven.
  func klopt(_ n: Nagaan) async -> Bool { true }
}

// MARK: - Motor, model en schakelaars

enum TaakmotorIPhone {
  /// Instelling "Melo doet het voor je (proef)". Standaard aan sinds 13 nov ("nee die moet automatisch aanstaan");
  /// elke actie blijft eerst op de Doe het-kaart. Zet je hem zelf uit, dan blijft hij uit.
  static let instelling = "takenmotorAan"
  /// Instelling "Bewaar mijn vragen voor de meetset (alleen op deze iPhone)". Standaard uit.
  static let logInstelling = "takenmotorLog"
  static var aan: Bool { UserDefaults.standard.bool(forKey: instelling) }
  /// Eenmalig: een "uit" van vóór 13 nov was de oude standaard, niet jouw keuze, dus die gaat weg. Daarna telt alleen wat jij kiest.
  private static let migratie = "takenmotorStandaardAan13nov"
  nonisolated static func standaard() {
    let d = UserDefaults.standard
    if !d.bool(forKey: migratie) { d.removeObject(forKey: instelling); d.set(true, forKey: migratie) }
    d.register(defaults: [instelling: true, logInstelling: false])
  }
  // Alleen in Debug en in de toetsen (App Store 2.5.19: geen testvlaggen in een release-bouw; review 15 nov).
  static var nep: Bool {
#if DEBUG || TOETS
    ProcessInfo.processInfo.environment["MELO_TAAK_NEP"] != nil || ProcessInfo.processInfo.arguments.contains("-taakNep")
#else
    false
#endif
  }

  /// Dezelfde lijst als Instellingen › Opdrachten › Mijn opdrachten (AppleOpdracht.bekend, Gedeeld/Koppelingen.swift).
  static var opdrachten: [String] { AppleOpdracht.bekend }
  static func onthoudOpdracht(_ naam: String) { AppleOpdracht.onthoud(naam) }

#if canImport(MLXLLM)
  /// Het model achter de motor volgens TaakModelKeuze (de enige plek waar dat gekozen wordt).
  /// Daaromheen de denkplek (2 dec, zoals op de Mac): met Melo Cloud of je eigen AI maakt die elke stap; alleen als je het model
  /// op dit toestel koos, doet Gemma of Apple het. Nooit gemengd, nooit stil terug naar het toestel (DenkplekModel.maak).
  @MainActor static func gekozenModel() -> TaakModel? {
    let toestel: TaakModel?
    switch TaakModelKeuze.huidig {
    case .apple:
      if #available(iOS 26.0, *), TaakmodelApple.klaar { toestel = TaakmodelApple.model } else { toestel = nil }
    case .gemma: toestel = model()
    }
    guard let toestel else { return nil }
    return DenkplekLijnen.model(toestel: toestel)
  }

  /// Gemma met afgedwongen JSON (17 nov: "constrained decoding"): het schema van Taakmotor.schema maskeert bij elke stap
  /// de tokens die niet passen (MLXGuidedGeneration, XGrammar), en de lus kiest steeds het meest waarschijnlijke token (argmax,
  /// dus temperatuur 0). Lukt het niet (grammatica, geheugen), dan de gewone weg van model(). Alleen bij TaakModelKeuze.gemma.
  @MainActor static func schemaModel() -> TaakSchemaModel? {
#if canImport(MLXGuidedGeneration)
    // Met Melo Cloud of je eigen AI geen Gemma met schema: dan maakt de gekozen route elke stap (2 dec).
    guard !AltijdKluis.aan, TaakModelKeuze.huidig == .gemma, UserDefaults.standard.object(forKey: schemaInstelling) as? Bool ?? true,
          let c = KleinModel.gedeeld.container, let gewoon = model() else { return nil }
    return { instructies, bericht, schema in
      let uit: String? = await Tijdslimiet.binnen(45) {
        await ModelRij.gedeeld.neem()
        defer { Task { await ModelRij.gedeeld.geef() } }
        if Task.isCancelled { return nil }
        return try? await c.perform { context in
          // Snelle motor (18 nov, App/SnelMotor.swift): zonder -snelMotor en -prefixCache precies als hiervoor.
          let meten = SnelMotor.meten
          let geheugenVoor = meten ? SnelMotor.geheugen() : ""
          let t0 = Date()
          let (regel, vocabSize) = try SnelMotor.regel(context, schema: schema)
          let t1 = Date()
          let invoer = try await context.processor.prepare(input: UserInput(chat: [.system(instructies), .user(bericht)], additionalContext: KleineSessie.zonderDenken))
          var lus = context, start = invoer, vast = 0
          if let s = try await SnelMotor.splits(context, volledig: invoer, instructies: instructies, parameters: GenerateParameters(), soort: "schema") {
            lus = ModelContext(configuration: context.configuration, model: VoorgevuldModel(context.model, cache: s.cache),
                               processor: context.processor, tokenizer: context.tokenizer)
            start = s.rest; vast = s.vast
          }
          let t2 = Date()
          var t = "", eerste: Date?
          let n = try GuidedGenerationLoop.run(input: start, context: lus, constraint: regel, maxTokens: 450, vocabSize: vocabSize) {
            if eerste == nil { eerste = Date() }
            t += $0; return true
          }
          if meten {
            let eind = Date(), e = eerste ?? eind
            let schrijf = eind.timeIntervalSince(e)
            SnelMotor.log("schema snel=\(SnelMotor.aan) prefix=\(SnelMotor.prefixAan) | grammatica \(SnelMotor.ms(t1.timeIntervalSince(t0))) | "
                          + "voorbereiden \(SnelMotor.ms(t2.timeIntervalSince(t1))) | inlezen \(start.text.tokens.size) tokens (+\(vast) uit cache) "
                          + "tot eerste tekst \(SnelMotor.ms(e.timeIntervalSince(t2))) | schrijven \(n) tokens in \(SnelMotor.ms(schrijf))"
                          + (n > 1 && schrijf > 0 ? " (\(Int((Double(n - 1) / schrijf).rounded())) tok/s)" : "")
                          + " | totaal \(SnelMotor.ms(eind.timeIntervalSince(t0))) | geheugen voor: \(geheugenVoor) | na: \(SnelMotor.geheugen())")
          }
          return t
        }
      } ?? nil
      if let uit, !uit.isEmpty { return uit }
      return await gewoon(instructies, bericht)
    }
#else
    return nil
#endif
  }
  /// Afgedwongen JSON aan (standaard) of uit, voor een vergelijking.
  static let schemaInstelling = "takenmotorSchema"

  /// Gemma 4 E4B (het kleine model), of nil als het niet geladen is. Eén vraag tegelijk (ModelRij), losse sessie, temperatuur 0.
  @MainActor static func model() -> TaakModel? {
    guard let c = KleinModel.gedeeld.container else { return nil }
    return { instructies, bericht in
      // Hooguit 45 s per stap (13 nov): wachtte de motor op een model dat niet terugkwam (de GPU bezet, een vastgelopen
      // antwoord), dan bleef de lege ballon staan en kon je niets meer typen. Leeg: de motor valt terug op de gewone route.
      await Tijdslimiet.binnen(45) {
        await ModelRij.gedeeld.neem()
        defer { Task { await ModelRij.gedeeld.geef() } }
        if Task.isCancelled { return "" }
        let meten = SnelMotor.meten
        let geheugenVoor = meten ? SnelMotor.geheugen() : ""
        let t0 = Date()
        // Prefixcache (18 nov, -prefixCache, App/SnelMotor.swift): het vaste begin uit de cache, alleen de rest inlezen.
        // nil (uit, of de tokens kloppen niet): de gewone sessie hieronder, precies als hiervoor.
        if SnelMotor.prefixAan, let t = await Self.metPrefix(c, instructies, bericht) {
          if meten { SnelMotor.log("gewoon prefix | totaal \(SnelMotor.ms(Date().timeIntervalSince(t0))) | geheugen voor: \(geheugenVoor) | na: \(SnelMotor.geheugen())") }
          return Taakmotor.schoon(Denklek.scheid(t).antwoord)
        }
        let s = ChatSession(c, instructions: instructies, generateParameters: ZuinigGeheugen.parameters(maxTokens: 450, temperature: 0, prefillStepSize: 128),
                            additionalContext: KleineSessie.zonderDenken)
        let t = (try? await s.respond(to: bericht)) ?? ""
        if meten { SnelMotor.log("gewoon | totaal \(SnelMotor.ms(Date().timeIntervalSince(t0))) | geheugen voor: \(geheugenVoor) | na: \(SnelMotor.geheugen())") }
        return Taakmotor.schoon(Denklek.scheid(t).antwoord)
      } ?? ""
    }
  }

  /// De gewone route met het vaste begin uit de prefixcache: dezelfde prompt en instellingen als de ChatSession hierboven,
  /// maar generate() met een kopie van de cache en alleen de rest als invoer. nil: niet gelukt, gebruik de gewone sessie.
  private static func metPrefix(_ c: ModelContainer, _ instructies: String, _ bericht: String) async -> String? {
    try? await c.perform { context -> String? in
      let p = ZuinigGeheugen.parameters(maxTokens: 450, temperature: 0, prefillStepSize: 128)
      let invoer = try await context.processor.prepare(input: UserInput(chat: [.system(instructies), .user(bericht)], additionalContext: KleineSessie.zonderDenken))
      guard let s = try await SnelMotor.splits(context, volledig: invoer, instructies: instructies, parameters: p, soort: "gewoon") else { return nil }
      var t = ""
      for await g in try generate(input: s.rest, cache: s.cache, parameters: p, context: context) {
        switch g {
        case .chunk(let stuk): t += stuk
        case .info(let i):
          SnelMotor.log("gewoon prefix | inlezen \(i.promptTokenCount) tokens (+\(s.vast) uit cache) in \(SnelMotor.ms(i.promptTime)) | "
                        + "schrijven \(i.generationTokenCount) tokens in \(SnelMotor.ms(i.generateTime)) (\(Int(i.tokensPerSecond.rounded())) tok/s)")
        default: break
        }
      }
      return t
    } ?? nil
  }

  /// EmbeddingGemma sorteert de taken voor; niet geladen: de vaste volgorde.
  static let rangschik: TaakRangschikker = { vraag, taken in
    guard let c = await MainActor.run(body: { Hulpmodel.herkenner.inbedder }) else { return taken }
    var vb = await cache.voorbeelden
    if vb == nil {
      let rij = taken.flatMap { t in t.voorbeelden.map { (t.soort, $0) } }
      let v = await Herkenner.inbed(rij.map { Herkenner.zin($0.1) }, c)
      guard v.count == rij.count else { return taken }
      vb = zip(rij.map(\.0), v).map { ($0, $1) }
      await cache.zet(vb!)
    }
    guard let vb, let q = await Herkenner.inbed([Herkenner.zin(vraag)], c).first else { return taken }
    var score: [MotorTaak: Float] = [:]
    for t in taken {
      let s = vb.filter { $0.0 == t.soort }.map { zip($0.1, q).reduce(Float(0)) { $0 + $1.0 * $1.1 } }.sorted(by: >)
      score[t.soort] = s.prefix(2).reduce(0, +) / Float(max(1, min(2, s.count)))
    }
    return taken.sorted { (score[$0.soort] ?? 0) > (score[$1.soort] ?? 0) }
  }
  private static let cache = Cache()
  private actor Cache {
    var voorbeelden: [(MotorTaak, [Float])]?
    func zet(_ v: [(MotorTaak, [Float])]) { voorbeelden = v }
  }
#endif

  /// De zin die Melo in het gesprek zet.
  static func zin(_ u: TaakUitkomst) -> String {
    ([u.gedaan.joined(separator: "\n")] + [u.vraagTerug, u.antwoord].compactMap { $0 }).filter { !$0.isEmpty }.joined(separator: "\n\n")
  }
}

// MARK: - Welk model (één plek)

/// Welk model achter de takenmotor zit (17 nov 2026). Eén plek, zodat dezelfde taken en toetsen met Gemma 4 E4B en met Apple
/// Intelligence draaien. Standaard Gemma. Kiezen: UserDefaults "takenmotorModel" = "apple" of "gemma"; in Debug ook het
/// startargument -taakModel apple.
enum TaakModelKeuze: String, CaseIterable, Sendable {
  case gemma, apple
  static let sleutel = "takenmotorModel"
  static var huidig: TaakModelKeuze {
#if DEBUG || TOETS
    let a = ProcessInfo.processInfo.arguments
    if let i = a.firstIndex(of: "-taakModel"), i + 1 < a.count, let k = TaakModelKeuze(rawValue: a[i + 1]) { return k }
#endif
    return UserDefaults.standard.string(forKey: sleutel).flatMap(TaakModelKeuze.init) ?? .gemma
  }
}

// MARK: - Logboek van echte zinnen (opt-in, alleen op dit toestel)

/// Elke vraag met de gekozen taak en de uitkomst, als één JSON-regel in Application Support/Melo/takenlog.jsonl. Alleen als je
/// "Bewaar mijn vragen voor de meetset" aanzet; gaat nergens heen. Uitzetten wist het bestand.
enum TaakLog {
  static var url: URL { URL.applicationSupportDirectory.appending(path: "Melo/takenlog.jsonl") }
  static func schrijf(vraag: String, bijlage: Bool, uitkomst: TaakUitkomst, seconden: Double) {
    guard UserDefaults.standard.bool(forKey: TaakmotorIPhone.logInstelling) else { return }
    let regel: [String: Any] = ["op": ISO8601DateFormatter().string(from: Date()), "vraag": vraag, "bijlage": bijlage, "taak": uitkomst.keuze,
                                "vroeg_terug": uitkomst.vraagTerug != nil, "gedaan": uitkomst.gedaan, "seconden": (seconden * 10).rounded() / 10]
    guard var d = try? JSONSerialization.data(withJSONObject: regel, options: [.sortedKeys]) else { return }
    d.append(0x0A)
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(d); try? h.close() }
    else { try? d.write(to: url, options: [.atomic, .completeFileProtection]) }
  }
  static func wis() { try? FileManager.default.removeItem(at: url) }
}
