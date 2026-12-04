// Een bericht aan iemand (28 okt 2026, de maker over "Hoi Sanne, ik kom later.": "dit is ook echt slecht..."). Melo wist niet
// waarvoor je later bent of hoe laat je er wel bent, dus schreef het model alleen de vraag terug. Nu haalt de app eerst wat
// het weet: de afspraak met die persoon in Agenda, met Kaarten de reistijd vanaf waar je bent (dan weet Melo hoe laat je er
// bent), en in Contacten het nummer. Het model schrijft het appje met die feiten; staat de tijd er daarna niet in, of is het
// nog steeds een kale zin, dan schrijft de app het zelf. Onder het antwoord: Stuur via WhatsApp, Berichten of Mail (versturen
// doe jij). Alles blijft op deze Mac; de route vraagt Kaarten aan Apple, niet aan Kamelo.
// Toets: sh toets-bericht.sh (regels, nl/en/de) en RONDES=3 sh toets-bericht.sh model (met de AI van Apple).
import Foundation

enum BerichtAan {
  /// `ziek`: met de dag uit de vraag ("morgen"), of leeg. Een ziekmelding is geen afzegging met "zullen we iets anders
  /// plannen?" (dagtoets 29 okt, K16: "een kort appje aan mijn baas dat ik morgen ziek ben").
  enum Soort: Equatable, Sendable { case later, afzeggen, ziek(String), anders }
  struct Vraag: Equatable, Sendable { var naam: String; var soort: Soort }
  struct Ontvanger: Equatable, Sendable { var naam: String; var telefoon: String?; var mail: String? }
  /// Wat de app vond, voor het model en om na te kijken.
  struct Voorbereid: Equatable, Sendable {
    var vraag: Vraag
    var ontvanger: Ontvanger
    var afspraak: String?
    var begin: Date?
    /// Hoe laat je er bent (afgerond op 5 minuten), als Kaarten de reistijd gaf en je dan later bent dan het begin.
    var aankomst: Date?
  }

  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func groepen(_ r: NSRegularExpression, _ t: String) -> [String: String]? {
    guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else { return nil }
    var uit: [String: String] = [:]
    for n in ["naam", "rest"] { let g = m.range(withName: n); if g.location != NSNotFound, let r = Range(g, in: t) { uit[n] = String(t[r]) } }
    return uit
  }

  static let naam = "(?<naam>(?:mijn |m'n |my |meine? |meinen )?[\\p{L}'’-]{2,20}(?: [\\p{Lu}][\\p{L}'’-]{1,20})?)"
  static let vormen = [
    rx("(?:schrijf|stuur|maak|stel|tik|typ)\\b.{0,25}?\\b(?:bericht|berichtje|appje|app|sms|smsje|tekst|mail|mailtje|whatsapp|whatsappje)\\s+(?:aan|naar|voor)\\s+\(naam)(?<rest>(?:\\s|,|:).*)?$"),
    rx("^(?:kun je |kan je |wil je |melo,? )?(?:laat|vertel)\\s+\(naam)\\s+(?:even\\s+)?weten(?<rest>.*)$"),
    rx("^(?:kun je |kan je |wil je |melo,? )?(?:app|sms|mail|stuur|whatsapp)\\s+\(naam)(?<rest>\\s+(?:dat|om|of)\\b.*)$"),
    rx("(?:write|send|draft|text|compose)\\b.{0,20}?\\b(?:message|text|note|email|e-mail|whatsapp)\\s+(?:to|for)\\s+\(naam)(?<rest>(?:\\s|,|:).*)?$"),
    rx("^(?:can you |could you )?(?:let|tell)\\s+\(naam)\\s+know(?<rest>.*)$"),
    rx("^(?:can you |could you )?text\\s+\(naam)(?<rest>\\s+(?:that|to)\\b.*)$"),
    rx("(?:schreib|schick|verfass)\\w*\\b.{0,20}?\\b(?:nachricht|sms|mail|e-mail|whatsapp)\\s+(?:an|für)\\s+\(naam)(?<rest>(?:\\s|,|:).*)?$"),
    rx("^(?:kannst du )?(?:sag|gib)\\s+\(naam)\\s+bescheid(?<rest>.*)$"),
  ]
  static let geenNaam: Set<String> = ["hem", "haar", "hen", "ze", "die", "iemand", "him", "her", "them", "someone", "ihm", "ihr", "jemand", "mij", "me", "mich", "mir"]

  /// "Schrijf een kort bericht aan Sanne dat ik later kom" → Sanne, later.
  static func herken(_ t: String) -> Vraag? {
    let s = t.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: ".!?"))
    for r in vormen {
      guard let g = groepen(r, s), var n = g["naam"]?.trimmingCharacters(in: .whitespaces) else { continue }
      // "aan Sanne dat", "aan mijn moeder dat": de naam stopt bij een klein woord dat geen naam is.
      var woorden = n.split(separator: " ").map(String.init)
      while woorden.count > 1, let l = woorden.last, ["dat", "of", "om", "en", "that", "to", "and", "dass", "ob", "und", "zu"].contains(l.lowercased()) { woorden.removeLast() }
      n = woorden.joined(separator: " ")
      guard !geenNaam.contains(n.lowercased()) else { continue }
      return Vraag(naam: n, soort: soort(g["rest"] ?? s))
    }
    return nil
  }

  static func soort(_ rest: String) -> Soort {
    let r = rest.lowercased()
    if r.range(of: "(?<!\\p{L})(ziek|sick|ill|krank)(?!\\p{L})", options: .regularExpression) != nil {
      let dag = ["morgen", "vandaag", "overmorgen", "tomorrow", "today", "heute", "übermorgen"].first { r.range(of: "(?<!\\p{L})\($0)(?!\\p{L})", options: .regularExpression) != nil } ?? ""
      return .ziek(dag)
    }
    if r.range(of: "(niet (kan )?komen|kan niet|kom niet|afzeggen|afzegging|annuleren|ziek|cancel|can'?t make it|won'?t make it|can'?t come|absagen|nicht kommen|kann nicht|komme nicht)", options: .regularExpression) != nil { return .afzeggen }
    if r.range(of: "(later|te laat|vertraging|uitloop|verlaat|vertraagd|running late|be late|delayed|später|verspätung|verspäte|zu spät)", options: .regularExpression) != nil { return .later }
    return .anders
  }

  static func voornaam(_ n: String) -> String {
    let k = n.lowercased()
    if k.hasPrefix("mijn ") || k.hasPrefix("m'n ") || k.hasPrefix("my ") || k.hasPrefix("mein") { return "" }
    return n.split(separator: " ").first.map(String.init) ?? n
  }

  static func uur(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "H:mm"; return f.string(from: d) }

  /// Afronden naar boven op 5 minuten: "14:17" wordt "14:20".
  static func opVijf(_ d: Date, kal: Calendar = .current) -> Date {
    let m = kal.component(.minute, from: d), s = kal.component(.second, from: d)
    let erbij = (5 - m % 5) % 5
    let zonderSec = d.addingTimeInterval(-Double(s))
    return erbij == 0 && s == 0 ? d : zonderSec.addingTimeInterval(Double((erbij == 0 ? 5 : erbij) * 60))
  }

  /// Wat het model erbij krijgt (onzichtbaar). Met feiten als die er zijn; anders "iets later", zonder tijd te verzinnen.
  static func aanwijzing(_ b: Voorbereid) -> String {
    let v = voornaam(b.vraag.naam)
    let aanhef = v.isEmpty ? L("Hoi,", "Hi,", "Hallo,") : L("Hoi \(v),", "Hi \(v),", "Hallo \(v),")
    var feiten: [String] = []
    if let a = b.afspraak, let begin = b.begin { feiten.append(L("De afspraak: ‘\(a)’ om \(uur(begin)).", "The appointment: ‘\(a)’ at \(uur(begin)).", "Der Termin: ‘\(a)’ um \(uur(begin)).")) }
    if let k = b.aankomst, let begin = b.begin {
      let min = Int(k.timeIntervalSince(begin) / 60)
      feiten.append(L("Volgens Kaarten is de gebruiker er rond \(uur(k)), ongeveer \(min) minuten later.", "According to Maps the user gets there around \(uur(k)), about \(min) minutes late.", "Laut Karten ist der Nutzer gegen \(uur(k)) da, etwa \(min) Minuten später."))
    }
    let wat: String
    switch b.vraag.soort {
    case .later:
      wat = b.aankomst != nil
        ? L("Zeg dat je later bent en noem de tijd \(uur(b.aankomst!)) letterlijk. Zeg kort sorry.", "Say you’re running late and give the time \(uur(b.aankomst!)) exactly. Say a short sorry.", "Sag, dass du später kommst, und nenne die Uhrzeit \(uur(b.aankomst!)) genau. Entschuldige dich kurz.")
        : L("Zeg dat je iets later bent, zeg kort sorry, en dat je laat weten hoe laat je er bent. Noem geen tijd.", "Say you’re a bit late, say a short sorry, and that you’ll let them know when you’ll be there. Don’t give a time.", "Sag, dass du etwas später kommst, entschuldige dich kurz und sag, dass du Bescheid gibst, wann du da bist. Nenne keine Uhrzeit.")
    case .ziek(let dag):
      wat = L("Zeg dat je ziek bent en \(dag.isEmpty ? "" : dag + " ")niet kunt komen. Geen diagnose, geen nieuwe afspraak voorstellen.", "Say you’re sick and can’t come\(dag.isEmpty ? "" : " " + dag). No diagnosis, don’t suggest a new plan.", "Sag, dass du krank bist und \(dag.isEmpty ? "" : dag + " ")nicht kommen kannst. Keine Diagnose, kein neuer Termin.")
    case .afzeggen:
      wat = L("Zeg vriendelijk dat je niet kunt komen, zeg sorry, en stel voor om iets nieuws te plannen.", "Say kindly that you can’t make it, say sorry, and suggest planning something new.", "Sag freundlich, dass du nicht kommen kannst, entschuldige dich und schlag vor, etwas Neues zu planen.")
    case .anders:
      wat = L("Schrijf alleen wat de gebruiker wil laten weten, in eigen woorden. Voeg niets toe wat niet in de vraag staat, zoals hoe blij je bent of dat je ernaar uitkijkt.", "Write only what the user wants to say, in your own words. Add nothing that isn’t in the request, like how happy you are or that you’re looking forward to it.", "Schreib nur, was der Nutzer sagen will, in eigenen Worten. Füge nichts hinzu, was nicht in der Bitte steht, etwa wie sehr du dich freust.")
    }
    return L("(Aanwijzing voor Melo: schrijf een appje aan \(b.vraag.naam), zoals je het zelf zou sturen: één of twee korte zinnen in de ik-vorm, op één regel. Begin met ‘\(aanhef)’. \(wat) \(feiten.joined(separator: " ")) Alleen het appje, zonder uitleg ervoor of erna, zonder onderwerpregel en zonder je naam eronder.)",
             "(Note for Melo: write a text message to \(b.vraag.naam), the way you’d send it yourself: one or two short sentences in the first person, on one line. Start with ‘\(aanhef)’. \(wat) \(feiten.joined(separator: " ")) Only the message, no explanation before or after, no subject line and no name at the end.)",
             "(Hinweis für Melo: schreib eine Nachricht an \(b.vraag.naam), so wie man sie selbst schickt: ein oder zwei kurze Sätze in der Ich-Form, in einer Zeile. Beginne mit ‘\(aanhef)’. \(wat) \(feiten.joined(separator: " ")) Nur die Nachricht, ohne Erklärung davor oder danach, ohne Betreff und ohne Namen am Ende.)")
  }

  /// Later of afzeggen: de app schrijft het appje zelf, zoals je het een vriend stuurt. De afspraak noemt het niet (die kent
  /// de ander al); de tijd wel, als Kaarten die gaf.
  static func sjabloon(_ b: Voorbereid) -> String {
    let v = voornaam(b.vraag.naam)
    let aanhef = v.isEmpty ? L("Hoi,", "Hi,", "Hallo,") : L("Hoi \(v),", "Hi \(v),", "Hallo \(v),")
    switch b.vraag.soort {
    case .later:
      if let k = b.aankomst {
        return aanhef + " " + L("ik ben wat later, rond \(uur(k)) ben ik er. Sorry!", "I’m running a bit late, I’ll be there around \(uur(k)). Sorry!", "ich bin etwas spät dran, gegen \(uur(k)) bin ich da. Sorry!")
      }
      return aanhef + " " + L("ik ben wat later dan gepland, sorry! Ik laat je zo weten hoe laat ik er ben.", "I’m running a bit later than planned, sorry! I’ll let you know soon when I’ll be there.", "ich bin etwas später als geplant, sorry! Ich sag dir gleich, wann ich da bin.")
    case .ziek(let dag):
      return aanhef + " " + L("ik ben helaas ziek en kan \(dag.isEmpty ? "" : dag + " ")niet komen. Ik laat weten hoe het gaat.", "I’m sick, unfortunately, and can’t come in\(dag.isEmpty ? "" : " " + dag). I’ll keep you posted.", "ich bin leider krank und kann \(dag.isEmpty ? "" : dag + " ")nicht kommen. Ich melde mich, wie es mir geht.")
    case .afzeggen:
      return aanhef + " " + L("het lukt me helaas niet om te komen. Sorry! Zullen we iets anders plannen?", "unfortunately I can’t make it. Sorry! Shall we plan something else?", "ich schaffe es leider nicht. Sorry! Wollen wir etwas anderes ausmachen?")
    case .anders:
      return ""
    }
  }

  /// Nakijken (een ander bericht, door het model geschreven): geen uitleg eromheen, geen aanhalingstekens, geen ondertekening
  /// ("Groetjes, Melo": het appje is van jou, niet van Melo) en geen invulplekken.
  static func nagekeken(_ a: String, _ b: Voorbereid) -> String {
    let sjabloon = sjabloon(b)
    if !sjabloon.isEmpty { return sjabloon }
    var t = a.trimmingCharacters(in: .whitespacesAndNewlines)
    t = t.replacingOccurrences(of: "^(?:hier is|hierbij|natuurlijk|zeker|here'?s|sure|klar|hier ist)[^\\n:]{0,60}:\\s*", with: "", options: [.regularExpression, .caseInsensitive])
    t = t.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”„'‘’ \n"))
    t = t.replacingOccurrences(of: "\\n+\\s*(?:groetjes|groet|liefs|met vriendelijke groet|vriendelijke groet|tot snel|best|cheers|kind regards|regards|love|viele grüße|liebe grüße|lg|gruß)?[,!.]?\\s*\\n*\\s*(?:melo|\\[[^\\]]*\\])?\\s*$", with: "", options: [.regularExpression, .caseInsensitive])
    t = t.replacingOccurrences(of: "\\s*\\[[^\\]]{1,30}\\]", with: "", options: .regularExpression)
    // Een appje is één alinea: "Hoi Sanne,\n\nIk ben…" wordt "Hoi Sanne, ik ben…".
    if t.count < 300 {
      t = t.replacingOccurrences(of: "\\s*\\n+\\s*", with: " ", options: .regularExpression)
      if let r = t.range(of: "^[^,\\n]{2,30}, \\p{Lu}(?!['’ ])", options: .regularExpression) { t.replaceSubrange(t.index(before: r.upperBound)..<r.upperBound, with: t[t.index(before: r.upperBound)..<r.upperBound].lowercased()) }
    }
    return t.trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
