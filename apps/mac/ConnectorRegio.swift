// ConnectorRegio.swift — de volgorde van de connectors per land (17 nov 2026, coördinator na de maker "ja ga door").
// Eén tabel: land → connectors in de volgorde waarin je ze daar het eerst nodig hebt. Het scherm Connectors toont de eerste
// zes; de rest staat onder "Meer". Niets verdwijnt: een connector die niet in de tabel staat komt achteraan, in de volgorde
// van het scherm. De tabel noemt alleen sleutels; wat in deze bouw niet bestaat wordt overgeslagen (nooit iets toevoegen dat
// niet gebouwd is). De weg van een vraag (ChatRoute) verandert hierdoor niet: dit is alleen de volgorde op het scherm.
// Hetzelfde bestand in Melo voor iPhone (Gedeeld/ConnectorRegio.swift) en Melo voor Mac (ConnectorRegio.swift): pas ze samen aan.
// Toets: sh toets-connectorregio.sh.
import Foundation

enum ConnectorRegio: String, CaseIterable, Sendable {
  case nl, be, de, uk, standaard

  /// Het land dat je koos bij de eerste start of in Instellingen › Taal en land (branch onboarding-taal: MeloRegio.sleutel).
  /// TODO(onboarding-taal): na het samenvoegen `MeloRegio.code` gebruiken in plaats van deze sleutel en Locale hieronder.
  static let landSleutel = "meloRegio"

  /// Het land van Melo: zelf gekozen, anders het land van het apparaat.
  static var code: String? { UserDefaults.standard.string(forKey: landSleutel) ?? Locale.current.region?.identifier }
  static var nu: ConnectorRegio { van(code) }

  /// "NL", "BE", "DE", "GB"/"UK" → hun tabel; elk ander land (of geen) → standaard.
  static func van(_ code: String?) -> ConnectorRegio {
    switch code?.uppercased() {
    case "NL": .nl
    case "BE": .be   // Vlaanderen: dezelfde Nederlandstalige diensten, zonder NS bovenaan
    case "DE": .de
    case "GB", "UK": .uk
    default: .standaard
    }
  }

  /// Hoeveel er boven "Meer" staan.
  static let boven = 6

  /// Sleutels: de rawValue van de connector (iPhone: ConnectorDienst en ToestelConnector; Mac: MacConnector). Eigen namen:
  /// "outlookAgenda" (de Outlook-agenda; op de iPhone ConnectorDienst.agenda), "agenda" (Apple Agenda), "mail" (Apple Mail).
  var volgorde: [String] {
    switch self {
    // Robin's volgorde voor Nederland: mail (Outlook, Gmail, iCloud), agenda, WhatsApp, NS, Pakketten, Notities, dan de rest.
    case .nl:
      ["outlook", "gmail", "icloud", "mail", "agenda", "outlookAgenda", "googleAgenda", "whatsapp", "ns", "pakketten", "notities",
       "herinneringen", "todo", "onedrive", "googleDrive", "dropbox", "muziek", "contacten", "fotos", "kaarten", "weer", "github"]
    // Vlaanderen: als Nederland, maar NS (alleen Nederlandse treinen) achteraan; NMBS/SNCB is niet gebouwd.
    case .be:
      ["outlook", "gmail", "icloud", "mail", "agenda", "outlookAgenda", "googleAgenda", "whatsapp", "pakketten", "notities",
       "herinneringen", "todo", "onedrive", "googleDrive", "dropbox", "muziek", "contacten", "fotos", "kaarten", "weer", "github", "ns"]
    // Duitsland: mail eerst (WEB.DE en GMX later, niet gebouwd), Gmail voor Outlook; geen DB, NS achteraan.
    case .de:
      ["gmail", "outlook", "icloud", "mail", "agenda", "googleAgenda", "outlookAgenda", "whatsapp", "pakketten", "notities",
       "onedrive", "googleDrive", "dropbox", "todo", "herinneringen", "muziek", "contacten", "fotos", "kaarten", "weer", "github", "ns"]
    // Verenigd Koninkrijk: Gmail eerst, Google Agenda vóór Outlook-agenda; geen treinen (National Rail niet gebouwd).
    case .uk:
      ["gmail", "outlook", "icloud", "mail", "agenda", "googleAgenda", "outlookAgenda", "whatsapp", "notities", "todo",
       "googleDrive", "onedrive", "dropbox", "pakketten", "herinneringen", "muziek", "contacten", "fotos", "kaarten", "weer", "github", "ns"]
    // Elders: mail en agenda, dan notities en lijstjes; landgebonden diensten (NS, Pakketten) achteraan.
    case .standaard:
      ["gmail", "outlook", "icloud", "mail", "agenda", "googleAgenda", "outlookAgenda", "notities", "whatsapp", "todo",
       "googleDrive", "onedrive", "dropbox", "herinneringen", "muziek", "contacten", "fotos", "kaarten", "weer", "github", "pakketten", "ns"]
    }
  }

  /// `items` in de volgorde van dit land. Wat de tabel niet kent komt erachter, in de volgorde waarin het binnenkwam.
  /// Niets valt weg en niets komt erbij.
  func orden<T>(_ items: [T], sleutel: (T) -> String) -> [T] {
    let plek = Dictionary(volgorde.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
    return items.enumerated()
      .sorted { a, b in
        let pa = plek[sleutel(a.element)] ?? Int.max, pb = plek[sleutel(b.element)] ?? Int.max
        return pa != pb ? pa < pb : a.offset < b.offset
      }
      .map(\.element)
  }

  /// De eerste `boven` voor het scherm, de rest voor "Meer". Samen precies `items`.
  func verdeel<T>(_ items: [T], sleutel: (T) -> String, boven n: Int = ConnectorRegio.boven) -> (boven: [T], meer: [T]) {
    let o = orden(items, sleutel: sleutel)
    return (Array(o.prefix(n)), Array(o.dropFirst(n)))
  }

  /// De kop boven de rest.
  static var meerNaam: String { L("Meer", "More", "Mehr") }
}

extension ConnectorDienst {
  /// De sleutel in ConnectorRegio (de Outlook-agenda heet daar "outlookAgenda"; "agenda" is Apple Agenda).
  var regioSleutel: String { self == .agenda ? "outlookAgenda" : rawValue }
}
