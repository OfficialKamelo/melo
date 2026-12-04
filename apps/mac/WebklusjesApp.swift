// Webklusjes in de app (15 nov 2026, proef): de echte wereld achter Webklusjes.swift. "Doe het" via Goedkeuring.swift, pdf's in de
// Melo-map (Documenten), een melding van macOS als een gevolgde prijs zakt. Niet in de toets (toets-web.swift heeft een nep-wereld).
import Foundation
import UserNotifications
import AppKit

@MainActor final class WebWereldApp: Webwereld {
  var map: URL { URL.applicationSupportDirectory.appending(path: "Melo/web", directoryHint: .isDirectory) }

  func vraagJa(_ zin: String, waar: String) async -> Bool {
    await Goedkeuring.gedeeld.vraag(.init(soort: .wijzig, waar: waar, wat: zin))
  }

  func bewaarPdf(_ data: Data, naam: String) throws -> String {
    let u = try MeloMap.bewaar(data, titel: naam, extensie: "pdf", vak: .documenten)
    return u.lastPathComponent
  }

  func meld(_ titel: String, _ tekst: String) {
    let c = UNMutableNotificationContent()
    c.title = titel; c.body = String(tekst.prefix(240)); c.sound = .default; c.threadIdentifier = "melo-web"
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "web-\(UUID().uuidString)", content: c, trigger: nil))
  }
}

extension Webklusjes {
  static let gedeeld: Webklusjes = {
    // Winkelen (28 nov, Muse stap 11): de kaart met jouw Ja voor In mijn mandje.
    Winkelhulp.vraagJa = { waar, wat, ja, h in
      var v = Goedkeuring.Verzoek(soort: .wijzig, waar: waar, wat: wat, handeling: h)
      v.jaTekst = ja
      return await Goedkeuring.gedeeld.vraagMetTik(v)
    }
    // Betalen met je kaart (28 nov, Kaartbetalen.swift): de betaalkaart, en na het mandje de kassa.
#if !TOETS   // de toetsen zonder scherm bouwen de kaart en het venster niet mee
    Kaartbetaler.vraagKeuze = { await BetaalVraag.gedeeld.vraag($0) }
    Kaartbetaler.browserZichtbaar = { WebLiveVenster.gedeeld.zichtbaar }
    Kaartbetaler.toonBrowser = { WebLiveVenster.gedeeld.toon() }
#endif
    Winkelhulp.heeftKaart = { Betaalkaart.label() != nil }
    Winkelhulp.naarKassa = { z, winkel, wat in await Kaartbetaler().betaal(z, winkel: winkel, mandje: nil, wat: wat) }
    WebTekst.vertaal = { L($0, $1, $2) }
#if canImport(MLXLLM)
    // Gemma op het moment van vragen (hij kan later geladen worden dan dit); niet geladen = leeg antwoord = de regels in code.
    let model: WebModel? = { instructies, bericht in
      guard let m = await MainActor.run(body: { TaakmotorGemma.model() }) else { return "" }
      return await m(instructies, bericht)
    }
#else
    let model: WebModel? = nil
#endif
    return Webklusjes(wereld: WebWereldApp(), model: model, kluis: Inlogkluis.gedeeld)
  }()

  /// Bij het starten van de app: als er prijzen gevolgd worden en de proef aan staat, de controle inplannen.
  static func start() {
    guard aan else { return }
    gedeeld.prijzen.plan()
    Inlogkluis.planControle()
  }
}

extension Inlogkluis {
  /// De kluis van de app: Application Support/Melo/kluis, geheimen in de keychain.
  static let gedeeld = Inlogkluis(map: URL.applicationSupportDirectory.appending(path: "Melo/kluis", directoryHint: .isDirectory), opslag: KluisSleutelhanger())
  private static var planner: NSBackgroundActivityScheduler?

  /// Eén keer per week de wachtwoorden nakijken (zwak, dubbel; gelekt alleen als jij dat aanzette). Een melding bij een nieuw lek.
  static func planControle() {
    guard planner == nil else { return }
    let p = NSBackgroundActivityScheduler(identifier: "eu.kamelo.melo.kluis.controle")
    p.repeats = true; p.interval = 7 * 24 * 3600; p.tolerance = 24 * 3600; p.qualityOfService = .utility
    p.schedule { klaar in
      Task { @MainActor in
        for l in await gedeeld.controleerWachtwoorden() {
          let m = lekMelding(l); WebWereldApp().meld(m.titel, m.tekst)
        }
        klaar(.finished)
      }
    }
    planner = p
  }
}
