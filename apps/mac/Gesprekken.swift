// Gesprekken blijven staan (24 okt 2026: "gesprekken moeten ook gwn blijven staan", "gwn voor iedereen"; dit vervangt
// "gratis Melo bewaart niets" van 17 okt). Versleuteld op deze Mac in gesprekken.kamelo naast Over jou (Kluis.map), met
// dezelfde sleutel (AES-GCM) en alleen voor jou te openen (600). Geen kopie elders; Vergeet alles wist ook dit bestand.
// Een bewaard gesprek krijgt bij het openen een verse sessie met de laatste berichten als achtergrond (Chat.init(bewaard:)).
// Plaatjes bij een vraag gaan niet mee (alleen de tekst); zoekbronnen wel.
import Foundation

struct BewaardGesprek: Codable, Equatable {
  var id: UUID
  var zonderOverJou: Bool
  var berichten: [Bericht]
  /// Wanneer het laatst iets gevraagd werd (sinds 24 okt; oudere bestanden hebben het niet).
  var datum: Date? = nil
  /// Een naam die je zelf gaf (sinds 25 okt); anders het begin van de eerste vraag.
  var titel: String? = nil
  /// De map waar het gesprek in staat (sinds 26 okt); nil: los, onder de dagen.
  var map: UUID? = nil
  /// Vastgezet: bovenaan in zijn map (of bovenaan de zijbalk).
  var vast: Bool? = nil
  /// Jij koos de map zelf (of haalde hem eruit): dan verplaatst Melo hem niet meer vanzelf.
  var mapZelf: Bool? = nil
  /// Er kwam tekst van buiten in dit gesprek (sinds 28 nov, Besmetting): blijft na heropenen. Oudere bestanden: nil (niet besmet).
  var besmet: Bool? = nil
  /// Er stond een verdachte mail in (sinds 28 nov, Uitgang.massaal).
  var verdacht: Bool? = nil
  struct Bericht: Codable, Equatable { var me: Bool; var tekst: String; var gezocht: Gezocht?
    /// Gevonden foto's (localIdentifier in Foto's, sinds 28 okt): alleen de verwijzing, de foto zelf blijft in Foto's.
    var fotos: [String]? = nil
    /// Sinds 8 nov (af-mac): het id van het bericht, voor het bestand in bijlagen/ (Bijlagen.swift).
    var id: UUID? = nil
    /// Een bestand dat Melo maakte; het bestand zelf staat versleuteld in bijlagen/.
    var bestand: BewaardBestand? = nil
    /// Wat Melo in Agenda of Herinneringen zette, als momentopname.
    var klaar: [BewaardKlaar]? = nil
    /// Kaarten van reizen en openingstijden: alleen links en gegevens, er wordt niets opnieuw opgehaald.
    var reizen: [ReisKaartGegevens]? = nil
    var open: [OpenPlek]? = nil
    /// Treinen en een vlucht als kaart (14 nov): alleen de gegevens, er wordt niets opnieuw opgehaald.
    var ritten: [TreinRit]? = nil
    var vlucht: VluchtStand? = nil
    var contact: ContactKaartGegevens? = nil
    /// Uit welke bestanden in Mijn mappen het antwoord kwam (10 nov): alleen pad en pagina, niet de tekst.
    var mappenBronnen: [MappenBron]? = nil
    /// Wat Melo voor dit antwoord deed en hoe lang het duurde (12 nov, Stappen.swift): alleen toolnamen en korte details.
    var stappen: StappenVerslag? = nil }
}

/// Een bron onder een antwoord uit Mijn mappen (MijnMappenMelo.swift): welk bestand, welke pagina.
struct MappenBron: Codable, Hashable, Sendable {
  var pad: String
  var pagina: Int
  var naam: String { (pad as NSString).lastPathComponent }
}

// Tolerant lezen (data-audit 5 nov, D-02): een veld dat ontbreekt of uit een nieuwere versie komt, kost niet het hele gesprek.
extension BewaardGesprek {
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    id = try c.decode(UUID.self, forKey: .id)
    zonderOverJou = c.of(.zonderOverJou, false)
    berichten = c.losseLijst(Bericht.self, .berichten) ?? []
    datum = c.of(.datum, nil); titel = c.of(.titel, nil); map = c.of(.map, nil); vast = c.of(.vast, nil); mapZelf = c.of(.mapZelf, nil)
    besmet = c.of(.besmet, nil); verdacht = c.of(.verdacht, nil)
  }
}
extension BewaardGesprek.Bericht {
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    me = try c.decode(Bool.self, forKey: .me); tekst = try c.decode(String.self, forKey: .tekst)
    gezocht = c.of(.gezocht, nil); fotos = c.of(.fotos, nil)
    id = c.of(.id, nil); bestand = c.of(.bestand, nil); klaar = c.losseLijst(BewaardKlaar.self, .klaar)
    reizen = c.losseLijst(ReisKaartGegevens.self, .reizen); open = c.losseLijst(OpenPlek.self, .open)
    mappenBronnen = c.losseLijst(MappenBron.self, .mappenBronnen)
    stappen = c.of(.stappen, nil)
    ritten = c.losseLijst(TreinRit.self, .ritten); vlucht = c.of(.vlucht, nil); contact = c.of(.contact, nil)
  }
}

enum GesprekkenKluis {
  /// Zoveel gesprekken blijven bewaard; oudere vallen eraf.
  static let maximum = 300
  nonisolated(unsafe) static var lijst = KluisLijst<BewaardGesprek>(naam: "gesprekken.kamelo")
  static var bestand: URL { lijst.bestand }

  static func lees() -> [BewaardGesprek] { lijst.lees() ?? [] }
  /// Geeft terug of het bewaard is (niet als de sleutel ontbrak of het bestand niet open kon).
  @discardableResult static func schrijf(_ g: [BewaardGesprek]) -> Bool { lijst.schrijf(Array(g.prefix(maximum))) }
  static func wis() { lijst.wis() }
}

/// Een map in de zijbalk (26 okt: "bouw echte mappen: zelf een map maken, gesprekken erin slepen, inklappen").
struct GesprekMap: Codable, Equatable, Identifiable {
  var id = UUID()
  var naam: String
  var open = true
}
extension GesprekMap {
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    id = try c.decode(UUID.self, forKey: .id); naam = try c.decode(String.self, forKey: .naam); open = c.of(.open, true)
  }
}

/// De mappen staan apart van de gesprekken (zo blijft gesprekken.kamelo zoals het was), versleuteld met dezelfde sleutel.
/// Ook een mapnaam kan iets persoonlijks zeggen ("Scheiding", "Schulden").
enum MappenKluis {
  nonisolated(unsafe) static var lijst = KluisLijst<GesprekMap>(naam: "mappen.kamelo")
  static var bestand: URL { lijst.bestand }

  static func lees() -> [GesprekMap] { lijst.lees() ?? [] }
  @discardableResult static func schrijf(_ m: [GesprekMap]) -> Bool { lijst.schrijf(m) }
  static func wis() { lijst.wis() }
}

extension Notification.Name {
  /// Vergeet alles (Geheugen.vergeetAlles): ook de gesprekken in het venster weg.
  static let meloVergeten = Notification.Name("eu.kamelo.melo.vergeten")
}
