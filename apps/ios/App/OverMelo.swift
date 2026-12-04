// Vragen over Melo zelf (31 okt 2026, de maker met een screenshot: "Can you tell me what's possible to do with mellow … how
// private you are and why I should pick you instead of ChatGPT" gaf "I can't answer that well right now"; "dit is toch gwn
// verschrikkelijk"). Het model legde zichzelf uit met de woorden van zijn instructies, de lekcontrole (MeloRegels.lekt) ving
// dat en zette er het nood-antwoord voor in de plaats. Nu antwoordt de app zelf, met alleen wat in deze bouw echt kan, net als
// bij "kun je dingen opzoeken?" (Zoeken.watKunJe). Toets: sh toets-overmelo.sh
import Foundation

enum OverMelo {
  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  private static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// Melo, ook zoals dicteren het schrijft ("mellow", "mello").
  static let naam = #"(?:melo|mello|mellow|melow|meloo)"#
  static let jij = #"(?:you|je|jij|jou|du|dich|dir|"# + naam + ")"

  static let patronen: [NSRegularExpression] = [
    // Wat kun je? Alleen als de vraag daar ophoudt: "wat kun je doen tegen hoofdpijn" is een gewone vraag.
    rx(#"^\W*(?:hey |hoi |hi |hallo )?(?:"# + naam + #"\W+)?(?:what can you do|what do you do|wat kun je|wat kan je|wat kun jij|wat doe je|was kannst du|was machst du)(?: allemaal| all| alles| eigentlich| precies| exactly| doen| tun| for me| voor mij| voor me| für mich)*\W*$"#),
    rx(#"\b(?:what|wat|was)\b.{0,20}\b(?:can|kan|kun|kann)\s+"# + naam + #"\b"#),
    rx(#"\b(?:possible|mogelijk|möglich|can i do|kan ik doen|kann ich machen)\b.{0,25}\b(?:with|met|mit)\s+"# + jij + #"\b"#),
    // Wie of wat ben je? Wie heeft je gemaakt? (harnas 4 nov: het model noemde Apple Intelligence en niet Kamelo)
    rx(#"\b(?:wie|wer)\b.{0,15}\b(?:heeft|hat)\b.{0,10}\b(?:je|jou|dich)\b.{0,10}\b(?:gemaakt|ontwikkeld|gebouwd|gemacht|entwickelt|gebaut)\b|\bwho\b.{0,10}\b(?:made|built|created|developed)\s+you\b|\bvan wie (?:ben|is) (?:je|jij|melo)\b"#),
    rx(#"^\W*(?:who|what) are you\W*$|^\W*(?:wie|wat) ben (?:je|jij)\W*$|^\W*(?:wer|was) bist du\W*$|\b(?:what|wat|was) (?:is|ist) "# + naam + #"\b"#),
    // Privacy: hoe privé ben je, waar gaan mijn gesprekken heen?
    rx(#"\b(?:how|hoe|wie)\s+(?:private|privé|prive|privat|safe|veilig|sicher|secure)\b.{0,20}\b"# + jij + #"\b|\b(?:are you|ben je|ben jij|bist du|is "# + naam + #")\s+(?:really |echt |wirklich )?(?:private|privé|prive|privat|safe|veilig|sicher|secure)\b"#),
    rx(#"\b(?:where|waar|wohin)\b.{0,20}\b(?:my|mijn|meine)\s+(?:data|chats?|gesprekken|gegevens|daten|gespräche)\b"#),
    // Waarom jij en niet ChatGPT?
    rx(#"\b(?:chat\s?gpt|openai|gemini|copilot|claude)\b.{0,60}\b(?:instead|in plaats|statt|anstatt|vs|versus|better|beter|besser|difference|verschil|unterschied|compared|vergeleken|vergleich)\b|\b(?:instead|in plaats|statt|anstatt|vs|versus|better|beter|besser|difference|verschil|unterschied|why|waarom|warum)\b.{0,60}\b(?:chat\s?gpt|openai|gemini|copilot)\b"#),
    rx(#"\b(?:why|waarom|warum)\b.{0,30}\b(?:pick|choose|use|kiezen|kies|gebruiken|nehmen|wählen|nutzen)\b.{0,10}\b"# + jij + #"\b"#),
    // Automatiseringen van Melo.
    rx(#"\b(?:your|je|jouw|deine)\s+(?:automations?|automatiseringen|automatisierungen)\b|\b(?:what|wat|welke|which|welche)\b.{0,20}\b(?:automations|automatiseringen|automatisierungen)\b"#),
    rx(naam + #"\b.{0,30}\b(?:private|privé|privacy|privat|datenschutz|veilig|safe|sicher|chat\s?gpt)\b"#),
  ]

  /// Gaat de vraag over Melo zelf?
  static func isVraag(_ t: String) -> Bool { t.count < 400 && patronen.contains { treft($0, t) } }

  /// Het vaste antwoord, in de taal van de vraag. `zoeken`: de bouw kan op het web zoeken (MELO_ZOEKEN). Oude vorm, voor de toets.
  static func antwoord(taal: String, zoeken: Bool) -> String { antwoord(taal: taal, stand: MeloStand(zoeken: zoeken)) }

  /// Het vaste antwoord uit wat er op dit toestel echt aan staat (Mogelijkheden.swift, 8 nov). Eerder beloofde het "Ik praat
  /// met geen enkele server" en "alleen een zoekterm gaat naar buiten", terwijl openingstijden, plekken, route, weer en NS dat
  /// wel doen (inventaris 8 nov).
  static func antwoord(taal: String, stand s: MeloStand) -> String {
    func t(_ nl: String, _ en: String, _ de: String) -> String {
      switch taal { case "nl": nl; case "en": en; case "de": de; default: L(nl, en, de) }
    }
    let dingen = Mogelijkheden.lijst(s, t: t)
    let model = s.gemma
      ? t("met Apple Intelligence, en voor moeilijke vragen met Gemma 4 van Google, ook op je iPhone", "with Apple Intelligence, and for hard questions Gemma 4 by Google, also on your iPhone", "mit Apple Intelligence, und für schwierige Fragen mit Gemma 4 von Google, auch auf deinem iPhone")
      : t("met Apple Intelligence", "with Apple Intelligence", "mit Apple Intelligence")
    var buiten = [t("Je gesprekken en Over jou blijven op deze iPhone, beschermd door iOS", "Your chats and About you stay on this iPhone, protected by iOS", "Deine Gespräche und Über dich bleiben auf diesem iPhone, geschützt von iOS")]
    var gezien = Set<String>()
    for d in dingen { if let b = d.naarBuiten, gezien.insert(b).inserted { buiten.append(b.prefix(1).uppercased() + b.dropFirst()) } }
    let chatgpt = [
      s.whatsapp ? t("Wat je in de app vraagt, gaat niet naar de servers van OpenAI. Op WhatsApp gaat het via WhatsApp en Kamelo", "What you ask in the app doesn't go to OpenAI's servers. On WhatsApp it goes via WhatsApp and Kamelo", "Was du in der App fragst, geht nicht an die Server von OpenAI. Auf WhatsApp geht es über WhatsApp und Kamelo")
                 : t("Wat je in de app vraagt, gaat niet naar de servers van OpenAI", "What you ask in the app doesn't go to OpenAI's servers", "Was du in der App fragst, geht nicht an die Server von OpenAI"),
      t("Ik werk met je agenda, herinneringen en contacten, en vraag eerst voordat er iets verandert", "I work with your calendar, reminders and contacts, and ask before anything changes", "Ich arbeite mit deinem Kalender, deinen Erinnerungen und Kontakten und frage, bevor sich etwas ändert"),
      t("Eerlijk is eerlijk: bij lange, moeilijke vragen is ChatGPT slimmer", "To be fair: for long, hard questions ChatGPT is smarter", "Ehrlich gesagt: bei langen, schwierigen Fragen ist ChatGPT klüger"),
    ]
    func blok(_ kop: String, _ punten: [String]) -> String { "**\(kop)**\n" + punten.map { "• " + $0 }.joined(separator: "\n") }
    return [
      t("Ik ben Melo, gemaakt door Kamelo. Ik draai op je iPhone zelf, \(model).", "I’m Melo, made by Kamelo. I run on your iPhone itself, \(model).", "Ich bin Melo, von Kamelo gemacht. Ich laufe auf deinem iPhone selbst, \(model)."),
      blok(t("Wat ik kan", "What I can do", "Was ich kann"), dingen.map(\.tekst)),
      blok(t("Wat er van je iPhone af gaat", "What leaves your iPhone", "Was dein iPhone verlässt"), buiten),
      blok(t("Waarom ik en niet ChatGPT", "Why me and not ChatGPT", "Warum ich und nicht ChatGPT"), chatgpt),
      t("Waar zal ik mee beginnen?", "What shall we start with?", "Womit sollen wir anfangen?"),
    ].joined(separator: "\n\n")
  }

  /// Melo Cloud (30 nov: "dit is niet waar"): wat er echt gebeurt als elk antwoord uit de kluis komt. Geen Apple
  /// Intelligence, en de vragen gaan wel van de iPhone af, versleuteld naar de kluis van Tinfoil.
  static func kluisAntwoord(taal: String, model m: String, naam: String) -> String {
    func t(_ nl: String, _ en: String, _ de: String) -> String {
      switch taal { case "nl": nl; case "en": en; case "de": de; default: L(nl, en, de) }
    }
    return [
      t("Ik ben \(naam), de privé AI-agent van Kamelo. Je vragen gaan versleuteld naar een kluis van Tinfoil, waar \(m) draait. Niemand kan meelezen, ook Kamelo niet.",
        "I'm \(naam), Kamelo's private AI agent. Your questions go encrypted to a Tinfoil vault, where \(m) runs. Nobody can read along, not even Kamelo.",
        "Ich bin \(naam), der private KI-Agent von Kamelo. Deine Fragen gehen verschlüsselt in einen Tresor von Tinfoil, wo \(m) läuft. Niemand kann mitlesen, auch Kamelo nicht."),
      t("**Wat ik kan**\n• Je agenda, herinneringen, mail en bestanden, altijd pas na jouw ja\n• Iets van nu op het web opzoeken\n• Meedenken, uitleggen en schrijven",
        "**What I can do**\n• Your calendar, reminders, mail and files, always only after your yes\n• Look up something current on the web\n• Think along, explain and write",
        "**Was ich kann**\n• Dein Kalender, Erinnerungen, Mail und Dateien, immer erst nach deinem Ja\n• Etwas Aktuelles im Web nachschlagen\n• Mitdenken, erklären und schreiben"),
      t("Je gesprekken en Over jou staan versleuteld op deze iPhone.", "Your chats and About you are stored encrypted on this iPhone.", "Deine Gespräche und Über dich liegen verschlüsselt auf diesem iPhone."),
      t("Waar zal ik mee beginnen?", "What shall we start with?", "Womit sollen wir anfangen?"),
    ].joined(separator: "\n\n")
  }
}
