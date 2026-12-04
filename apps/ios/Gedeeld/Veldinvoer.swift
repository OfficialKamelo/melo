// Het invoerveld weet wat erin geplakt, gesleept of van buiten neergezet is (28 nov 2026, pen test "ja fix alles").
// Een plaksel (Startpoort.geplakt: 40 tekens of meer in één keer, of een nieuwe regel) en tekst uit een link, een opdracht of de
// browser zijn tekst van buiten (Invoer.uitVeld): dat start nooit zelf een taak en Over jou leert er niets uit. Wat je om het
// plaksel heen typt, blijft van jou. Is een plaksel daarna aangepast (niet meer letterlijk terug te vinden), dan telt bij
// twijfel het hele bericht als tekst van buiten.
// Alleen Foundation. Toets: sh toets-veldinvoer.sh.
import Foundation

struct Veldinvoer: Equatable, Sendable {
  /// Waar een concept vandaan kwam: de regel boven het veld.
  enum Bron: String, Sendable, Equatable { case browser, link, opdracht }

  private(set) var geplakt: [String] = []
  private(set) var bron: Bron?

  /// Bij elke wijziging van het veld. Leeg veld: alles vergeten.
  mutating func wijzig(oud: String, nieuw: String) {
    // Zonder kopie van de tekst (2 dec, plakken soepel): stopt bij het eerste teken dat geen spatie of nieuwe regel is.
    if nieuw.unicodeScalars.allSatisfy(CharacterSet.whitespacesAndNewlines.contains) { self = Veldinvoer(); return }
    if let p = Startpoort.geplakt(oud: oud, nieuw: nieuw) { geplakt.append(p) }
  }
  /// Tekst die de app zelf in het veld zet uit een link, opdracht of de browser.
  mutating func zet(_ tekst: String, bron b: Bron) {
    guard !tekst.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
    geplakt.append(tekst); bron = b
  }
  mutating func leeg() { self = Veldinvoer() }

  /// Wat er bij versturen gebeurt: de invoer met per stuk de bron.
  func invoer(_ tekst: String) -> Invoer {
    let stukken = geplakt.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    // Een plaksel dat je daarna aanpaste: bij twijfel alles van buiten.
    if stukken.contains(where: { !tekst.contains($0) }) {
      return Invoer([.init(bron: bron == nil ? .geplakt : .web, tekst: tekst)])
    }
    var i = Invoer.uitVeld(tekst, geplakt: stukken)
    if bron != nil { i.stukken = i.stukken.map { $0.bron == .geplakt ? .init(bron: .web, tekst: $0.tekst) : $0 } }
    return i
  }

  /// De regel boven het veld, of nil.
  var regel: String? { bron.map(Veldinvoer.regel) }
  static func regel(_ b: Bron) -> String {
    switch b {
    case .link, .opdracht:
      L("Deze tekst komt van een link.", "This text comes from a link.", "Dieser Text kommt von einem Link.")
    case .browser:
      L("Deze tekst komt uit je browser.", "This text comes from your browser.", "Dieser Text kommt aus deinem Browser.")
    }
  }
}

/// Een besmet gesprek (28 nov 2026, pen test): zodra er tekst van buiten in een gesprek kwam (geplakt, een bijlage, mail, een
/// koppeling, een zoekresultaat, een MCP-antwoord), blijft het gesprek besmet tot je een nieuw gesprek begint. Dan geldt voor
/// elke beurt wat eerst alleen voor die ene beurt gold: `onvertrouwd` aan en de startpoort met tekst van buiten (Poort: alles
/// via een kaart, geen gereedschap dat iets verandert).
enum Besmetting {
  /// De markering in de beurt van een besmet gesprek: een stuk van buiten zonder tekst die ergens heen gaat.
  static let merk = "(eerder in dit gesprek: tekst van buiten)"

  /// Wat de startpoort van deze beurt weet.
  static func beurt(tekst: String, vanBuiten: Bool, eigen: String?, besmet: Bool) -> Invoer {
    var stukken: [Invoerstuk] = []
    if vanBuiten {
      stukken = [.init(bron: .getypt, tekst: eigen ?? ""), .init(bron: .geplakt, tekst: tekst)]
    } else {
      stukken = [.init(bron: .getypt, tekst: tekst)]
    }
    if besmet { stukken.append(.init(bron: .mail, tekst: merk)) }
    return Invoer(stukken)
  }

  /// Welke bewaarde gesprekken besmet of verdacht zijn (iPhone, 28 nov): alleen de id's, in de voorkeuren, geen inhoud.
  nonisolated(unsafe) static var opslag: UserDefaults = .standard
  static func zet(_ id: UUID, besmet: Bool, verdacht: Bool) {
    for (sleutel, aan) in [("gesprekken.besmet", besmet), ("gesprekken.verdacht", verdacht)] {
      var s = Set(opslag.stringArray(forKey: sleutel) ?? [])
      if aan { s.insert(id.uuidString) } else { s.remove(id.uuidString) }
      opslag.set(Array(s.suffix(500)), forKey: sleutel)
    }
  }
  static func lees(_ id: UUID) -> (besmet: Bool, verdacht: Bool) {
    (Set(opslag.stringArray(forKey: "gesprekken.besmet") ?? []).contains(id.uuidString),
     Set(opslag.stringArray(forKey: "gesprekken.verdacht") ?? []).contains(id.uuidString))
  }

  /// Wordt het gesprek (nu of al eerder) besmet?
  static func na(_ was: Bool, onvertrouwd: Bool, buitenGezien: Bool) -> Bool { was || onvertrouwd || buitenGezien }
}
