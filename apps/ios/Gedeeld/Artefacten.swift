// Artefacten (28 okt 2026: "voeg toe", met een screenshot van "Artefacten" in de zijbalk van Claude): één plek met
// wat Melo voor je maakte, zodat je een brief, lijstje of opzet terugvindt zonder het gesprek te zoeken. Niets nieuws bewaard:
// de lijst komt uit je bewaarde gesprekken (versleuteld op dit apparaat), elke keer opnieuw. Wis je een gesprek, dan is ook
// het artefact weg. Kaarten die je erin zette staan in Agenda of Herinneringen, niet hier.
// Hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: toets-artefacten.sh.
import Foundation

struct Artefact: Identifiable, Equatable {
  enum Soort: String, CaseIterable { case tekst, lijst, opzet, oefenen }
  /// Gesprek + plek van het antwoord: blijft gelijk zolang het gesprek bestaat.
  var id: String { gesprek.uuidString + "-\(plek)" }
  let gesprek: UUID
  let plek: Int
  let datum: Date
  let soort: Soort
  let titel: String
  let tekst: String
}

extension Artefact.Soort {
  var naam: String {
    switch self {
    case .tekst: rekenTekst("Tekst", "Text", "Text")
    case .lijst: rekenTekst("Lijst", "List", "Liste")
    case .opzet: rekenTekst("Opzet", "Outline", "Entwurf")
    case .oefenen: rekenTekst("Oefenen", "Practice", "Üben")
    }
  }
  var icoon: String {
    switch self {
    case .tekst: "doc.text"
    case .lijst: "checklist"
    case .opzet: "rectangle.on.rectangle"
    case .oefenen: "checklist.checked"
    }
  }
}

enum Artefacten {
  /// Eén bewaard gesprek, los van hoe de app het opslaat (iPhone: Bewaard.swift, Mac: Gesprekken.swift).
  struct Bron {
    let id: UUID, datum: Date, titel: String
    let regels: [(ik: Bool, tekst: String)]
  }

  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// Je vroeg om iets geschrevens. Na Herkenning.naarEngels, dus ook de andere talen (Talen.swift).
  static let schrijfVraag = rx("\\b(schrijf|stel .{0,30}op|formuleer|write|draft|compose|schreib|verfass|formulier)|\\b(brief|mail|e-mail|bericht|appje|uitnodiging|sollicitatie|motivatie|letter|email|message|invitation|nachricht|einladung)\\b.{0,30}\\b(maken|voor|aan|to|for|für|an)\\b")
  /// Je vroeg om een lijst.
  static let lijstVraag = rx("lijst|boodschappen|checklist|to-?do|stappenplan|\\bstappen\\b|\\blists?\\b|packing|groceries|shopping|\\bsteps\\b|liste\\b|einkauf|schritte|tabel|table|tabelle|excel|spreadsheet|overzicht|overview|übersicht")   // ook in één woord: "boodschappenlijst"
  /// Een opzet voor een presentatie, zoals Melo hem maakt (Melo.swift / Chat.swift: presentatieAanwijzing).
  static let dia = rx("\\*\\*\\s*(dia|slide|folie|diapositiv[ae]|diapositive|lysbilde|bild)\\s*1\\b")
  /// De boodschappen onder een recept (melo-ios Recepten.antwoord, 1 nov): ook zonder "lijst" in de vraag ("hoe maak ik
  /// lasagne") een lijst, met de kop als titel.
  static let boodschappenKop = rx("^\\*\\*(Boodschappen voor|Shopping list for|Einkaufsliste für) (.+)\\*\\*\\s*$")
  /// Een punt in een lijst: •, -, *, een vakje of 1. / 1)
  static let punt = rx("^\\s*(•|-|\\*|☐|\\d{1,2}[.)])\\s+\\S")

  /// Wat Melo maakte, nieuwste eerst. Alleen Melo's antwoorden, met de vraag ervoor.
  static func uit(_ gesprekken: [Bron]) -> [Artefact] {
    var uit: [Artefact] = []
    for g in gesprekken {
      for (i, r) in g.regels.enumerated() where !r.ik && i > 0 && g.regels[i - 1].ik {
        let vraag = Herkenning.naarEngels(g.regels[i - 1].tekst)
        guard let soort = soort(vraag: vraag, antwoord: r.tekst) else { continue }
        uit.append(Artefact(gesprek: g.id, plek: i, datum: g.datum, soort: soort, titel: titel(g.titel, soort: soort, tekst: r.tekst), tekst: r.tekst))
      }
    }
    return uit.sorted { $0.datum == $1.datum ? $0.plek > $1.plek : $0.datum > $1.datum }
  }

  static func soort(vraag: String, antwoord a: String) -> Artefact.Soort? {
    let regels = a.split(whereSeparator: \.isNewline).map(String.init)
    // Een oefentoets of flitskaarten (melo-ios Interactief.swift, 5 nov): herkend aan het merkteken op de eerste regel.
    if a.hasPrefix("<!-- melo:toets -->") || a.hasPrefix("<!-- melo:kaarten -->") { return .oefenen }
    if treft(dia, a) { return .opzet }
    if regels.contains(where: { treft(boodschappenKop, $0) }), regels.filter({ treft(punt, $0) }).count >= 3 { return .lijst }
    // Ook een tabel ("maak een Excel met mijn uitgaven", 31 okt): drie regels of meer die met | beginnen.
    if treft(lijstVraag, vraag), regels.filter({ treft(punt, $0) || $0.trimmingCharacters(in: .whitespaces).hasPrefix("|") }).count >= 3 { return .lijst }
    // Ook een kort appje telt ("Hoi Sanne, ik kom later."); een tegenvraag ("Wat wil je hem laten weten?") niet.
    if treft(schrijfVraag, vraag), a.count >= 20, !a.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("?") { return .tekst }
    return nil
  }

  /// "Onderwerp: …" uit een mail, anders de titel van het gesprek.
  static func titel(_ gesprek: String, soort: Artefact.Soort, tekst: String) -> String {
    if soort == .oefenen, let r = tekst.split(whereSeparator: \.isNewline).dropFirst().first, r.hasPrefix("TITLE: ") {
      return String(r.dropFirst(7)).trimmingCharacters(in: .whitespaces)
    }
    if soort == .lijst, let kop = tekst.split(whereSeparator: \.isNewline).first(where: { treft(boodschappenKop, String($0)) }) {
      return String(kop).replacingOccurrences(of: "**", with: "").trimmingCharacters(in: .whitespaces)
    }
    if soort == .tekst, let eerste = tekst.split(whereSeparator: \.isNewline).first {
      let r = String(eerste).trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "**", with: "")
      for kop in ["Onderwerp:", "Subject:", "Betreff:"] where r.hasPrefix(kop) {
        let t = r.dropFirst(kop.count).trimmingCharacters(in: .whitespaces)
        if !t.isEmpty { return t }
      }
    }
    return gesprek
  }
}
