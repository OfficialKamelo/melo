// Moeilijke vragen naar een groter model op het toestel (29 okt 2026: "als er een moeilijkere vraag komt dat we dan
// opschakelen naar een groot model ook lokaal", "op deze allemaal de E4B zetten"). Apple (of Gemma 4 E4B) doet het snelle
// werk; een vraag over recht, contracten, geld met regels, een brief aan een instantie of een lange afweging gaat naar
// Gemma 4 E4B (App/GrootModel.swift). Gemeten op de Mac (docs/onderzoek/MOEILIJKE-VRAGEN-2026-10-28.md): Apple 1 van 8
// goed, Gemma 4 E4B 5 van 8. Streng gehouden: plannen, rekenen, groeten en korte vragen blijven bij het snelle model.
import Foundation

enum Router {
  /// Onderwerpen waar het snelle model fouten maakte die schade doen (ontslag mag, borg betalen, verkeerde rechten).
  nonisolated static let zwaar = try! NSRegularExpression(pattern: #"\b(recht(en)?|wet(telijk)?|juridisch\w*|advocaat|rechter|rechtbank|ontslag\w*|op staande voet|proeftijd|arbeidscontract|cao|borg|huurcontract|huurverhoging|verhuurder|huurder|contract\w*|clausule\w*|voorwaarden|opzeg\w*|bezwaar\w*|boete\w*|aansprakelijk\w*|schadeclaim|letselschade|verzekeraar|garantie|consumentenrecht|retourrecht|erfenis|testament|belastingaangifte|toeslag\w*|uitkering|bijstand|incasso|deurwaarder|schuldeiser|vergelijk\w*|verschil tussen|voor- en nadelen|afweg\w*|strategie|plan van aanpak|law|legal|lawyer|court|fired|dismiss\w*|lease|landlord|tenant|deposit|contract\w*|clause\w*|terms|cancel\w* (my|the) (subscription|contract)|complaint|claim|warranty|inheritance|tax return|compare|difference between|pros and cons|trade-?offs?|gesetz\w*|anwalt|gericht|kündigung\w*|vermieter|mieter|kaution|vertrag\w*|klausel\w*|widerspruch|einspruch|haftung|garantie|erbschaft|steuererklärung|vergleich\w*|unterschied zwischen|vor- und nachteile)\b"#, options: [.caseInsensitive])
  /// Een brief of mail aan een instantie of iemand waar het op aankomt (KLM, verhuurder, werkgever, gemeente).
  nonisolated static let brief = try! NSRegularExpression(pattern: #"\b(brief|klacht|bezwaarschrift|motivatiebrief|sollicitatiebrief|formele mail|letter|complaint|cover letter|beschwerde|anschreiben)\b"#, options: [.caseInsensitive])

  /// Een vervolgvraag op het antwoord van het grotere model (doorvragen, 9 nov): alles wat geen groet of bedankje is en niet
  /// lang (een nieuwe situatie uitleggen is een nieuwe vraag; Router.moeilijk beslist dan zelf).
  nonisolated static func vervolg(_ vraag: String) -> Bool {
    let t = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty, t.count < 400 else { return false }
    let r = NSRange(t.startIndex..., in: t)
    return MeloRegels.groetPatroon.firstMatch(in: t, range: r) == nil && MeloRegels.dankPatroon.firstMatch(in: t, range: r) == nil
  }

  /// Gaat deze vraag naar het grotere model? `bijlage`: er hoort een document of foto bij.
  nonisolated static func moeilijk(_ vraag: String, bijlage: Bool = false) -> Bool {
    let t = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    guard t.count >= 12 else { return false }
    let r = NSRange(t.startIndex..., in: t)
    if zwaar.firstMatch(in: t, range: r) != nil { return true }
    if brief.firstMatch(in: t, range: r) != nil, t.count > 40 { return true }
    // Een lange vraag (een situatie uitleggen) met een "waarom" of "wat moet ik": nadenken, geen snel antwoord.
    if t.count > 280, t.range(of: #"\?|wat moet ik|wat kan ik|waarom|what should i|why|was soll ich|warum"#, options: [.regularExpression, .caseInsensitive]) != nil { return true }
    // Een document met een vraag om advies ("mag dit?", "klopt dit?").
    if bijlage, t.range(of: #"\b(mag (dit|dat|hij|zij|ze)|klopt (dit|dat|het)|wat moet ik|is this (legal|right|allowed)|darf (er|sie|das)|stimmt das)\b"#, options: [.regularExpression, .caseInsensitive]) != nil { return true }
    return false
  }

  // MARK: wiskunde (10 nov, zelfde regels als Melo voor Mac, Specialisten.swift)

  /// Wiskunde die meer is dan een som: vergelijkingen met een letter, afgeleiden, integralen, kansen, bewijzen, delers, modulo.
  /// "Wat is 15% van 240" valt erbuiten (dat doet de tool reken exact).
  nonisolated static let wiskundewoorden = try! NSRegularExpression(pattern: #"\b(vergelijking\w*|ongelijkheid\w*|los\b.{0,40}\bop\b|oplossing\w*|afgeleide\w*|differentie\w*|integra\w*|primitieve|limiet\w*|asymptoot|extreme? waarden?|maximum van|minimum van|kansberekening|kans (dat|op)|verwachtingswaarde|standaardafwijking|bewijs|bewijzen|toon aan|matrix|matrices|determinant|vector\w*|sinus|cosinus|tangens|goniometr\w*|logaritme\w*|exponenti\w*|wortel uit|abc-formule|kwadratische?|parabool|discriminant|stelsel|rekenkundige rij|meetkundige rij|reeks|faculteit|combinaties|permutaties|binomia\w*|volgordes|op hoeveel (manieren|verschillende)|hoeveel mogelijkheden|delers?|deelbaar|rest als|gehele getallen|natuurlijke getallen|rijtjes|zonder terugleggen|met terugleggen|divisors?|divisible|remainder|integers|priemgetal\w*|ggd|kgv|modulo|stelling van|pythagoras|equation\w*|inequalit\w*|solve|derivative\w*|differentiate|integral\w*|antiderivative|limit|probability|expected value|prove|proof|show that|eigenvalue\w*|trigonometr\w*|logarithm\w*|quadratic|polynomial|factori[sz]e|series|factorial|prime\w*|gleichung\w*|ableitung|wahrscheinlichkeit|beweis\w*)\b"#, options: [.caseInsensitive])
  nonisolated static let formule = try! NSRegularExpression(pattern: #"(\d\s*\^\s*\d|\|\s*[a-z]|\d\s*/\s*\(|\.\.\.\s*\+|\d\s*[a-z]\b|\b[a-z]\s*(\^|²|³)|\b[a-z]\s*=\s*[-\d(]|[-+*/]\s*[a-z]\b\s*[-+*/=)]|\bf\s*\(\s*x\s*\)|\b(sin|cos|tan|log|ln|exp|sqrt)\s*\(|[√∫∑∏π∞≤≥≠]|\\frac|\\int|\\sum)"#, options: [.caseInsensitive])

  nonisolated static func wiskunde(_ vraag: String) -> Bool {
    let t = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    let r = NSRange(t.startIndex..., in: t)
    if wiskundewoorden.firstMatch(in: t, range: r) != nil {
      // "Los dit probleem met mijn huisbaas op" is geen wiskunde: bij losse woorden ook een getal of formule.
      let sterk = t.range(of: #"\b(los\b.{0,40}\bop|oplossing\w*|bewijs|bewijzen|reeks|series|limit|prove|proof|prime\w*|kans op|integers)\b"#, options: [.regularExpression, .caseInsensitive]) == nil
      return sterk || Rekenen.heeftGetal(t) || formule.firstMatch(in: t, range: r) != nil
        || t.range(of: #"\b(getal\w*|even|oneven|priem\w*|driehoek\w*|cirkel\w*|hoek\w*|number\w*|integer\w*|triangle\w*|zahl\w*)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }
    return formule.firstMatch(in: t, range: r) != nil && (t.contains("=") || t.contains("^") || t.contains("²") || t.contains("<") || t.contains(">") || t.contains("...") || t.range(of: #"\\[a-z]+"#, options: .regularExpression) != nil)
  }

  /// Wat het model meekrijgt als Phi het al uitrekende: uitleggen in de taal van de vraag, uitkomst niet veranderen.
  nonisolated static func rekenAanwijzing(_ uitwerking: String, vraag: String) -> String {
    let taal = Locale(identifier: "en").localizedString(forLanguageCode: (MeloTaal.van(vraag) ?? MeloTaal.nu).rawValue) ?? "Dutch"
    return """
    (Melo's math model on this iPhone (Phi-4-mini-reasoning) already solved this. Its worked solution, in English:)
    \(uitwerking)
    (Answer the user in \(taal). Start with one sentence that gives the final answer. Then explain the steps, each with a \
    short sentence in \(taal) and its formula between $…$. End with the final answer in bold. Keep every number, formula and \
    the final answer exactly as above; don't redo the calculation.)
    """
  }
}
