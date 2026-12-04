// De iPhone-kant van Melo op de Apple Watch (Pro; Gedeeld/WatchBericht.swift). De iPhone stuurt de stand (Pro, open kaarten)
// via WatchConnectivity, en voert uit wat je op je pols kiest. Alles tussen je eigen iPhone en Watch; geen server.
// Pro: Melo Plus (StoreKit), Melo Pro via WhatsApp (het zoekbewijs) of een TestFlight-build (26 okt: testers krijgen
// Pro vanzelf). Zonder Pro toont de Watch één scherm; de gespiegelde melding met knoppen blijft gratis (dat doet iOS zelf).
//
// Meteen (11 nov: "dit moet sws gebeuren eigenlijk... behalve als je in de app werkt"): een zin die je op de Watch
// dicteert en die Melo zeker herkent (afspraak, herinnering, lijst; Vorm.swift) gaat meteen in Agenda of Herinneringen, met
// "Je hebt dan al …" bij een botsing en Terugdraaien op de Watch. Zo doet Siri het ook (Ingang.zetMeteen). De open kaarten
// op de Watch zijn taken die in de app startten en op Zet erin wachten (TakenLijst): die houden Zet erin en Niet doen.
// Melo verstuurt, verwijdert of betaalt vanaf de Watch nooit iets.
// Van secretaris (28 okt) kwam alleen de Watch mee: de kaarten in het Dynamic Island en het vertrek bestaan op deze lijn niet.
// Niet in 1.2 (15 nov, App Review 2.3.1): de Watch-app zit niet in de build, dus ook geen WatchConnectivity. Terug met Pro:
// zet MELO_WATCH in SWIFT_ACTIVE_COMPILATION_CONDITIONS (project.yml) en de MeloWatch-target terug in de dependencies.
#if MELO_WATCH
import Foundation
import WatchConnectivity
import StoreKit
import UserNotifications

@MainActor final class WatchBrug: NSObject, WCSessionDelegate {
  static let gedeeld = WatchBrug()

  func start() {
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  /// De nieuwste stand naar de Watch (alleen als die er is en de app erop staat).
  func stuurStand() async {
    if Droog.aan { return }   // proef (-droog, 14 nov): niets naar de Watch
    guard WCSession.isSupported() else { return }
    let s = WCSession.default
    guard s.activationState == .activated, s.isPaired, s.isWatchAppInstalled else { return }
    try? s.updateApplicationContext(await Self.stand().woordenboek())
  }

  static func isPro() async -> Bool {
    if Plus.gedeeld.actief || Zoekbewijs.heeft { return true }
    if let r = try? await AppTransaction.shared, case .verified(let t) = r, t.environment == .sandbox { return true }
    return false
  }

  static func stand() async -> WatchStand {
    WatchStand(pro: await isPro(), kaarten: kaarten(TakenLijst.gedeeld.taken))
  }

  /// Taken die op jou wachten, als kaart op de Watch: "taak:<id>".
  static func kaarten(_ taken: [Taak]) -> [WatchKaart] {
    taken.filter { $0.stand == .wachtOpJou && !$0.voorstel.isEmpty }.map { t in
      WatchKaart(id: "taak:" + t.id.uuidString, titel: t.titel,
                 regel: t.voorstel.first.map { Vormen.dagTekst($0.begin) + " · " + Vormen.tijdTekst($0.begin) } ?? "", icoon: "checklist")
    }
  }

  static let geenKaart = L("Daar maak ik nog geen afspraak of herinnering van. Vraag het Melo op je iPhone.",
                           "I can’t turn that into an event or reminder yet. Ask Melo on your iPhone.",
                           "Daraus mache ich noch keinen Termin und keine Erinnerung. Frag Melo auf deinem iPhone.")
  static let kaartWeg = L("Die kaart is er niet meer.", "That card is gone.", "Diese Karte gibt es nicht mehr.")

  /// Wat de Watch vraagt. Zonder Pro gebeurt er niets, behalve de vraag om Pro te regelen (een melding op de iPhone).
  static func verwerk(_ v: WatchVraag?) async -> WatchAntwoord {
    if Droog.aan { return WatchAntwoord(tekst: "(proef)") }
    guard let v else { return WatchAntwoord(tekst: L("Dat begreep ik niet.", "I didn’t get that.", "Das habe ich nicht verstanden.")) }
    if case .pro = v {
      let c = UNMutableNotificationContent()
      c.title = L("Melo op je Watch", "Melo on your Watch", "Melo auf deiner Watch")
      c.body = L("Melo op je pols hoort bij Pro. Tik om het te regelen.", "Melo on your wrist is part of Pro. Tap to set it up.", "Melo am Handgelenk gehört zu Pro. Tippe, um es einzurichten.")
      try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "watch-pro", content: c, trigger: nil))
      return WatchAntwoord(tekst: L("Kijk op je iPhone.", "Check your iPhone.", "Schau auf dein iPhone."))
    }
    guard await isPro() else { return WatchAntwoord(tekst: L("Melo op je pols hoort bij Pro.", "Melo on your wrist is part of Pro.", "Melo am Handgelenk gehört zu Pro.")) }
    let uit: WatchAntwoord
    switch v {
    case .ja(let id), .nee(let id):
      var ja = false; if case .ja = v { ja = true }
      if id.hasPrefix("taak:"), let u = UUID(uuidString: String(id.dropFirst(5))) {
        await TakenLijst.gedeeld.antwoord(u, ja: ja)
        uit = WatchAntwoord(tekst: ja ? L("Staat erin", "Added", "Eingetragen") : L("Niet gedaan", "Not done", "Nicht erledigt"))
      } else {
        uit = WatchAntwoord(tekst: kaartWeg)
      }
    case .zin(let t):
      uit = await dictaat(t)
    case .terug(let id):
      uit = WatchAntwoord(tekst: Meteen.teruggedraaid(await Meteen.draaiTerug(id, toestemming: Poort.naTik(Meteen.terugHandeling(id)))))
    case .pro:
      uit = WatchAntwoord(tekst: "")
    }
    await gedeeld.stuurStand()
    return uit
  }

  /// Een gedicteerde zin. Zeker herkend als afspraak, herinnering of lijst: meteen erin, met de id om terug te draaien.
  /// "Terug" draait het laatste terug. Anders de eerlijke zin: vraag het op je iPhone.
  static func dictaat(_ t: String) async -> WatchAntwoord {
    if Meteen.wilTerug(t) {
      guard let id = Meteen.laatste() else { return WatchAntwoord(tekst: Ingang.nietsTerug) }
      return WatchAntwoord(tekst: Meteen.teruggedraaid(await Meteen.draaiTerug(id, toestemming: Poort.naTik(Meteen.terugHandeling(id)))))
    }
    guard let v = herken(t) else { return WatchAntwoord(tekst: geenKaart) }
    if let n = Ingang.nogNooitGevraagd(v.soort) { return WatchAntwoord(tekst: n) }
    let (zin, gezet) = await Meteen.neemOp { await Ingang.zetMeteen(v) }
    return WatchAntwoord(tekst: Ingang.platteTekst(zin), terug: Meteen.bewaar(gezet))
  }

  /// Wordt deze zin op de Watch meteen iets in Agenda of Herinneringen? Alleen wat Vorm.swift zeker herkent, geen som.
  static func herken(_ t: String, nu: Date = Date()) -> Vorm? {
    guard let v = Vormen.herken(t, nu: nu), v.zeker, v.soort != .som else { return nil }
    return v
  }

  // MARK: WCSessionDelegate

  nonisolated func session(_ s: WCSession, activationDidCompleteWith a: WCSessionActivationState, error: Error?) {
    Task { @MainActor in await WatchBrug.gedeeld.stuurStand() }
  }
  nonisolated func sessionDidBecomeInactive(_ s: WCSession) {}
  nonisolated func sessionDidDeactivate(_ s: WCSession) { s.activate() }
  nonisolated func session(_ s: WCSession, didReceiveMessage m: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
    let vraag = WatchVraag(m)
    let antwoord = Antwoorder(replyHandler)
    Task { @MainActor in antwoord.geef(await WatchBrug.verwerk(vraag).woordenboek()) }
  }
}

/// De replyHandler van WatchConnectivity is niet Sendable; zo gaat hij veilig naar de main actor.
private final class Antwoorder: @unchecked Sendable {
  let f: ([String: Any]) -> Void
  init(_ f: @escaping ([String: Any]) -> Void) { self.f = f }
  func geef(_ w: [String: Any]) { f(w) }
}
#endif
