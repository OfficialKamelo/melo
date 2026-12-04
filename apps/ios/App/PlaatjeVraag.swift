// Plaatjes maken (6 nov 2026: "Nu bouwen", na CHATGPT-GATEN-31OKT.md punt 4): herkent "maak een plaatje van …",
// "teken een …", "draw me a …", "zeichne mir …". Alleen Foundation: de toets draait op de Mac (sh toets-plaatjes.sh).
// Het maken zelf staat in App/Plaatjes.swift (Image Playground van Apple, op het toestel).
import Foundation

struct PlaatjeVraag: Equatable {
  enum Stijl: String { case animatie, illustratie, schets, foto }
  /// Wat er op het plaatje moet ("een kameleon op een fiets"), zonder de stijlwoorden.
  var onderwerp: String
  var stijl: Stijl
  /// Wat de maker krijgt, als dat anders is dan het onderwerp: de Engelse beschrijving die het model schreef (tool maakPlaatje).
  var prompt: String? = nil

  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  private static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  private static func groep(_ r: NSRegularExpression, _ t: String, _ n: Int) -> String? {
    guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let g = Range(m.range(at: n), in: t) else { return nil }
    return String(t[g])
  }

  private static let beleefd = #"(?:(?:kun|kan|wil|zou|mag)\s+(?:je|jij|u)\s+|(?:can|could|would|will)\s+you\s+|(?:kannst|könntest|würdest)\s+du\s+|please\s+|bitte\s+|graag\s+)*"#
  private static let mij = #"(?:(?:voor\s+)?(?:me|mij|ons|us|mir|uns)\s+)?"#
  private static let lidwoord = #"(?:(?:een|'n|a|an|ein|eine|einen|some|wat|twee|drie|two|three|zwei|drei)\s+)?"#
  private static let maakWerkwoord = #"(?:maak|genereer|creëer|creeer|ontwerp|teken|make|create|generate|design|draw|render|mach|erstelle?|generiere?|zeichne|entwirf)"#
  private static let ding = #"(plaatjes?|afbeelding(?:en)?|tekening(?:en|etje)?|illustraties?|schets(?:en|je)?|cartoons?|prent(?:je)?|images?|pictures?|pics?|drawings?|illustrations?|sketch(?:es)?|bild(?:er|chen)?|zeichnung(?:en)?|illustration(?:en)?|skizzen?)"#
  private static let over = #"(?:van|met|over|of|about|with|showing|von|mit|über|zu)"#
  private static let eind = #"[\s.!?]*$"#

  /// "Maak een grappig plaatje van een kat", "can you draw me a picture of a dog", "erstelle ein Bild von einem Hund".
  private static let voorop = rx(#"^\s*"# + beleefd + maakWerkwoord + #"\s+"# + mij + lidwoord + #"(?:[\p{L}-]+\s+){0,2}?"# + ding + #"\s+"# + over + #"\s+(.+?)"# + eind)
  /// "Kun je een plaatje maken van een kat?", "Kannst du mir ein Bild von einem Hund machen?"
  private static let achteraan = rx(#"^\s*"# + beleefd + mij + lidwoord + #"(?:[\p{L}-]+\s+){0,2}?"# + ding + #"\s+(?:(?:maken|tekenen|genereren)\s+)?"# + over + #"\s+(.+?)(?:\s+(?:maken|tekenen|genereren|machen|zeichnen|erstellen|generieren))?"# + eind)
  /// "Teken een kat", "draw me a dragon", "zeichne mir einen Hund": alleen met een lidwoord erna ("teken hier" niet).
  private static let teken = rx(#"^\s*"# + beleefd + #"(?:teken|draw|zeichne|schets|sketch)\s+"# + mij + #"((?:een|'n|a|an|ein|eine|einen|twee|drie|two|three|zwei|drei)\s+.+?)"# + eind)
  /// "Kun je een kat tekenen?", "Kannst du mir einen Hund zeichnen?"
  private static let tekenAchter = rx(#"^\s*"# + beleefd + mij + #"((?:een|'n|a|an|ein|eine|einen)\s+.+?)\s+(?:tekenen|zeichnen)"# + eind)
  /// "Teken het contract", "teken een huurovereenkomst", "draw up a lease": tekenen als ondertekenen, geen plaatje.
  private static let ondertekenen = rx(#"contract|overeenkomst|formulier|document|handtekening|petitie|machtiging|conclusi|agreement|lease|cheque|vertrag|formular|unterschrift|vollmacht|vergleich|parallel|grens|lijn\b|line\b|linie\b"#)

  private static let schetsWoord = rx(#"schets|sketch|skizze|potlood|pencil|bleistift"#)
  private static let illustratieWoord = rx(#"illustrati"#)
  /// "Een foto-echt plaatje", "realistisch", "photorealistic", "fotorealistisch": de stijl foto (eigen beeldmodel).
  private static let fotoWoord = rx(#"foto-?echt|fotorealisti|realisti|photo-?real|photograph|als (?:een )?foto|like a photo|wie ein foto|echt lijk"#)
  /// "in schetsstijl", "als illustratie", "in cartoon style", "im Skizzenstil": weg uit het onderwerp.
  private static let stijlZin = rx(#"[\s,]*(?:\b(?:in|als|as|im|als)\s+(?:een\s+|a\s+|an\s+|eine?\s+)?)?\b(?:schets|sketch|skizzen?|illustratie|illustration|cartoon|tekenfilm|animatie|animation|potlood|pencil|bleistift|foto-?echte?|fotorealistisch|realistisch|photorealistic|realistic)(?:-?stijl|\s+style|-?stil)?\b"#)

  /// De vraag om een plaatje, of nil als het iets anders is.
  static func herken(_ tekst: String) -> PlaatjeVraag? {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    guard t.count >= 8, t.count <= 300, !t.contains("\n") else { return nil }
    var onderwerp: String?
    var woord = ""
    if let o = groep(voorop, t, 2) { onderwerp = o; woord = groep(voorop, t, 1) ?? "" }
    else if let o = groep(achteraan, t, 2) { onderwerp = o; woord = groep(achteraan, t, 1) ?? "" }
    else if let o = groep(teken, t, 1) ?? groep(tekenAchter, t, 1), !treft(ondertekenen, o) { onderwerp = o }
    guard var o = onderwerp else { return nil }
    let stijl: Stijl = treft(fotoWoord, t) ? .foto : treft(schetsWoord, woord) || treft(schetsWoord, t) ? .schets
      : treft(illustratieWoord, woord) || treft(illustratieWoord, t) ? .illustratie : .animatie
    o = stijlZin.stringByReplacingMatches(in: o, range: NSRange(o.startIndex..., in: o), withTemplate: "")
    o = o.trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ".,!?;:\"“”'")))
    return o.count >= 2 ? PlaatjeVraag(onderwerp: o, stijl: stijl) : nil
  }

  /// Na een plaatje: "nog een", "another one" (hetzelfde opnieuw), of "maak het als schets" (een andere stijl).
  private static let nogEen = rx(#"^\s*(?:(?:maak\s+|doe\s+)?(?:er\s+)?nog\s+(?:een|eentje|één)(?:\s+keer)?|(?:make\s+|draw\s+)?(?:another(?:\s+one)?|one\s+more)|(?:noch\s+)?(?:ein(?:e|en)?\s+)?(?:anderes|noch\s+eins?))[\s.!]*$"#)
  private static let andereStijl = rx(#"^\s*(?:(?:maak|doe|teken)\s+(?:het|hem|dat|er\s+een)\s+|(?:nu|maar\s+dan|and|now|make\s+it|do\s+it|jetzt|mach\s+es)\s+)(?:(?:als|in|as|im)\s+)?(?:een\s+|a\s+|an\s+|eine?\s+)?(schets|sketch|skizze|illustratie|illustration|cartoon|tekenfilm|animatie|animation|foto|photo|realistisch|realistic)"#)

  /// Een vervolg op het vorige plaatje: dezelfde vraag, eventueel in een andere stijl.
  static func vervolg(_ tekst: String, op vorige: PlaatjeVraag) -> PlaatjeVraag? {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    guard t.count <= 60 else { return nil }
    if let s = groep(andereStijl, t, 1) {
      let stijl: Stijl = treft(schetsWoord, s) ? .schets : treft(illustratieWoord, s) ? .illustratie : treft(rx(#"foto|photo|realisti"#), s) ? .foto : .animatie
      return PlaatjeVraag(onderwerp: vorige.onderwerp, stijl: stijl, prompt: vorige.prompt)
    }
    return treft(nogEen, t) ? vorige : nil
  }
}
