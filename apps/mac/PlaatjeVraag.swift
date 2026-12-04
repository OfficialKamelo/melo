// Plaatjes maken (6 nov 2026: "Nu bouwen", na CHATGPT-GATEN-31OKT.md punt 4): herkent "maak een plaatje van …",
// "teken een …", "draw me a …", "zeichne mir …". Alleen Foundation: de toets draait op de Mac (sh toets-plaatjes.sh).
// Het maken zelf staat in Plaatjes.swift (Image Playground van Apple, op het toestel).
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

  /// De stijl die iemand zelf noemde ("als schets", "foto-echt", "cartoon"), of nil. Voor de tool maakPlaatje: het model koos
  /// zonder zo'n woord willekeurig (proef 6 nov: "hoe ziet een okapi eruit?" werd schets, illustratie en foto).
  static func genoemdeStijl(_ t: String) -> Stijl? {
    if treft(fotoWoord, t) || treft(rx(#"\bfoto\b|\bphoto\b"#), t) { return .foto }
    if treft(schetsWoord, t) { return .schets }
    if treft(illustratieWoord, t) { return .illustratie }
    if treft(rx(#"cartoon|tekenfilm|animati"#), t) { return .animatie }
    return nil
  }
  /// "Hoe ziet een okapi eruit?", "what does a tapir look like", "wie sieht ein Okapi aus": een echt beeld helpt dan het meest.
  static func vraagtUiterlijk(_ t: String) -> Bool { treft(rx(#"\bziet?\b.*\b(er\b.*\buit|eruit)\b|eruit\s?zien|look(s)?\s+like|aus(sieht|sehen)|sieht\s.*\saus"#), t) }

  /// Waar "hoe ziet … eruit" over gaat: "hoe ziet een okapi eruit?" → "een okapi". Nil bij iets anders, of als het over de
  /// gebruiker zelf of iemand anders gaat ("hoe zie ik eruit", "hoe ziet mijn dag eruit").
  static func uiterlijkVan(_ tekst: String) -> String? {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    guard t.count <= 120 else { return nil }
    let patronen = [#"^\s*(?:en\s+)?hoe\s+zie[nt]?\s+(.+?)\s+(?:er\s+)?(?:eigenlijk\s+|precies\s+|nou\s+)?(?:er\s*)?uit[\s?.!]*$"#,
                    #"^\s*what\s+(?:does|do)\s+(.+?)\s+look\s+like[\s?.!]*$"#,
                    #"^\s*wie\s+(?:sieht|sehen)\s+(.+?)\s+aus[\s?.!]*$"#]
    for p in patronen {
      guard var o = groep(rx(p), t, 1) else { continue }
      o = o.trimmingCharacters(in: .whitespaces)
      // Over jezelf, je eigen dingen of een dag: geen plaatje.
      if treft(rx(#"^(?:ik|je|jij|u|we|wij|jullie|het|dat|dit|mijn|je\s|jouw|uw|onze?|i|you|we|it|this|that|my|your|our|ich|du|es|das|mein|dein|unser)\b|morgen|vandaag|week|dag\b|planning|agenda|weer\b|schedule|weather|day\b"#), o) { return nil }
      return o.count >= 2 ? o : nil
    }
    return nil
  }

  /// De naam die op een logo, poster of bord moet: "ontwerp een logo voor bakkerij De Korrel" → "Bakkerij De Korrel". Het
  /// beeldmodel schrijft letters beter als ze er letterlijk tussen aanhalingstekens staan (proef 6 nov: "BAKKER-IJ", "De Korrell").
  static func tekstInBeeld(_ tekst: String) -> String? {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    if let q = groep(rx(#"["“]([^"”]{2,40})["”]"#), t, 1) { return q }
    guard var n = groep(rx(#"\b(?:logo|poster|uithangbord|bord|visitekaartje|flyer|etiket|label|sign|banner|schild|plakat)\s+(?:voor|for|für|van|of|von)\s+(?:mijn|my|onze?|our|mein(?:e|en)?|unser(?:e|en)?|de|het|the|die|der|das)?\s*(.{2,40}?)[\s.!?]*$"#), t, 1) else { return nil }
    n = n.trimmingCharacters(in: .whitespaces)
    // Alleen als er een naam in staat (een hoofdletter na het eerste woord of meer woorden), niet "een logo voor mijn bedrijf".
    guard n.split(separator: " ").dropFirst().contains(where: { $0.first?.isUppercase == true }) || n.first?.isUppercase == true else { return nil }
    return n.prefix(1).uppercased() + n.dropFirst()
  }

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

/// Plaatjes aan of uit (10 nov, 6 nov: "niet uitbrengen"). De kamelo.eu-versie voor de site bouwt met
/// MELO_ZONDER_PLAATJES: geen tool maakPlaatje, geen "maak een plaatje"-herkenning en geen NSFW-model in de app.
#if MELO_ZONDER_PLAATJES
let meloPlaatjesAan = false
#else
let meloPlaatjesAan = true
#endif
