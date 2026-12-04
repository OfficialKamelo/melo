// Visuele antwoorden bij huiswerk en opdrachten (30 nov 2026: "bij huiswerk of opdrachten etc moeten we altijd met
// visuele antwoorden werken. dat snapt iemand meteen en helpt bij het begrijpen").
//
// Zoals bij de oefentoets (Interactief.swift) schrijft het model geen code, alleen inhoud in een vast formaat. De app leest dat
// en tekent er een kaart van (UitlegKaart.swift): de kern in één zin, genummerde stappen, een schema met pijlen, een uitgewerkt
// voorbeeld, soms een tabel, en een vraag om zelf te proberen met het antwoord achter een tik. Lukt het lezen niet, dan blijft het
// gewone tekst. Het antwoord in het gesprek is dat formaat zelf, dus het gesprek bewaart het zoals het is.
// Alleen Foundation: dezelfde code op de Mac, de iPhone en in de toets (toets-uitleg).
import Foundation

enum Uitleg {
  struct Ding: Equatable, Sendable {
    var kern: String
    var stappen: [String]
    var schema: [String] = []
    var voorbeeld: [String] = []
    var tabel: [[String]] = []
    var zelf: String = ""
    var antwoord: String = ""
  }

  // MARK: herkennen

  /// Woorden van een leervraag (nl, en, de). Een woord telt alleen heel; met * erachter mag het doorlopen (bereken* = berekenen).
  /// Een stuk met een spatie erin is een vaste woordgroep. 30 nov (toets-uitleg): eerst telden woorddelen mee ("toets" in
  /// "toetsenbord", "les" in "alles", "breuk" in "inbreuk"), en blokkeerde "bel" in "tabel" een huiswerkvraag.
  static let woorden: [String] = [
    "huiswerk", "opdracht*", "proefwerk*", "toets", "toetsen", "overhoring", "oefening*", "werkblad*", "som", "sommen", "leg uit", "uitleggen",
    "uitleg", "hoe werkt", "hoe bereken", "bereken*", "los op", "oplossen", "vergelijking*", "breuk", "breuken", "grammatica", "vervoeg*",
    "werkwoord*", "spelling", "ontleed*", "redekundig", "taalkundig", "fotosynthese", "wat is het verschil tussen", "hoe komt het dat",
    "snap ik niet", "begrijp ik niet", "ik snap het niet", "ik snap niet", "examen*", "wiskunde", "natuurkunde", "scheikunde", "biologie",
    "aardrijkskunde", "topografie", "spreekbeurt", "werkstuk", "boekverslag", "procent", "percent", "prozent",
    "homework", "assignment*", "worksheet*", "explain", "how do i solve", "solve", "calculate", "equation*", "fraction*", "exam", "exams",
    "quiz", "grammar", "conjugate", "theorem", "i don't understand", "i don’t understand", "math", "maths", "physics", "chemistry", "biology",
    "hausaufgabe*", "aufgabe*", "erklär*", "berechne*", "gleichung*", "bruch", "brüche", "verstehe ich nicht", "mathe",
  ]
  /// Geen leervraag: iets doen met je mail, agenda of berichten (dezelfde regel voor hele woorden).
  static let nietLeren: [String] = ["mail", "mails", "e-mail", "email", "agenda", "afspraak*", "herinner*", "stuur", "stuurt", "bel", "whatsapp",
                                    "app me", "reserveer*", "boek een", "boek me", "calendar", "remind*", "send", "schedule my", "book a",
                                    "korting", "aanbieding"]

  private static func woordenVan(_ t: String) -> [String] {
    t.lowercased().split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "'" || $0 == "’") }).map(String.init)
  }
  /// Komt `k` (een woord, een woord met *, of een woordgroep) als hele woorden voor in de woorden `w`?
  static func treft(_ k: String, in w: [String]) -> Bool {
    let delen = k.split(separator: " ").map(String.init)
    guard !delen.isEmpty, delen.count <= w.count else { return false }
    for i in 0...(w.count - delen.count) {
      var ok = true
      for (j, d) in delen.enumerated() {
        if d.hasSuffix("*") { if !w[i + j].hasPrefix(String(d.dropLast())) { ok = false; break } }
        else if w[i + j] != d { ok = false; break }
      }
      if ok { return true }
    }
    return false
  }
  /// Een som of vergelijking: getallen of één letter met een rekenteken, en een = (geen link, geen code als wachtwoord=abc).
  static let som = try! NSRegularExpression(pattern: #"(?:\d|\b[a-zA-Z]\b)\s*[+\-*/×÷^]\s*(?:\d|\b[a-zA-Z]\b)[^=\n]{0,40}=|(?:\d|\b[a-zA-Z]\b)\s*=\s*\d"#)
  /// "Hoeveel is 7 x 8", "15% van 80": een som zonder =.
  static let vraagSom = try! NSRegularExpression(pattern: #"(?i)\b(hoeveel is|wat is|what is|how much is|was ist|wieviel ist)\s+-?\d+([.,]\d+)?\s*([x×*+\-/÷:]|keer|maal|times|plus|min|minus)\s*-?\d+|\d+([.,]\d+)?\s*%\s*(van|of|von)\s+\d+"#)

  /// Is dit een vraag om iets te leren of te begrijpen (huiswerk, een opdracht, een som)?
  static func isLeervraag(_ vraag: String) -> Bool {
    let w = woordenVan(vraag)
    guard vraag.count >= 8, !w.isEmpty, !nietLeren.contains(where: { treft($0, in: w) }) else { return false }
    if woorden.contains(where: { treft($0, in: w) }) { return true }
    guard !vraag.contains("://"), !vraag.contains("?id=") else { return false }
    let r = NSRange(vraag.startIndex..., in: vraag)
    return som.firstMatch(in: vraag, range: r) != nil || vraagSom.firstMatch(in: vraag, range: r) != nil
  }

  /// Wil je echt oefenen of leren voor een toets? Alleen dan een oefenvraag (ZELF/ANTWOORD) onder de uitleg (2 dec: "nu maakt
  /// ie overal een soort toets van. dat is niet de bedoeling"). "Explain the difference …" krijgt wel stappen, schema en tabel, geen toets.
  static let oefenWoorden: [String] = ["huiswerk", "oefen*", "toets", "toetsen", "proefwerk*", "overhoor*", "examen*", "exam", "exams", "quiz",
                                       "leren voor", "studeer*", "studeren", "test me", "overhoren", "homework", "practice", "practise",
                                       "quiz me", "study", "studying", "hausaufgabe*", "übung*", "üben", "prüfung*", "abfrag*"]
  static func wilOefenen(_ vraag: String) -> Bool {
    let w = woordenVan(vraag)
    return oefenWoorden.contains { treft($0, in: w) }
  }

  /// Wat het model erbij krijgt: het vaste formaat, in de taal van de vraag. Eenvoudige woorden: ook een kind van tien snapt het.
  /// `oefenen`: met een oefenvraag erbij (wilOefenen); anders niet.
  static func instructies(taal: String, oefenen: Bool = false) -> String {
    let t = Interactief.taalNaam(taal)
    return """

    This is a learning question. Answer it visually, in \(t), in EXACTLY this format and nothing else (no introduction, no markdown, no other lines):
    KERN: the answer or main idea in one short sentence
    STAP: first step (one short sentence)
    STAP: next step (2 to 6 steps in total)
    SCHEMA: idea 1 -> idea 2 -> idea 3   (optional: how things lead to each other, 2 to 5 short parts)
    VOORBEELD: a worked example, one line per step (optional, repeat VOORBEELD: for each line)
    TABEL: header 1 | header 2   (optional; then one TABEL: line per row)
    \(oefenen ? "ZELF: one short practice question so the student can try it\nANTWOORD: the answer to that practice question\n" : "")Use simple words that a ten-year-old understands. Explain how to get there; do not just give the final answer without the steps. Only facts you are sure of.
    """
  }

  // MARK: lezen

  private static func label(_ r: String) -> (String, String)? {
    var s = r.trimmingCharacters(in: .whitespaces)
    while let f = s.first, "-*•#> ".contains(f) { s.removeFirst() }
    s = s.replacingOccurrences(of: "**", with: "")
    guard let dp = s.firstIndex(where: { $0 == ":" || $0 == "：" }) else { return nil }
    let k = s[..<dp].trimmingCharacters(in: .whitespaces).uppercased()
    let w = s[s.index(after: dp)...].trimmingCharacters(in: .whitespaces)
    let soort: String? = switch k {
    case "KERN", "CORE", "MAIN IDEA", "KURZ": "kern"
    case "STAP", "STEP", "SCHRITT": "stap"
    case "SCHEMA", "DIAGRAM", "FLOW": "schema"
    case "VOORBEELD", "EXAMPLE", "BEISPIEL": "voorbeeld"
    case "TABEL", "TABLE", "TABELLE": "tabel"
    case "ZELF", "TRY", "TRY IT", "PROBEER", "SELBST": "zelf"
    case "ANTWOORD", "ANSWER", "ANTWORT", "LÖSUNG": "antwoord"
    default:
      // "STAP 2", "STEP 3"
      k.hasPrefix("STAP") || k.hasPrefix("STEP") || k.hasPrefix("SCHRITT") ? "stap" : nil
    }
    guard let soort else { return nil }
    return (soort, w)
  }

  /// Het antwoord als kaart, of nil (dan blijft het gewone tekst). Nodig: een kern en minstens twee stappen.
  static func lees(_ tekst: String) -> Ding? {
    let regels = tekst.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    guard let eerste = regels.first, label(eerste)?.0 == "kern" else { return nil }
    var d = Ding(kern: "", stappen: [])
    var laatste = ""
    for r in regels {
      if let (s, w) = label(r) {
        laatste = s
        switch s {
        case "kern": if d.kern.isEmpty { d.kern = w }
        case "stap": if !w.isEmpty { d.stappen.append(w) }
        case "schema":
          let delen = w.components(separatedBy: CharacterSet(charactersIn: "→")).flatMap { $0.components(separatedBy: "->") }
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
          if delen.count >= 2, d.schema.isEmpty { d.schema = Array(delen.prefix(6)) }
        case "voorbeeld": if !w.isEmpty { d.voorbeeld.append(w) }
        case "tabel":
          let cellen = w.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
          if cellen.count >= 2 { d.tabel.append(Array(cellen.prefix(5))) }
        case "zelf": if d.zelf.isEmpty { d.zelf = w }
        case "antwoord": if d.antwoord.isEmpty { d.antwoord = w }
        default: break
        }
      } else if laatste == "voorbeeld" {
        d.voorbeeld.append(r)   // een voorbeeld dat doorloopt zonder label
      } else if laatste == "stap", !d.stappen.isEmpty {
        d.stappen[d.stappen.count - 1] += " " + r
      }
    }
    guard !d.kern.isEmpty, d.stappen.count >= 2 else { return nil }
    d.stappen = Array(d.stappen.prefix(8))
    d.voorbeeld = Array(d.voorbeeld.prefix(12))
    // Een tabel met rijen van verschillende lengte: alles even breed.
    if let n = d.tabel.map(\.count).max() { d.tabel = Array(d.tabel.prefix(10)).map { $0 + Array(repeating: "", count: n - $0.count) } }
    if d.antwoord.isEmpty { d.zelf = "" }
    return d
  }

  /// Het antwoord als gewone tekst (kopiëren, voorlezen, een samenvatting in de lijst).
  static func leesbaar(_ d: Ding) -> String {
    var r = [d.kern, ""]
    for (i, s) in d.stappen.enumerated() { r.append("\(i + 1). \(s)") }
    if !d.schema.isEmpty { r += ["", d.schema.joined(separator: " → ")] }
    if !d.voorbeeld.isEmpty { r += [""] + d.voorbeeld }
    if !d.tabel.isEmpty { r += [""] + d.tabel.map { $0.joined(separator: " | ") } }
    if !d.zelf.isEmpty { r += ["", d.zelf, d.antwoord] }
    return r.joined(separator: "\n")
  }
}
