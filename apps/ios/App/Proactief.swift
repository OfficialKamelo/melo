// Melo meldt zich uit zichzelf (8 nov 2026, de maker hief de bouwstop voor proactief op; plan in FUNCTIES-8NOV.md groep 2).
// De regels staan in Gedeeld/ProactiefRegels.swift (getoetst met toets-proactief.sh); hier haalt de app agenda, herinneringen en
// weer op en zet de meldingen klaar.
//
// Dagstart: om een gekozen tijd (standaard 7:30) één melding met je dag. iOS wekt een app niet op een vaste tijd, dus Melo
// zet de melding van tevoren klaar (UNCalendarNotificationTrigger) met wat het dan weet, en ververst hem als iOS de app
// eerder wekt (rond 20 minuten ervoor, BGAppRefresh via TakenLijst.plan): dan komt het weer erbij, met de tijd ("weer van
// 07:12"). Weer dat ouder is dan 3 uur gaat niet mee. Niets te melden: geen melding.
// Regen: als het binnen het uur gaat regenen waar je afspraak buiten de deur is (of waar je bent, in de spits). Standaard
// uit. Hooguit één per dagdeel, 's nachts nooit, alleen met weer van minder dan 30 minuten oud.
// Wat er weggaat: niets naar Kamelo. Het weer komt van Apple (WeatherKit, met de plek); de plek van een afspraak zoekt
// Kaarten van Apple op. Je laatst bekende plek staat afgerond op ±1 km in Lijsten/plek.json (niet in de back-up), zodat het
// weer ook op de achtergrond werkt.
// Proef (alleen DEBUG): -dagstartProef (melding en kaart nu), -regenProef (regen over 20 min, melding nu), -proactiefAan.
import Foundation
import SwiftUI
import EventKit
import CoreLocation
import MapKit
import WeatherKit
import UserNotifications

enum ProactiefInstelling {
  static let dagstart = "dagstart.aan", uur = "dagstart.uur", minuut = "dagstart.minuut", regen = "regen.aan", vlucht = "vlucht.aan"
  /// Dagstart en regen staan uit tot je ze aanzet (ze vragen om meldingen, agenda en locatie); vluchten volgen kan altijd,
  /// maar gebeurt pas na een tik op Volg.
  static func standaard() { UserDefaults.standard.register(defaults: [dagstart: false, uur: 7, minuut: 30, regen: false, vlucht: true]) }
  static var dagstartAan: Bool { UserDefaults.standard.bool(forKey: dagstart) }
  static var regenAan: Bool { UserDefaults.standard.bool(forKey: regen) }
  static var vluchtAan: Bool { UserDefaults.standard.bool(forKey: vlucht) }
}

/// Een tik op de dagstart-melding: de chat opent met hetzelfde overzicht als kaart (Chat.swift).
@MainActor final class DagstartOpener: ObservableObject {
  static let gedeeld = DagstartOpener()
  /// Staat aan tot de chat het overzicht toont; zo gaat de tik niet verloren als de app nog moest opstarten.
  @Published var open = false
}

@MainActor enum Proactief {
  /// Bij de start van de app, als hij naar voren komt en als iOS hem op de achtergrond wekt.
  static func kijk(nu: Date = Date(), voorgrond: Bool) async {
    if Droog.aan { return }   // proef (-droog, 14 nov): geen meldingen
    if voorgrond { await onthoudPlek() }
    await DagstartMelding.kijk(nu: nu)
    await RegenWacht.gedeeld.kijk(nu: nu)
    await VluchtVolgen.gedeeld.kijk(nu: nu)
  }

  /// Wanneer iOS de app weer mag wekken voor dagstart, regen en vluchten (TakenLijst.plan). Nil: niets nodig.
  static func volgende(nu: Date = Date()) -> Date? {
    var m: [Date] = []
    if ProactiefInstelling.dagstartAan, let d = DagstartMelding.volgende(nu: nu) { m.append(d) }
    if ProactiefInstelling.regenAan { m.append(RegenWacht.volgende(nu: nu)) }
    if let v = VluchtVolgen.gedeeld.volgende(nu: nu) { m.append(v) }
    return m.min()
  }

  // MARK: plek

  struct Plek: Codable { var lat: Double; var lon: Double; var tijd: Date }
  static let plekBestand = Opslag.lijsten.appending(path: "plek.json")

  /// Je plek op ±1 km, alleen als dagstart of regen aan staat en je locatie al gaf (Melo vraagt het hier niet).
  static func onthoudPlek() async {
    guard ProactiefInstelling.dagstartAan || ProactiefInstelling.regenAan else { return }
    let s = CLLocationManager().authorizationStatus
    guard s == .authorizedWhenInUse || s == .authorizedAlways, let l = await Koppelingen.hier() else { return }
    let p = Plek(lat: (l.coordinate.latitude * 100).rounded() / 100, lon: (l.coordinate.longitude * 100).rounded() / 100, tijd: Date())
    Opslag.schrijf([p], naar: plekBestand, bescherming: Opslag.achtergrond)
  }

  /// De plek voor het weer: wat iOS nog weet (ook op de achtergrond), anders de laatst bewaarde (hooguit 2 dagen oud).
  static func plek() -> CLLocation? {
    if let l = CLLocationManager().location, Date().timeIntervalSince(l.timestamp) < 6 * 3600 { return l }
    guard let p = Opslag.lees(Plek.self, uit: plekBestand).0.first, Date().timeIntervalSince(p.tijd) < 2 * 86400 else { return nil }
    return CLLocation(latitude: p.lat, longitude: p.lon)
  }

  /// Een adres uit een afspraak op de kaart (Kaarten van Apple). Nil als Kaarten het niet vindt.
  static func plek(van adres: String) async -> CLLocation? {
    Verstuurd.noteer(.ophalen)   // Kaarten of Weer van Apple (App/Verstuurd.swift)
    guard let r = MKGeocodingRequest(addressString: adres) else { return nil }
    return try? await r.mapItems.first?.location
  }

  /// Gegevens wissen (GegevensWissen.swift).
  static func wisAlles() {
    Opslag.wis(plekBestand)
    let d = UserDefaults.standard
    for k in [DagstartMelding.geplandSleutel, DagstartMelding.overgeslagenSleutel, RegenWacht.gemeldSleutel] { d.removeObject(forKey: k) }
    VluchtVolgen.gedeeld.wisAlles()
  }

  // MARK: agenda en herinneringen (alleen lezen, alleen als je dat al gaf)

  nonisolated static func afspraken(van: Date, tot: Date) -> [EKEvent] {
    guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return [] }
    let w = EKEventStore()
    return (Droog.nep ? [] : w.events(matching: w.predicateForEvents(withStart: van, end: tot, calendars: nil))).filter { $0.status != .canceled }
  }

  nonisolated static func herinneringen(tot: Date) async -> [Dagstart.Herinnering] {
    if Droog.nep { return [] }   // proef (-droog, 14 nov): geen echte afspraken of herinneringen in de uitslag op de Mac
    guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return [] }
    let w = EKEventStore()
    let p = w.predicateForIncompleteReminders(withDueDateStarting: nil, ending: tot, calendars: nil)
    let lijst: [(String, Date?)] = await withCheckedContinuation { c in
      w.fetchReminders(matching: p) { r in c.resume(returning: (r ?? []).map { ($0.title ?? "", $0.dueDateComponents?.date) }) }
    }
    return lijst.filter { !$0.0.isEmpty }.sorted { ($0.1 ?? .distantPast) < ($1.1 ?? .distantPast) }.map { Dagstart.Herinnering(titel: $0.0, tijd: $0.1) }
  }
}

// MARK: dagstart

@MainActor enum DagstartMelding {
  static let geplandSleutel = "dagstart.gepland", overgeslagenSleutel = "dagstart.overgeslagen"
  static let draad = "melo-dagstart"

  static var gepland: [String: Date] {
    get { (UserDefaults.standard.dictionary(forKey: geplandSleutel) as? [String: Double] ?? [:]).mapValues { Date(timeIntervalSince1970: $0) } }
    set { UserDefaults.standard.set(Dictionary(uniqueKeysWithValues: newValue.sorted { $0.key > $1.key }.prefix(7).map { ($0.key, $0.value.timeIntervalSince1970) }), forKey: geplandSleutel) }
  }
  static var overgeslagen: Set<String> {
    get { Set(UserDefaults.standard.stringArray(forKey: overgeslagenSleutel) ?? []) }
    set { UserDefaults.standard.set(Array(newValue.sorted().suffix(7)), forKey: overgeslagenSleutel) }
  }

  static var uur: Int { UserDefaults.standard.integer(forKey: ProactiefInstelling.uur) }
  static var minuut: Int { UserDefaults.standard.integer(forKey: ProactiefInstelling.minuut) }

  /// 20 minuten voor het moment wakker worden voor vers weer; is dat voorbij, dan het moment van morgen.
  static func volgende(nu: Date) -> Date? {
    guard case .plan(_, let om)? = Dagstart.actie(nu: nu, uur: uur, minuut: minuut, gepland: gepland, overgeslagen: overgeslagen) else { return nu.addingTimeInterval(60) }
    let vroeg = om.addingTimeInterval(-20 * 60)
    return vroeg > nu.addingTimeInterval(60) ? vroeg : om.addingTimeInterval(60)
  }

  static func id(_ dag: Date) -> String { "dagstart-" + Dagstart.sleutel(dag) }

  static func kijk(nu: Date) async {
    if Droog.aan { return }   // proef (-droog, 14 nov): geen meldingen
    let c = UNUserNotificationCenter.current()
    guard ProactiefInstelling.dagstartAan else {
      let weg = await c.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("dagstart-") }
      c.removePendingNotificationRequests(withIdentifiers: weg)
      return
    }
    guard let a = Dagstart.actie(nu: nu, uur: uur, minuut: minuut, gepland: gepland, overgeslagen: overgeslagen) else { return }
    switch a {
    case .plan(let dag, let om):
      // Andere dagen die nog klaarstaan (tijd of dag veranderd): weg, zodat er nooit twee komen.
      let anders = await c.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("dagstart-") && $0 != id(dag) }
      c.removePendingNotificationRequests(withIdentifiers: anders)
      guard let i = await inhoud(dag: dag, om: om, nu: nu) else {
        c.removePendingNotificationRequests(withIdentifiers: [id(dag)])
        var g = gepland; g[Dagstart.sleutel(dag)] = nil; gepland = g
        print("[Dagstart] \(Dagstart.sleutel(dag)): niets te melden")
        return
      }
      let d = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: om)
      await stuur(i, dag: dag, trigger: UNCalendarNotificationTrigger(dateMatching: d, repeats: false))
      var g = gepland; g[Dagstart.sleutel(dag)] = om; gepland = g
      print("[Dagstart] klaargezet voor \(om): \(i.tekst.replacingOccurrences(of: "\n", with: " | "))")
    case .nuSturen(let dag):
      c.removePendingNotificationRequests(withIdentifiers: [id(dag)])
      guard let i = await inhoud(dag: dag, om: nu, nu: nu) else {
        var o = overgeslagen; o.insert(Dagstart.sleutel(dag)); overgeslagen = o
        return
      }
      await stuur(i, dag: dag, trigger: nil)
      var g = gepland; g[Dagstart.sleutel(dag)] = nu; gepland = g
      print("[Dagstart] nu gestuurd: \(i.tekst.replacingOccurrences(of: "\n", with: " | "))")
    }
  }

  private static func stuur(_ i: Dagstart.Inhoud, dag: Date, trigger: UNNotificationTrigger?) async {
    if Droog.aan { return }
    let c = UNMutableNotificationContent()
    c.title = i.titel
    c.body = i.tekst
    c.sound = .default
    c.threadIdentifier = draad
    c.userInfo = ["dagstart": Dagstart.sleutel(dag)]
    try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id(dag), content: c, trigger: trigger))
  }

  /// Wat er die dag in de melding komt. Weer alleen als het moment binnen 3 uur is (anders is het niet vers genoeg).
  static func inhoud(dag: Date, om: Date, nu: Date) async -> Dagstart.Inhoud? {
    // Je ochtend (18 nov, Gedeeld/Ochtend.swift): elk deel kan uit in Instellingen › Meldingen › Je ochtend.
    let agenda = Ochtend.aan(.agenda), reizen = Ochtend.aan(.reizen)
    let (alle, vluchtZinnen, _) = await dagGegevens(dag: dag)
    let afspraken = agenda ? alle : []
    let kal = Calendar.current
    let eind = kal.date(byAdding: .day, value: 1, to: kal.startOfDay(for: dag))!
    let herinneringen = Ochtend.aan(.herinneringen) ? await Proactief.herinneringen(tot: eind) : []
    let weer = Ochtend.aan(.weer) && om.timeIntervalSince(nu) <= Dagstart.weerHooguitOud ? await dagWeer(dag: dag, nu: nu) : nil
    return Dagstart.inhoud(om: om, afspraken: afspraken, herinneringen: herinneringen, weer: weer,
                           trein: reizen ? await trein(dag: dag, afspraken: alle, na: om) : nil, vluchten: reizen ? vluchtZinnen : [],
                           mail: await ochtendMail(nu: nu), pakketten: ochtendPakketten(nu: nu), agenda: agenda)
  }

  /// Mail die op je antwoord wacht, uit elke mailbox die aan staat (Je ochtend, 18 nov). Zelfde bron en tijdvak als het
  /// beginscherm (MailBron.opvolgen, 7 dagen). Hooguit 8 seconden per mailbox: lukt het niet (geen netwerk, iOS wekte de app
  /// op de achtergrond zonder toegang tot de sleutelhanger), dan gaat de melding zonder mail. Er gaat niets naar Kamelo: Melo
  /// leest rechtstreeks bij Gmail, Outlook of iCloud.
  static func ochtendMail(nu: Date) async -> [Ochtend.Mail] {
    guard Ochtend.aan(.mail) else { return [] }
    return Ochtend.kiesMail(await ochtendMailRuw(nu: nu).map { Ochtend.Mail(van: $0.van, onderwerp: $0.onderwerp, datum: $0.datum) }, nu: nu)
  }

  /// Wat op jouw antwoord wacht (MailBron.opvolgen, 7 dagen), van een mens en niet uit Ongewenst. Ook voor Te doen in Je ochtend
  /// (18 nov, dagfuncties): dezelfde mails, met adres en stukje.
  static func ochtendMailRuw(nu: Date) async -> [Outlook.Mail] {
    var alle: [Outlook.Mail] = []
    for b in MailBron.allCases where b.dienst.aan {
      let lijst: [Outlook.Mail]? = await Tijdslimiet.binnen(8) { try? await b.opvolgen(nu: nu, dagen: 7) }
      guard let lijst else { print("[Je ochtend] mail \(b.rawValue): niet gelukt"); continue }
      alle += lijst.filter { !$0.automatisch && !$0.ongewenst }
    }
    return alle
  }

  /// Pakketten die Melo onthoudt en nog niet bezorgd zijn (App/Pakketten.swift). Alleen lezen, niets ophalen.
  static func ochtendPakketten(nu: Date) -> [Ochtend.Pakket] {
    guard Ochtend.aan(.pakketten), KoppelSchakel.aan(Pakketten.schakel) else { return [] }
    return Ochtend.kiesPakketten(Pakketten.gedeeld.lijst.map {
      Ochtend.Pakket(vervoerder: $0.vervoerder.naam, titel: $0.link != nil ? ($0.naam ?? $0.vervoerder.naam) : $0.code, status: $0.status, sinds: $0.sinds)
    }, nu: nu)
  }

  /// De afspraken van die dag, de vluchten erin (met een zin voor de melding) en de kaarten voor in de chat.
  static func dagGegevens(dag: Date) async -> ([Dagstart.Afspraak], [String], [AfspraakKaartGegevens]) {
    let kal = Calendar.current, begin = kal.startOfDay(for: dag), eind = kal.date(byAdding: .day, value: 1, to: begin)!
    let ev = Proactief.afspraken(van: begin, tot: eind).sorted { ($0.startDate ?? begin) < ($1.startDate ?? begin) }
    let afspraken = ev.compactMap { e -> Dagstart.Afspraak? in
      guard let b = e.startDate, let ei = e.endDate else { return nil }
      return Dagstart.Afspraak(titel: e.title ?? "", begin: b, eind: ei, heleDag: e.isAllDay, plek: e.location ?? "")
    }
    let gevolgd = VluchtVolgen.gedeeld.lijst
    let vluchten = ev.compactMap { e -> String? in
      guard let b = e.startDate, let ei = e.endDate, let v = Vlucht.uitAgenda(titel: e.title ?? "", notitie: e.notes ?? "", plek: e.location ?? "", begin: b, eind: ei) else { return nil }
      if let w = gevolgd.first(where: { $0.stand.nummer == v.nummer }), let g = w.stand.gate {
        return L("Vlucht \(v.nummer.naam) om \(Vlucht.uur(w.stand.vertrekVerwacht ?? b)), gate \(g).", "Flight \(v.nummer.naam) at \(Vlucht.uur(w.stand.vertrekVerwacht ?? b)), gate \(g).", "Flug \(v.nummer.naam) um \(Vlucht.uur(w.stand.vertrekVerwacht ?? b)), Gate \(g).")
      }
      return L("Vlucht \(v.nummer.naam) om \(Vlucht.uur(b)). Tik op Volg in Melo voor gate en vertraging.", "Flight \(v.nummer.naam) at \(Vlucht.uur(b)). Tap Follow in Melo for gate and delays.", "Flug \(v.nummer.naam) um \(Vlucht.uur(b)). Tippe in Melo auf Folgen für Gate und Verspätung.")
    }
    let kaarten = AfspraakKaartGegevens.voor(afspraken.map { AfspraakKaartGegevens(titel: $0.titel, begin: $0.begin, eind: $0.eind, heleDag: $0.heleDag, plek: $0.plek) })
    return (afspraken, vluchten, kaarten)
  }

  /// De trein die je volgt (TreinKaart, TreinWacht), als hij die dag rijdt. Anders, op een werkdag met thuis- en werkstation
  /// (keuze 5, 8 nov), de trein van thuis naar je werk rond je eerste afspraak of je gewone vertrektijd. Zonder NS, zonder
  /// relay of als NS niet antwoordt: geen regel.
  static func trein(dag: Date, afspraken: [Dagstart.Afspraak], na: Date) async -> Dagstart.Trein? {
    if ConnectorDienst.ns.aan, let g = TreinWacht.gevolgd, Calendar.current.isDate(g.rit.van, inSameDayAs: dag) {
      return Dagstart.Trein(vertrek: g.rit.van, naar: g.rit.naarStation, spoor: g.laatst.spoor, vertraging: g.laatst.vertraging)
    }
    // Geen thuis- en werkstation meer (9 nov: "geen thuis station of werk station"): alleen de trein die je volgt.
    return nil
  }

  /// De trein van je thuisstation naar je werkstation die bij die dag past (Dagstart.treinPlan, kiesRit). Alleen de twee
  /// stationscodes en een tijd gaan via de relay naar NS. Hooguit 8 seconden: op de achtergrond heeft iOS weinig tijd.
  static func naarWerk(dag: Date, afspraken: [Dagstart.Afspraak], na: Date) async -> Dagstart.Trein? {
    guard ConnectorDienst.ns.aan, NS.klaar, let thuis = NS.thuis, let werk = NS.werk, thuis.code != werk.code else { return nil }
    let g = NS.gewoonVertrek
    guard let plan = Dagstart.treinPlan(dag: dag, afspraken: afspraken, gewoonUur: g.uur, gewoonMinuut: g.minuut) else { return nil }
    let r = await TreinHerinnering.binnen(8) { try? await NS.ritten(van: thuis.code, naar: werk.code, om: plan.vanaf, alle: true, plek: TreinKaart.plek) }
    guard let ritten = r?.ritten, let rit = Dagstart.kiesRit(ritten, plan, na: na) else { print("[Dagstart] geen trein naar je werk"); return nil }
    return Dagstart.Trein(vertrek: rit.van, naar: werk.naam, spoor: rit.spoor, vertraging: rit.vertraging, van: thuis.naam, aan: rit.aan, voor: plan.afspraak)
  }

  /// Het weer van die dag waar je bent (Apple Weer). Nil zonder plek, zonder Weer-koppeling of als Apple niet antwoordt.
  static func dagWeer(dag: Date, nu: Date) async -> Dagstart.DagWeer? {
#if DEBUG
    if Proef.args.contains("-weerNep") { return ProactiefProef.weerNep(nu) }
#endif
    guard KoppelSchakel.aan("weer"), let plek = Proactief.plek() else { return nil }
    // Hooguit 8 seconden: op de achtergrond heeft iOS maar ~30 s, en zonder weer gaat de melding ook.
    Verstuurd.noteer(.ophalen)   // Kaarten of Weer van Apple (App/Verstuurd.swift)
    let dagen = await TreinHerinnering.binnen(8) { try? await WeatherService.shared.weather(for: plek, including: .daily) }
    guard let dagen, let d = dagen.forecast.first(where: { Calendar.current.isDate($0.date, inSameDayAs: dag) }) else { print("[Dagstart] geen weer van Apple"); return nil }
    return Dagstart.DagWeer(laag: d.lowTemperature.converted(to: .celsius).value, hoog: d.highTemperature.converted(to: .celsius).value,
                            regen: d.precipitationChance, soort: Weer.soort(d.condition), opgehaald: nu)
  }

  /// Voor de chat na een tik op de melding: hetzelfde overzicht, nu opgehaald, met de afspraken als kaarten.
  static func overzicht(nu: Date = Date()) async -> (tekst: String, kaarten: [AfspraakKaartGegevens]) {
    let (afspraken, vluchten, kaarten) = await dagGegevens(dag: nu)
    let eind = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: nu))!
    let i = Dagstart.inhoud(om: nu, afspraken: afspraken, herinneringen: await Proactief.herinneringen(tot: eind), weer: await dagWeer(dag: nu, nu: nu), trein: await trein(dag: nu, afspraken: afspraken, na: nu), vluchten: vluchten)
    return (i?.tekst ?? L("Vandaag staat er niets in je agenda en zijn er geen herinneringen.", "Nothing in your calendar today and no reminders.", "Heute steht nichts in deinem Kalender und es gibt keine Erinnerungen."), kaarten)
  }

  /// Aanzetten in Instellingen: dan vraagt Melo om meldingen, agenda en herinneringen (de app is dan open).
  static func zetAan() async {
    _ = await Meldingen.vraagToestemming()
    let w = EKEventStore()
    if EKEventStore.authorizationStatus(for: .event) == .notDetermined, await Voorvraag.mag(.agenda) { _ = try? await w.requestFullAccessToEvents() }
    if EKEventStore.authorizationStatus(for: .reminder) == .notDetermined, await Voorvraag.mag(.herinneringen) { _ = try? await w.requestFullAccessToReminders() }
    // 2 dec ("niet de heeltijd voor alles permissie vragen"): locatie niet meer hier, met drie andere vragen tegelijk; die komt
    // pas bij een tik op de weer- of treinkaart. onthoudPlek kijkt zelf of er al toegang is en vraagt niets.
    await Proactief.onthoudPlek()
    await kijk(nu: Date())
    TakenLijst.gedeeld.plan()
  }
}

// MARK: regen

@MainActor final class RegenWacht {
  static let gedeeld = RegenWacht()
  static let gemeldSleutel = "regen.gemeld"
  private var laatsteRonde = Date.distantPast

  var gemeld: Set<String> {
    get { Set(UserDefaults.standard.stringArray(forKey: Self.gemeldSleutel) ?? []) }
    set { UserDefaults.standard.set(Array(newValue.sorted().suffix(12)), forKey: Self.gemeldSleutel) }
  }

  /// Overdag elk halfuur kijken (iOS beslist of het lukt); 's nachts pas weer om 7:00.
  static func volgende(nu: Date) -> Date {
    if Regenmelding.dagdeel(nu) != nil { return nu.addingTimeInterval(30 * 60) }
    let k = Calendar.current
    let zeven = k.date(bySettingHour: 7, minute: 0, second: 0, of: nu)!
    return zeven > nu ? zeven : k.date(byAdding: .day, value: 1, to: zeven)!
  }

  func kijk(nu: Date, proef: Bool = false) async {
    if Droog.aan { return }   // proef (-droog, 14 nov): geen meldingen
    guard ProactiefInstelling.regenAan, KoppelSchakel.aan("weer"), let deel = Regenmelding.dagdeel(nu) else { return }
    guard proef || nu.timeIntervalSince(laatsteRonde) >= 15 * 60 else { return }
    guard !gemeld.contains(Dagstart.sleutel(nu) + "-" + deel.rawValue) else { return }
    laatsteRonde = nu
    let ev = Proactief.afspraken(van: nu.addingTimeInterval(-5 * 60), tot: nu.addingTimeInterval(2 * 3600)).filter { !$0.isAllDay }
    let afspraken = ev.compactMap { e in e.startDate.map { Regenmelding.Afspraak(titel: e.title ?? "", begin: $0, plek: e.location ?? "") } }
    // Het weer waar je afspraak is, anders waar je bent.
    var plek: CLLocation?
    if let a = afspraken.filter(Regenmelding.buiten).min(by: { $0.begin < $1.begin }) { plek = await Proactief.plek(van: a.plek) }
    if plek == nil { plek = Proactief.plek() }
    guard let plek else { print("[Regen] geen plek"); return }
    let minuten: [Regenmelding.Minuut]?, uren: [Regenmelding.Uur]
#if DEBUG
    if proef {
      minuten = (0..<60).map { Regenmelding.Minuut(tijd: nu.addingTimeInterval(Double($0) * 60), mmPerUur: $0 >= 20 ? 1.4 : 0, kans: $0 >= 20 ? 0.8 : 0.05) }
      // Nat tot drie uur van nu, daarna droog: de melding zegt dan ook hoe lang.
      uren = (0..<6).map { Regenmelding.Uur(tijd: nu.addingTimeInterval(Double($0) * 3600), regen: $0 < 3 ? 0.8 : 0.1) }
    } else {
      guard let w = await TreinHerinnering.binnen(8, { try? await WeatherService.shared.weather(for: plek, including: .minute, .hourly) }) else { print("[Regen] Apple Weer gaf geen antwoord"); return }
      minuten = w.0?.forecast.map { Regenmelding.Minuut(tijd: $0.date, mmPerUur: $0.precipitationIntensity.converted(to: .metersPerSecond).value * 3_600_000, kans: $0.precipitationChance) }
      uren = w.1.forecast.map { Regenmelding.Uur(tijd: $0.date, regen: $0.precipitationChance) }
    }
#else
    guard let w = await TreinHerinnering.binnen(8, { try? await WeatherService.shared.weather(for: plek, including: .minute, .hourly) }) else { return }
    minuten = w.0?.forecast.map { Regenmelding.Minuut(tijd: $0.date, mmPerUur: $0.precipitationIntensity.converted(to: .metersPerSecond).value * 3_600_000, kans: $0.precipitationChance) }
    uren = w.1.forecast.map { Regenmelding.Uur(tijd: $0.date, regen: $0.precipitationChance) }
#endif
    let begin = Regenmelding.begin(nu: nu, minuten: minuten, uren: uren)
    // Hoe lang het regent (17 nov): per minuut waar Apple dat heeft, daarna per uur.
    let eind = begin.flatMap { RegenTijd.eind(na: $0, minuten: minuten ?? [], uren: uren) }
    var b = Regenmelding.beslis(nu: nu, begin: begin, eind: eind, afspraken: afspraken, gemeld: gemeld, opgehaald: nu)
#if DEBUG
    // De proef draait ook buiten de spits en zonder afspraak.
    if proef, b == nil, let begin { b = Regenmelding.Besluit(sleutel: Dagstart.sleutel(nu) + "-" + deel.rawValue, tekst: L("Rond \(Dagstart.hhmm(begin)) gaat het regenen waar je bent\(RegenTijd.totZin(begin: begin, eind: eind)). Weer van \(Dagstart.hhmm(nu)).", "Rain starts around \(Dagstart.hhmm(begin)) where you are\(RegenTijd.totZin(begin: begin, eind: eind)). Weather from \(Dagstart.hhmm(nu)).", "Gegen \(Dagstart.hhmm(begin)) fängt es an zu regnen, wo du bist\(RegenTijd.totZin(begin: begin, eind: eind)). Wetter von \(Dagstart.hhmm(nu)).")) }
#endif
    guard let b else { return }
    var g = gemeld; g.insert(b.sleutel); gemeld = g
    let c = UNMutableNotificationContent()
    c.title = L("Regen", "Rain", "Regen")
    c.body = b.tekst
    c.sound = .default
    c.threadIdentifier = "melo-regen"
    try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "regen-" + b.sleutel, content: c, trigger: nil))
    print("[Regen] melding: \(b.tekst)")
  }

  /// Aanzetten in Instellingen: meldingen en locatie (bij gebruik) vragen; agenda alleen als je die al gaf.
  static func zetAan() async {
    _ = await Meldingen.vraagToestemming()
    if CLLocationManager().authorizationStatus == .notDetermined { _ = await Koppelingen.hier() }
    await Proactief.onthoudPlek()
    TakenLijst.gedeeld.plan()
  }
}

#if DEBUG
/// Alleen in de simulator en vanuit Xcode (startargumenten in Chat.swift); niet in een release-build (App Store 2.5.19).
/// -proactiefAan zet dagstart en regen aan zonder het scherm Instellingen. -herinneringVul zet twee herinneringen voor vandaag.
/// -weerNep geeft de dagstart nagebootst weer (WeatherKit werkt in de simulator niet altijd). -dagstartProef stuurt de melding
/// nu; -dagstartTik tikt er daarna op. -regenProef: regen over 20 minuten (nagebootst), melding nu. -vluchtVolg "KL1234":
/// volgen zonder tik, met -vluchtNep en -vluchtRondes n daarna n rondes kijken (elke ronde een stap verder).
@MainActor enum ProactiefProef {
  static func start() async {
    if Droog.aan { return }
    if Proef.args.contains("-proactiefAan") {
      UserDefaults.standard.set(true, forKey: ProactiefInstelling.dagstart)
      UserDefaults.standard.set(true, forKey: ProactiefInstelling.regen)
    }
    if Proef.args.contains("-herinneringVul") { await vulHerinneringen() }
    if Proef.args.contains("-vluchtInAgenda") { await vluchtInAgenda() }
    if Proef.args.contains("-dagstartProef") {
      try? await Task.sleep(for: .seconds(4))
      _ = await Meldingen.vraagToestemming()
      let nu = Date()
      guard let i = await DagstartMelding.inhoud(dag: nu, om: nu, nu: nu) else { print("[Proef] dagstart: niets te melden"); return }
      let c = UNMutableNotificationContent()
      c.title = i.titel; c.body = i.tekst; c.sound = .default; c.threadIdentifier = DagstartMelding.draad
      c.userInfo = ["dagstart": Dagstart.sleutel(nu)]
      try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: DagstartMelding.id(nu), content: c, trigger: nil))
      print("[Proef] dagstart-melding:\n\(i.tekst)\n[Proef] dagstart klaar")
      if Proef.args.contains("-dagstartTik") { try? await Task.sleep(for: .seconds(5)); DagstartOpener.gedeeld.open = true }
    }
    if Proef.args.contains("-regenProef") {
      try? await Task.sleep(for: .seconds(4))
      _ = await Meldingen.vraagToestemming()
      // Zonder plek in de simulator: Amsterdam (de proef bootst het weer toch na).
      if Proactief.plek() == nil { Opslag.schrijf([Proactief.Plek(lat: 52.37, lon: 4.9, tijd: Date())], naar: Proactief.plekBestand, bescherming: Opslag.achtergrond) }
      await RegenWacht.gedeeld.kijk(nu: Date(), proef: true)
      print("[Proef] regen klaar")
    }
    if let v = Proef.waarde("-vluchtVolg"), let n = Vlucht.herken(v) {
      VluchtVolgen.gedeeld.wisAlles()   // schoon beginnen: geen vlucht van een vorige proef
      try? await Task.sleep(for: .seconds(3))
      VluchtDienst.nepStap = 0
      _ = await Meldingen.vraagToestemming()
      let u = await VluchtDienst.haal(n, datum: Vlucht.datum(Date()), agenda: nil)
      VluchtVolgen.gedeeld.volg(u.stand)
      print("[Proef] volgt \(n.naam): \(Vlucht.naam(u.stand.fase)) \(u.noot ?? "")")
      let rondes = Int(Proef.waarde("-vluchtRondes") ?? "0") ?? 0
      for r in 0..<rondes {
        try? await Task.sleep(for: .seconds(3))
        await VluchtVolgen.gedeeld.kijk(nu: Date(), altijd: true)
        print("[Proef] vluchtronde \(r + 1): \(VluchtVolgen.gedeeld.lijst.first.map { Vlucht.naam($0.stand.fase) + " gemeld=" + $0.gemeld.joined(separator: ",") } ?? "gestopt")")
      }
      print("[Proef] vlucht klaar")
    }
  }

  static func weerNep(_ nu: Date) -> Dagstart.DagWeer {
    Dagstart.DagWeer(laag: 6.4, hoog: 11.2, regen: 0.7, soort: L("buien", "showers", "Schauer"), opgehaald: nu.addingTimeInterval(-18 * 60))
  }

  /// Een vlucht morgen om 10:05 in de agenda, zoals KLM hem erin zet ("is mijn vlucht van morgen op tijd?").
  static func vluchtInAgenda() async {
    if Droog.aan { return }
    let w = EKEventStore()
    guard await Voorvraag.mag(.agenda), (try? await w.requestFullAccessToEvents()) == true else { return }
    let k = Calendar.current, morgen = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: Date()))!
    for e in (Droog.nep ? [] : w.events(matching: w.predicateForEvents(withStart: morgen, end: morgen.addingTimeInterval(86400), calendars: nil))) where e.notes == "melo-proef-vlucht" { try? w.remove(e, span: .thisEvent, commit: false) }
    let e = EKEvent(eventStore: w)
    e.title = "Flight KL 1234 Amsterdam - Barcelona"; e.location = "AMS → BCN"; e.notes = "melo-proef-vlucht"
    e.startDate = k.date(bySettingHour: 10, minute: 5, second: 0, of: morgen)!; e.endDate = k.date(bySettingHour: 12, minute: 20, second: 0, of: morgen)!
    e.calendar = w.defaultCalendarForNewEvents
    try? w.save(e, span: .thisEvent, commit: true)
    print("[Proef] vlucht in agenda")
  }

  static func vulHerinneringen() async {
    if Droog.aan { return }
    let w = EKEventStore()
    guard await Voorvraag.mag(.herinneringen), (try? await w.requestFullAccessToReminders()) == true, let lijst = w.defaultCalendarForNewReminders() else { print("[Proef] geen toegang tot herinneringen"); return }
    let oud: [String] = await withCheckedContinuation { c in w.fetchReminders(matching: w.predicateForReminders(in: nil)) { r in c.resume(returning: (r ?? []).filter { $0.notes == "melo-proef" }.map(\.calendarItemIdentifier)) } }
    for id in oud { if let r = (Droog.nep ? nil : w.calendarItem(withIdentifier: id)) as? EKReminder { try? w.remove(r, commit: false) } }
    for t in [L("Vuilnis buiten zetten", "Put the bins out", "Müll rausstellen"), L("Bel de huisarts", "Call the GP", "Hausarzt anrufen")] {
      let r = EKReminder(eventStore: w); r.title = t; r.notes = "melo-proef"; r.calendar = lijst
      r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: Date())!)
      try? w.save(r, commit: false)
    }
    try? w.commit()
    print("[Proef] herinneringen gevuld")
  }
}
#endif
