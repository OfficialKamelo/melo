// Wat Melo op het web of in Kaarten vond, als kaart in de chat (31 okt: "een paar lekkere recepten … met plaatjes
// erbij van het eten. dat moet ook bij als ik iets over restaurants of plekken vraag"). Alleen de gegevens: zoeken en tonen
// staan in App/Recepten.swift en App/Plekken.swift. Hier, in Gedeeld, omdat MeloBericht ze draagt en ze met het gesprek
// bewaard worden (Bewaard.swift).
import Foundation

/// Een recept van een receptsite (schema.org/Recipe in de pagina): naam, foto, kcal per portie, tijd, en ons label.
struct Recept: Codable, Equatable, Hashable, Sendable {
  enum Label: String, Codable, Sendable { case gezond, gemiddeld, minderGezond }
  var naam: String
  var adres: String
  var beeld: String?
  var kcal: Int?
  var minuten: Int?
  var label: Label?
  var vega: Bool = false
  /// Geen maaltijd (gebak, toetje, drankje, saus, kruidenmix): valt af, tenzij je daarom vroeg.
  var zoet: Bool = false
  /// Welke allergenen in de naam of de ingrediënten zitten (Allergie.swift). Nil bij kaarten van vóór 1 nov.
  var allergenen: [String]? = nil
  /// Het hele recept (1 nov: "als je meer wil weten dan info over hoe je het maakt etc en het recept"): voor hoeveel
  /// personen, de ingrediënten (ook de boodschappenlijst) en de stappen, zoals de site ze geeft. Optioneel: oudere bewaarde
  /// gesprekken hebben ze niet.
  var porties: String?
  var ingredienten: [String]?
  var stappen: [String]?
}

/// Soepel lezen (D-02, SoepelLezen.swift): een kaart zonder `vega` of `zoet`, of met een label uit een nieuwere bouw, blijft staan.
extension Recept {
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    naam = try c.decode(String.self, forKey: .naam)
    adres = c.of(.adres, "")
    beeld = c.misschien(.beeld); kcal = c.misschien(.kcal); minuten = c.misschien(.minuten); label = c.misschien(.label)
    vega = c.of(.vega, false); zoet = c.of(.zoet, false)
    allergenen = c.misschien(.allergenen); porties = c.misschien(.porties); ingredienten = c.misschien(.ingredienten); stappen = c.misschien(.stappen)
  }
}

/// Een plek uit Kaarten (MapKit): genoeg om de kaart te tekenen en de plek in Kaarten terug te vinden.
struct Plek: Codable, Equatable, Hashable, Sendable {
  var naam: String
  var soort: String?
  var adres: String?
  var breedte: Double
  var lengte: Double
  /// MKMapItem.Identifier (iOS 18+): zo opent de plaatskaart van Apple met foto's en beoordelingen.
  var id: String?
  var telefoon: String?
  var site: String?
}
