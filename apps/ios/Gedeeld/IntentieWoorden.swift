// De woordregels als kiezer (16 nov 2026): de terugval zonder model, en de snelle weg voor wat onmiskenbaar is. Ze geven
// hetzelfde soort voorstel als Apple FM en Gemma (IntentieVoorstel), zodat er één uitvoerweg is (Uitvoering.swift). Ze kijken alleen
// naar jouw zin, nooit naar de tekst van een mail. Alleen Foundation. Toets: sh toets-router.sh.
import Foundation

struct WoordKiezer: IntentieKiezer {
  var naam: String { "woordregels" }
  func kies(_ vraag: String, context: IntentieContext) async -> Intentie? { WoordKiezer.voorstel(vraag, context: context).stappen.first }

  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  private static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { IntentieRegels.treft(r, t) }

  static let lees = rx(#"\b(check\w*|bekijk\w*|kijk\w*|lees|lezen|wat staat|wat heb ik|welke|wanneer|hoeveel|toon|laat zien|heb ik|show|what'?s|what is|which|do i have|look at|read|zeig\w*|was steht|welche|habe ich|prüf\w*|schau\w*)\b"#)
  static let schrijf = rx(#"\b(schrijf\w*|beantwoord\w*|antwoord(?:en)? (?:op|aan)|reageer|reactie|concept|opstellen|write|reply|respond|draft|answer|compose|schreib\w*|antworte\w*|entwurf|formulier\w*)\b"#)
  static let agendaZet = rx(#"\b(zet (?:het|dit|dat|die|deze)? ?in (?:mijn |de )?agenda|in (?:mijn |de )?agenda (?:zetten|zet)|plan (?:het|dit|een)|nodig\b.{0,30}\buit|put (?:it|this)? ?in (?:my )?calendar|add (?:it|this)? ?to (?:my )?calendar|schedule|invite|trag\w*\b.{0,30}\bein|in (?:meinen|den) kalender|lad\w*\b.{0,30}\bein)\b"#)
  static let vraagVorm = rx(#"^\s*(welke|which|wat|what|hoeveel|how many|auf welche|welche|was|zijn er|are there|is er|is there|moet ik|do i|heb ik|have i|muss ich|gibt es)\b"#)
  static let uitnodig = rx(#"\b(nodig\b.{0,30}\buit|invite|lad\w*\b.{0,30}\bein)\b"#)
  static let mailWoord = rx(#"\b(mail\w*|e-?mails?|inbox|postvak|posteingang|nachricht\w*|bericht\w*)\b"#)
  static let agendaWoord = rx(#"\b(agenda|kalender|calendar|afspraak|afspraken|meeting|termin\w*|schedule)\b"#)
  static let taakWoord = rx(#"\b(taak|taken|to ?do|herinner\w*|reminder\w*|aufgabe\w*|erinnerung\w*)\b"#)
  static let viaWhatsApp = rx(#"\b(whats ?app|appje|app (?:het|dit|haar|hem))\b"#)
  static let viaSlack = rx(#"\bslack\b"#)
  static let viaMail = rx(#"\b(via|per|by|over|als|as|per) (?:e-?)?mail\b"#)
  static let dag = rx(#"\b(vandaag|morgen|overmorgen|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|today|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday|heute|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag)\b"#)
  /// Delen van een samengestelde vraag: "check mijn agenda en schrijf Eva …".
  static let deler = rx(#"\s*(?:,\s*)?\b(?:en dan|en daarna|en|and then|and|und dann|und|daarna|then|dann)\b\s+(?=(?:schrijf|stuur|verstuur|zet|nodig|plan|check|kijk|write|send|put|add|invite|reply|schreib|schick|sende|trag|lade|prüf|antworte|beantwoord)\b)"#)
  static let geenNaam: Set<String> = ["Ik", "I", "Ich", "Check", "Schrijf", "Stuur", "Verstuur", "Zet", "Nodig", "Write", "Send", "Put", "Add", "Invite",
    "Schreib", "Schick", "Sende", "Trag", "Lade", "Prüf", "Kijk", "Welke", "Which", "Welche", "Wat", "What", "Was", "WhatsApp", "Slack", "Outlook", "Gmail",
    "Maandag", "Dinsdag", "Woensdag", "Donderdag", "Vrijdag", "Zaterdag", "Zondag", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday",
    "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag", "Verstuur", "Beantwoord", "Antworte", "Reply", "Mail", "Kun", "Kan", "Can", "Kannst", "Bitte", "Please"]

  /// Namen: woorden met een hoofdletter die geen werkwoord, dag of dienst zijn ("Eva").
  static func namen(_ t: String) -> [String] {
    t.split(whereSeparator: { !$0.isLetter && $0 != "-" }).map(String.init).filter { w in
      guard let f = w.first, f.isUppercase, w.count >= 2, !geenNaam.contains(w) else { return false }
      return true
    }
  }

  static func stap(_ deel: String) -> Intentie? {
    let wanneer = IntentieWoorden.groep(dag, deel)
    let wie = namen(deel)
    var b: Intentie.Bestemming = .chat
    if treft(viaWhatsApp, deel) { b = .whatsapp } else if treft(viaSlack, deel) { b = .slack } else if treft(viaMail, deel) { b = .mail }
    if treft(IntentieRegels.verstuurWoord, deel) {
      return Intentie(actie: .versturen, soort: .bericht, bestemming: b == .chat ? .mail : b, wie: wie, verwijzing: treft(IntentieRegels.verwijsWoord, deel) ? .vorigConcept : .geen, wanneer: wanneer)
    }
    if treft(agendaZet, deel) {
      return Intentie(actie: .wijzigen, soort: .agenda, bestemming: .agenda, wie: treft(uitnodig, deel) ? wie : [], verwijzing: treft(IntentieRegels.verwijsWoord, deel) ? .vorigConcept : .geen, wanneer: wanneer)
    }
    // "Welke mails moet ik beantwoorden?", "Which emails do I need to answer?": een vraag is lezen, ook met "beantwoorden".
    if treft(vraagVorm, deel) {
      let soort: Intentie.Soort = treft(agendaWoord, deel) ? .agenda : treft(taakWoord, deel) ? .taak : treft(mailWoord, deel) ? .mail : .algemeen
      return Intentie(actie: .lezen, soort: soort, bestemming: .chat, wanneer: wanneer)
    }
    if treft(schrijf, deel) {
      let soort: Intentie.Soort = treft(mailWoord, deel) ? .mail : .bericht
      return Intentie(actie: .opstellen, soort: soort, bestemming: .chat, wie: wie, verwijzing: treft(IntentieRegels.verwijsWoord, deel) ? .openItem : .geen, wanneer: wanneer)
    }
    if treft(lees, deel) || treft(mailWoord, deel) || treft(agendaWoord, deel) {
      let soort: Intentie.Soort = treft(agendaWoord, deel) ? .agenda : treft(taakWoord, deel) ? .taak : treft(mailWoord, deel) ? .mail : .algemeen
      return Intentie(actie: .lezen, soort: soort, bestemming: .chat, wanneer: wanneer)
    }
    return nil
  }

  /// Het voorstel van de woordregels: elk deel van de vraag een stap; niets herkend = onduidelijk.
  static func voorstel(_ vraag: String, context: IntentieContext) -> IntentieVoorstel {
    let delen = IntentieWoorden.splits(vraag, deler)
    var stappen = delen.compactMap(stap)
    // "Zet het in mijn agenda en nodig Eva uit": één agendastap, met Eva (de uitnodiging hoort bij dezelfde afspraak).
    if stappen.count == 2, stappen[0].bestemming == .agenda, stappen[1].bestemming == .agenda, stappen[0].actie == .wijzigen, stappen[1].actie == .wijzigen {
      var een = stappen[0]
      een.wie = Array(NSOrderedSet(array: stappen[0].wie + stappen[1].wie)) as? [String] ?? stappen[1].wie
      een.wanneer = een.wanneer ?? stappen[1].wanneer
      stappen = [een]
    }
    // "Check mijn agenda en schrijf Eva …": de schrijfstap leest eerst de agenda (één voorstel, twee stappen).
    if stappen.count == 2, stappen[0].actie == .lezen, stappen[1].actie == .opstellen {
      stappen[1].eerstLezen = stappen[0].soort; stappen[1].wanneer = stappen[1].wanneer ?? stappen[0].wanneer
      stappen.removeFirst()
    }
    return IntentieVoorstel(stappen: stappen.isEmpty ? [Intentie(actie: .onduidelijk, soort: .algemeen)] : stappen)
  }
}

enum IntentieWoorden {
  static func groep(_ r: NSRegularExpression, _ t: String) -> String? {
    guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let g = Range(m.range(at: 1), in: t) else { return nil }
    return String(t[g]).lowercased()
  }
  static func splits(_ t: String, _ r: NSRegularExpression) -> [String] {
    var delen: [String] = [], begin = t.startIndex
    for m in r.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let g = Range(m.range, in: t) else { continue }
      delen.append(String(t[begin..<g.lowerBound])); begin = g.upperBound
    }
    delen.append(String(t[begin...]))
    return delen.map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".?!"))) }.filter { !$0.isEmpty }
  }
}
