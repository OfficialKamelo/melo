// Melo let voor je op (28 okt 2026: "botsende afspraken melden op de iPhone, zoals op de Mac, met een melding en
// Ja / Niet doen"). Zoals Voorstellen.swift in melo-mac: twee afspraken die de komende 48 uur botsen, en de latere kan
// verzet worden (geen genodigden, een agenda die je mag wijzigen, en daar staat niets): een melding met Ja en Niet doen.
// Ja verzet hem naar het eind van de eerste, en dat kun je in Agenda terugdraaien. De agenda verlaat je iPhone niet.
// Kijkt als de app naar voren komt en als iOS de app op de achtergrond wekt (hooguit elk uur, TakenLijst.plan). Vraagt
// zelf nooit om agendatoegang: alleen als je die al gaf (plannen, taken).
// Proef (alleen DEBUG): -botsingProef zet twee botsende afspraken van morgen in de agenda en kijkt meteen.
import Foundation
import SwiftUI
import EventKit
import UserNotifications

/// De regel, los van agenda en meldingen (toets-voorstel.sh). Gelijk aan VoorstelRegels.botsing in melo-mac.
enum VoorstelRegels {
  struct Item: Equatable { let id: String; let start: Date; let eind: Date; let verplaatsbaar: Bool }

  /// Twee afspraken die elkaar overlappen: de latere schuift naar het eind van de eerste, als hij verplaatsbaar is en daar
  /// niets anders staat. Geeft (welke, nieuwe start, met welke botst hij).
  /// Een blok van 6 uur of langer is geen afspraak die botst, maar een dag waarin je plant: een reis ("NEW YORK" 04:00–02:00),
  /// een werkdag, een festival. Daarbinnen botst niets (31 okt: "er staat gwn de hele dag new york nu. hoe kunnen we
  /// ervoor zorgen dat ik gwn bij kan plannen zonder deze meldingen").
  static let blok: TimeInterval = 6 * 3600
  /// Nooit verzetten naar de nacht: "Zal ik ‘Borrel’ verzetten naar 02:00?" (31 okt).
  static let vroegst = 7, laatst = 23

  static func botsing(_ items: [Item]) -> (verzet: Item, nieuweStart: Date, met: Item)? {
    let s = items.filter { $0.eind.timeIntervalSince($0.start) < blok }.sorted { $0.start < $1.start }
    for i in s.indices {
      for j in s.indices where j > i && s[j].start < s[i].eind {
        let a = s[i], b = s[j]
        guard b.verplaatsbaar else { continue }
        let nieuw = a.eind, duur = b.eind.timeIntervalSince(b.start), nieuwEind = nieuw.addingTimeInterval(duur)
        let k = Calendar.current, u = k.component(.hour, from: nieuw), uEind = k.component(.hour, from: nieuwEind)
        guard u >= vroegst, u < laatst, k.isDate(nieuw, inSameDayAs: b.start), uEind < laatst || k.component(.minute, from: nieuwEind) == 0 && uEind == laatst else { continue }
        let vrij = !s.contains { $0.id != b.id && $0.id != a.id && $0.start < nieuwEind && $0.eind > nieuw }
        if vrij { return (b, nieuw, a) }
      }
    }
    return nil
  }

  /// Het tijdvak voor de poort en je regels (audit 18 nov): de echte duur van de afspraak, niet een vaste 30 minuten. Met 30
  /// minuten zag de regel "niets na 18:00" een afspraak van twee uur die om 17:30 begint als 17:30–18:00, en liet hem door.
  /// Een voorstel van vóór deze bouw heeft geen duur: dan 30 minuten, zoals eerst.
  static func tijdvak(start: Date, duur: TimeInterval?) -> DateInterval {
    DateInterval(start: start, duration: max(60, duur ?? 30 * 60))
  }

  /// Klopt het voorstel nog op het moment van jouw Ja (audit 18 nov)? Een melding kan uren blijven staan. Niet meer als de
  /// nieuwe tijd voorbij is, of als er intussen iets anders op die plek staat (`anderen`: de afspraken van die dag, zonder
  /// deze zelf).
  static func nogGeldig(start: Date, duur: TimeInterval, nu: Date, anderen: [Item]) -> Bool {
    guard start > nu else { return false }
    let eind = start.addingTimeInterval(duur)
    return !anderen.contains { $0.eind.timeIntervalSince($0.start) < blok && $0.start < eind && $0.eind > start }
  }
}

struct Voorstel: Codable, Identifiable, Equatable {
  var id: String
  /// Per botsing één voorstel.
  var sleutel: String
  var tekst: String
  var eventID: String
  var nieuweStart: Date
  var gemaakt = Date()
  var open = true
  /// Het begin van de keer die verzet wordt (bugjacht 15 nov): bij een terugkerende afspraak gaf event(withIdentifier:) de
  /// eerste keer van de reeks. Nil bij voorstellen van vóór deze bouw.
  var oudeStart: Date? = nil
  /// De duur van de afspraak die verzet wordt (audit 18 nov), voor de poort en je regels. Nil bij voorstellen van vóór deze bouw.
  var duur: TimeInterval? = nil
}

/// Soepel lezen (D-02).
extension Voorstel {
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = try c.decode(String.self, forKey: .id); sleutel = c.of(.sleutel, id); tekst = c.of(.tekst, "")
    eventID = try c.decode(String.self, forKey: .eventID); nieuweStart = try c.decode(Date.self, forKey: .nieuweStart)
    gemaakt = c.of(.gemaakt, Date()); open = c.of(.open, true)
    oudeStart = (try? c.decodeIfPresent(Date.self, forKey: .oudeStart)) ?? nil
    duur = (try? c.decodeIfPresent(TimeInterval.self, forKey: .duur)) ?? nil
  }
}

@MainActor final class Voorstellen: ObservableObject {
  static let gedeeld = Voorstellen()
  nonisolated static let instelling = "letOpBotsingen"
  /// Standaard aan, zoals op de Mac (28 okt: "ik wil dat het gwn automatisch me een update stuurt").
  nonisolated static func standaard() { UserDefaults.standard.register(defaults: [instelling: true]) }
  nonisolated static var aan: Bool { UserDefaults.standard.bool(forKey: instelling) }

  @Published private(set) var lijst: [Voorstel] = []
  private var laatsteRonde = Date.distantPast

  /// Application Support/Lijsten/voorstellen.json, niet in de back-up (D-14; tot 5 nov in UserDefaults, die wel in de
  /// back-up gaan). Leesbaar na de eerste ontgrendeling: Melo kijkt ook op de achtergrond.
  private static let bestand = Opslag.lijsten.appending(path: "voorstellen.json")
  private var geladen = false

  private init() { herlaadAlsNodig() }

  /// Lezen, en één keer de oude lijst uit UserDefaults overzetten. Op slot: false, en dan schrijft Melo niets (D-01).
  @discardableResult func herlaadAlsNodig() -> Bool {
    guard !geladen else { return true }
    var (l, stand) = Opslag.lees(Voorstel.self, uit: Self.bestand)
    guard stand.geladen else { return false }
    Opslag.overstap(Voorstel.self, sleutel: "voorstellen", naar: Self.bestand, stand: stand, lijst: &l, bescherming: Opslag.achtergrond)
    lijst = l; geladen = true
    return true
  }

  /// Kijken, hooguit elke 15 minuten. Per ronde hooguit één melding.
  func kijk(nu: Date = Date()) async {
    guard Self.aan, herlaadAlsNodig(), nu.timeIntervalSince(laatsteRonde) >= 15 * 60,
          EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return }
    laatsteRonde = nu
    lijst.removeAll { nu.timeIntervalSince($0.gemaakt) > 3 * 24 * 3600 }
    if let v = Self.botsing(nu: nu), !lijst.contains(where: { $0.sleutel == v.sleutel }) {
      lijst.append(v); bewaar()
      await Meldingen.stuurLetOp(id: "letop-\(v.id)", tekst: v.tekst, voorstel: v.id)
    }
  }

  /// Een tik op Ja of Niet doen in de melding. De uitkomst komt als melding terug.
  func antwoord(_ id: String, ja: Bool) async {
    guard herlaadAlsNodig(), let i = lijst.firstIndex(where: { $0.id == id }), lijst[i].open else { return }
    lijst[i].open = false; bewaar()
    guard ja else { return }
    // Jouw Ja in de melding is de tik (Gedeeld/Poort.swift), voor precies deze afspraak en tijd.
    let uit = Self.verzet(lijst[i], toestemming: Poort.naTik(Self.verzetHandeling(lijst[i])))
    await Meldingen.stuurLetOp(id: "letop-klaar-\(id)", tekst: uit, voorstel: nil)
  }

  static func verzetHandeling(_ v: Voorstel) -> Handeling {
    Handeling(soort: .wijzigen, dienst: "agenda", doelen: [v.eventID], wanneer: [VoorstelRegels.tijdvak(start: v.nieuweStart, duur: v.duur)], actie: "verzet")
  }
  private static func verzet(_ v: Voorstel, toestemming: Toestemming?) -> String {
    if Droog.aan { return "(proef) niet verzet" }
    // De poort (Gedeeld/Poort.swift, 16 nov): je regels én de tik van de melding, voor precies deze afspraak en tijd.
    switch Poort.mag(verzetHandeling(v), toestemming) {
    case .nee(let z): return z
    case .nep: return "(proef) niet verzet"
    case .ja: break
    }
    let winkel = EKEventStore(), uur = DateFormatter(); uur.locale = MeloTaal.nu.locale; uur.dateFormat = "HH:mm"
    guard let e = (Droog.nep ? nil : Bestaand.keer(v.eventID, was: v.oudeStart, in: winkel)), let s0 = e.startDate, let e0 = e.endDate else {
      return L("Dat lukte niet: ik kan die afspraak niet meer vinden.", "That didn’t work: I can’t find that event anymore.", "Das hat nicht geklappt: Ich finde den Termin nicht mehr.")
    }
    // Klopt het nog (audit 18 nov)? De melding kan uren oud zijn: de nieuwe tijd is voorbij, je verzette hem zelf al, of er
    // staat intussen iets anders op die plek. Dan niets doen en dat zeggen.
    let duur = e0.timeIntervalSince(s0)
    if let was = v.oudeStart, abs(s0.timeIntervalSince(was)) >= 60 {
      return L("Ik heb niets verzet: ‘\(e.title ?? "")’ staat al op een andere tijd.", "I didn’t move anything: ‘\(e.title ?? "")’ is already at a different time.", "Ich habe nichts verschoben: ‚\(e.title ?? "")‘ steht schon zu einer anderen Zeit.")
    }
    let dag = Calendar.current.startOfDay(for: v.nieuweStart)
    let anderen = winkel.events(matching: winkel.predicateForEvents(withStart: dag, end: dag.addingTimeInterval(36 * 3600), calendars: nil))
      .filter { !$0.isAllDay && $0.availability != .free && $0.status != .canceled && $0.calendarItemIdentifier != e.calendarItemIdentifier }
      .compactMap { a -> VoorstelRegels.Item? in
        guard let s = a.startDate, let eind = a.endDate, eind > s else { return nil }
        return VoorstelRegels.Item(id: a.calendarItemIdentifier, start: s, eind: eind, verplaatsbaar: false)
      }
    guard VoorstelRegels.nogGeldig(start: v.nieuweStart, duur: duur, nu: Date(), anderen: anderen) else {
      return L("Ik heb niets verzet: die tijd is voorbij of er staat nu iets anders.", "I didn’t move anything: that time has passed or something else is there now.", "Ich habe nichts verschoben: Die Zeit ist vorbei oder da steht jetzt etwas anderes.")
    }
    e.startDate = v.nieuweStart; e.endDate = v.nieuweStart.addingTimeInterval(duur)
    do { try winkel.save(e, span: .thisEvent) } catch {
      return L("Dat lukte niet: je agenda wilde de wijziging niet bewaren.", "That didn’t work: your calendar wouldn’t save the change.", "Das hat nicht geklappt: Dein Kalender wollte die Änderung nicht speichern.")
    }
    let titel = e.title ?? ""
    return L("‘\(titel)’ staat nu om \(uur.string(from: v.nieuweStart)).", "‘\(titel)’ is now at \(uur.string(from: v.nieuweStart)).", "‚\(titel)‘ ist jetzt um \(uur.string(from: v.nieuweStart)).")
  }

  /// Gegevens wissen (GegevensWissen.swift).
  func wisAlles() {
    lijst = []; laatsteRonde = .distantPast; geladen = true
    UserDefaults.standard.removeObject(forKey: "voorstellen"); Opslag.wis(Self.bestand)
  }
  private func bewaar() {
    guard herlaadAlsNodig() else { return }
    Opslag.schrijf(Array(lijst.suffix(100)), naar: Self.bestand, versie: 1, bescherming: Opslag.achtergrond)
  }

  /// De komende 48 uur: de eerste botsing die Melo kan oplossen, als voorstel.
  static func botsing(nu: Date) -> Voorstel? {
    let winkel = EKEventStore()
    let events = (Droog.nep ? [] : winkel.events(matching: winkel.predicateForEvents(withStart: nu, end: nu.addingTimeInterval(48 * 3600), calendars: nil)))
      .filter { !$0.isAllDay && $0.availability != .free && $0.status != .canceled }
    let items = events.compactMap { e -> VoorstelRegels.Item? in
      guard let s = e.startDate, let eind = e.endDate, eind > s else { return nil }
      return .init(id: e.calendarItemIdentifier, start: s, eind: eind, verplaatsbaar: !e.hasAttendees && e.calendar.allowsContentModifications)
    }
    guard let b = VoorstelRegels.botsing(items), let ev = events.first(where: { $0.calendarItemIdentifier == b.verzet.id }),
          let met = events.first(where: { $0.calendarItemIdentifier == b.met.id }), let eventID = ev.eventIdentifier else { return nil }
    let uur = DateFormatter(); uur.locale = MeloTaal.nu.locale; uur.dateFormat = "HH:mm"
    let dag = Calendar.current.isDateInToday(b.verzet.start) ? L("Vandaag", "Today", "Heute") : L("Morgen", "Tomorrow", "Morgen")
    let a = met.title ?? "", t = ev.title ?? ""
    let tekst = L("\(dag) botsen ‘\(a)’ (\(uur.string(from: b.met.start))–\(uur.string(from: b.met.eind))) en ‘\(t)’ (\(uur.string(from: b.verzet.start))). Zal ik ‘\(t)’ verzetten naar \(uur.string(from: b.nieuweStart))?",
                  "\(dag), ‘\(a)’ (\(uur.string(from: b.met.start))–\(uur.string(from: b.met.eind))) and ‘\(t)’ (\(uur.string(from: b.verzet.start))) overlap. Shall I move ‘\(t)’ to \(uur.string(from: b.nieuweStart))?",
                  "\(dag) überschneiden sich ‚\(a)‘ (\(uur.string(from: b.met.start))–\(uur.string(from: b.met.eind))) und ‚\(t)‘ (\(uur.string(from: b.verzet.start))). Soll ich ‚\(t)‘ auf \(uur.string(from: b.nieuweStart)) verschieben?")
    return Voorstel(id: UUID().uuidString, sleutel: "b:\(b.verzet.id):\(b.met.id):\(Int(b.verzet.start.timeIntervalSince1970))",
                    tekst: tekst, eventID: eventID, nieuweStart: b.nieuweStart, oudeStart: b.verzet.start,
                    duur: b.verzet.eind.timeIntervalSince(b.verzet.start))
  }

#if DEBUG
  /// -botsingProef: morgen 10:00–11:00 "Overleg" en 10:30–11:00 "Tandarts" (zonder genodigden), dan meteen kijken.
  static func proef() async {
    let w = EKEventStore()
    guard await Voorvraag.mag(.agenda), (try? await w.requestFullAccessToEvents()) == true else { print("[Proef] geen agendatoegang"); return }
    let k = Calendar.current, morgen = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: Date()))!
    func zet(_ van: (Int, Int), _ tot: (Int, Int), _ titel: String) {
      if Droog.aan { return }
      let e = EKEvent(eventStore: w)
      e.title = titel; e.notes = "melo-proef"; e.calendar = w.defaultCalendarForNewEvents
      e.startDate = k.date(bySettingHour: van.0, minute: van.1, second: 0, of: morgen)!
      e.endDate = k.date(bySettingHour: tot.0, minute: tot.1, second: 0, of: morgen)!
      try? w.save(e, span: .thisEvent, commit: false)
    }
    // Eerdere proefafspraken weg, anders botst de proef met zichzelf van gisteren.
    let oud = (Droog.nep ? [] : w.events(matching: w.predicateForEvents(withStart: morgen, end: morgen.addingTimeInterval(24 * 3600), calendars: nil)))
    for e in oud where e.notes == "melo-proef" { try? w.remove(e, span: .thisEvent, commit: false) }
    zet((10, 0), (11, 0), "Overleg"); zet((10, 30), (11, 0), "Tandarts")
    try? w.commit()
    gedeeld.laatsteRonde = .distantPast
    gedeeld.lijst.removeAll()
    if let v = botsing(nu: Date()) { print("[Proef] voorstel: \(v.tekst)") } else { print("[Proef] geen voorstel") }
    await gedeeld.kijk()
    // -botsingAutoJa: zelf Ja tikken en nakijken waar de tandarts nu staat.
    guard Proef.args.contains("-botsingAutoJa"), let v = gedeeld.lijst.last else { return }
    await gedeeld.antwoord(v.id, ja: true)
    let staat = EKEventStore().event(withIdentifier: v.eventID)?.startDate
    print("[Proef] na Ja: \(staat.map { $0 == v.nieuweStart ? "verzet naar de nieuwe tijd" : "staat op \($0)" } ?? "niet gevonden")")
  }
#endif
}
