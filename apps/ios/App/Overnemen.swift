// Overnemen wat ChatGPT, Claude of Gemini al over je weet (21 okt 2026: "mensen hebben al een hele infobasis
// opgebouwd bij ChatGPT, Claude etc., dit kunnen ze gebruiken zodat Melo weet hoe en wat").
// Zo gaat het: Melo geeft een vraag om te kopiëren, je plakt die in je andere AI, en het antwoord plak je terug in Over jou.
// Melo haalt er je naam en de feiten uit en bewaart ze meteen ("alles meteen bewaren"; wissen kan daarna per feit).
// Er gaat niets van je iPhone of Mac af: jij kopieert en plakt, Melo praat met niemand.
// Dit bestand is hetzelfde in Melo voor iPhone (App/Overnemen.swift) en Melo voor Mac (Overnemen.swift). Alleen Foundation,
// getoetst met `sh toets-overnemen.sh`.
import Foundation

enum Overnemen {
  /// Hooguit zoveel feiten per keer: Over jou blijft overzichtelijk, en per bericht gaan er toch maar een paar mee.
  static let maxFeiten = 100

  /// De vraag voor de andere AI, in de taal van Melo ("nl", "en" of "de"; anders Engels).
  static func vraag(taal: String) -> String {
    switch taal {
    case "nl": return """
      Ik neem wat je over mij weet mee naar een andere assistent. Zet alles op een rij wat je over mij hebt onthouden of uit \
      onze gesprekken weet: je geheugen, mijn instructies voor jou en wat je verder over mij weet.

      Schrijf het precies zo:
      NAAM: mijn naam (of NAAM: - als je hem niet weet)
      - één feit per regel, in de ik-vorm, hooguit 15 woorden

      Alleen blijvende dingen: mijn werk of studie, waar ik woon, mensen om me heen, interesses, plannen, en hoe ik wil dat \
      je antwoordt. Niets verzinnen. Geen kopjes, geen opmaak, niets ervoor of erna. Schrijf in het Nederlands.
      """
    case "de": return """
      Ich nehme mit, was du über mich weißt, zu einem anderen Assistenten. Liste alles auf, was du dir über mich gemerkt hast \
      oder aus unseren Gesprächen weißt: dein Gedächtnis, meine Anweisungen an dich und was du sonst über mich weißt.

      Schreib es genau so:
      NAME: mein Name (oder NAME: - wenn du ihn nicht weißt)
      - ein Fakt pro Zeile, in der Ich-Form, höchstens 15 Wörter

      Nur Bleibendes: meine Arbeit oder mein Studium, wo ich wohne, Menschen um mich herum, Interessen, Pläne und wie du mir \
      antworten sollst. Nichts erfinden. Keine Überschriften, keine Formatierung, nichts davor oder danach. Schreib auf Deutsch.
      """
    default: return """
      I’m taking what you know about me to another assistant. List everything you’ve remembered about me or know from our \
      conversations: your memory, my instructions for you, and anything else you know about me.

      Write it exactly like this:
      NAME: my name (or NAME: - if you don’t know it)
      - one fact per line, in the first person, 15 words at most

      Only lasting things: my work or studies, where I live, people around me, interests, plans, and how I want you to answer. \
      Don’t make anything up. No headings, no formatting, nothing before or after. Write in English.
      """
    }
  }

  /// Plakte iemand de vraag zelf in plaats van het antwoord?
  static func isVraag(_ t: String) -> Bool {
    ["Ik neem wat je over mij weet mee", "Ich nehme mit, was du über mich weißt", "I’m taking what you know about me"].contains { t.contains($0) }
      || t.contains("one fact per line, in the first person") || t.contains("één feit per regel, in de ik-vorm")
  }

  /// Wat er in het antwoord staat: je naam (als die erin staat) en de feiten, kort en zonder opmaak. Werkt ook als de andere
  /// AI zich niet aan het formaat hield: kopjes, vet, nummers, datums en inleidende zinnen gaan eruit.
  static func lees(_ antwoord: String, maxFeit: Int = 120) -> (naam: String?, feiten: [String]) {
    var naam: String?
    var opsomming: [String] = [], los: [String] = []
    for ruw in antwoord.components(separatedBy: .newlines) {
      var r = schoon(ruw)
      guard !r.isEmpty, !r.hasPrefix("```") else { continue }
      if let n = naamUit(r) { if naam == nil { naam = n }; continue }
      if r.hasPrefix("#") { continue }   // kopje
      if let inhoud = opsommingsteken(r) {
        if let n = naamUit(inhoud) { if naam == nil { naam = n }; continue }   // "- Naam: Sam"
        opsomming.append(inhoud); continue
      }
      r = r.trimmingCharacters(in: .whitespaces)
      if r.hasSuffix(":") || r.count < 4 { continue }   // "Werk:" of "Hier is wat ik weet:"
      los.append(r)
    }
    // Met opsommingstekens: alleen die (de rest is inleiding of afsluiting). Zonder: elke zin.
    let regels = opsomming.isEmpty ? los.flatMap(zinnen) : opsomming
    var feiten: [String] = [], gezien = Set<String>()
    for regel in regels {
      for f in kort(schoon(regel), maxFeit) where f.count >= 4 && !kopLabel(f) {
        let k = f.lowercased()
        guard gezien.insert(k).inserted else { continue }
        feiten.append(f)
        if feiten.count == maxFeiten { return (naam, feiten) }
      }
    }
    return (naam, feiten)
  }

  // MARK: hulp

  /// Opmaak eruit: **vet**, _schuin_, `code`, een datum vooraan ("[2025-03-01]", "2025-03-01:"), aanhalingstekens eromheen.
  private static func schoon(_ s: String) -> String {
    var t = s.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "").replacingOccurrences(of: "`", with: "")
    t = t.replacingOccurrences(of: #"^\s*>\s*"#, with: "", options: .regularExpression)   // citaat
    t = t.replacingOccurrences(of: #"^\s*[\[(]?\d{4}-\d{2}-\d{2}[\])]?\s*[:\-–|]?\s*"#, with: "", options: .regularExpression)
    t = t.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    if t.count > 2, let f = t.first, let l = t.last, "\"“„'‘".contains(f), "\"”“'’".contains(l) { t = String(t.dropFirst().dropLast()) }
    return t
  }

  /// "NAAM: Sam", "Name: Sam", "Naam - Sam". Nil voor "-", "onbekend" en dergelijke.
  private static func naamUit(_ r: String) -> String?? {
    guard let m = r.range(of: #"^(naam|name|nom|nombre)\s*[:：\-–]\s*"#, options: [.regularExpression, .caseInsensitive]) else { return nil }
    let n = String(r[m.upperBound...]).trimmingCharacters(in: CharacterSet(charactersIn: " .-–—?"))
    // Ook "(niet opgegeven)", "[Not specified]": anders kreeg de AI elk bericht "Ik heet niet opgegeven" mee (doorlichting 22 okt).
    let kaal = n.trimmingCharacters(in: CharacterSet(charactersIn: "()[]<>{}*_ ")).lowercased()
    if kaal.isEmpty || ["onbekend", "unknown", "unbekannt", "n/a", "n.v.t.", "nvt", "niet bekend", "not known", "weet ik niet", "nicht bekannt",
                        "niet opgegeven", "geen", "geen naam", "not provided", "not specified", "not given", "none", "no name",
                        "nicht angegeben", "keine angabe", "kein name", "naam", "name"].contains(kaal) { return .some(nil) }
    guard n.count <= 60, n.split(separator: " ").count <= 4 else { return nil }   // een zin, geen naam
    return .some(n)
  }

  /// De tekst na -, *, •, of een nummer (1. of 1)).
  private static func opsommingsteken(_ r: String) -> String? {
    guard let m = r.range(of: #"^\s*([-*•·–—▪◦]|\d{1,3}[.)])\s+"#, options: .regularExpression) else { return nil }
    let inhoud = String(r[m.upperBound...]).trimmingCharacters(in: .whitespaces)
    return inhoud.isEmpty ? nil : inhoud
  }

  /// Alleen een kopje in een opsomming ("Werk:", "Interesses"), zonder feit erachter.
  private static func kopLabel(_ f: String) -> Bool { f.hasSuffix(":") }

  /// Een alinea in zinnen.
  private static func zinnen(_ t: String) -> [String] {
    var uit: [String] = [], zin = ""
    for c in t {
      zin.append(c)
      if ".!?".contains(c) { let z = zin.trimmingCharacters(in: .whitespaces); if !z.isEmpty { uit.append(z) }; zin = "" }
    }
    let rest = zin.trimmingCharacters(in: .whitespaces)
    if !rest.isEmpty { uit.append(rest) }
    return uit
  }

  /// Een te lang feit in stukken van hooguit `max` tekens: eerst bij zinnen en puntkomma's, anders bij het laatste woord.
  private static func kort(_ f: String, _ max: Int) -> [String] {
    guard f.count > max else { return [f] }
    let delen = f.components(separatedBy: "; ").flatMap(zinnen)
    if delen.count > 1 { return delen.flatMap { kort($0, max) } }
    var t = String(f.prefix(max - 1))
    if let spatie = t.lastIndex(of: " ") { t = String(t[..<spatie]) }
    return [t.trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-")) + "…"]
  }
}
