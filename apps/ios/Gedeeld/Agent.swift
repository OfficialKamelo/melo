// De pagina Agent (28 nov 2026, Muse-functies stap 9): Activiteit, Goedkeuringen, Geplande taken en Sleutels. Hier de regels
// zonder scherm: wat Melo deed op een rij (uit het taakjournaal en de logboeken van Taken) en welke logins en koppelingen Melo
// heeft, alleen de namen: nooit een wachtwoord, token of sleutel. Alleen Foundation (met Taakjournaal.swift voor de toestanden).
import Foundation

struct ActiviteitRij: Identifiable, Equatable, Sendable {
  let id: String
  let tijd: Date
  let titel: String
  let regel: String
}

struct SleutelRij: Identifiable, Equatable, Sendable {
  enum Soort: Int, Sendable { case koppeling, website, mcp, denkplek }
  var id: String { "\(soort.rawValue):\(naam)" }
  let soort: Soort
  let naam: String
  let regel: String
}

enum AgentRegels {
  static func toestand(_ t: TaakToestand) -> String {
    switch t {
    case .vraagt: L("Vraagt iets", "Asking something")
    case .wacht_op_akkoord: L("Wacht op jou", "Waiting for you")
    case .bezig: L("Bezig", "Working")
    case .bevestigd: L("Gelukt", "Done")
    case .uitkomst_onbekend: L("Uitkomst nog niet bekend", "Outcome not known yet")
    case .concept_geopend: L("Concept klaargezet, jij verstuurt", "Draft ready, you send")
    case .wacht_op_mac: L("Wacht op de Mac", "Waiting for the Mac")
    case .mislukt: L("Mislukt", "Failed")
    case .geannuleerd: L("Geannuleerd", "Cancelled")
    case .verouderd: L("Verouderd, er kwam een nieuwe kaart", "Outdated, a new card came")
    }
  }

  static func soortNaam(_ s: String) -> String {
    switch s {
    case "tafel": L("Tafel reserveren", "Book a table")
    case "agenda", "afspraak": L("Afspraak", "Appointment")
    case "mail": L("Mail", "Mail")
    case "herinnering": L("Herinnering", "Reminder")
    default: s.prefix(1).uppercased() + s.dropFirst()
    }
  }

  /// Alles door elkaar, nieuwste eerst, hooguit `max`.
  static func activiteit(journaal: [JournaalTaak], taken: [(id: String, titel: String, tijd: Date, tekst: String)], max: Int = 100) -> [ActiviteitRij] {
    let a = journaal.map { j in ActiviteitRij(id: "j:" + j.id, tijd: j.bijgewerkt, titel: soortNaam(j.soort), regel: toestand(j.toestand) + (j.reden.map { " · " + $0 } ?? "")) }
    let b = taken.map { ActiviteitRij(id: "t:" + $0.id, tijd: $0.tijd, titel: $0.titel, regel: $0.tekst) }
    return Array((a + b).sorted { $0.tijd > $1.tijd }.prefix(max))
  }

  /// De sleutels die Melo heeft: koppelingen, website-logins (naam en site), MCP-servers en een eigen denkplek.
  static func sleutels(koppelingen: [String], logins: [(naam: String, site: String)], mcp: [String], denkplek: String?) -> [SleutelRij] {
    var r = koppelingen.map { SleutelRij(soort: .koppeling, naam: $0, regel: L("Ingelogd, sleutel in de Sleutelhanger", "Signed in, key in the Keychain")) }
    r += logins.map { SleutelRij(soort: .website, naam: $0.naam, regel: $0.site) }
    r += mcp.map { SleutelRij(soort: .mcp, naam: $0, regel: L("MCP-server", "MCP server")) }
    if let d = denkplek { r.append(SleutelRij(soort: .denkplek, naam: d, regel: L("Eigen sleutel voor waar Melo denkt", "Your own key for where Melo thinks"))) }
    return r.sorted { ($0.soort.rawValue, $0.naam.lowercased()) < ($1.soort.rawValue, $1.naam.lowercased()) }
  }

  static func soortKop(_ s: SleutelRij.Soort) -> String {
    switch s {
    case .koppeling: L("Koppelingen", "Connections")
    case .website: L("Websites", "Websites")
    case .mcp: L("MCP", "MCP")
    case .denkplek: L("Waar Melo denkt", "Where Melo thinks")
    }
  }
}
