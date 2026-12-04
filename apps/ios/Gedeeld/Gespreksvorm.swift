// Gesprekken als een gesprek (14 nov 2026, de maker na de toets van 1000: "Gespreksantwoorden korter en menselijker: eerst
// reageren, geen lijst tenzij gevraagd" en "Kleine vervolgbeurten ("bedankt") niet op het grote model laten wachten").
// In de toets werd bijna elk antwoord een lijstje met vette kopjes, ook op "Het was zwaarder dan ik dacht", en kostte
// "haha oké, bedankt!" 11 s omdat het gesprek op het grotere model bleef.
// - `isSociaal`: een klein sociaal vervolg (bedankt, oké, haha, top, ja/nee zonder open vraag, een emoji). Gaat naar het
//   snelste model, nooit naar het grotere, en laat het gesprek daarna niet op het grotere model hangen.
// - `wilLijst`: de gebruiker vraagt zelf om een lijst, stappen, tips of een schema, of het is een hoe-doe-ik-vraag. Alleen
//   dan mag het antwoord kopjes en opsommingen hebben.
// - `aanwijzing`: voor elke andere beurt: eerst reageren op wat iemand zegt, 1 tot 4 gewone zinnen, geen kopjes of lijst.
// - `naarZinnen`: kwam er toch een zware lijst terug op een gewone beurt, dan worden kopjes, vet en opsommingstekens
//   gewone zinnen (goedkoop, zonder tweede modelbeurt).
// Zuiver (alleen Foundation), zodat toets-gespreksvorm het nakijkt. Zelfde bestand op iPhone (Gedeeld/) en Mac.
import Foundation

enum Gespreksvorm {
  private static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  private static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  // Woorden waaruit een klein sociaal vervolg bestaat (nl, en, de). Er moet minstens één `kern`-woord in zitten: "heel erg",
  // "oh nee" of "ach" alleen is geen bedankje of instemming (review 15 nov: die kregen "Fijn!").
  private static let kern: Set<String> = [
    "haha", "hahaha", "hihi", "lol", "oké", "oke", "ok", "okay", "okee", "oki", "top", "super", "leuk", "cool", "mooi", "fijn", "prima",
    "nice", "great", "perfect", "perfecto", "bedankt", "dank", "dankje", "dankjewel", "dankuwel", "thanks", "thank", "thx", "ty",
    "danke", "merci", "klar", "toll", "mega", "ja", "yes", "jep", "yep", "jawel", "precies", "klopt", "inderdaad", "snap", "got",
    "verstehe", "alright", "sure", "tof", "gaaf", "lief", "goed", "gut", "schön",
  ]
  private static let vulwoorden: Set<String> = [
    "je", "wel", "u", "you", "vielen", "melo", "hoor", "zeg", "ah", "aha", "oh", "ach", "so", "alles", "echt", "heel", "erg", "zo", "nou",
    "ik", "het", "it", "i", "see", "dat", "is", "das",
  ]
  private static let jaNee: Set<String> = ["ja", "nee", "yes", "no", "nein", "jep", "yep", "nope", "jawel"]
  private static let nee: Set<String> = ["nee", "no", "nein", "nope"]
  private static let instemming: Set<String> = ["ja", "yes", "jep", "yep", "jawel", "ok", "oké", "oke", "okay", "okee", "oki", "prima", "goed", "gut", "klopt", "precies", "inderdaad", "top", "super", "sure", "alright", "perfect", "klar", "graag", "please", "bitte", "gerne"]
  // Alleen vrolijke of instemmende emoji; 😢 of 😭 is geen "top" (review 15 nov).
  private static let blijeEmoji: Set<Unicode.Scalar> = ["👍", "🙏", "😂", "🤣", "😄", "😀", "😊", "🙂", "😁", "😆", "👌", "💪", "🎉", "🥰", "😍", "❤", "🧡", "💛", "💚", "💙", "💜", "🤍", "🙌", "👏", "✅", "😎", "🤗"]
  private static func woorden(_ t: String) -> [String] { t.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) }
  /// Stelde Melo net een vraag (ergens in het antwoord)? Dan is elk kort "ok", "prima" of "ja" een antwoord op die vraag.
  static func steldeVraag(_ vorigAntwoord: String?) -> Bool { (vorigAntwoord ?? "").contains("?") }

  /// Een klein sociaal vervolg: hooguit 6 woorden uit de lijsten hierboven, met minstens één kernwoord (of alleen blije
  /// emoji), geen vraag. Stelde Melo net een vraag, dan nooit: dan is het een antwoord, en dat hoort bij het gesprek
  /// ("Zal ik een herinnering zetten?" → "ok"). "alles goed" is een groet, geen instemming.
  static func isSociaal(_ tekst: String, vorigAntwoord: String? = nil) -> Bool {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty, t.count <= 60, !t.contains("?") else { return false }
    let w = woorden(t)
    // Na een vraag van Melo alleen een kaal bedankje ("bedankt", "thanks Melo"); "ok", "prima", "ja" of "oké, bedankt" kan
    // een ja zijn op "Zal ik een herinnering zetten?" en gaat naar het gesprek (review 15 nov).
    if steldeVraag(vorigAntwoord), !(w.contains(where: dankWoorden.contains) && !w.contains(where: instemming.contains)) { return false }
    if w.isEmpty {
      let tekens = t.unicodeScalars.filter { !$0.properties.isWhitespace && $0.value != 0xFE0F && $0.value != 0x200D && !(0x1F3FB...0x1F3FF).contains($0.value) }
      return !tekens.isEmpty && tekens.allSatisfy(blijeEmoji.contains)
    }
    guard w.count <= 6, w.allSatisfy({ kern.contains($0) || vulwoorden.contains($0) || jaNee.contains($0) }), w.contains(where: kern.contains) else { return false }
    if w.first == "alles", w.contains("goed") { return false }
    return true
  }

  // Een opdracht: iets opzoeken, laten zien, openen, plannen of in een app zetten (15 nov 2026: "Kijk is oude mail in
  // Outlook" kreeg "Dat klinkt frustrerend. Ik help je graag verder…": de gespreksaanwijzing "reageer eerst op wat iemand
  // voelt" ging ook mee met een opdracht). Een opdracht krijgt geen gespreksaanwijzing, geen nafilter en geen vast
  // antwoord: de taak gaat voor.
  // - een werkwoord vooraan ("Kijk is…", "zoek…", "check my inbox", "zeig mir…"), niet "Kijk, het zit zo" of "Open gezegd";
  // - "kun je (even) … kijken/opzoeken/zetten", "can you … check", "kannst du … suchen";
  // - een ding uit een app (mail, agenda, bestand, trein, …) samen met een vraag. Alleen het ding is geen opdracht: "Ik heb
  //   mijn trein gemist en voel me rot" of "Mijn meeting ging slecht" blijft een gesprek (review 15 nov).
  static let opdrachtWerkwoord = re(#"^\s*(?:(?:melo|hey melo|hoi melo)[,!]?\s+)?(?:please\s+|bitte\s+)?(kijk|check|zoek|vind|laat( me)? (?:zien|weten wat)|toon|open|lees|zet|plan|maak|stuur|bel|app|schrijf|herinner|noteer|voeg|wis|verwijder|verplaats|archiveer|beantwoord|bekijk|show|look|find|search|open|read|put|add|set|schedule|remind|send|call|text|write|note|delete|remove|move|archive|reply|zeig|zeige|schau|schaue|such|suche|finde|öffne|lies|prüf|prüfe|trag|trage|setz|setze|plane|erinner|erinnere|schick|schicke|ruf|schreib|schreibe|notier|notiere|lösch|lösche|verschieb|verschiebe|antworte)(?!\p{L})(?!\s*,)(?! gezegd)"#)
  static let opdrachtVraag = re(#"(?:^|[,.!;]\s*)(?:(?:melo|hey melo|hoi melo)[,!]?\s+)?(?:(?:kun|kan|wil|zou) je|can you|could you|would you|will you|kannst du|könntest du|würdest du)\s+(?:[\p{L}\p{N}:.']+\s+){0,5}?(kijken|opzoeken|zoeken|lezen|openen|zetten|inzetten|plannen|inplannen|inroosteren|sturen|maken|bellen|checken|laten zien|vinden|toevoegen|verwijderen|nakijken|bekijken|check|look|find|show|open|read|put|add|set|send|search|schedule|remind|nachsehen|nachschauen|suchen|zeigen|öffnen|lesen|eintragen|setzen|schicken|prüfen|finden|planen|einplanen|erinnern)(?!\p{L})"#)
  static let opdrachtDing = re(#"(?<!\p{L})(mail|mails|e-?mail|e-?mails|inbox|postvak|posteingang|outlook|gmail|icloud|hotmail|agenda|kalender|calendar|afspraak|afspraken|termin|termine|meeting|herinnering|herinneringen|reminder|reminders|erinnerung|bestand|bestanden|file|files|datei|dateien|folder|ordner|onedrive|dropbox|github|notitie|notities|note|notes|notiz|wekker|alarm|wecker|taak|taken|task|tasks|aufgabe|to-?do|contact|contacten|contacts|kontakt|whatsapp|sms|pakket|pakketje|package|paket|trein|train|zug|vlucht|flight|flug)(?!\p{L})"#)
  static let laatZien = re(#"^\s*(?:(?:melo|hey melo|hoi melo)[,!]?\s+)?laat (?:\p{L}+\s+){1,6}?zien(?!\p{L})"#)
  static func isOpdracht(_ tekst: String) -> Bool {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    return treft(opdrachtWerkwoord, t) || treft(opdrachtVraag, t) || treft(laatZien, t) || (treft(opdrachtDing, t) && t.contains("?"))
  }

  // Een gevoel of tegenslag in een opdracht ("Ik heb mijn trein gemist, wat nu?", "Kut, mijn vlucht is geannuleerd, wat moet
  // ik doen?"): de taak gaat voor, maar Melo erkent het eerst in een korte bijzin (15 nov, na de review: niet óf warm óf doen).
  static let gevoel = re(#"(?<!\p{L})(rot|baal|balen|stress|gestrest|moe|verdrietig|boos|bang|zenuwachtig|gefrustreerd|frustrerend|vervelend|zwaar|kut|shit|helaas|jammer|gemist|vergeten|kwijt|geannuleerd|vertraagd|paniek|sad|upset|angry|stressed|tired|annoyed|frustrated|worried|missed|forgot|lost|cancelled|canceled|delayed|panic|ugh|damn|traurig|wütend|müde|gestresst|sauer|ärgerlich|leider|verpasst|vergessen|verloren|abgesagt|verspätet|mist)(?!\p{L})"#)
  static func heeftGevoel(_ tekst: String) -> Bool { treft(gevoel, tekst) }

  /// Bij een opdracht: alleen een aanwijzing als er een gevoel in zit (eerst een korte erkenning, dan meteen doen); anders "".
  static func opdrachtAanwijzing(_ tekst: String, taal: String) -> String {
    guard isOpdracht(tekst), heeftGevoel(tekst) else { return "" }
    switch ["nl", "de"].contains(taal) ? taal : "en" {
    case "en": return "\n\n(Note for Melo: do what is asked right away. Start with one short clause that acknowledges how the user feels, then do it and say what you found or did. No headings. Answer in English.)"
    case "de": return "\n\n(Hinweis für Melo: erledige sofort, worum gebeten wird. Beginne mit einem kurzen Halbsatz, der anerkennt, wie es dem Nutzer geht, dann erledige es und sag, was du gefunden oder getan hast. Keine Überschriften. Antworte auf Deutsch.)"
    default: return "\n\n(Aanwijzing voor Melo: doe meteen wat gevraagd wordt. Begin met een korte bijzin die erkent hoe de gebruiker zich voelt, doe het dan en zeg wat je vond of deed. Geen kopjes.)"
    }
  }

  // Een kort vervolg op een vraag om een lijst ("Geef me tips voor de 10 km" → "en voor kinderen?"): ook een lijst (15 nov,
  // na de review: de nafilter maakte er zinnen van).
  static let vervolgBegin = re(#"^\s*(en|and|und|ook|also|auch|maar|but|aber|wat als|what if|und wenn|of|or|oder)(?!\p{L})"#)
  static func wilLijst(_ tekst: String, vorigeVraag: String?) -> Bool {
    if wilLijst(tekst) { return true }
    guard let v = vorigeVraag, wilLijst(v) else { return false }
    let w = tekst.split(whereSeparator: \.isWhitespace).count
    return w <= 6 && (treft(vervolgBegin, tekst) || w <= 3)
  }

  // Een vast kort antwoord op een klein sociaal vervolg, zonder model (15 nov 2026; in de droge proef kostte "haha oké,
  // bedankt!" op het snelle model nog 8,4 s, en Melo stelde er een nieuwe vraag achteraan). Geen vraag terug, geen
  // uitroepteken, en rustig genoeg voor na slecht nieuws ("Je trein valt uit." → "oké" → "Oké.", niet "Fijn!").
  private static let dankWoorden: Set<String> = ["bedankt", "dank", "dankje", "dankjewel", "dankuwel", "thanks", "thank", "thx", "ty", "danke", "merci"]
  private static let engels: Set<String> = ["thanks", "thank", "you", "thx", "ty", "okay", "great", "nice", "yes", "no", "yep", "nope", "got", "it", "i", "see", "sure", "alright", "perfect"]
  private static let duits: Set<String> = ["danke", "schön", "vielen", "gut", "toll", "klar", "alles", "nein", "verstehe", "ach", "so", "das"]
  private static let nederlands: Set<String> = ["bedankt", "dankje", "dankjewel", "dankuwel", "je", "wel", "hoor", "zeg", "leuk", "mooi", "fijn", "goed",
                                                 "nou", "ja", "nee", "jep", "jawel", "precies", "klopt", "inderdaad", "snap", "ik", "het", "heel", "erg", "echt", "zo", "tof", "gaaf", "lief", "oké", "oke", "okee"]

  /// De taal van een klein sociaal vervolg uit de woorden zelf ("danke" is Duits, "thanks" Engels); woorden als "ok", "top"
  /// of een emoji zeggen niets, dan `taal` (de taal van de app). Een andere taal dan nl, en of de: Engels.
  static func taal(vanSociaal tekst: String, anders taal: String) -> String {
    let w = woorden(tekst)
    let en = w.filter(engels.contains).count, de = w.filter(duits.contains).count, nl = w.filter(nederlands.contains).count
    if de > en, de > nl { return "de" }
    if en > de, en > nl { return "en" }
    if nl > en, nl > de { return "nl" }
    return ["nl", "de"].contains(taal) ? taal : "en"
  }

  /// Het vaste antwoord, of nil als het geen klein sociaal vervolg is (dan gaat het naar het model). Nooit op een antwoord
  /// op Melo's vraag, nooit op "nee" (dan verbetert iemand Melo meestal), nooit op een opdracht. `keuze`: wat afwisseling.
  static func vasteReactie(_ tekst: String, vorigAntwoord: String?, taal: String, keuze: Int = 0) -> String? {
    guard isSociaal(tekst, vorigAntwoord: vorigAntwoord), !isOpdracht(tekst) else { return nil }
    let w = woorden(tekst)
    if w.contains(where: nee.contains) { return nil }
    let t = Self.taal(vanSociaal: tekst, anders: taal)
    let dank = w.contains(where: dankWoorden.contains)
    let lijst: [String]
    switch (t, dank) {
    case ("en", true): lijst = ["You’re welcome.", "Happy to help.", "Glad I could help."]
    case ("de", true): lijst = ["Gern geschehen.", "Gerne.", "Schön, dass ich helfen konnte."]
    case (_, true): lijst = ["Graag gedaan.", "Graag gedaan, hoor.", "Fijn dat ik kon helpen."]
    case ("en", false): lijst = ["Okay.", "Sounds good.", "All right."]
    case ("de", false): lijst = ["Okay.", "Gut.", "Alles klar."]
    default: lijst = ["Oké.", "Prima.", "Helemaal goed."]
    }
    return lijst[abs(keuze % lijst.count)]
  }

  // Zelf om een lijst, stappen of tips vragen, of een hoe-doe-ik-vraag (dan helpt een lijst echt).
  static let lijstVraag = re(#"(?<!\p{L})(lijst|lijstje|opsomming|op een rij|stappen|stappenplan|stap voor stap|schema|overzicht|checklist|punten|tips|tip|ideeën|ideeen|opties|ingrediënten|ingredienten|recept|wat heb ik nodig|list|bullet|steps?|step by step|plan|schedule|overview|checklist|tips?|ideas|options|ingredients|recipe|what do i need|liste|schritte|schritt für schritt|plan|übersicht|tipps?|ideen|optionen|zutaten|rezept|was brauche ich)(?!\p{L})"#)
  static let hoeDoeIk = re(#"^\s*(hoe (doe|maak|zet|installeer|kook|bak|bereid|regel|vraag|vul|krijg|stel|verander|verwijder|werkt)|how (do|can) i (make|set|install|cook|bake|fix|change|remove|apply|fill)|how does|wie (mache|stelle|installiere|koche|backe|beantrage|ändere|lösche)|wie funktioniert)"#)
  static func wilLijst(_ tekst: String) -> Bool { treft(lijstVraag, tekst) || treft(hoeDoeIk, tekst) }

  /// De aanwijzing voor een gewone gespreksbeurt (taal van de vraag), of "" als de gebruiker om een lijst vraagt.
  static func aanwijzing(_ tekst: String, taal: String, vorigeVraag: String? = nil) -> String {
    guard !wilLijst(tekst, vorigeVraag: vorigeVraag), !isOpdracht(tekst) else { return "" }
    switch ["nl", "de"].contains(taal) ? taal : "en" {
    case "en": return "\n\n(Note for Melo: answer like in a conversation. First react in one sentence to what the user says or feels, then help in 1 to 3 short, plain sentences. No headings, no bold, no bullet points or numbered list. At most one short question back. Don't introduce yourself. Answer in English.)"
    case "de": return "\n\n(Hinweis für Melo: antworte wie in einem Gespräch. Reagiere zuerst in einem Satz auf das, was der Nutzer sagt oder fühlt, und hilf dann in 1 bis 3 kurzen, einfachen Sätzen. Keine Überschriften, kein Fettdruck, keine Aufzählung oder nummerierte Liste. Höchstens eine kurze Rückfrage. Stell dich nicht vor. Antworte auf Deutsch.)"
    default: return "\n\n(Aanwijzing voor Melo: antwoord zoals in een gesprek. Reageer eerst in één zin op wat de gebruiker zegt of voelt, en help dan in 1 tot 3 korte, gewone zinnen. Geen kopjes, geen vetgedrukte tekst, geen opsomming of genummerde lijst. Hooguit één korte vraag terug. Stel jezelf niet voor.)"
    }
  }

  // Een kopregel: markdown-kop, of een regel die alleen vet is ("**Rust en herstel**"), eventueel met een nummer.
  private static let kopRegel = re(#"^\s*(?:#{1,6}\s+.+|(?:\d+[.)]\s*)?(?:\*\*|__)[^*_]{1,80}(?:\*\*|__)\s*:?\s*)$"#)
  private static let lijstRegel = re(#"^\s*(?:[-•*]|\d+[.)])\s+\S"#)

  /// Een zwaar lijstantwoord: minstens 3 opsommingsregels, of 2 kopjes.
  static func isZwareLijst(_ antwoord: String) -> Bool {
    let regels = antwoord.components(separatedBy: "\n")
    let lijst = regels.filter { treft(lijstRegel, $0) }.count, koppen = regels.filter { treft(kopRegel, $0) }.count
    return lijst >= 3 || koppen >= 2
  }

  /// Kopjes weg, vet weg, opsommingspunten worden zinnen in één alinea (allemaal, er valt niets weg). Wat vóór de punten
  /// stond (de reactie) blijft vooraan; wat erna kwam (een slotvraag) achteraan.
  static func naarZinnen(_ antwoord: String) -> String {
    var voor: [String] = [], na: [String] = [], punten: [String] = []
    func zin(_ s: String) -> String {
      var z = s.replacingOccurrences(of: #"\*\*"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
      z = z.replacingOccurrences(of: #"^\s*(?:[-•*]|\d+[.)])\s+"#, with: "", options: .regularExpression)
      guard let eerste = z.first else { return z }
      z = eerste.uppercased() + z.dropFirst()
      if z.hasSuffix(":") { z.removeLast(); z += "." }
      // Geen punt achter een adres: dan klopt de link niet meer.
      let laatste = z.split(separator: " ").last.map(String.init) ?? ""
      if let l = z.last, !".!?".contains(l), !laatste.contains("://"), !laatste.hasPrefix("www.") { z += "." }
      return z
    }
    var huidig = ""
    func sluit() { if !huidig.isEmpty { (punten.isEmpty ? { voor.append(huidig) } : { na.append(huidig) })(); huidig = "" } }
    for regel in antwoord.components(separatedBy: "\n") {
      let r = regel.trimmingCharacters(in: .whitespaces)
      if r.isEmpty { sluit(); continue }
      if treft(kopRegel, r) { sluit(); continue }
      if treft(lijstRegel, r) { sluit(); punten.append(zin(r)); continue }
      huidig += (huidig.isEmpty ? "" : " ") + zin(r)
    }
    sluit()
    var uit = voor
    if !punten.isEmpty { uit.append(punten.joined(separator: " ")) }
    uit += na
    return uit.joined(separator: "\n\n")
  }

  // Wat de nafilter nooit aanraakt: formules ($), code (```), tabellen (| … |), sommen ("2x+3=7", "x = 2"). Daar is de vorm de
  // inhoud (review 15 nov: "**x = 2**" verdween als kopje, "$$" werd "$$.").
  private static let vasteVorm = re(#"\$|```|^\s*\|.*\|\s*$|[0-9a-z)]\s*[=≈<>]\s*[-0-9a-z(√]"#)
  private static let somVraag = re(#"(?<!\p{L})(los op|bereken|reken|vereenvoudig|differentieer|integreer|afgeleide|integraal|vergelijking|solve|calculate|simplify|derivative|integral|equation|löse|berechne|vereinfache|ableitung|gleichung)(?!\p{L})|\d\s*[-+*/×÷^=]\s*\d|\d+\s*x\b|\bx\s*[=+^-]"#)

  /// Voor na het antwoord: was het een gewone beurt (geen lijst gevraagd, geen opdracht, geen som) en kwam er een zware
  /// lijst zonder formules, code of tabel, dan zinnen.
  static func nagekeken(_ antwoord: String, vraag: String, vorigeVraag: String? = nil) -> String {
    guard !wilLijst(vraag, vorigeVraag: vorigeVraag), !isOpdracht(vraag), !treft(somVraag, vraag), isZwareLijst(antwoord) else { return antwoord }
    let regels = antwoord.components(separatedBy: "\n")
    guard !regels.contains(where: { treft(vasteVorm, $0) }) else { return antwoord }
    return naarZinnen(antwoord)
  }
}
