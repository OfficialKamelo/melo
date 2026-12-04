// Eén ingang voor Melo buiten de app op de Mac (2 dec 2026: "hetzelfde op de computer"). Opdrachten en Siri
// (VraagIntent.swift) stellen de vraag hier; het vraagvenster (⌃⌥M), Diensten en Fn-dicteren lopen al via een gewone Chat in
// het vraagvenster en krijgen hier alleen de regels van buiten de app. Elke vraag is een echte Chat (Melo.swift), dus precies
// de opbouw van het hoofdvenster: de gekozen route (Melo Cloud of je eigen AI), Over jou en het geheugen, koppelingen,
// connectors, Mijn mappen, zoeken en de takenmotor. Buiten de app (Gedeeld/BuitenDeApp.swift): agenda en herinneringen meteen
// met Terugdraaien (Planner.meteen en Goedkeuring.buiten), versturen, wissen en betalen na je ja in het venster van Melo.
// Het gesprek staat daarna in de zijbalk van Melo (VraagVenster.bewaar).
import AppKit
import Foundation
import UserNotifications

@MainActor enum MeloIngang {
  /// De route die nu geldt, als naam (voor de opbouw).
  static var route: String {
    guard AltijdKluis.aan else { return "toestel" }
    switch DenkplekKeuze.huidig {
    case .meloKluis: return "meloKluis"
    case .eigenTinfoil: return "eigenTinfoil"
    case .eigenServer: return "eigenServer"
    case .toestel: return "toestel"
    }
  }

  static func opbouw(_ bron: BuitenDeApp.Bron?) -> BuitenDeApp.Opbouw { BuitenDeApp.opbouw(bron, route: route, takenmotor: Taakmotor.aan) }

  /// Wat MeloDelegate bij de start doet, ook als macOS Melo net startte voor Siri of Opdrachten: het bewijs van Pro en een warme
  /// kluis. Wacht hooguit 8 seconden op het bewijs.
  static func bereid() async {
    DenkplekLijnen.startToegang()
    DenkplekLijnen.houdWarm()
    if AltijdKluis.aan, case .meloKluis = DenkplekKeuze.huidig, Zoekbewijs.waarde == nil {
      let t = Task { _ = await KluisToegang.zorg() }
      _ = await BuitenDeApp.wacht(Task { await t.value; return true }, seconden: 8)
    }
  }

  /// Stuur een vraag in een chat met de regels van buiten de app (het vraagvenster, Diensten, Fn-dicteren).
  static func stuur(_ doe: () -> Void) { Goedkeuring.$buiten.withValue(true) { doe() } }

  /// Eén vraag uit Opdrachten of Siri: een nieuwe Chat met jouw Over jou, meteen in de zijbalk. Geeft het hele antwoord en of
  /// Melo iets meteen zette (de id om terug te draaien).
  static func vraag(_ t: String, bron: BuitenDeApp.Bron) async -> (tekst: String, terug: String?) {
    await bereid()
    // Melo is net gestart: wacht tot het model van de app er is (MeloApp zet hem bij de start).
    var n = 0
    while VraagVenster.shared.melo == nil, n < 50 { try? await Task.sleep(for: .milliseconds(200)); n += 1 }
    guard let melo = VraagVenster.shared.melo else { return (Chat.vastZin, nil) }
    let c = Chat(geheugen: melo.geheugen)
    c.planner.meteen = true
    stuur { c.send(t) }
    VraagVenster.shared.bewaar(c)
    let eind = Date().addingTimeInterval(BuitenDeApp.klusWacht)
    while c.busy, Date() < eind { try? await Task.sleep(for: .milliseconds(200)) }
    VraagVenster.shared.bewaar(c)
    let laatste = c.msgs.last(where: { !$0.me })
    return (laatste?.text ?? Chat.vastZin, laatste?.terug)
  }

  /// Wat Melo meteen zette, op de main actor (voor de melding met Terugdraaien).
  @MainActor final class Terugdoos { var terug: String? }

  /// Het antwoord als melding, met Terugdraaien als Melo iets meteen zette.
  static func meld(_ tekst: String, terug: String?) async {
    let c = UNMutableNotificationContent()
    c.title = "Melo"
    c.body = BuitenDeApp.kort(tekst, max: 240)
    c.sound = .default
    c.threadIdentifier = "melo-ingang"
    c.categoryIdentifier = terug == nil ? Meldingen.gewoneSoort : Meldingen.gedaanSoort
    if let terug { c.userInfo["terug"] = terug }
    try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "ingang-" + UUID().uuidString, content: c, trigger: nil))
  }
}
