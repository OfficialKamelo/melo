// Vraag Melo in het Dynamic Island (3 dec 2026: "dat ie via de UI island van apple reageert zoals claude. maar dan
// geconnect met melo"). Je drukt op de Actieknop, iOS vraagt "Wat wil je Melo vragen?", en terwijl Melo werkt staat in het
// Dynamic Island wat Melo doet (de echte stappen uit MeloStappen: de kluis, denken, zoeken, je agenda). Het antwoord komt als
// kaart in het venster van iOS; daarna toont het eiland kort "Klaar" met de eerste regel van het antwoord en verdwijnt.
//
// Dit bestand is alleen de stand en het verloop, zonder ActivityKit: de app (VraagMeloIntent), de widget (VraagLiveActivity)
// en de toets (toets-vraageiland.sh) gebruiken hetzelfde. De echte Live Activity zit in VraagActiviteit.swift.
// Geen modelnaam, geen gedachtestreepje in deze teksten (toets-vraageiland, toets-geenmodelnaam).
import Foundation

/// Wat het eiland toont. Het is de ContentState van VraagAttributen.
struct VraagEilandStand: Codable, Hashable, Sendable {
  /// De stap van nu, voluit (MeloStap.tekst), of nil vóór de eerste echte stap.
  var stap: String?
  /// De stap in één woord, voor rechts in het compacte eiland.
  var kort: String?
  /// SF Symbol van de stap.
  var icoon: String
  var klaar: Bool
  /// Na het antwoord: de eerste regel, hooguit `VraagEiland.maxRegel` tekens.
  var regel: String?
  /// Melo zette iets in Agenda of Herinneringen.
  var gedaan: Bool

  static let begin = VraagEilandStand(stap: nil, kort: nil, icoon: "sparkle", klaar: false, regel: nil, gedaan: false)
}

/// Waar het eiland heen gaat: in de app ActivityKit (VraagActiviteitLijn), in de toets een nep die alles telt.
protocol VraagEilandLijn: Sendable {
  /// Start de Live Activity. False: iOS staat het niet toe (Live Activities uit, of geen ruimte); de vraag gaat gewoon door.
  func start(vraag: String, adres: String?, stand: VraagEilandStand) async -> Bool
  func zet(_ stand: VraagEilandStand) async
  /// Eindstand, en weg na `naSeconden` (0: meteen).
  func eind(_ stand: VraagEilandStand, naSeconden: Double) async
}

/// Het verloop van één vraag: begin, stappen, klaar. Een stap na klaar telt niet meer; klaar en stop gebeuren één keer.
@MainActor final class VraagEiland {
  /// Zo lang blijft "Klaar" met de eerste regel staan.
  static let nablijven: Double = 6
  static let maxVraag = 80
  static let maxRegel = 90

  let lijn: any VraagEilandLijn
  private(set) var stand = VraagEilandStand.begin
  private(set) var loopt = false
  private(set) var af = false

  init(lijn: any VraagEilandLijn) { self.lijn = lijn }

  func begin(vraag: String, adres: String?) async {
    guard !loopt, !af else { return }
    loopt = await lijn.start(vraag: Self.eenRegel(vraag, max: Self.maxVraag), adres: adres, stand: stand)
  }

  /// Een echte stap van Melo (MeloStappen.live). Dezelfde stap twee keer achter elkaar zet niets.
  func stap(_ tekst: String, kort: String, icoon: String) async {
    guard loopt, !af else { return }
    let t = Self.eenRegel(tekst, max: Self.maxRegel)
    guard !t.isEmpty, t != stand.stap else { return }
    stand.stap = t; stand.kort = Self.eenRegel(kort, max: 14); stand.icoon = icoon
    await lijn.zet(stand)
  }

  /// Het antwoord is er: "Klaar", de eerste regel, en na `nablijven` seconden weg.
  func klaar(antwoord: String, gedaan: Bool) async {
    guard loopt, !af else { return }
    af = true
    stand = VraagEilandStand(stap: nil, kort: Self.klaarKort, icoon: "checkmark", klaar: true,
                             regel: Self.eersteRegel(antwoord), gedaan: gedaan)
    await lijn.eind(stand, naSeconden: Self.nablijven)
  }

  /// Geen antwoord (geannuleerd, fout): meteen weg.
  func stop() async {
    guard loopt, !af else { return }
    af = true
    await lijn.eind(stand, naSeconden: 0)
  }

  // MARK: teksten

  static var bezig: String { L("Melo is bezig", "Melo is working", "Melo arbeitet") }
  static var bezigKort: String { L("Bezig", "Working", "Arbeitet") }
  static var klaarTitel: String { L("Klaar", "Done", "Fertig") }
  static var klaarKort: String { L("Klaar", "Done", "Fertig") }
  static var openInMelo: String { L("Tik om verder te gaan in Melo", "Tap to continue in Melo", "Tippe, um in Melo weiterzumachen") }

  /// De eerste regel met inhoud van het antwoord, zonder opmaak (#, *, `, >, -, opsommingstekens) en zonder gedachtestreepje.
  static func eersteRegel(_ antwoord: String) -> String {
    for r in antwoord.components(separatedBy: .newlines) {
      var t = r.trimmingCharacters(in: .whitespaces)
      while let c = t.first, "#>*-•`|".contains(c) { t.removeFirst(); t = t.trimmingCharacters(in: .whitespaces) }
      t = t.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "").replacingOccurrences(of: "`", with: "")
      t = t.trimmingCharacters(in: .whitespaces)
      if t.isEmpty || t.allSatisfy({ "|-:= ".contains($0) }) { continue }
      return eenRegel(t, max: maxRegel)
    }
    return klaarTitel
  }

  /// Eén regel, geen gedachtestreepjes (— en – worden een komma), hooguit `max` tekens met … aan het eind.
  static func eenRegel(_ t: String, max: Int) -> String {
    var s = t.replacingOccurrences(of: #"\s*[—–]\s*"#, with: ", ", options: .regularExpression)
    s = s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
    guard s.count > max else { return s }
    return String(s.prefix(max - 1)).trimmingCharacters(in: .whitespaces) + "…"
  }
}
