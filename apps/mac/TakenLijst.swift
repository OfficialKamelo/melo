// De taken op deze Mac en wie ze uitvoert (Melo-taken, Melo Plus; Taken.swift heeft de stappen zelf). Zoals
// App/TakenLijst.swift van Melo voor iPhone, met drie Mac-verschillen:
// - Opslag: taken.kamelo naast Over jou (Kluis.map), versleuteld met dezelfde sleutel (AES-GCM) en alleen voor jou (600).
//   Zonder sleutel bewaart Melo niets en blijven de taken alleen in het geheugen.
// - Op tijd: de Mac kent geen BGAppRefreshTask. Zolang Melo loopt kijkt een wekker elke minuut of er iets klaarstaat (ook na
//   de slaapstand); met taken blijft Melo in de menubalk als je het venster sluit (MeloApp). Liep Melo niet, dan komt 15
//   minuten later de terugvalmelding "Klik en Melo doet het nu", en "Doe mijn taken" kan in een automatisering (Opdrachten).
// - Uitvoeren, "Wat Melo deed", meldingen met Zet erin / Niet doen en het nakijken zijn gelijk aan de iPhone.
// Proef (alleen DEBUG, App Store 2.5.19): -plus, -proefAgenda (eigen kalender "Melo proef", nooit je eigen agenda),
// -agendaVul, -taakProef "doel", -taakAutoJa, -taakNu, -toonTaken, -takenWis, -proefAgendaWeg, -intentProef (proef-taken.sh).
import Foundation
import SwiftUI
import AppKit
import CryptoKit
import UserNotifications
import EventKit

@MainActor final class TakenLijst: ObservableObject {
  static let gedeeld = TakenLijst()

  enum Bron { case app, achtergrond, opdracht, melding }

  @Published private(set) var taken: [Taak] = []
  /// Een taak uit de chat die op "Start" wacht (TaakKaart), met het gesprek waar hij bij hoort.
  @Published var concept: Taak?
  var conceptChat: UUID?
  /// Melding aangeklikt: de pagina Taken open, met deze taak.
  @Published var toon: UUID?

  /// taken.kamelo (Geheugen.swift, KluisLijst): kon hij niet open, dan schrijft Melo er niet overheen.
  private var opslag = KluisLijst<Taak>(naam: "taken.kamelo")
  private var bestand: URL { opslag.bestand }
  private var wekker: Task<Void, Never>?

  private init() {
#if DEBUG
    if CommandLine.arguments.contains("-takenWis") { try? FileManager.default.removeItem(at: bestand) }
#endif
    laad()
    // Vergeet alles (Geheugen.vergeetAlles): taken.kamelo is dan al weg (Kluis.wis), ook wat hier nog in het geheugen staat.
    NotificationCenter.default.addObserver(forName: .meloVergeten, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated { self?.vergeet() }
    }
  }

  /// Alle taken weg, met hun meldingen. Bewaart niets (het bestand is al gewist).
  func vergeet() {
    for t in taken { Meldingen.haalWeg(t.id) }
    taken = []; concept = nil; conceptChat = nil; toon = nil
    opslag.wis()
    plan()
  }

  func laad() {
    if let t = opslag.lees() { taken = t }
  }

  @discardableResult private func bewaar() -> Bool { opslag.schrijf(taken) }

  func taak(_ id: UUID) -> Taak? { taken.first { $0.id == id } }

  private func werk(_ id: UUID, _ f: (inout Taak) -> Void) {
    guard let i = taken.firstIndex(where: { $0.id == id }) else { return }
    f(&taken[i])
    bewaar()
  }

  private func log(_ id: UUID, _ s: Logregel.Soort, _ tekst: String) {
    werk(id) { $0.log.append(Logregel(soort: s, tekst: tekst)); if $0.log.count > 60 { $0.log.removeFirst($0.log.count - 60) } }
  }

  /// Bij het starten van Melo: wat klaarstaat nu doen (een taak waarvan het moment voorbij is), dan de wekker zetten.
  func start() {
    // 2 dec: taken bij het opstarten lopen "op de achtergrond": ze lezen je agenda alleen als je al toegang gaf (Taken.opAchtergrond).
    Task { await Taken.$opAchtergrond.withValue(true) { await doeWatKlaarStaat(bron: .app) } }
  }

  // MARK: aanmaken en wissen

  /// Na "Start" op de kaart. Eenmalig: meteen doen. Anders: op tijd, met de wekker en een terugvalmelding.
#if DEBUG
  /// -draadProef (30 nov): een taak alleen in het geheugen, nooit bewaard en zonder meldingen, om de draadregel te tekenen.
  func proefTaak(_ t: Taak) { taken.insert(t, at: 0) }
#endif

  func voegToe(_ t: Taak) async {
    var t = t
    t.log = [Logregel(soort: .gedaan, tekst: L("Taak aangenomen", "Task accepted", "Aufgabe angenommen") + ": “" + t.doel + "”")]
    taken.insert(t, at: 0)
    bewaar()
    _ = await Meldingen.vraagToestemming()
    if t.herhaling == .eenmalig { await doe(t.id, bron: .app) } else { plan() }
  }

  /// Delete data (GegevensWissen.swift): alle taken weg, ook uit het geheugen, en het bestand. Meldingen haalt GegevensWissen weg.
  func wisAlles() {
    wekker?.cancel(); wekker = nil
    taken = []; concept = nil; conceptChat = nil; toon = nil
    try? FileManager.default.removeItem(at: bestand)
  }

  func wis(_ id: UUID) {
    taken.removeAll { $0.id == id }
    bewaar()
    Meldingen.haalWeg(id)
    plan()
  }

  // MARK: uitvoeren

  /// Alle taken waarvan het moment voorbij is (of binnen 10 minuten komt: een automatisering om 7:30 die net te vroeg is).
  @discardableResult func doeWatKlaarStaat(bron: Bron) async -> Int {
    laad()
    let grens = Date().addingTimeInterval(10 * 60)
    let klaar = taken.filter { ($0.volgende.map { $0 <= grens } ?? false) && $0.stand != .bezig && $0.stand != .wachtOpJou }
    for t in klaar { await doe(t.id, bron: bron) }
    plan()
    return klaar.count
  }

  /// Eén keer de stappen van een taak. Elke stap komt in het logboek; aan het eind een melding met de uitkomst.
  func doe(_ id: UUID, bron: Bron) async {
    guard let t = taak(id), t.stand != .bezig else { return }
    werk(id) { $0.stand = .bezig }
    if bron != .app { log(id, .gedaan, Self.waar(bron)) }
    Meldingen.haalWeg(id)
    switch t.soort {
    case .overzicht, .terugblik:
      do {
        let dagen = t.soort == .overzicht ? try await Taken.lees(vanaf: 0, dagen: 1) : try await Taken.lees(vanaf: t.vanaf, dagen: t.dagen)
        let n = dagen.reduce(0) { $0 + $1.afspraken.count }
        log(id, .gedaan, L("Agenda gelezen: \(n) \(n == 1 ? "afspraak" : "afspraken")", "Read calendar: \(n) \(n == 1 ? "event" : "events")", "Kalender gelesen: \(n) \(n == 1 ? "Termin" : "Termine")"))
        let (tekst, eigen) = await Taken.vat(dagen, soort: t.soort)
        log(id, .nagekeken, eigen
            ? L("De samenvatting van het model noemde iets wat niet in je agenda staat. Melo schreef hem zelf.", "The model’s summary mentioned something that isn’t in your calendar. Melo wrote it himself.", "Die Zusammenfassung des Modells nannte etwas, das nicht in deinem Kalender steht. Melo hat sie selbst geschrieben.")
            : L("Samenvatting nagekeken tegen je agenda", "Summary checked against your calendar", "Zusammenfassung mit deinem Kalender abgeglichen"))
        klaar(id, uitkomst: tekst)
      } catch {
        mislukt(id, Self.geenAgenda)
      }
    case .inplannen:
      do {
        let dagen = try await Taken.lees(vanaf: t.vanaf, dagen: t.dagen)
        let vrij = dagen.reduce(0) { $0 + $1.vrij.count }
        log(id, .gedaan, L("Vrije tijd gezocht: \(vrij) vrije stukken in \(dagen.count) dagen", "Looked for free time: \(vrij) free slots in \(dagen.count) days", "Freie Zeit gesucht: \(vrij) freie Abschnitte in \(dagen.count) Tagen"))
        // Met een schema (Push, Pull, Legs) om de beurt die namen, anders de activiteit (zoals op de iPhone).
        let namen = (t.schema ?? []).filter { !$0.isEmpty }
        let momenten = Taken.kies(aantal: t.aantal, minuten: t.minuten, uit: dagen).enumerated()
          .map { i, d in Moment(titel: namen.isEmpty ? t.activiteit : namen[i % namen.count], begin: d, minuten: t.minuten) }
        guard !momenten.isEmpty else {
          mislukt(id, L("Geen vrije tijd gevonden van \(t.minuten) minuten.", "No free time of \(t.minuten) minutes found.", "Keine freie Zeit von \(t.minuten) Minuten gefunden."))
          return
        }
        if momenten.count < t.aantal {
          log(id, .gedaan, L("Maar \(momenten.count) van de \(t.aantal) gevonden", "Only found \(momenten.count) of \(t.aantal)", "Nur \(momenten.count) von \(t.aantal) gefunden"))
        }
        werk(id) { $0.voorstel = momenten; $0.stand = .wachtOpJou }
        // Buiten de app (achtergrond, Opdrachten, een melding): meteen erin, met Terugdraaien in de melding (11 nov:
        // "dit moet sws gebeuren eigenlijk... behalve als je in de app werkt"). In de app: de kaart met Zet erin.
        if bron != .app { await antwoord(id, ja: true, meteen: true); return }
        log(id, .wacht, L("Wacht op jou: \(momenten.count) \(momenten.count == 1 ? "moment" : "momenten") klaargezet", "Waiting for you: \(momenten.count) \(momenten.count == 1 ? "slot" : "slots") ready", "Wartet auf dich: \(momenten.count) \(momenten.count == 1 ? "Termin" : "Termine") vorbereitet"))
        await Meldingen.stuurVoorstel(taak(id)!)
      } catch {
        mislukt(id, Self.geenAgenda)
      }
    case .vraag:
      let a = await Taken.beantwoord(t.vraag)
      log(id, .gedaan, L("Vraag beantwoord", "Question answered", "Frage beantwortet"))
      klaar(id, uitkomst: a)
    }
  }

  private static var geenAgenda: String { L("Melo mag je agenda niet lezen. Zet het aan in Systeeminstellingen › Privacy en beveiliging › Agenda’s.",
                                    "Melo isn’t allowed to read your calendar. Turn it on in System Settings › Privacy & Security › Calendars.",
                                    "Melo darf deinen Kalender nicht lesen. Schalte es in Systemeinstellungen › Datenschutz & Sicherheit › Kalender ein.") }

  /// Jouw klik op "Zet erin" of "Niet doen" (kaart, pagina of melding). Daarna kijkt Melo in Agenda na of het er echt staat.
  func antwoord(_ id: UUID, ja: Bool, meteen: Bool = false) async {
    guard let t = taak(id), t.stand == .wachtOpJou, !t.voorstel.isEmpty else { return }
    guard ja else {
      log(id, .gedaan, L("Je zei: niet doen", "You said: don’t", "Du hast gesagt: lieber nicht"))
      werk(id) { $0.voorstel = []; $0.stand = .klaar; $0.volgende = Taken.volgende($0, na: Date()) }
      Meldingen.haalWeg(id)
      plan()
      return
    }
    log(id, .gedaan, meteen ? L("Buiten de app: meteen erin gezet", "Outside the app: added right away", "Außerhalb der App: sofort eingetragen")
                            : L("Je zei: zet erin", "You said: add it", "Du hast gesagt: eintragen"))
    werk(id) { $0.stand = .bezig }
    Meldingen.haalWeg(id)
    do {
      let gezet = try await Taken.zetErin(t.voorstel)
      if meteen { terugVoor[id] = Meteen.bewaar(Meteen.Terug(afspraken: gezet.compactMap(\.afspraak))) }
      log(id, .gedaan, L("\(gezet.count) in Agenda gezet", "Added \(gezet.count) to Calendar", "\(gezet.count) in den Kalender eingetragen"))
      let staan = await Taken.kijkNa(gezet)
      werk(id) { $0.voorstel = gezet }
      if staan == gezet.count {
        log(id, .nagekeken, L("Nagekeken: alle \(staan) staan in Agenda", "Checked: all \(staan) are in Calendar", "Geprüft: alle \(staan) stehen im Kalender"))
        let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.dateFormat = "EEEE HH:mm"
        let wanneer = gezet.map { f.string(from: $0.begin) }.joined(separator: ", ")
        klaar(id, uitkomst: L("\(t.activiteit) staat erin: \(wanneer).", "\(t.activiteit) is in: \(wanneer).", "\(t.activiteit) ist eingetragen: \(wanneer)."), voorstelWeg: false)
      } else {
        mislukt(id, L("Nagekeken: \(staan) van de \(gezet.count) staan in Agenda. Kijk even zelf.", "Checked: \(staan) of \(gezet.count) are in Calendar. Have a look yourself.", "Geprüft: \(staan) von \(gezet.count) stehen im Kalender. Schau bitte selbst nach."))
      }
    } catch {
      mislukt(id, L("Melo mag niet in je agenda. Zet het aan in Systeeminstellingen › Privacy en beveiliging › Agenda’s.", "Melo isn’t allowed into your calendar. Turn it on in System Settings › Privacy & Security › Calendars.", "Melo darf nicht in deinen Kalender. Schalte es in Systemeinstellungen › Datenschutz & Sicherheit › Kalender ein."))
    }
  }

  private func klaar(_ id: UUID, uitkomst: String, voorstelWeg: Bool = true) {
    werk(id) {
      $0.uitkomst = uitkomst; $0.stand = .klaar; $0.volgende = Taken.volgende($0, na: Date())
      if voorstelWeg { $0.voorstel = [] }
    }
    let terug = terugVoor.removeValue(forKey: id)
    if let t = taak(id) { Task { await Meldingen.stuurUitkomst(t, terug: terug); await Self.verslag(t) } }
    plan()
  }
  /// Meteen erin gezet (buiten de app): de id om terug te draaien, tot de melding met de uitkomst weg is.
  private var terugVoor: [UUID: String] = [:]

  /// Remote control aan: de uitkomst ook als verslag in WhatsApp.
  private static func verslag(_ t: Taak) async {
#if MELO_WHATSAPP
    let wat = t.stand == .mislukt ? L("⚠️ Taak lukte niet", "⚠️ Task failed", "⚠️ Aufgabe hat nicht geklappt") : L("✅ Taak klaar", "✅ Task done", "✅ Aufgabe erledigt")
    await RemoteControl.gedeeld.verslag("\(wat): \(t.titel)\n\(String((t.uitkomst ?? "").prefix(600)))")
#endif
  }

  private func mislukt(_ id: UUID, _ tekst: String) {
    terugVoor[id] = nil
    log(id, .mislukt, tekst)
    werk(id) { $0.uitkomst = tekst; $0.stand = .mislukt; $0.volgende = Taken.volgende($0, na: Date()) }
    if let t = taak(id) { Task { await Meldingen.stuurUitkomst(t); await Self.verslag(t) } }
    plan()
  }

  private static func waar(_ b: Bron) -> String {
    switch b {
    case .app: L("Gestart in de app", "Started in the app", "In der App gestartet")
    case .achtergrond: L("Op tijd gestart, Melo liep op de achtergrond", "Started on time, Melo was running in the background", "Pünktlich gestartet, Melo lief im Hintergrund")
    case .opdracht: L("Gestart via Siri of Opdrachten", "Started from Siri or Shortcuts", "Über Siri oder Kurzbefehle gestartet")
    case .melding: L("Gestart vanuit een melding", "Started from a notification", "Aus einer Mitteilung gestartet")
    }
  }

  // MARK: op tijd

  /// Melo blijft in de menubalk (en loopt door als het venster dicht gaat) zolang er taken zijn.
  var inMenubalk: Bool {
#if MELO_WHATSAPP
    // Ook als Melo voor je oplet (Voorstellen): anders stopt het kijken zodra je het venster sluit.
    if Voorstellen.gedeeld.aan { return true }
#endif
    return !taken.isEmpty
  }

  /// Het eerstvolgende moment van een taak die kan draaien.
  var komend: Date? { taken.filter { $0.stand != .bezig && $0.stand != .wachtOpJou }.compactMap(\.volgende).min() }

  /// De wekker: zolang Melo loopt, op het moment van de eerstvolgende taak (en elke minuut opnieuw rekenen, zodat de slaapstand
  /// of een andere klok niets overslaat). Per taak een terugvalmelding 15 minuten later, voor als Melo dan niet liep.
  func plan() {
    wekker?.cancel()
    if let komend {
      wekker = Task { [weak self] in
        try? await Task.sleep(for: .seconds(min(max(komend.timeIntervalSinceNow, 1), 60)))
        guard !Task.isCancelled, let self else { return }
        if komend <= Date() { await self.doeWatKlaarStaat(bron: .achtergrond) } else { self.plan() }
      }
    }
    for t in taken { Meldingen.terugval(t) }
  }
}

/// Meldingen: de uitkomst, een voorstel met Zet erin / Niet doen, en de terugval als Melo op het moment niet liep.
enum Meldingen {
  static let voorstelSoort = "MELO_VOORSTEL"
  /// Elke andere melding: zonder voorvertoning (vergrendeld scherm, "Toon voorvertoning: Nooit") staat er alleen dit, niet
  /// wat de taak vond (Apple-richtlijnen: geen persoonlijke inhoud in een verborgen melding).
  static let gewoneSoort = "MELO_TAAK"
  static var verborgen: String { L("Een taak van Melo", "A task from Melo", "Eine Aufgabe von Melo") }
  static let ja = "ZET_ERIN", nee = "NIET_DOEN"
  /// "Melo let voor je op" (Voorstellen.swift): een voorstel met Ja / Niet doen.
  static let letopSoort = "MELO_LETOP", letopJa = "LETOP_JA", letopNee = "LETOP_NEE"
  /// Een botsing in je agenda: Ja (verzetten), Verwijder… (opent Melo met de vraag, Voorstellen.vraagEnVerwijder), Niet doen.
  static let letopBotsingSoort = "MELO_LETOP_BOTSING", letopVerwijder = "LETOP_VERWIJDER"
  /// Meteen gedaan (buiten de app, Plannen.swift): de melding zegt wat erin staat, met Terugdraaien.
  static let gedaanSoort = "MELO_GEDAAN", terugdraaien = "TERUGDRAAIEN"
  /// Netjes houden (18 nov): "Ik heb 20 mails naar ‘Archief’ gezet", stil, met één knop Zet terug.
  static let opgeruimdSoort = "MELO_OPGERUIMD", mailTerug = "MAIL_ZET_TERUG"

  static func registreer() {
    let zet = UNNotificationAction(identifier: ja, title: L("Zet erin", "Add", "Eintragen"), options: [])
    let niet = UNNotificationAction(identifier: nee, title: L("Niet doen", "Don’t", "Lieber nicht"), options: [.destructive])
    UNUserNotificationCenter.current().setNotificationCategories([
      UNNotificationCategory(identifier: voorstelSoort, actions: [zet, niet], intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: verborgen, options: []),
      UNNotificationCategory(identifier: gewoneSoort, actions: [], intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: verborgen, options: []),
      UNNotificationCategory(identifier: gedaanSoort, actions: [
        UNNotificationAction(identifier: terugdraaien, title: L("Terugdraaien", "Undo", "Rückgängig"), options: [.destructive]),
      ], intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: L("Melo heeft iets voor je gedaan", "Melo did something for you", "Melo hat etwas für dich erledigt"), options: []),
      UNNotificationCategory(identifier: opgeruimdSoort, actions: [
        UNNotificationAction(identifier: mailTerug, title: L("Zet terug", "Move back", "Zurücklegen"), options: []),
      ], intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: L("Melo heeft je inbox opgeruimd", "Melo tidied your inbox", "Melo hat deinen Posteingang aufgeräumt"), options: []),
      UNNotificationCategory(identifier: letopSoort, actions: [
        UNNotificationAction(identifier: letopJa, title: L("Ja", "Yes", "Ja"), options: []),
        UNNotificationAction(identifier: letopNee, title: L("Niet doen", "Don’t", "Lieber nicht"), options: [.destructive]),
      ], intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: L("Melo heeft een voorstel", "Melo has a suggestion", "Melo hat einen Vorschlag"), options: []),
      UNNotificationCategory(identifier: letopBotsingSoort, actions: [
        UNNotificationAction(identifier: letopJa, title: L("Ja", "Yes", "Ja"), options: []),
        // .foreground: Melo komt naar voren met de vraag; verwijderen gebeurt nooit zonder die tweede klik.
        UNNotificationAction(identifier: letopVerwijder, title: L("Verwijder…", "Delete…", "Löschen …"), options: [.foreground, .destructive]),
        UNNotificationAction(identifier: letopNee, title: L("Niet doen", "Don’t", "Lieber nicht"), options: [.destructive]),
      ], intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: L("Melo heeft een voorstel", "Melo has a suggestion", "Melo hat einen Vorschlag"), options: []),
    ])
  }

  static func vraagToestemming() async -> Bool {
    (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
  }

  private static func stuur(_ id: String, titel: String, tekst: String, taak: UUID, soort: String? = nil, wanneer: UNNotificationTrigger? = nil, terug: String? = nil) async {
    let c = UNMutableNotificationContent()
    c.title = titel
    c.body = String(tekst.prefix(240))
    c.sound = .default
    c.userInfo = ["taak": taak.uuidString]
    if let terug { c.userInfo["terug"] = terug }
    c.threadIdentifier = "melo-taken"
    c.categoryIdentifier = soort ?? gewoneSoort
    try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: wanneer))
  }

  static func stuurUitkomst(_ t: Taak, terug: String? = nil) async {
    await stuur("uitkomst-\(t.id)", titel: t.titel, tekst: t.uitkomst ?? "", taak: t.id, soort: terug == nil ? nil : gedaanSoort, terug: terug)
  }

  static func stuurVoorstel(_ t: Taak) async {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.dateFormat = "EEE d MMM HH:mm"
    let regels = t.voorstel.map { "\($0.titel) · " + f.string(from: $0.begin) }.joined(separator: "\n")
    await stuur("voorstel-\(t.id)", titel: L("Melo wil dit inplannen", "Melo wants to schedule this", "Melo möchte das einplanen"),
                tekst: regels, taak: t.id, soort: voorstelSoort)
  }

  /// 15 minuten na het moment: "Klik en Melo doet het". Weg zodra de taak gedraaid heeft (haalWeg in TakenLijst.doe).
  static func terugval(_ t: Taak) {
    let c = UNUserNotificationCenter.current()
    c.removePendingNotificationRequests(withIdentifiers: ["terugval-\(t.id)"])
    guard let v = t.volgende?.addingTimeInterval(15 * 60), v > Date() else { return }
    let d = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: v)
    Task {
      await stuur("terugval-\(t.id)", titel: t.titel, tekst: L("Klik en Melo doet het nu.", "Click and Melo does it now.", "Klick, und Melo erledigt es jetzt."),
                  taak: t.id, wanneer: UNCalendarNotificationTrigger(dateMatching: d, repeats: false))
    }
  }

  static func haalWeg(_ id: UUID) {
    let c = UNUserNotificationCenter.current()
    c.removePendingNotificationRequests(withIdentifiers: ["terugval-\(id)"])
    c.removeDeliveredNotifications(withIdentifiers: ["terugval-\(id)", "voorstel-\(id)"])
  }
}

/// Een klik op een melding of op Zet erin / Niet doen. Staat in de AppDelegate (MeloApp), zodat hij er is vóór de eerste melding,
/// ook als de melding Melo opstartte.
final class MeldingLuisteraar: NSObject, UNUserNotificationCenterDelegate {
  func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions {
    [.banner, .list, .sound]
  }

  func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
    // Terugdraaien op een melding van iets wat Melo meteen deed (Meteen, Plannen.swift): weghalen, en zeggen dat het weg is.
    if r.actionIdentifier == Meldingen.terugdraaien, let id = r.notification.request.content.userInfo["terug"] as? String {
      let n = await Meteen.draaiTerug(id)
      let inhoud = UNMutableNotificationContent()
      inhoud.title = "Melo"; inhoud.body = Meteen.teruggedraaid(n); inhoud.categoryIdentifier = Meldingen.gewoneSoort
      try? await c.add(UNNotificationRequest(identifier: "terug-\(id)", content: inhoud, trigger: nil))
      return
    }
#if MELO_WHATSAPP && MELO_DIRECT
    // Zet terug onder "Inbox opgeruimd" (Voorstellen.ruimOp, 18 nov): jouw klik, alleen die mails terug naar de inkomende post.
    if r.actionIdentifier == Meldingen.mailTerug, let id = r.notification.request.content.userInfo["mailTerug"] as? String {
      await Voorstellen.gedeeld.zetTerug(id)
      return
    }
#endif
#if MELO_WHATSAPP
    // "Melo let voor je op": Ja of Niet doen; een klik op de melding zelf opent Melo (de bel staat links onder).
    if let v = r.notification.request.content.userInfo["voorstel"] as? String {
      switch r.actionIdentifier {
      case Meldingen.letopJa: await Voorstellen.gedeeld.antwoordUitMelding(v, ja: true)
      case Meldingen.letopNee: await Voorstellen.gedeeld.antwoordUitMelding(v, ja: false)
      case Meldingen.letopVerwijder: await Voorstellen.gedeeld.vraagEnVerwijder(v, melding: true)
      default: if !ZonderVenster.aan { await MainActor.run { _ = NSApp.activate() } }
      }
      return
    }
#endif
    guard let s = r.notification.request.content.userInfo["taak"] as? String, let id = UUID(uuidString: s) else { return }
    let actie = r.actionIdentifier, terugval = r.notification.request.identifier.hasPrefix("terugval-")
    await TakenLijst.gedeeld.reageer(id, actie: actie, terugval: terugval)
  }
}

extension TakenLijst {
  func reageer(_ id: UUID, actie: String, terugval: Bool) async {
    switch actie {
    case Meldingen.ja: await antwoord(id, ja: true)
    case Meldingen.nee: await antwoord(id, ja: false)
    default:
      toon = id
      // Het venster kan dicht zijn (Melo in de menubalk): melo://taken opent het, op de pagina Taken.
      NSWorkspace.shared.open(URL(string: "melo://taken")!)
      if terugval { await doe(id, bron: .melding) }
    }
  }
}

#if DEBUG
/// Alleen vanuit Xcode of een Debug-build (startargumenten in MeloApp); niet in een release-build (App Store 2.5.19). Schrijft
/// alleen in de kalender "Melo proef", nooit in je eigen agenda.
@MainActor enum TakenProef {
  static var args: [String] { CommandLine.arguments }
  static func waarde(_ a: String) -> String? { args.firstIndex(of: a).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } }

  /// De kalender "Melo proef" (lokaal of iCloud, waar je nieuwe afspraken ook komen), met een nepweek: werk, een etentje, een
  /// verjaardag, de tandarts.
  static func vulAgenda() async {
    let w = EKEventStore()
    guard (try? await w.requestFullAccessToEvents()) == true else { log("[Proef] geen agendatoegang"); return }
    var kal = w.calendars(for: .event).first { $0.title == "Melo proef" }
    if kal == nil, let bron = w.defaultCalendarForNewEvents?.source {
      let n = EKCalendar(for: .event, eventStore: w); n.title = "Melo proef"; n.source = bron
      do { try w.saveCalendar(n, commit: true); kal = n } catch { log("[Proef] kalender maken lukte niet: \(error)"); return }
    }
    guard let kal else { return }
    let k = Calendar.current, vandaag = k.startOfDay(for: Date())
    for e in w.events(matching: w.predicateForEvents(withStart: vandaag.addingTimeInterval(-86400), end: k.date(byAdding: .day, value: 14, to: vandaag)!, calendars: [kal])) {
      try? w.remove(e, span: .thisEvent, commit: false)
    }
    func zet(_ dag: Int, _ van: Int, _ tot: Int, _ titel: String) {
      let d = k.date(byAdding: .day, value: dag, to: vandaag)!
      let e = EKEvent(eventStore: w)
      e.title = titel; e.calendar = kal
      e.startDate = k.date(bySettingHour: van / 100, minute: van % 100, second: 0, of: d)!
      e.endDate = k.date(bySettingHour: tot / 100, minute: tot % 100, second: 0, of: d)!
      try? w.save(e, span: .thisEvent, commit: false)
    }
    for d in 0..<7 where ![0, 6].contains((k.component(.weekday, from: k.date(byAdding: .day, value: d, to: vandaag)!) - 1)) { zet(d, 900, 1700, L("Werk", "Work", "Arbeit")) }
    zet(0, 1830, 1930, L("Etentje met Sam", "Dinner with Sam", "Essen mit Sam"))
    zet(1, 1730, 2200, L("Verjaardag Noor", "Noor’s birthday", "Geburtstag Noor"))
    zet(2, 1300, 1400, L("Tandarts", "Dentist", "Zahnarzt"))
    try? w.commit()
    log("[Proef] agenda gevuld (Melo proef)")
  }

#if MELO_WHATSAPP
  /// `-botsingProef`: Verwijder en Ja bij een botsing, echt in EventKit, alleen in de kalender "Melo proef" (botsingen kijkt
  /// dan nergens anders). Drie rondes: verwijderen, verzetten, en verwijderen van één keer uit een herhalende afspraak.
  /// Op stderr "[Proef] ✓/✗ …"; daarna gaat de proefkalender weg.
  static func botsingProef() async {
    let w = EKEventStore(), k = Calendar.current
    guard (try? await w.requestFullAccessToEvents()) == true else { log("[Proef] ✗ geen agendatoegang"); return }
    var kal = w.calendars(for: .event).first { $0.title == "Melo proef" }
    if kal == nil, let bron = w.defaultCalendarForNewEvents?.source {
      let n = EKCalendar(for: .event, eventStore: w); n.title = "Melo proef"; n.source = bron
      do { try w.saveCalendar(n, commit: true); kal = n } catch { log("[Proef] ✗ kalender maken: \(error)"); return }
    }
    guard let kal else { return }
    let morgen = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: Date()))!
    func tijd(_ hhmm: Int, _ dag: Date = morgen) -> Date { k.date(bySettingHour: hhmm / 100, minute: hhmm % 100, second: 0, of: dag)! }
    func leeg() { for e in w.events(matching: w.predicateForEvents(withStart: morgen.addingTimeInterval(-3 * 86400), end: morgen.addingTimeInterval(5 * 86400), calendars: [kal])) { try? w.remove(e, span: .futureEvents, commit: false) }; try? w.commit() }
    @discardableResult func zet(_ titel: String, _ van: Int, _ tot: Int, dag: Date = morgen, dagelijks: Bool = false) -> EKEvent {
      let e = EKEvent(eventStore: w); e.title = titel; e.calendar = kal; e.startDate = tijd(van, dag); e.endDate = tijd(tot, dag)
      if dagelijks { e.addRecurrenceRule(EKRecurrenceRule(recurrenceWith: .daily, interval: 1, end: EKRecurrenceEnd(occurrenceCount: 6))) }
      try? w.save(e, span: .thisEvent, commit: true); return e
    }
    func op(_ titel: String) -> [EKEvent] {
      w.reset()
      return w.events(matching: w.predicateForEvents(withStart: morgen.addingTimeInterval(-3 * 86400), end: morgen.addingTimeInterval(5 * 86400), calendars: [kal])).filter { $0.title == titel }
    }
    var goed = 0, fout = 0
    func zie(_ naam: String, _ ok: Bool, _ extra: String = "") { if ok { goed += 1; log("[Proef] ✓ \(naam)") } else { fout += 1; log("[Proef] ✗ \(naam) \(extra)") } }
    let vs = Voorstellen.gedeeld; var ids: [String] = []
    func voorstel() async -> Voorstel? {
      guard let v = await Voorstellen.botsingen(nu: Date(), kalender: kal.calendarIdentifier).first else { return nil }
      vs.proefVoegToe(v); ids.append(v.id); log("[Proef] voorstel: \(v.tekst)"); return v
    }

    // 1. Verwijder: de afspraak die Melo zou verzetten is weg, de andere staat er nog.
    leeg(); zet("Proef Stage", 900, 1730); zet("Proef botsing", 1400, 1500)
    if let v = await voorstel() {
      let q = vs.verwijderVraag(v.id); log("[Proef] vraag: \(q.kop) | \(q.tekst)")
      zie("vraag noemt de afspraak", q.kop.contains("Proef botsing"), q.kop)
      let uit = await vs.verwijder(v.id, toestemming: Poort.naTik(VoorstelPoort.verwijderHandeling(v))); log("[Proef] uitkomst: \(uit ?? "-")")
      zie("verwijderd uit de agenda", op("Proef botsing").isEmpty)
      zie("de andere afspraak blijft", op("Proef Stage").count == 1)
      zie("voorstel is dicht", vs.lijst.first { $0.id == v.id }?.open == false)
      zie("tweede keer verwijderen doet niets", await vs.verwijder(v.id, toestemming: Poort.naTik(VoorstelPoort.verwijderHandeling(v))) == nil)
    } else { zie("botsing gevonden (verwijder)", false) }

    // 2. Ja: verzetten naar het eind van Stage (17:30), ook nu het voorstel het id via calendarItemIdentifier bewaart.
    leeg(); zet("Proef Stage", 900, 1730); zet("Proef verzet", 1400, 1500)
    if let v = await voorstel() {
      let uit = await vs.reageer("melo:ja:\(v.id)", vanKnop: true); log("[Proef] uitkomst: \(uit ?? "-")")
      zie("Ja verzet naar 17:30", op("Proef verzet").first?.startDate == tijd(1730), "\(String(describing: op("Proef verzet").first?.startDate))")
    } else { zie("botsing gevonden (ja)", false) }

    // 3. Herhalende afspraak: alleen de keer van morgen gaat weg.
    leeg(); zet("Proef Stage", 900, 1730); zet("Proef herhaalt", 1400, 1500, dag: k.date(byAdding: .day, value: -1, to: morgen)!, dagelijks: true)
    let voor = op("Proef herhaalt").count
    if let v = await voorstel() {
      let q = vs.verwijderVraag(v.id); log("[Proef] vraag: \(q.kop) | \(q.tekst)")
      zie("vraag zegt: alleen deze keer", q.tekst.contains(L("Alleen deze keer", "Only this time")), q.tekst)
      await vs.verwijder(v.id, toestemming: Poort.naTik(VoorstelPoort.verwijderHandeling(v)))
      let na = op("Proef herhaalt")
      zie("één keer minder", na.count == voor - 1, "\(voor) → \(na.count)")
      zie("morgen weg, de rest blijft", !na.contains { k.isDate($0.startDate, inSameDayAs: morgen) } && na.contains { $0.startDate < morgen }, na.map { "\($0.startDate!)" }.joined(separator: ", "))
    } else { zie("botsing gevonden (herhaalt)", false) }

    vs.proefWeg(ids)
    try? w.removeCalendar(kal, commit: true)
    log("[Proef] botsing klaar: \(goed) goed, \(fout) fout")
  }

  /// `-botsingBeeld`: zoals op de schermafbeelding van de maker ("Stage" 09:00–17:30, "11/11 HUEHHH" om 14:00, morgen), in
  /// "Melo proef", als voorstel in de bel. Opruimen daarna: -proefAgendaWeg.
  static func botsingBeeld() async {
    let w = EKEventStore(), k = Calendar.current
    guard (try? await w.requestFullAccessToEvents()) == true else { log("[Proef] geen agendatoegang"); return }
    var kal = w.calendars(for: .event).first { $0.title == "Melo proef" }
    if kal == nil, let bron = w.defaultCalendarForNewEvents?.source {
      let n = EKCalendar(for: .event, eventStore: w); n.title = "Melo proef"; n.source = bron
      try? w.saveCalendar(n, commit: true); kal = n
    }
    guard let kal else { return }
    let morgen = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: Date()))!
    for (t, van, tot) in [("Stage", 900, 1730), ("11/11 HUEHHH", 1400, 1500)] {
      let e = EKEvent(eventStore: w); e.title = t; e.calendar = kal
      e.startDate = k.date(bySettingHour: van / 100, minute: van % 100, second: 0, of: morgen)!
      e.endDate = k.date(bySettingHour: tot / 100, minute: tot % 100, second: 0, of: morgen)!
      try? w.save(e, span: .thisEvent, commit: true)
    }
    if let v = await Voorstellen.botsingen(nu: Date(), kalender: kal.calendarIdentifier).first { Voorstellen.gedeeld.proefVoegToe(v); beeldID = v.id; log("[Proef] voorstel \(v.id)") }
    log("[Proef] botsing in de bel")
  }
#endif

  /// `-meteenProef` (met -proefAgenda en -dicteerProef, 11 nov): in "Melo proef" morgen Padel 22:00–23:00 en een week vakantie
  /// met tijden (niet "hele dag"), zodat de proef laat zien dat Padel wel botst en de vakantie niet. Opruimen: -proefAgendaWeg.
  static func meteenProef() async {
    let w = EKEventStore(), k = Calendar.current
    guard (try? await w.requestFullAccessToEvents()) == true else { log("[Proef] geen agendatoegang"); return }
    var kal = w.calendars(for: .event).first { $0.title == "Melo proef" }
    if kal == nil, let bron = w.defaultCalendarForNewEvents?.source {
      let n = EKCalendar(for: .event, eventStore: w); n.title = "Melo proef"; n.source = bron
      try? w.saveCalendar(n, commit: true); kal = n
    }
    guard let kal else { log("[Proef] geen kalender"); return }
    let morgen = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: Date()))!
    for (t, van, tot) in [("Padel", k.date(bySettingHour: 22, minute: 0, second: 0, of: morgen)!, k.date(bySettingHour: 23, minute: 0, second: 0, of: morgen)!),
                          ("Vakantie", k.date(byAdding: .day, value: -1, to: morgen)!, k.date(byAdding: .day, value: 6, to: morgen)!)] {
      let e = EKEvent(eventStore: w); e.title = t; e.calendar = kal; e.startDate = van; e.endDate = tot
      try? w.save(e, span: .thisEvent, commit: true)
    }
    log("[Proef] meteen: Padel en Vakantie in Melo proef")
  }
  /// Wat er morgen in "Melo proef" staat, voor de proef.
  static func proefMorgen() async -> [String] {
    let w = EKEventStore(), k = Calendar.current
    guard (try? await w.requestFullAccessToEvents()) == true, let kal = w.calendars(for: .event).first(where: { $0.title == "Melo proef" }) else { return [] }
    let morgen = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: Date()))!
    let f = DateFormatter(); f.dateFormat = "HH:mm"
    return w.events(matching: w.predicateForEvents(withStart: morgen, end: morgen.addingTimeInterval(86400), calendars: [kal]))
      .map { "\($0.title ?? "") \($0.isAllDay ? "hele dag" : f.string(from: $0.startDate))" }.sorted()
  }

  /// De kalender "Melo proef" weer weg, met alles erin.
  static func agendaWeg() async {
    let w = EKEventStore()
    guard (try? await w.requestFullAccessToEvents()) == true, let kal = w.calendars(for: .event).first(where: { $0.title == "Melo proef" }) else { return }
    try? w.removeCalendar(kal, commit: true)
    UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    log("[Proef] kalender Melo proef weg")
  }

  /// Naar stderr, ongebufferd: proef-taken.sh leest mee en maakt bij "[Proef] foto …" een plaatje van het venster.
  static func log(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }
  static func foto(_ naam: String) async {
    let c = UNUserNotificationCenter.current()
    let stand = await c.notificationSettings().authorizationStatus.rawValue, getoond = await c.deliveredNotifications().count
    log("[Proef] meldingen: toestemming \(stand) (2 = mag), \(getoond) getoond")
    log("[Proef] foto \(naam)"); try? await Task.sleep(for: .seconds(3))
  }
  static var gedaan = false, agendaKlaar = false
  /// Het voorstel dat -botsingBeeld in de bel zette (Meldingen.swift opent alleen dit).
  static var beeldID: String?

  /// Bij het starten (MeloDelegate): de proefkalender vullen of weghalen, de intents zonder Siri.
  static func start() async {
    if args.contains("-proefAgendaWeg") { await agendaWeg(); NSApp.terminate(nil); return }
    if args.contains("-meteenProef") { await meteenProef() }
#if MELO_WHATSAPP
    if args.contains("-botsingProef") { await botsingProef(); NSApp.terminate(nil); return }
    if args.contains("-botsingBeeld") { await botsingBeeld() }
    if args.contains("-proefOpruimen") {
      // De proefkalender weg, en uit jouw voorstellen alles wat naar een proefafspraak wijst (na de proef van 10 nov).
      let w = EKEventStore(); _ = try? await w.requestFullAccessToEvents()
      if let kal = w.calendars(for: .event).first(where: { $0.title == "Melo proef" }) {
        let ids = Set(w.events(matching: w.predicateForEvents(withStart: Date().addingTimeInterval(-7 * 86400), end: Date().addingTimeInterval(14 * 86400), calendars: [kal])).map(\.calendarItemIdentifier))
        let weg = Voorstellen.gedeeld.lijst.filter { $0.eventID.map(ids.contains) == true }.map(\.id)
        log("[Kijk] proefvoorstellen weg: \(weg.count) van \(Voorstellen.gedeeld.lijst.count)")
        Voorstellen.gedeeld.proefWeg(weg)
        do { try w.removeCalendar(kal, commit: true); log("[Kijk] kalender Melo proef weg") } catch { log("[Kijk] kalender weg lukte niet: \(error)") }
      }
      log("[Kijk] klaar"); NSApp.terminate(nil); return
    }
    if let t = waarde("-agendaKijk") {
      let w = EKEventStore(); _ = try? await w.requestFullAccessToEvents()
      for e in w.events(matching: w.predicateForEvents(withStart: Date().addingTimeInterval(-86400), end: Date().addingTimeInterval(4 * 86400), calendars: nil))
        where (e.title ?? "").contains(t) || e.calendar.title == "Melo proef" {
        log("[Kijk] \(e.title ?? "") | \(e.calendar.title) | \(e.startDate!) | \(e.calendarItemIdentifier)")
      }
      log("[Kijk] klaar"); NSApp.terminate(nil); return
    }
#endif
    if args.contains("-agendaVul") { await vulAgenda() }
    agendaKlaar = true
    if args.contains("-intentProef") { await intents() }
  }

  /// `-taakProef "doel"` (ChatView): het doel in de chat typen, de kaart, Start, met `-taakNu` meteen doen alsof het tijd is,
  /// met `-taakAutoJa` Zet erin, met `-toonTaken` de pagina Taken. Bij elke stap een foto.
  static func taak(_ doel: String, typ: (String) -> Void, gemeld: (String) -> Void, toonTaken: () -> Void) async {
    let lijst = TakenLijst.gedeeld
    try? await Task.sleep(for: .seconds(1.5))
    while !agendaKlaar { try? await Task.sleep(for: .milliseconds(200)) }
    typ(doel)
    for _ in 0..<300 where lijst.concept == nil { try? await Task.sleep(for: .milliseconds(200)) }
    guard let c = lijst.concept else { log("[Proef] geen taakkaart"); return }
    await foto("1-taak-kaart")
    lijst.concept = nil
    await lijst.voegToe(c)
    if c.herhaling != .eenmalig { gemeld(L("Afgesproken. \(Taken.wanneer(c)) doe ik dit en stuur ik je een melding.", "Deal. \(Taken.wanneer(c)) I’ll do this and send you a notification.", "Abgemacht. \(Taken.wanneer(c)) mache ich das und schicke dir eine Mitteilung.")) }
    if args.contains("-taakNu"), lijst.taak(c.id)?.stand == .gepland { await lijst.doe(c.id, bron: .achtergrond) }
    if lijst.taak(c.id)?.stand == .wachtOpJou {
      await foto("2-voorstel-kaart")
      if args.contains("-taakAutoJa") {
        await lijst.antwoord(c.id, ja: true)
        if let u = lijst.taak(c.id)?.uitkomst { gemeld(u) }
        await foto("3-na-zet-erin")
      }
    } else if let u = lijst.taak(c.id)?.uitkomst { gemeld(u); await foto("2-uitkomst") }
    if let t = lijst.taak(c.id) { log(uitkomst(t)) }
    if args.contains("-toonTaken") { lijst.toon = c.id; toonTaken(); await foto("4-taken-detail") }
    log("[Proef] taak klaar")
  }

  static func uitkomst(_ t: Taak) -> String {
    "[Proef] taak \(t.titel) stand=\(t.stand.rawValue) volgende=\(String(describing: t.volgende))\n" + t.log.map { "  [\($0.soort.rawValue)] \($0.tekst)" }.joined(separator: "\n") + "\n  uitkomst: \(t.uitkomst ?? "-")"
  }

  static func intents() async {
    try? await Task.sleep(for: .seconds(4))
    let a = try? await VandaagIntent().perform()
    log("[Proef] intent Wat staat er vandaag: \(String(describing: a?.value ?? nil))")
    _ = try? await DoeTakenIntent().perform()
    log("[Proef] intent Doe mijn taken: klaar")
  }
}
#endif
