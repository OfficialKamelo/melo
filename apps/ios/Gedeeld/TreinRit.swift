// Eén treinrit van de NS-connector (4 nov 2026): de kaart in de chat (App/TreinKaart.swift) en bewaard met het gesprek
// (MeloBericht.ritten). Een eigen bestand zonder andere afhankelijkheden, omdat de extensies MeloGesprek.swift wel meenemen en
// Connectors.swift niet. In Connectors.swift heet hij NS.Reis.
import Foundation

struct TreinRit: Codable, Equatable, Identifiable {
  var van: Date; var aan: Date; var minuten: Int; var overstappen: Int; var treinen: String; var spoor: String; var vertraging: Int; var vervalt: Bool
  var vanStation = ""; var naarStation = ""
  /// Stationscodes ("SHL", "ASDZ"), om de rit later bij NS na te kijken (App/TreinKaart.swift, TreinWacht). Optioneel: ritten
  /// die eerder bewaard zijn hebben ze niet.
  var vanCode: String? = nil; var naarCode: String? = nil
  /// Hoe het met de reis staat volgens NS ("NORMAL", "ALTERNATIVE_TRANSPORT", "CHANGE_NOT_POSSIBLE" …) en NS' eigen kopje
  /// ("Alternatief vervoer"). Nil bij eerder bewaarde ritten.
  var status: String? = nil; var bericht: String? = nil
  /// Iets bijzonders dat je moet weten (vervangend vervoer, overstap haal je niet, storing); nil als alles normaal is.
  var afwijking: String? {
    guard let s = status, s != "NORMAL" else { return nil }
    if let b = bericht, !b.isEmpty { return b }
    switch s {
    case "CANCELLED", "NOT_POSSIBLE": return L("Rijdt niet", "Cancelled", "Fällt aus")
    case "CHANGE_NOT_POSSIBLE": return L("Overstap haal je niet", "Connection not possible", "Umstieg nicht möglich")
    case "CHANGE_COULD_BE_POSSIBLE": return L("Overstap wordt krap", "Tight connection", "Knapper Umstieg")
    case "ALTERNATIVE_TRANSPORT": return L("Vervangend vervoer", "Replacement transport", "Ersatzverkehr")
    case "DISRUPTION": return L("Storing op je route", "Disruption on your route", "Störung auf deiner Strecke")
    case "MAINTENANCE": return L("Werkzaamheden op je route", "Engineering works on your route", "Bauarbeiten auf deiner Strecke")
    default: return nil
    }
  }
  var id: String { "\(Int(van.timeIntervalSince1970))-\(treinen)" }
}
