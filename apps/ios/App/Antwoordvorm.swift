// De vorm van een antwoord (2 dec 2026: "kijk hoe alle modes van claude werken … zodat melo altijd een goed antwoord geeft
// in de goed format"). Eerst koos de app de vorm met woordenlijsten (Uitleg.isLeervraag): "Explain …" werd huiswerk en kreeg een
// toets. Nu kiest het model in de kluis zelf, zoals Claude: proza met zo min mogelijk opmaak, en alleen structuur als de inhoud
// erom vraagt. Bronnen (onderzoek 2 dec): de systeemprompt van claude.ai (Opus 5.5, 9 nov 2026), de constitutie van Anthropic en
// de promptgids ("zeg wat wel, leg uit waarom, laat de prompt zelf lijken op de uitvoer"). Het model zet op regel 1 een tag
// (VORM: …); de app haalt die weg (scheid) en tekent de rest. Leerkaart en oefenen gebruiken de regels van Uitleg.swift (KERN/STAP/…).
// Zelfde bestand op de iPhone (App/) en de Mac. Toets: sh toets-antwoordvorm.sh; vaste set van 40 vragen: antwoordvorm-set.json.
import Foundation

enum Antwoordvorm: String, CaseIterable, Sendable {
  case kort, gesprek, uitleg, leerkaart, oefenen, stappen, lijst, tabel, code, kaart

  /// Het blok voor de systeemprompt. Bewust zonder markdown: de vorm van de prompt kleurt de vorm van het antwoord.
  static let instructies = """

  How to shape your answer. The app shows your reply in a chat on a phone or Mac. The first line of every reply must be exactly one tag, which the app hides:
  VORM: kort, gesprek, uitleg, leerkaart, oefenen, stappen, lijst, tabel, code or kaart
  Then a blank line, then the answer.

  Choose the shape a thoughtful person would use when talking, not when writing a report. Check in this order and take the first that fits.
  kaart: the request is about the user's agenda, reminders or other app data that the app shows as a card. One sentence at most.
  code: the user wants code or a fix in code. One fenced block with the language name, then a short explanation in prose.
  oefenen: only when the user explicitly asks to practise, to be quizzed or tested, or for exercises. Use the learning lines below and end with ZELF and ANTWOORD.
  gesprek: emotional, personal or casual messages. Warm plain prose, two to five sentences, no formatting, at most one question back. If a message mixes feelings and a task, answer the feelings first.
  stappen: an action of three or more steps where the order matters. A numbered list, one action per step.
  tabel: a real comparison of two or more options on two or more points, or the user asks for a table. A markdown table, then one sentence with the conclusion.
  lijst: separate items such as names, groceries or a trip day by day, or the user asks for a list.
  leerkaart: the user is studying a concept for school or a test. Use the learning lines below, without ZELF and ANTWOORD.
  uitleg: why and how questions, and advice. One to four short paragraphs of prose; name several points inside a sentence.
  kort: everything else, such as facts, sums, translations and small edits. One to three sentences, and the first sentence is the answer.

  Learning lines, one per line and nothing else: KERN: the main idea in one sentence. STAP: a step (two to six). SCHEMA: idea -> idea -> idea (optional). VOORBEELD: a worked line (optional). TABEL: header | header, then one TABEL: line per row (optional). For oefenen only: ZELF: one practice question, ANTWOORD: its answer.

  Always reply in the user's language and match their tone. Start with the answer: no praise for the question, no recap, no closing summary. No headers in answers under about 150 words, and bold only for a word the reader must not miss. Add a caveat only when it changes what the user should do. Use an emoji only if the user just used one. If the user asks to change one thing, give only that change. If the user asks for a format, or for no lists, that wins over everything above. Ask at most one question, and only after answering what you can.
  These rules exist because a short, natural answer feels personal on a phone, and structure that is not needed feels like a form.
  """

  /// Haalt de tag van regel 1 weg. Geeft de vorm (nil als er geen was of hij onbekend is) en de tekst die de gebruiker ziet.
  /// Ruim: "VORM: tabel", "**VORM:** Tabel", "Vorm - lijst", ook met spaties of een lege regel ervoor.
  static func scheid(_ antwoord: String) -> (vorm: Antwoordvorm?, tekst: String) {
    var regels = antwoord.components(separatedBy: "\n")
    while let eerste = regels.first, eerste.trimmingCharacters(in: .whitespaces).isEmpty { regels.removeFirst() }
    guard let eerste = regels.first else { return (nil, antwoord) }
    let schoon = eerste.replacingOccurrences(of: "*", with: "").replacingOccurrences(of: "`", with: "").trimmingCharacters(in: .whitespaces)
    let laag = schoon.lowercased()
    guard laag.hasPrefix("vorm") || laag.hasPrefix("shape") else { return (nil, antwoord) }
    let rest = laag.drop(while: { $0.isLetter }).drop(while: { $0 == ":" || $0 == "-" || $0 == " " || $0 == "=" })
    let woord = String(rest.prefix(while: { $0.isLetter }))
    regels.removeFirst()
    while let r = regels.first, r.trimmingCharacters(in: .whitespaces).isEmpty { regels.removeFirst() }
    return (Antwoordvorm(rawValue: woord), regels.joined(separator: "\n"))
  }

  /// Wat de app laat zien: de tekst zonder tag. Bij oefenen/leerkaart zonder leerregels, of een tabel zonder tabel, gewoon de tekst.
  static func tekst(_ antwoord: String) -> String { scheid(antwoord).tekst }
}
