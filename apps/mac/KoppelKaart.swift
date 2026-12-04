// De kaart "Koppel <connector>" in de chat (17 nov 2026, de maker "OK" op de mockup, borden 5 en 6). Vervangt de zin
// "Dat haal ik uit Dropbox. Koppel Dropbox bij Koppelingen…" bij ChatRoute .koppelEerst.
// - Koppel: de bestaande koppeling van die connector (OAuth of schakelaar), alleen na jouw tik. Gelukt: "Dropbox gekoppeld"
//   en je vraag gaat één keer opnieuw (KoppelWacht, hooguit 10 minuten). Afgebroken of mislukt: de kaart blijft, geen lus.
// - Niet nu: de kaart weg, de vraag vergeten.
// Hier alleen de stand en de stroom, zonder scherm (toets: sh toets-koppelkaart.sh). De kaart zelf: KoppelKaartView.swift.
// Gelijk aan melo-ios Gedeeld/KoppelKaart.swift, met de Mac-connectors (geen Pakketten, geen iCloud Mail: Mail op deze Mac).
import Foundation

struct KoppelKaartGegevens: Equatable, Sendable {
  enum Stand: Equatable, Sendable { case open, bezig, mislukt, gekoppeld }
  var doel: ConnectorDoel
  var stand: Stand = .open
  /// Toestemming van macOS eerder geweigerd (2 dec): de knop opent Instellingen; een volgende tik kijkt of het nu mag.
  var naarInstellingen = false

  var titel: String {
    switch doel {
    case .eenMailbox: L("Koppel je mail", "Connect your email", "Verbinde deine Mail")
    case .notities: L("Zet \(doel.naam) aan", "Turn on \(doel.naam)", "\(doel.naam) einschalten")
    case .dienst, .muziek: L("Koppel \(doel.naam)", "Connect \(doel.naam)", "\(doel.naam) verbinden")
    case .systeem: L("Geef toegang tot \(doel.naam)", "Give access to \(doel.naam)", "Zugriff auf \(doel.naam) geben")
    }
  }
  static var ondertitel: String { L("Daarna kijk ik meteen.", "Then I'll look right away.", "Dann schaue ich sofort nach.") }
  /// De regel onder de titel: na een eerder nee eerst langs Instellingen.
  var regel: String {
    naarInstellingen ? L("Zet Melo aan in Instellingen. Daarna kijk ik meteen.", "Turn Melo on in Settings. Then I'll look right away.", "Schalte Melo in den Einstellungen ein. Dann schaue ich sofort nach.")
      : Self.ondertitel
  }
  var gekoppeld: String {
    switch doel {
    case .notities: L("\(doel.naam) staat aan", "\(doel.naam) is on", "\(doel.naam) ist an")
    case .systeem: L("Melo mag in \(doel.naam)", "Melo can use \(doel.naam)", "Melo darf \(doel.naam) nutzen")
    default: L("\(doel.naam) gekoppeld", "\(doel.naam) connected", "\(doel.naam) verbunden")
    }
  }
  static var mislukt: String { L("Koppelen lukte niet. Probeer het nog eens.", "Couldn't connect. Try again.", "Verbinden hat nicht geklappt. Versuch es noch einmal.") }
  static var nietNu: String { L("Niet nu", "Not now", "Nicht jetzt") }
  var knop: String {
    switch doel {
    case .notities: L("Zet aan", "Turn on", "Einschalten")
    case .systeem: naarInstellingen ? L("Open Instellingen", "Open Settings", "Einstellungen öffnen") : L("Geef toegang", "Allow access", "Zugriff geben")
    default: L("Koppel", "Connect", "Verbinden")
    }
  }
}

@MainActor enum KoppelStroom {
  enum Uitkomst: Equatable, Sendable {
    /// Verbonden. `vraag`: de wachtende vraag, één keer (nil als hij al gesteld is, verlopen is of bij een andere connector hoort).
    case gekoppeld(vraag: String?)
    /// Jij brak het inloggen af: de kaart blijft, zonder melding.
    case afgebroken
    /// Het lukte niet (geen netwerk, geen recht): de kaart blijft, met één zin. Geen nieuwe poging vanzelf.
    case mislukt
  }

  /// Connectors waar de kaart niet zelf kan inloggen: GitHub (een code op de site) en "je mail" (Outlook of Mail op deze Mac:
  /// jij kiest). Dan opent Koppel de pagina Connectors; een volgende tik op Koppel kijkt of het gelukt is (`naConnectors`).
  static func viaConnectors(_ d: ConnectorDoel) -> Bool {
    switch d {
    case .eenMailbox, .dienst(.github): true
    default: false
    }
  }

  /// Na jouw tik op Koppel. `verbind`: de bestaande koppeling (in de toets nagebootst); `isAan`: staat hij nu echt aan.
  static func koppel(_ d: ConnectorDoel, verbind: () async throws -> Void, isAan: () -> Bool, nu: () -> Date = { Date() }) async -> Uitkomst {
    do { try await verbind() }
    catch ConnectorFout.afgebroken { return .afgebroken }
    catch { return .mislukt }
    guard isAan() else { return .mislukt }
    return .gekoppeld(vraag: KoppelWacht.neem(na: d, nu: nu()))
  }

  /// De lijst Connectors ging dicht: verbonden = gekoppeld (met de vraag, één keer); anders blijft de kaart (nil).
  static func naConnectors(_ d: ConnectorDoel, isAan: Bool, nu: Date = Date()) -> Uitkomst? {
    guard isAan else { return nil }
    return .gekoppeld(vraag: KoppelWacht.neem(na: d, nu: nu))
  }

  /// Niet nu: de kaart weg en de vraag vergeten (alleen die van deze connector).
  static func nietNu(_ d: ConnectorDoel) { KoppelWacht.wis(alleen: d) }
}
