// Interactieve artefacten (5 nov 2026: "hoe claude artefacten maakt moet voor melo er ook in", "dus ook oefentoetsen
// in html etc..."). Claude schrijft een hele pagina met code; het model op de iPhone is daar te klein voor (4.096 tokens bij
// Apple, en een fout in de code is een kapotte toets). Dus: Melo schrijft alleen de inhoud in een vast formaat, de app leest
// dat en giet het in een vaste HTML-pagina met nakijken, score en opnieuw. Zo draait er nooit code die het model schreef:
// de inhoud gaat als JSON in de pagina en komt er alleen als tekst uit (textContent), en de pagina mag niets laden (CSP).
// - Oefentoets: meerkeuze, meteen goed of fout met uitleg, score, opnieuw of alleen de foute.
// - Flitskaarten: tik om te draaien, "Kende ik" / "Nog niet", daarna de kaarten die je nog niet kende.
// Het antwoord in het gesprek is de inhoud zelf, met een merkteken op de eerste regel. Zo bewaart het gesprek het (versleuteld,
// Bewaard.swift), toont Chat er een kaart voor, en vindt Artefacten het terug zonder iets nieuws op te slaan.
// Alleen Foundation: de toets draait op de Mac zonder simulator (sh toets-interactief.sh).
import Foundation

enum Interactief {
  enum Soort: String, Equatable { case toets, kaarten }

  struct Vraag: Equatable, Codable {
    var vraag: String
    var opties: [String]
    var goed: Int
    var uitleg: String
    /// Een duwtje zonder het antwoord ("Denk aan het jaar van de Bastille"), zoals in ChatGPT (5 nov). Kan leeg zijn.
    var hint: String = ""
    /// Juist of onjuist: een bewering met twee opties, die niet geschud worden.
    var stelling: Bool { Interactief.juistOnjuist.contains { $0.map { $0.lowercased() } == opties.map { $0.lowercased() } } }
  }
  /// Juist/onjuist per taal; het model schrijft ze in de taal van de toets.
  static let juistOnjuist: [[String]] = [["Juist", "Onjuist"], ["True", "False"], ["Richtig", "Falsch"], ["Vrai", "Faux"], ["Verdadero", "Falso"],
                                         ["Vero", "Falso"], ["Verdadeiro", "Falso"], ["Waar", "Niet waar"], ["Rigtigt", "Forkert"], ["Riktig", "Feil"], ["Sant", "Falskt"]]
  static func juistOnjuist(_ taal: String) -> [String] {
    switch taal {
    case "nl": ["Juist", "Onjuist"]
    case "de": ["Richtig", "Falsch"]
    case "fr": ["Vrai", "Faux"]
    case "es": ["Verdadero", "Falso"]
    case "it": ["Vero", "Falso"]
    case "pt": ["Verdadeiro", "Falso"]
    default: ["True", "False"]
    }
  }
  struct Kaart: Equatable, Codable { var voor: String; var achter: String }

  struct Ding: Equatable {
    var soort: Soort
    var titel: String
    var vragen: [Vraag] = []
    var kaarten: [Kaart] = []
    var aantal: Int { soort == .toets ? vragen.count : kaarten.count }
  }

  // MARK: herkennen

  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  static func eerste(_ r: NSRegularExpression, _ t: String, groep: Int = 1) -> String? {
    guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let g = Range(m.range(at: groep), in: t) else { return nil }
    return String(t[g])
  }

  static let toetsWoord = rx(#"(?<!\p{L})(oefen-?toets\p{L}*|proef-?toets\p{L}*|oefentest\p{L}*|toets(je)?|quiz\p{L}*|kwis|overhoor\p{L}*|overhoring|meerkeuze\p{L}*|practice (test|exam|quiz)|mock (test|exam)|test me|quiz me|multiple[- ]choice|übungstest|probetest|probeklausur|abfrage|frag mich ab|teste mich|examen blanc|test d'entraînement|interroge-moi|examen de práctica|simulacro de examen)(?!\p{L})"#)
  static let kaartenWoord = rx(#"(?<!\p{L})(flits-?kaart\p{L}*|flash-?cards?|leer-?kaart\p{L}*|woordjes(lijst)? (leren|oefenen|overhoren)|karteikarte\p{L}*|lernkarte\p{L}*|vokabeln (lernen|abfragen)|fiches de révision|tarjetas de estudio)(?!\p{L})"#)
  /// "Maak er een toets van", "overhoor me hierover": over het vorige antwoord, niet iets nieuws.
  static let vorige = rx(#"(?<!\p{L})(er|ervan|hiervan|daarvan|hierover|daarover|dit|deze|dat|this|that|these|it|daraus|davon|darüber|dazu|das|dies)(?!\p{L})"#)
  static let onderwerpWoord = rx(#"(?<!\p{L})(over|about|on|über|zu|sur|sobre|su)\s+\S"#)
  /// "10 vragen", "15 questions", "20 Fragen", "met 12 kaarten".
  static let getal = rx(#"(?<!\d)(\d{1,2})\s*(vragen|questions|fragen|kaarten|kaartjes|cards|karten|woorden|words|wörter|questions|preguntas)"#)
  /// Een uitleg óver toetsen ("hoe maak ik een goede toets?", "wat is een quiz?") is een gewone vraag.
  static let vraagErover = rx(#"^\s*(hoe|wat|waarom|wanneer|how|what|why|when|wie|was|warum|wann)\b.*\?\s*$"#)

  /// Iets maken of laten doen: "maak", "geef me", "make", "erstelle". "Ik heb morgen een toets" is geen opdracht.
  static let maken = rx(#"(?<!\p{L})(maak|maken|geef|schrijf|bedenk|stel .{0,20}op|wil( graag)?|kun je|kan je|make|create|give|write|generate|build|can you|i want|i'd like|mach|erstell\p{L}*|gib|schreib|kannst du|fais|crée|créer|donne|haz|crea|dame|genera)(?!\p{L})"#)
  /// Zelf al een opdracht: "overhoor me", "quiz me", "frag mich ab".
  static let opdrachtWoord = rx(#"(?<!\p{L})(overhoor|test me|quiz me|frag mich ab|teste mich|interroge-moi)(?!\p{L})"#)

  /// Woordjes leren: "flitskaarten met 12 woorden Spaans" → "es". Dan krijgen de kaarten een andere opdracht dan feiten: met één
  /// voorbeeld voor beide liet Apple de planeten in het Spaans vertalen (modelproef 5 nov).
  static let talen: [(String, String)] = [("spaans|spanish|spanisch|espagnol|español", "es"), ("frans|french|französisch|français", "fr"),
    ("duits|german|deutsch|allemand|alemán", "de"), ("engels|english|englisch|anglais|inglés", "en"), ("italiaans|italian|italienisch|italien", "it"),
    ("portugees|portuguese|portugiesisch", "pt"), ("nederlands|dutch|niederländisch|néerlandais", "nl"), ("latijn|latin|latein", "la"),
    ("zweeds|swedish|schwedisch", "sv"), ("turks|turkish|türkisch", "tr")]
  static let woordWoord = rx(#"(?<!\p{L})(woord\p{L}*|vocab\p{L}*|words?|wörter|vokabeln|mots|palabras|parole|palavras|glosor|gloser|kelime)(?!\p{L})"#)
  static func woordjes(_ t: String) -> String? {
    guard treft(woordWoord, t) || treft(kaartenWoord, t) else { return nil }
    for (namen, code) in talen where treft(rx("(?<!\\p{L})(" + namen + ")(?!\\p{L})"), t) { return code }
    return nil
  }

  /// Wil je een oefentoets of flitskaarten? Dan welk soort, hoeveel, en of het over het vorige antwoord gaat.
  static func vraag(_ t: String) -> (soort: Soort, aantal: Int, vanVorige: Bool)? {
    guard !treft(vraagErover, t), treft(maken, t) || treft(opdrachtWoord, t) else { return nil }
    let soort: Soort
    if treft(kaartenWoord, t) { soort = .kaarten } else if treft(toetsWoord, t) { soort = .toets } else { return nil }
    let gevraagd = eerste(getal, t).flatMap(Int.init)
    let aantal = min(max(gevraagd ?? (soort == .toets ? 8 : 12), 3), soort == .toets ? 15 : 25)
    let vanVorige = !treft(onderwerpWoord, t) && (treft(vorige, t) || t.count < 30)
    return (soort, aantal, vanVorige)
  }

  // MARK: het model

  static func taalNaam(_ code: String) -> String {
    Locale(identifier: "en").localizedString(forLanguageCode: code) ?? "the language of the request"
  }

  /// De instructies voor een eigen sessie, zonder agenda- en zoekregels (zoals Vertaal.swift). Met een ingevuld voorbeeld:
  /// met <plekhouders> nam Apple de haakjes over en schreef het twaalf keer "¿Qué? → comida" (modelproef 5 nov).
  static func instructies(_ s: Soort, aantal: Int, taal: String, vraag: String = "") -> String {
    switch s {
    case .toets:
      return """
      You write practice tests for students. Write \(aantal) questions about the text the user gives. \
      Write everything in \(taalNaam(taal)). Every question asks about a different fact from the text; never ask the same \
      thing twice and never reuse the same options. Most questions have four short options and exactly one is correct; the \
      wrong options are believable but clearly wrong according to the text. About one in three questions is a statement to \
      judge, with the two options \(juistOnjuist(taal)[0]) and \(juistOnjuist(taal)[1]); make some statements false. Every \
      question has a hint that helps without giving the answer away. Only use what is in the text. The student does not see \
      the text: never mention "the text", a sentence or a line, in questions, hints or explanations. Statements must be \
      about a real fact, never obvious ("The king was a king"). No yes/no/unknown options. \
      The examples below are in English only to show the format: write everything in \(taalNaam(taal)). \
      Use exactly this format, nothing before or after. Example of two questions:
      TITLE: The water cycle

      Q: What makes water evaporate from the sea?
      A) The wind
      B) The heat of the sun
      C) The moon
      D) Salt in the water
      ANSWER: B
      HINT: Think of what gets warm on a summer day.
      WHY: The sun warms the water, so it turns into water vapour.

      Q: Clouds are made of tiny drops of water.
      A) \(juistOnjuist(taal)[0])
      B) \(juistOnjuist(taal)[1])
      ANSWER: A
      HINT: Think of what falls out of a cloud.
      WHY: Water vapour cools down high in the air and turns into tiny drops: a cloud.
      """
    case .kaarten:
      if let doel = woordjes(vraag), doel != taal {
        let (a, b) = (voorbeeldWoorden[taal] ?? voorbeeldWoorden["en"]!, voorbeeldWoorden[doel] ?? voorbeeldWoorden["en"]!)
        return """
        You make a word list for learning \(taalNaam(doel)). Make \(aantal) flashcards with common, different words about the topic \
        the user asks for; never repeat a word and never make variations of one word. The front is the word in \(taalNaam(taal)) \
        with its article, the back is the same word in \(taalNaam(doel)) with its article. Use exactly this format, nothing before or after. \
        Example of two cards about fruit:
        TITLE: \(taalNaam(doel)): fruit

        FRONT: \(a.0)
        BACK: \(b.0)

        FRONT: \(a.1)
        BACK: \(b.1)
        """
      }
      return """
      You make flashcards for studying. Make \(aantal) flashcards from the request or text the user gives, each about a \
      different thing; never repeat a front. Write in \(taalNaam(taal)). The front is a short term or question, the back a \
      short answer of at most 15 words. Do not translate anything. Only use facts you are sure of. The example is in English \
      only to show the format. Use exactly this format, nothing before or after. Example of two cards about the human body:
      TITLE: The human body

      FRONT: The largest organ of the body
      BACK: The skin

      FRONT: Pumps blood through the body
      BACK: The heart
      """
    }
  }

  /// "de appel" en "de sinaasappel" per taal, voor het voorbeeld bij woordjes.
  static let voorbeeldWoorden: [String: (String, String)] = [
    "nl": ("de appel", "de sinaasappel"), "en": ("the apple", "the orange"), "de": ("der Apfel", "die Orange"), "fr": ("la pomme", "l'orange"),
    "es": ("la manzana", "la naranja"), "it": ("la mela", "l'arancia"), "pt": ("a maçã", "a laranja"), "sv": ("äpplet", "apelsinen"),
    "tr": ("elma", "portakal"), "la": ("malum", "malum aurantium")]

  /// Bij alleen een onderwerp eerst een korte uitleg, dan de toets daaruit: zonder tekst stelde Apple zeven keer "Welke rol
  /// speelde … tijdens de Franse Revolutie?" met dezelfde vier antwoorden; uit een tekst waren de vragen wel goed (5 nov).
  static func uitlegInstructies(taal: String) -> String {
    "You explain a school topic clearly and correctly. Write in \(taalNaam(taal)). Give about 12 short sentences, each with one concrete, well-known fact (who, what, when, why, how). Only facts you are sure of. No introduction, no headings, no questions."
  }

  /// Wat het model krijgt: het onderwerp, of de tekst om van te leren.
  /// De taal staat er nog eens achter: met alleen de instructies schreef Apple Spaanse woordjes met een Engelse vertaling op
  /// een Nederlandse vraag (modelproef 5 nov).
  static func opdracht(_ vraag: String, bron: String?, taal: String, soort: Soort) -> String {
    // Alleen bij flitskaarten: bij een toets schreef Apple dan "**Vraag 1:**" en "**Antwoord:** B" (modelproef 5 nov).
    let slot = soort == .kaarten ? "\n\nWrite in \(taalNaam(taal))." : ""
    // Zonder tekst (ook als de uitleg leeg bleef): zeggen dat er geen tekst is. Anders weigerde Gemma: "de tekst ontbreekt".
    guard let bron, !bron.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      return "Topic: \(vraag)\n\nThere is no text: use well-known facts about this topic that you are sure of." + slot
    }
    return "Request: \(vraag)\n\nText to learn from:\n\(bron)" + slot
  }

  // MARK: lezen

  static let titelRegel = rx(#"^\W*(title|titel|titre|título|titolo)\s*[*_]*\s*[:：]\s*(.+)$"#)
  static let vraagRegel = rx(#"^\W*(?:q|question|vraag|frage)\s*\d*\s*[*_]*\s*[:.)：]\s*(.+)$|^\s*\**\s*(?:\d{1,2})[.)]\s+(.+)$"#)
  static let optieRegel = rx(#"^\s*\**\s*([A-Fa-f])\s*[).:]\s*(.+)$"#)
  static let goedRegel = rx(#"^\W*(?:answer|correct answer|correct|antwoord|juiste antwoord|goed|antwort|richtig|réponse|respuesta|risposta)\s*[*_]*\s*[:：]\s*[*_\s]*\(?([A-Fa-f])\b"#)
  static let uitlegRegel = rx(#"^\W*(?:why|explanation|uitleg|waarom|toelichting|erklärung|warum|pourquoi|explication|explicación|por qué)\s*[*_]*\s*[:：]\s*(.+)$"#)
  static let hintRegel = rx(#"^\W*(?:hint|tip|hinweis|indice|pista|suggerimento|dica)\s*[*_]*\s*[:：]\s*(.+)$"#)
  static let voorRegel = rx(#"^\W*(?:front|voor(?:kant)?|vorderseite|recto|anverso)\s*[*_]*\s*[:：]\s*(.+)$"#)
  static let achterRegel = rx(#"^\W*(?:back|achter(?:kant)?|rückseite|verso|reverso)\s*[*_]*\s*[:：]\s*(.+)$"#)

  static func schoon(_ t: String) -> String {
    var s = latex(t).replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "")
    s = s.trimmingCharacters(in: .whitespaces)
    // "<Mercury>": de haakjes van een plekhouder.
    if s.hasPrefix("<"), s.hasSuffix(">"), !s.dropFirst().dropLast().contains("<") { s = String(s.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces) }
    // "B) 1789 ✓" of "(correct)" achter een optie: het merkje weg; ANSWER zegt welke het is.
    for weg in [" ✓", "✓", " ✔", "(correct)", "(juist)", "(goed)", "(richtig)"] { s = s.replacingOccurrences(of: weg, with: "") }
    return s.trimmingCharacters(in: .whitespaces)
  }

  /// Gemma schreef formules in LaTeX ("$\\text{CO}_2$", modelproef 5 nov): gewone tekst met subscript, CO₂.
  static let latexTekst = rx(#"\\(?:text|mathrm|textbf)\{([^}]*)\}"#)
  static let sub = rx(#"_\{?(\d+)\}?"#), sup = rx(#"\^\{?(\d+)\}?"#)
  static func latex(_ t: String) -> String {
    guard t.contains("$") || t.contains("\\") else { return t }
    var s = latexTekst.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: "$1")
    s = s.replacingOccurrences(of: "\\rightarrow", with: "→").replacingOccurrences(of: "\\to", with: "→").replacingOccurrences(of: "\\times", with: "×")
    func cijfers(_ r: NSRegularExpression, _ tabel: [Character]) {
      while let m = r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let heel = Range(m.range, in: s), let g = Range(m.range(at: 1), in: s) {
        s.replaceSubrange(heel, with: String(s[g].compactMap { $0.wholeNumberValue.map { tabel[$0] } }))
      }
    }
    cijfers(sub, Array("₀₁₂₃₄₅₆₇₈₉")); cijfers(sup, Array("⁰¹²³⁴⁵⁶⁷⁸⁹"))
    return s.replacingOccurrences(of: "$", with: "").replacingOccurrences(of: "\\", with: "")
  }
  /// "Juist of Onjuist: …" voor een stelling: de knoppen zeggen dat al.
  static let stellingKop = rx(#"^\s*(juist of onjuist|waar of niet waar|true or false|richtig oder falsch|vrai ou faux|verdadero o falso)\s*[:?.]\s*"#)
  /// Een voorbeeldregel die als kaart meekwam ("Dutch word + Article (e.g., De appel)").
  static let voorbeeldRegel = rx(#"(?<!\p{L})(e\.g\.|bijv\.|bijvoorbeeld|z\.b\.|article|lidwoord|artikel|placeholder)(?!\p{L})"#)

  /// Wat het model schreef → een toets of kaarten. Nil als er te weinig bruikbaars in stond (minder dan 3).
  static func lees(_ ruw: String, soort: Soort, standaardTitel: String) -> Ding? {
    // Het denkdeel van Gemma ("<|channel>thought … <channel|>") hoort niet bij het antwoord.
    var tekst = ruw
    if let eind = tekst.range(of: "<channel|>") { tekst = String(tekst[eind.upperBound...]) }
    var titel = ""
    var vragen: [Vraag] = []
    var kaarten: [Kaart] = []
    var v: Vraag?
    var voor: String?
    var gemarkeerd: Int?
    func sluitVraag() {
      guard var x = v else { return }
      if x.goed < 0, let g = gemarkeerd { x.goed = g }
      vragen.append(x)
      v = nil; gemarkeerd = nil
    }
    for ruw in tekst.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: .newlines) {
      let r = ruw.trimmingCharacters(in: .whitespaces)
      if r.isEmpty || r.hasPrefix("<!--") { continue }
      if titel.isEmpty, let t = eerste(titelRegel, r, groep: 2) { titel = schoon(t); continue }
      switch soort {
      case .toets:
        if let g = eerste(goedRegel, r), v != nil {
          v!.goed = Int(g.uppercased().unicodeScalars.first!.value) - 65
          continue
        }
        if let u = eerste(uitlegRegel, r), v != nil { v!.uitleg = schoon(u); continue }
        if let h = eerste(hintRegel, r), v != nil { v!.hint = schoon(h); continue }
        if let o = eerste(optieRegel, r, groep: 2), v != nil {
          let letter = Int((eerste(optieRegel, r) ?? "A").uppercased().unicodeScalars.first!.value) - 65
          // Alleen de volgende letter: "A) …" midden in een vraag hoort er niet bij.
          if letter == v!.opties.count {
            if o.contains("✓") || o.contains("✔") || o.lowercased().contains("(correct)") { gemarkeerd = letter }
            v!.opties.append(schoon(o)); continue
          }
        }
        let m = vraagRegel.firstMatch(in: r, range: NSRange(r.startIndex..., in: r))
        if let m, let g = Range(m.range(at: 1), in: r) ?? Range(m.range(at: 2), in: r) {
          sluitVraag()
          v = Vraag(vraag: schoon(String(r[g])), opties: [], goed: -1, uitleg: "")
          continue
        }
        // Een vraag die over twee regels doorloopt.
        if var x = v, x.opties.isEmpty { x.vraag += " " + schoon(r); v = x }
      case .kaarten:
        if let f = eerste(voorRegel, r) { voor = schoon(f); continue }
        if let b = eerste(achterRegel, r), let f = voor {
          let a = schoon(b)
          kaarten.append(Kaart(voor: f, achter: a))
          voor = nil
        }
      }
    }
    sluitVraag()
    return netjes(Ding(soort: soort, titel: titel.isEmpty ? standaardTitel : titel, vragen: vragen, kaarten: kaarten))
  }

  /// Wat het model ook gaf: schoonmaken en alleen houden wat klopt. Nil als er
  /// minder dan 3 overblijven.
  static func netjes(_ d: Ding) -> Ding? {
    var uit = d
    uit.titel = schoon(d.titel)
    uit.vragen = []
    for var x in d.vragen {
      x.vraag = schoon(x.vraag); x.opties = x.opties.map(schoon); x.uitleg = schoon(x.uitleg); x.hint = schoon(x.hint)
      if x.stelling { x.vraag = stellingKop.stringByReplacingMatches(in: x.vraag, range: NSRange(x.vraag.startIndex..., in: x.vraag), withTemplate: "") }
      // Een hint die het antwoord voorzegt is geen hint.
      if !x.stelling, x.opties.indices.contains(x.goed), x.opties[x.goed].count >= 3,
         x.hint.lowercased().contains(x.opties[x.goed].lowercased()) { x.hint = "" }
      let set = Set(x.opties.map { $0.lowercased() })
      // Twee tot zes opties, de goede bestaat, geen lege of dubbele opties.
      guard (2...6).contains(x.opties.count), x.opties.indices.contains(x.goed), !x.vraag.isEmpty, set.count == x.opties.count,
            !set.contains("") else { continue }
      // De uitleg moet het goede antwoord steunen, meer dan een fout antwoord (Apple gaf "Het DNA zorgt ervoor dat de cel in
      // en uit kan gaan" met als uitleg "De celkern bevat het DNA", modelproef 5 nov).
      // Een hint die naar "de tekst" of "de derde zin" wijst (de leerling ziet die tekst niet), of die de vraag of de uitleg
      // bijna herhaalt, is geen hint (modelproef 5 nov).
      if treft(tekstVerwijzing, x.hint) || lijkt(x.hint, op: x.vraag) >= 0.7 || lijkt(x.hint, op: x.uitleg) >= 0.8 { x.hint = "" }
      // Geen ja/nee/onbekend als meerkeuze ("Was Lodewijk XVI een absolute monarch? → Onbekend").
      if !x.stelling, x.opties.contains(where: { treft(jaNee, $0) }) { continue }
      if treft(tekstVerwijzing, x.vraag) || treft(tekstVerwijzing, x.uitleg) { continue }
      if x.stelling {
        // Een stelling moet een uitleg hebben die erbij past: bij Juist dezelfde feiten, bij Onjuist niet letterlijk dezelfde
        // zin (dan spreekt het model zichzelf tegen: de goede formule van fotosynthese als Onjuist).
        guard !x.uitleg.isEmpty else { continue }
        let zelfde = lijkt(x.vraag, op: x.uitleg)
        if x.goed == 1, zelfde >= 0.8 { continue }
        if x.goed == 0, zelfde < 0.25 { continue }
      } else if !gesteund(x) { continue }
      // Niet twee keer dezelfde vraag, dezelfde set antwoorden of hetzelfde goede antwoord (Apple herhaalde zich, 5 nov).
      // Bij stellingen alleen dezelfde bewering: die hebben allemaal Juist/Onjuist.
      guard !uit.vragen.contains(where: { $0.vraag.lowercased() == x.vraag.lowercased()
        || (!x.stelling && !$0.stelling && (Set($0.opties.map { $0.lowercased() }) == set || $0.opties[$0.goed].lowercased() == x.opties[x.goed].lowercased())) })
      else { continue }
      uit.vragen.append(x)
    }
    uit.kaarten = []
    for k in d.kaarten {
      let f = schoon(k.voor), a = schoon(k.achter)
      // Geen lege of dubbele voorkant, en voor en achter niet hetzelfde.
      guard !f.isEmpty, !a.isEmpty, f.lowercased() != a.lowercased(), !uit.kaarten.contains(where: { $0.voor.lowercased() == f.lowercased() }) else { continue }
      // Geen voorbeeldregel en geen achterkant die doorpraat ("Saturn (or Jupiter, depending on current count, …)").
      guard !treft(voorbeeldRegel, f + " " + a), a.split(separator: " ").count <= 20, f.split(separator: " ").count <= 25 else { continue }
      uit.kaarten.append(Kaart(voor: f, achter: a))
    }
    return uit.aantal >= 3 ? uit : nil
  }

  /// Woorden die iets zeggen: drie letters of meer (of een getal), zonder "het", "deze", "with". Met "het" erbij telde
  /// "In het membraan" even zwaar als "In de celkern" bij de uitleg "Het DNA zit in de celkern".
  static let vulwoorden: Set<String> = ["het", "een", "van", "met", "die", "dat", "aan", "uit", "bij", "om", "the", "and", "for", "are", "was",
    "its", "der", "das", "den", "dem", "des", "und", "ist", "les", "une", "est", "los", "las", "con", "por", "deze", "voor", "zijn", "werd", "worden", "wordt", "door", "naar", "maar", "ook", "niet", "heeft", "hebben",
    "with", "from", "that", "this", "they", "their", "have", "been", "were", "which", "eine", "einen", "einer", "nicht", "sind", "wird", "wurde", "durch"]
  static func woorden(_ t: String) -> Set<String> {
    Set(t.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
      .filter { ($0.count >= 3 && !vulwoorden.contains($0)) || $0.allSatisfy(\.isNumber) })
  }
  static let tekstVerwijzing = rx(#"(?<!\p{L})(de tekst|het tekstje|in de tekst|the text|im text|dem text|le texte|el texto|(eerste|tweede|derde|vierde|vijfde|zesde|zevende|achtste|negende|tiende|first|second|third|\d+(e|de|th)) (zin|regel|sentence|line|satz))(?!\p{L})"#)
  static let jaNee = rx(#"^\s*(ja|nee|yes|no|nein|oui|non|sí|si|onbekend|onduidelijk|unknown|unclear|unbekannt|weet ik niet)\s*\.?\s*$"#)
  /// Hoeveel van de woorden van a staan ook in b (0…1).
  static func lijkt(_ a: String, op b: String) -> Double {
    let wa = woorden(a); guard !wa.isEmpty else { return 0 }
    return Double(wa.intersection(woorden(b)).count) / Double(wa.count)
  }

  /// Steunt de uitleg het goede antwoord? Per optie de woorden die niet in alle opties staan; het goede antwoord moet er in de
  /// uitleg minstens zoveel van hebben als elk fout antwoord, en meer dan geen. Zonder uitleg, of met opties zonder eigen woorden: niet te zeggen, blijft.
  static func gesteund(_ v: Vraag) -> Bool {
    guard !v.uitleg.isEmpty, v.opties.indices.contains(v.goed) else { return true }
    let per = v.opties.map(woorden)
    let gedeeld = per.dropFirst().reduce(per[0]) { $0.intersection($1) }
    let eigen = per.map { $0.subtracting(gedeeld) }
    guard eigen.allSatisfy({ !$0.isEmpty }) else { return true }
    let uitleg = woorden(v.uitleg)
    let score = eigen.map { $0.intersection(uitleg).count }
    return score[v.goed] > 0 && score.allSatisfy { $0 <= score[v.goed] }
  }

  /// De opties in een andere volgorde: kleine modellen zetten het goede antwoord bijna altijd bij B. Vast per vraag (dezelfde
  /// toets geeft dezelfde volgorde), en gebeurt één keer, vóór het bewaren.
  static func geschud(_ d: Ding) -> Ding {
    var d = d
    d.vragen = d.vragen.enumerated().map { (i, v) in
      if v.stelling { return v }
      var g = Generator(zaad: UInt64(truncatingIfNeeded: v.vraag.unicodeScalars.reduce(UInt64(i + 7)) { $0 &* 31 &+ UInt64($1.value) }))
      let volgorde = Array(v.opties.indices).shuffled(using: &g)
      return Vraag(vraag: v.vraag, opties: volgorde.map { v.opties[$0] }, goed: volgorde.firstIndex(of: v.goed) ?? v.goed, uitleg: v.uitleg, hint: v.hint)
    }
    return d
  }
  struct Generator: RandomNumberGenerator {
    var zaad: UInt64
    mutating func next() -> UInt64 { zaad &+= 0x9E3779B97F4A7C15; var z = zaad; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
  }

  // MARK: bewaren in het gesprek

  static func merk(_ s: Soort) -> String { "<!-- melo:\(s.rawValue) -->" }

  /// Het antwoord zoals het in het gesprek staat en bewaard wordt: merkteken + het vaste formaat.
  static func alsTekst(_ d: Ding) -> String {
    var r = [merk(d.soort), "TITLE: \(d.titel)", ""]
    for v in d.vragen {
      r.append("Q: \(v.vraag)")
      for (i, o) in v.opties.enumerated() { r.append("\(Character(UnicodeScalar(65 + i)!))) \(o)") }
      r.append("ANSWER: \(Character(UnicodeScalar(65 + v.goed)!))")
      if !v.hint.isEmpty { r.append("HINT: \(v.hint)") }
      if !v.uitleg.isEmpty { r.append("WHY: \(v.uitleg)") }
      r.append("")
    }
    for k in d.kaarten { r += ["FRONT: \(k.voor)", "BACK: \(k.achter)", ""] }
    return r.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Een bericht uit het gesprek: is het een toets of kaarten? (Alleen met het merkteken, nooit zomaar een antwoord.)
  static func uitBericht(_ tekst: String) -> Ding? {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    for s in [Soort.toets, .kaarten] where t.hasPrefix(merk(s)) { return lees(t, soort: s, standaardTitel: "Melo") }
    return nil
  }

  /// Leesbare tekst, om te kopiëren of te delen als tekst: de vragen, en de antwoorden onderaan.
  static func leesbaar(_ d: Ding, taal: String) -> String {
    let w = Woorden(taal)
    var r = ["**\(d.titel)**", ""]
    if d.soort == .toets {
      for (i, v) in d.vragen.enumerated() {
        r.append("\(i + 1). \(v.vraag)")
        for (j, o) in v.opties.enumerated() { r.append("   \(Character(UnicodeScalar(65 + j)!))) \(o)") }
        r.append("")
      }
      r.append("**\(w.antwoorden)**")
      for (i, v) in d.vragen.enumerated() { r.append("\(i + 1). \(Character(UnicodeScalar(65 + v.goed)!))" + (v.uitleg.isEmpty ? "" : ": \(v.uitleg)")) }
    } else {
      for k in d.kaarten { r.append("• \(k.voor): \(k.achter)") }
    }
    return r.joined(separator: "\n")
  }

  // MARK: de pagina

  struct Woorden: Encodable {
    var vraag, van, volgende, uitslag, opnieuw, alleenFout, goed, fout, uitlegKop, antwoorden, tikOmTeDraaien, kendeIk, nogNiet,
        kaart, klaarKaarten, nogEens, alles, allesGoed, goedVan, hint, toonAntwoord, verbergAntwoord, vorige: String
    init(_ taal: String) {
      switch taal {
      case "nl":
        (vraag, van, volgende, uitslag, opnieuw, alleenFout) = ("Vraag", "van", "Volgende", "Bekijk je score", "Opnieuw", "Alleen de foute")
        (goed, fout, uitlegKop, antwoorden) = ("Goed", "Niet goed", "Uitleg", "Antwoorden")
        (tikOmTeDraaien, kendeIk, nogNiet, kaart) = ("Tik om te draaien", "Kende ik", "Nog niet", "Kaart")
        (klaarKaarten, nogEens, alles, allesGoed, goedVan) = ("kaarten kende je", "Oefen de rest", "Opnieuw", "alles goed", "goed")
        (hint, toonAntwoord, verbergAntwoord, vorige) = ("Hint", "Toon antwoord", "Verberg antwoord", "Vorige")
      case "de":
        (vraag, van, volgende, uitslag, opnieuw, alleenFout) = ("Frage", "von", "Weiter", "Ergebnis ansehen", "Nochmal", "Nur die falschen")
        (goed, fout, uitlegKop, antwoorden) = ("Richtig", "Nicht richtig", "Erklärung", "Antworten")
        (tikOmTeDraaien, kendeIk, nogNiet, kaart) = ("Tippen zum Umdrehen", "Wusste ich", "Noch nicht", "Karte")
        (klaarKaarten, nogEens, alles, allesGoed, goedVan) = ("Karten gewusst", "Den Rest üben", "Alles nochmal", "Alles richtig", "richtig")
        (hint, toonAntwoord, verbergAntwoord, vorige) = ("Tipp", "Antwort zeigen", "Antwort verbergen", "Zurück")
      default:
        (vraag, van, volgende, uitslag, opnieuw, alleenFout) = ("Question", "of", "Next", "See your score", "Try again", "Only the wrong ones")
        (goed, fout, uitlegKop, antwoorden) = ("Correct", "Not quite", "Why", "Answers")
        (tikOmTeDraaien, kendeIk, nogNiet, kaart) = ("Tap to flip", "Knew it", "Not yet", "Card")
        (klaarKaarten, nogEens, alles, allesGoed, goedVan) = ("cards you knew", "Practise the rest", "Start over", "All correct", "correct")
        (hint, toonAntwoord, verbergAntwoord, vorige) = ("Hint", "Show answer", "Hide answer", "Previous")
      }
    }
  }

  struct Inhoud: Encodable {
    let soort: String, titel: String, intro: String, vragen: [Vraag], kaarten: [Kaart], woorden: Woorden
  }

  /// JSON dat veilig in een <script> staat: geen </script>, geen <!--, geen U+2028.
  static func json<T: Encodable>(_ x: T) -> String {
    let e = JSONEncoder()
    e.outputFormatting = [.sortedKeys]
    let s = String(data: (try? e.encode(x)) ?? Data("{}".utf8), encoding: .utf8) ?? "{}"
    return s.replacingOccurrences(of: "<", with: "\\u003c").replacingOccurrences(of: ">", with: "\\u003e")
      .replacingOccurrences(of: "&", with: "\\u0026").replacingOccurrences(of: "\u{2028}", with: "\\u2028").replacingOccurrences(of: "\u{2029}", with: "\\u2029")
  }
  static func html(tekst t: String) -> String {
    t.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
  }

  /// De hele pagina, los te openen (ook in Safari, na Deel). Niets van buiten: geen lettertype, geen script, geen beeld.
  static func pagina(_ d: Ding, taal: String) -> String {
    let inhoud = Inhoud(soort: d.soort.rawValue, titel: d.titel, intro: intro(d, taal: taal), vragen: d.vragen, kaarten: d.kaarten, woorden: Woorden(taal))
    return """
    <!doctype html>
    <html lang="\(html(tekst: taal))"><head><meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
    <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src data:; form-action 'none'; base-uri 'none'">
    <meta name="color-scheme" content="light dark">
    <title>\(html(tekst: d.titel))</title>
    <style>\(stijl)</style></head>
    <body><main id="app"></main>
    <script id="inhoud" type="application/json">\(json(inhoud))</script>
    <script>\(script)</script>
    </body></html>
    """
  }

  /// De zin boven de toets of de kaarten (ook in de app, InteractiefKaart.intro).
  static func intro(_ d: Ding, taal: String) -> String {
    let n = d.aantal, st = d.vragen.contains(where: \.stelling)
    switch (taal, d.soort) {
    case ("nl", .kaarten): return "\(n) kaarten. Bedenk eerst zelf het antwoord, draai dan om."
    case ("de", .kaarten): return "\(n) Karten. Überlege erst selbst, dann umdrehen."
    case (_, .kaarten): return "\(n) cards. Think of the answer first, then flip."
    case ("nl", _): return st ? "\(n) vragen: meerkeuze en juist of onjuist. Probeer het eerst zonder je boek." : "\(n) meerkeuzevragen. Probeer het eerst zonder je boek."
    case ("de", _): return st ? "\(n) Fragen: Multiple Choice und richtig oder falsch. Versuch es erst ohne Buch." : "\(n) Multiple-Choice-Fragen. Versuch es erst ohne Buch."
    default: return st ? "\(n) questions: multiple choice and true or false. Try it without your book first." : "\(n) multiple-choice questions. Try it without your book first."
    }
  }

  /// Hetzelfde ontwerp als in de app (InteractiefKaart.swift), naar ChatGPT: kop, één zin, een wit vlak met een haarlijn.
  static let stijl = """
  :root { --bg:#ffffff; --tekst:#0a0a0a; --zacht:#6b6b70; --vlak:#f2f2f4; --rand:rgba(0,0,0,.12); --blauw:#0C88FE;
          --goed:#22b14c; --fout:#ec3b3b; --knop:#0a0a0a; --knoptekst:#ffffff; }
  @media (prefers-color-scheme: dark) { :root { --bg:#000000; --tekst:#f5f5f7; --zacht:#9a9aa0; --vlak:#1c1c1e; --rand:rgba(255,255,255,.16);
          --knop:#f5f5f7; --knoptekst:#000000; } }
  * { box-sizing:border-box; -webkit-tap-highlight-color:transparent; }
  html,body { margin:0; background:var(--bg); color:var(--tekst); font:17px/1.45 -apple-system, BlinkMacSystemFont, "SF Pro Text", system-ui, sans-serif; }
  main { max-width:600px; margin:0 auto; padding:max(28px, env(safe-area-inset-top)) 20px max(28px, env(safe-area-inset-bottom)); }
  h1 { font-size:26px; line-height:1.2; letter-spacing:-.4px; font-weight:600; margin:0 0 10px; }
  .intro { color:var(--zacht); margin:0 0 18px; }
  .vlak { border:1px solid var(--rand); border-radius:22px; padding:18px; background:var(--bg); }
  button { font:inherit; color:inherit; cursor:pointer; background:none; border:0; padding:0; }
  button:disabled { cursor:default; opacity:.35; }
  .rij { display:flex; align-items:center; gap:6px; color:var(--zacht); font-size:15px; margin-bottom:12px; }
  .rij .pijl { width:28px; height:32px; font-size:20px; color:var(--zacht); }
  .rij .ruim { flex:1; }
  .rij .hint { height:30px; padding:0 12px; border:1px solid var(--rand); border-radius:15px; font-size:14px; color:var(--zacht); }
  .vraag { font-size:18px; font-weight:500; margin:0 0 10px; }
  .hinttekst { color:var(--zacht); font-size:15px; margin:-2px 0 10px; }
  .optie { display:flex; gap:14px; align-items:center; width:100%; text-align:left; padding:6px 0; }
  .optie b { flex:none; width:32px; height:32px; border-radius:50%; border:1px solid var(--rand); display:grid; place-items:center; font-size:14px; font-weight:500; color:var(--zacht); }
  .optie.goed b { background:var(--goed); border-color:var(--goed); color:#fff; }
  .optie.fout b { background:var(--fout); border-color:var(--fout); color:#fff; }
  .optie.weg span { color:var(--zacht); }
  .optie:disabled { opacity:1; }
  .uitleg { margin-top:12px; padding:14px; background:var(--vlak); border-radius:14px; font-size:15px; }
  .uitleg strong { display:block; margin-bottom:2px; }
  .uitleg strong.goed { color:var(--goed); } .uitleg strong.fout { color:var(--fout); }
  .onder { display:flex; justify-content:flex-end; gap:10px; margin-top:16px; }
  .onder.tussen { justify-content:space-between; }
  .pil { height:40px; padding:0 18px; border-radius:20px; border:1px solid var(--rand); font-size:15px; font-weight:500; }
  .pil.vol { background:var(--knop); color:var(--knoptekst); border-color:transparent; }
  .pil.breed { width:100%; margin-top:14px; }
  .score { display:flex; align-items:baseline; gap:8px; margin-bottom:8px; }
  .score .getal { font-size:44px; font-weight:700; letter-spacing:-1px; }
  .score span { color:var(--zacht); }
  .gemist { padding:10px 0; border-top:1px solid var(--rand); font-size:15px; }
  .gemist em { display:block; font-style:normal; font-weight:500; color:var(--goed); margin-top:2px; }
  .kop { display:flex; justify-content:space-between; align-items:baseline; margin-bottom:12px; }
  .kop strong { font-size:16px; } .kop span { color:var(--zacht); font-size:15px; }
  .balk { display:flex; gap:4px; margin-bottom:14px; } .balk i { flex:1; height:4px; border-radius:2px; background:var(--rand); }
  .balk i.aan { background:var(--blauw); }
  .kaart { width:100%; min-height:210px; border-radius:16px; background:var(--vlak); display:flex; flex-direction:column; align-items:center;
           justify-content:center; gap:10px; padding:24px; text-align:center; }
  .kaart .groot { font-size:28px; font-weight:600; }
  .kaart .groot.om { color:var(--blauw); }
  .kaart .klein { font-size:19px; font-weight:500; }
  .kaart .tik { font-size:12px; font-weight:500; color:var(--blauw); background:rgba(12,136,254,.1); border-radius:10px; padding:4px 10px; }
  """

  static let script = """
  (function () {
    var d = JSON.parse(document.getElementById('inhoud').textContent), w = d.woorden, app = document.getElementById('app');
    function el(tag, cls, tekst) { var e = document.createElement(tag); if (cls) e.className = cls; if (tekst != null) e.textContent = tekst; return e; }
    function pil(tekst, vol, fn) { var b = el('button', 'pil' + (vol ? ' vol' : ''), tekst); b.addEventListener('click', fn); return b; }
    app.appendChild(el('h1', '', d.titel)); app.appendChild(el('p', 'intro', d.intro));
    var vlak = el('div', 'vlak'); app.appendChild(vlak);
    function leeg() { vlak.textContent = ''; }

    function toets() {
      var lijst = d.vragen.map(function (_, i) { return i; }), plek = 0, gekozen = {}, klaar = false;
      function teken() {
        leeg();
        if (klaar) return score();
        var n = lijst[plek], v = d.vragen[n], a = gekozen[n];
        var rij = el('div', 'rij');
        var terug = el('button', 'pijl', '‹'); terug.disabled = plek === 0; terug.onclick = function () { plek--; teken(); };
        var verder = el('button', 'pijl', '›'); verder.disabled = a == null || plek + 1 >= lijst.length; verder.onclick = function () { plek++; teken(); };
        rij.appendChild(terug); rij.appendChild(el('span', '', (plek + 1) + ' ' + w.van + ' ' + lijst.length)); rij.appendChild(verder);
        rij.appendChild(el('span', 'ruim'));
        var hintVak = null;
        if (v.hint && a == null) {
          var h = el('button', 'hint', w.hint);
          h.onclick = function () { hintVak.hidden = !hintVak.hidden; };
          rij.appendChild(h);
        }
        vlak.appendChild(rij);
        vlak.appendChild(el('p', 'vraag', v.vraag));
        if (v.hint && a == null) { hintVak = el('p', 'hinttekst', v.hint); hintVak.hidden = true; vlak.appendChild(hintVak); }
        v.opties.forEach(function (o, j) {
          var b = el('button', 'optie'), goed = a != null && j === v.goed, fout = a === j && j !== v.goed;
          if (goed) b.classList.add('goed'); else if (fout) b.classList.add('fout'); else if (a != null) b.classList.add('weg');
          b.appendChild(el('b', '', goed ? '✓' : fout ? '✕' : String.fromCharCode(65 + j))); b.appendChild(el('span', '', o));
          if (a == null) b.onclick = function () { gekozen[n] = j; teken(); }; else b.disabled = true;
          vlak.appendChild(b);
        });
        if (a != null) {
          var u = el('div', 'uitleg'); u.appendChild(el('strong', a === v.goed ? 'goed' : 'fout', a === v.goed ? w.goed : w.fout));
          if (v.uitleg) u.appendChild(el('span', '', v.uitleg)); vlak.appendChild(u);
        }
        var onder = el('div', 'onder'), knop = pil(plek + 1 < lijst.length ? w.volgende : w.uitslag, a != null, function () {
          if (plek + 1 < lijst.length) plek++; else klaar = true; teken();
        });
        knop.disabled = a == null; onder.appendChild(knop); vlak.appendChild(onder);
      }
      function score() {
        var fout = lijst.filter(function (x) { return gekozen[x] !== d.vragen[x].goed; }), goed = lijst.length - fout.length;
        var s = el('div', 'score'); s.appendChild(el('span', 'getal', goed + '/' + lijst.length)); s.appendChild(el('span', '', fout.length ? w.goedVan : w.allesGoed));
        vlak.appendChild(s);
        fout.forEach(function (x) { var v = d.vragen[x], g = el('div', 'gemist', v.vraag); g.appendChild(el('em', '', v.opties[v.goed])); vlak.appendChild(g); });
        var onder = el('div', 'onder');
        if (fout.length) onder.appendChild(pil(w.alleenFout, false, function () { fout.forEach(function (x) { delete gekozen[x]; }); lijst = fout; plek = 0; klaar = false; teken(); }));
        onder.appendChild(pil(w.opnieuw, true, function () { gekozen = {}; lijst = d.vragen.map(function (_, i) { return i; }); plek = 0; klaar = false; teken(); }));
        vlak.appendChild(onder);
      }
      teken();
    }

    function kaarten() {
      var plek = 0, om = false, n = d.kaarten.length;
      function teken() {
        leeg(); var k = d.kaarten[plek];
        var kop = el('div', 'kop'); kop.appendChild(el('strong', '', w.kaart + ' ' + (plek + 1) + ' ' + w.van + ' ' + n));
        kop.appendChild(el('span', '', Math.round((plek + 1) / n * 100) + '%')); vlak.appendChild(kop);
        var balk = el('div', 'balk'); for (var i = 0; i < Math.min(n, 16); i++) { var s = el('i'); if (i <= plek * Math.min(n, 16) / n) s.className = 'aan'; balk.appendChild(s); }
        vlak.appendChild(balk);
        var c = el('button', 'kaart');
        if (om) { c.appendChild(el('span', 'groot om', k.achter)); c.appendChild(el('span', 'klein', k.voor)); }
        else { c.appendChild(el('span', 'groot', k.voor)); c.appendChild(el('span', 'tik', w.tikOmTeDraaien)); }
        c.onclick = function () { om = !om; teken(); }; vlak.appendChild(c);
        var t = pil(om ? w.verbergAntwoord : w.toonAntwoord, false, function () { om = !om; teken(); }); t.classList.add('breed'); vlak.appendChild(t);
        var onder = el('div', 'onder tussen');
        var v = pil('‹ ' + w.vorige, false, function () { om = false; plek--; teken(); }); v.disabled = plek === 0;
        onder.appendChild(v);
        onder.appendChild(pil(plek + 1 < n ? w.volgende + ' ›' : w.alles, true, function () { om = false; plek = plek + 1 < n ? plek + 1 : 0; teken(); }));
        vlak.appendChild(onder);
      }
      teken();
    }

    if (d.soort === 'kaarten') kaarten(); else toets();
  })();
  """

  // MARK: bestand

  /// De pagina als .html in tmp van de app (zoals Bestanden.swift), om te delen: opent in Safari en in elke browser.
  static func bestand(_ d: Ding, taal: String) throws -> URL {
    let map = FileManager.default.temporaryDirectory.appending(path: "Interactief", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    // "Spaanse woorden: eten" → "Spaanse woorden eten" (niet met twee spaties).
    let naam = d.titel.components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>\n")).joined(separator: " ")
      .split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ").prefix(60)
    let url = map.appending(path: (naam.isEmpty ? "Melo" : String(naam)) + ".html")
    try Data(pagina(d, taal: taal).utf8).write(to: url, options: [.atomic, .completeFileProtection])
    return url
  }
}
