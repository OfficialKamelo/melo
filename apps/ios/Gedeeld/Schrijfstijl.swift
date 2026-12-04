// Schrijfstijl zoals June (22 okt 2026: "kijk hoe de ai hier schrijft… ik wil dat je het ook zo maakt voor melo";
// KAMELO/docs/private-chat/MELO-SCHRIJFSTIJL.md). De instructies zeggen het al, maar het kleine model van Apple volgt een
// lange lijst regels maar half (proef 22 okt: geen huisartsblok, geen slotvraag, een som met veel uitleg). Een korte
// aanwijzing direct achter de vraag volgt het beter, zoals bij alarmsignalen. Per soort vraag:
// - om hulp of advies, of iets persoonlijks: sinds 14 nov een gesprek (Gespreksvorm.swift): eerst reageren, een paar gewone
//   zinnen, geen lijst. Alleen als iemand zelf om een lijst, stappen of tips vraagt: kern, 3 tot 5 vette kopjes met concrete
//   punten, een gerichte slotvraag;
// - over gezondheid daarbij een vet blok "Wanneer naar de huisarts";
// - een vergelijking of som om op te lossen: alleen de stappen.
// Hetzelfde bestand in Melo voor iPhone (Gedeeld/Schrijfstijl.swift) en Melo voor Mac (Schrijfstijl.swift).
import Foundation

enum Schrijfstijl {
  private static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  fileprivate static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// Een vraag om hulp of advies, of iemand die iets persoonlijks vertelt.
  static let advies = re(#"^\s*(hoe (kan|moet|maak|word|krijg|ga|hou|houd|leer|zorg)|wat (kan|moet|zal) ik|heb je tips|tips (voor|om|bij)|kun je me helpen|ik (slaap|voel|heb|ben|maak me|weet niet|kan niet|twijfel|wil)|mijn \p{L}+ (is|heeft|wil|doet)|how (do|can|should) i|what (should|can) i|any tips|i (can'?t|feel|have|am|don'?t know|want)|wie (kann|soll|mache|werde) ich|was (soll|kann) ich|hast du tipps|ich (schlafe|fühle|habe|bin|mache mir|weiß nicht|kann nicht))"#)
  /// Gezondheid: dan hoort er een blok "Wanneer naar de huisarts" bij.
  static let gezondheid = re(#"slaap|slapen|moe\b|moeheid|pijn|ziek|klacht|hoofdpijn|stress|angst|somber|depress|duizelig|misselijk|hoest|koorts|\beten\b|gewicht|zwanger|nachtdienst|sleep|tired|pain|sick|headache|anxious|anxiety|depress|dizzy|fever|cough|weight|schlaf|müde|schmerz|krank|kopfschmerz|angst|schwindel|fieber|husten|gewicht"#)
  /// Een som of vergelijking om op te lossen.
  static let som = re(#"^\s*(los op|bereken|reken uit|solve|calculate|löse|berechne)\b|[0-9][a-z]?\s*[-+*/×÷]\s*[0-9a-z].*="#)

  /// Een presentatie maken (31 okt, App/Bestanden.swift): dan dia's met een vet kopje en korte punten, zodat de app er een
  /// presentatie van kan maken.
  static let presentatie = re(#"presentatie|presentation|präsentation|présentation|presentaci[oó]n|presentazione|apresenta[cç][aã]o|presentasjon|sunum|\bdia'?s\b|\bslides?\b|slide ?deck|diapositiv|lysbilde|powerpoint|\bpptx?\b|keynote|\bfolien\b|プレゼン|スライド|演示|幻灯片|프레젠테이션|슬라이드"#)
  /// Een opdracht om iets te maken, in de talen van Melo. Japans, Chinees en Koreaans zonder woordgrenzen.
  static let maken = re(#"\b(maak|maken|schrijf|zet|geef|bewaar|stuur|make|write|create|give|turn|put|save|export|generate|mach|schreib|erstell|gib|speicher|exportier|fais|faire|crée|créer|creer|génère|enregistre|écris|haz|hacer|crea|crear|genera|guarda|escribe|fai|fare|salva|scrivi|faça|faz|fazer|cria|criar|gere|salve|escreva|lav|lag|gør|gör|skapa|spara|gem|skriv|oluştur|yap|kaydet|yaz|tạo|làm|viết|lưu)\b|作|做|生成|作成|保存|変換|转换|만들|저장|작성"#)
  /// "Hoe geef ik een goede presentatie?" is een vraag om advies, geen opdracht.
  static let vraagwoord = re(#"^\s*(hoe|wat|waarom|wanneer|how|what|why|when|wie|was|warum|wann|comment|pourquoi|quand|qu'est|cómo|como|qué|por qué|cuándo|perché|cosa|quando|o que|hvordan|hvad|hva|hvorfor|hur|vad|varför|nasıl|neden|nedir|tại sao|làm sao|là gì)(?!\p{L})"#)
  /// Een spreadsheet of tabel: dan schrijft Melo een tabel in markdown, waar de app een Excel- of csv-bestand van maakt.
  static let tabel = re(#"(?<!\p{L})(excel|xlsx|csv|spreadsheet|rekenblad|werkblad|tabel|table|tabelle|tableau|tableur|tabla|tabella|tabela|planilha|regneark|kalkylark|tablo|bảng)(?!\p{L})|表|표"#)
  /// Hulp bij iets wat je zelf maakt ("geef me tips voor mijn presentatie", "verbeter mijn tabel"): geen opdracht om het te maken.
  static let hulp = re(#"(?<!\p{L})(tips?|advies|advice|help|helpen|hilfe|helfen|conseils?|consejos?|consigli|dicas|ayuda|aiuto|ajuda|oefen\p{L}*|practi[cs]e|üben|nervous|zenuwachtig|nerveus|feedback|verbeter\p{L}*|improve|verbesser\p{L}*|lees|read|lies|controleer|check|nakijken)(?!\p{L})"#)
  static func opdracht(_ t: String) -> Bool { treft(maken, t) && !treft(vraagwoord, t) && !treft(hulp, t) }
  static func wilTabel(_ t: String) -> Bool { treft(tabel, t) && opdracht(t) }
  static func wilPresentatie(_ t: String) -> Bool { treft(presentatie, t) && opdracht(t) }

  /// Regels waarin het model de aanwijzing overnam in plaats van te volgen (Mac 22 okt: een vet kopje "Eén eerste zin met de
  /// kern en waarom het lastig is:"). Die gaan uit het antwoord.
  static let echo = re(#"^\W*(aanwijzing voor melo|note for melo|hinweis für melo|(\S+ )?(eerste zin met de kern|first sentence with the core|erster satz mit dem kern|zin over de kern|sentence about the core|satz über den kern))"#)
  static func zonderEcho(_ a: String) -> String {
    let regels = a.components(separatedBy: "\n")
    let over = regels.filter { !treft(echo, $0) && !legeSom($0) }
    return over.count == regels.count ? a : over.joined(separator: "\n").replacingOccurrences(of: "\n\n\n", with: "\n\n")
  }

  /// Een regel die alleen de uitkomst van de rekentool herhaalt zonder iets te zeggen ("**145.00 = 145**", proef 23 okt: het
  /// model rekende een bedrag "uit" en zette dat als kop boven het antwoord).
  static func legeSom(_ regel: String) -> Bool {
    let t = regel.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "*_ "))
    let delen = t.components(separatedBy: "=").map { $0.replacingOccurrences(of: "€", with: "").replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces) }
    guard delen.count == 2, let a = Double(delen[0]), let b = Double(delen[1]) else { return false }
    return abs(a - b) < 1e-9
  }

  /// De aanwijzing voor deze vraag, of "" als er geen bij hoort. In de taal van de vraag: het model antwoordt in de taal van
  /// de aanwijzing die het laatst leest (meting 22 okt: Engelse vraag, Nederlandse aanwijzing, Nederlands antwoord).
  static func aanwijzing(_ t: String, vorigeVraag: String? = nil) -> String {
    func tekst(_ nl: String, _ en: String, _ de: String) -> String {
      switch Beeld.taal(van: t) { case "nl": nl; case "en": en.dropLast() + " Answer in English.)"; case "de": de.dropLast() + " Antworte auf Deutsch.)"; default: rekenTekst(nl, en, de) }
    }
    if treft(som, t) {
      return tekst("\n\n(Aanwijzing voor Melo: alleen de stappen, elke stap een formule op een eigen regel met één korte zin ertussen, zoals \"Trek 7 van beide kanten af:\". Geen inleiding en geen slot.)",
                        "\n\n(Note for Melo: only the steps, each step a formula on its own line with one short sentence in between, like \"Subtract 7 from both sides:\". No introduction and no closing.)",
                        "\n\n(Hinweis für Melo: nur die Schritte, jeder Schritt eine Formel in einer eigenen Zeile mit einem kurzen Satz dazwischen, wie \"Zieh auf beiden Seiten 7 ab:\". Keine Einleitung und kein Schluss.)")
    }
    if wilTabel(t) {
      return tekst("\n\n(Aanwijzing voor Melo: zet het in een tabel in markdown. De eerste regel zijn de kolomnamen, zoals | Wat | Bedrag |, daarna één regel per rij. Bedragen als getal, zoals € 12,50. Alleen kolommen waar de gebruiker iets voor gaf; verzin geen datums of andere gegevens. Geen uitleg na de tabel.)",
                   "\n\n(Note for Melo: put it in a markdown table. The first line holds the column names, like | What | Amount |, then one line per row. Amounts as numbers, like $12.50. Only columns the user gave data for; don't make up dates or other data. No explanation after the table.)",
                   "\n\n(Hinweis für Melo: setz es in eine Markdown-Tabelle. Die erste Zeile sind die Spaltennamen, wie | Was | Betrag |, dann eine Zeile pro Eintrag. Beträge als Zahl, wie 12,50 €. Nur Spalten, für die der Nutzer etwas genannt hat; erfinde keine Daten. Keine Erklärung nach der Tabelle.)")
    }
    if wilPresentatie(t) {
      return tekst("\n\n(Aanwijzing voor Melo: schrijf 5 tot 7 dia's. Elke dia begint met een vette regel zoals **Dia 1: Titel**, met daaronder 2 tot 4 korte punten met •. Geen inleiding en geen slotvraag.)",
                   "\n\n(Note for Melo: write 5 to 7 slides. Each slide starts with a bold line like **Slide 1: Title**, followed by 2 to 4 short points with •. No introduction and no closing question.)",
                   "\n\n(Hinweis für Melo: schreib 5 bis 7 Folien. Jede Folie beginnt mit einer fetten Zeile wie **Folie 1: Titel**, darunter 2 bis 4 kurze Punkte mit •. Keine Einleitung und keine Schlussfrage.)")
    }
    // Geen lijst gevraagd (14 nov: "eerst reageren, geen lijst tenzij gevraagd"): een gesprek, geen kopjes. Bij
    // advies, iets persoonlijks, een mededeling of een kort vervolg; een feitelijke vraag ("wat is de hoofdstad…") krijgt niets
    // extra's. De structuur hieronder (kopjes, punten, slotvraag) alleen als iemand zelf om een lijst, stappen of tips vraagt.
    let taal = Beeld.taal(van: t) ?? MeloTaal.nu.rawValue
    // Een opdracht ("Kijk is oude mail in Outlook") krijgt geen stijl: de taak gaat voor (review 15 nov).
    if Gespreksvorm.isOpdracht(t), !Gespreksvorm.wilLijst(t) { return Gespreksvorm.opdrachtAanwijzing(t, taal: taal) }
    if !Gespreksvorm.wilLijst(t, vorigeVraag: vorigeVraag) {
      let woorden = t.split(whereSeparator: \.isWhitespace).count
      let vraag = t.contains("?") || treft(vraagwoord, t)
      guard treft(advies, t) || !vraag || woorden <= 8 else { return "" }
      // Een klacht in een gesprek ("Ik slaap al weken maar 4 uur"): geen vet huisartsblok meer, wel één gewone zin als het
      // ernstig is of lang duurt (review 15 nov: het blok viel met de lijst weg).
      let huisarts = treft(gezondheid, t) ? tekst("\n\n(Aanwijzing voor Melo: duurt de klacht al lang, wordt hij erger of is hij ernstig, zeg dan in één gewone zin wanneer naar de huisarts.)",
                                                    "\n\n(Note for Melo: if the complaint has lasted long, is getting worse or is serious, say in one plain sentence when to see a doctor.)",
                                                    "\n\n(Hinweis für Melo: dauert die Beschwerde schon lange, wird sie schlimmer oder ist sie ernst, sag in einem einfachen Satz, wann man zum Hausarzt geht.)") : ""
      return Gespreksvorm.aanwijzing(t, taal: taal, vorigeVraag: vorigeVraag) + huisarts
    }
    guard treft(advies, t) else { return "" }
    let gezond = treft(gezondheid, t)
    return tekst(
      "\n\n(Aanwijzing voor Melo, schrijf zo, zonder deze woorden over te nemen: begin met één zin over de kern\(gezond ? " en waarom het lastig is" : ""). Dan 3 tot 5 korte **vette kopjes**, elk met 2 of 3 korte, concrete punten die iemand meteen kan doen, met een getal waar dat echt iets zegt; verzin geen getallen.\(gezond ? " Dan een vet blok **Wanneer naar de huisarts** met 2 of 3 signalen die bij deze klacht passen (zoals hoe lang het al duurt)." : "") Eindig met één gerichte vraag die je volgende antwoord persoonlijker maakt, en zeg wat je dan kunt doen.)",
      "\n\n(Note for Melo, write like this, without copying these words: start with one sentence about the core\(gezond ? " and why it is hard" : ""). Then 3 to 5 short **bold headings**, each with 2 or 3 short, concrete points someone can do right away, with a number where it really says something; never make up numbers.\(gezond ? " Then a bold **When to see your doctor** block with 2 or 3 signs that fit this complaint (like how long it has lasted)." : "") End with one specific question that makes your next answer more personal, and say what you can then do.)",
      "\n\n(Hinweis für Melo, schreib so, ohne diese Wörter zu übernehmen: beginne mit einem Satz über den Kern\(gezond ? " und warum es schwer ist" : ""). Dann 3 bis 5 kurze **fette Überschriften**, jede mit 2 oder 3 kurzen, konkreten Punkten, die man sofort umsetzen kann, mit einer Zahl, wo sie wirklich etwas aussagt; erfinde keine Zahlen.\(gezond ? " Dann ein fetter Block **Wann zum Hausarzt** mit 2 oder 3 Anzeichen, die zu dieser Beschwerde passen (wie lange es schon dauert)." : "") Beende mit einer gezielten Frage, die deine nächste Antwort persönlicher macht, und sag, was du dann tun kannst.)")
  }
}

extension Schrijfstijl {
  /// Het blok "Wanneer naar de huisarts" hoort alleen bij gezondheid. Gemma zette het onder "Vereenvoudig (6x)/(3x)" met
  /// "Dit is een wiskundige vraag, dus dit blok is niet van toepassing" (modeltoets 10 nov). In code, niet in de prompt: zonder
  /// gezondheidswoord in de vraag gaat het blok eruit, tot het volgende kopje of het einde. Zelfde op de iPhone en de Mac.
  static let huisartsKop = try! NSRegularExpression(pattern: #"^\s*(?:#{1,6}\s*)?(?:\*\*|__)?\s*(?:wanneer (?:naar|moet je naar) de (?:huisarts|dokter)|when to (?:see|call) (?:your|a) (?:doctor|gp)|wann (?:zum|zur) (?:hausarzt|hausärztin|arzt|ärztin))\b"#, options: [.caseInsensitive])
  static let volgendeKop = try! NSRegularExpression(pattern: #"^\s*(?:#{1,6}\s+\S|\*\*[^*]+\*\*\s*:?\s*$|__[^_]+__\s*:?\s*$)"#)
  static func zonderHuisartsblok(_ a: String, vraag: String) -> String {
    guard !treft(gezondheid, vraag) else { return a }
    var regels = a.components(separatedBy: "\n")
    guard let begin = regels.firstIndex(where: { treft(huisartsKop, $0) }) else { return a }
    var eind = begin + 1
    while eind < regels.count, !treft(volgendeKop, regels[eind]) { eind += 1 }
    regels.removeSubrange(begin..<eind)
    return regels.joined(separator: "\n").replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
  }
}

/// De toon die je kiest op je profielpagina (29 nov: "hz kan ik niks aanpassen?"): een korte aanwijzing achter elke
/// vraag. Gewoon voegt niets toe. Zelfde op de iPhone en de Mac.
enum MeloToon: String, CaseIterable, Identifiable {
  case gewoon, kort, warm, zakelijk
  static let sleutel = "melo.toon"
  var id: String { rawValue }
  static var nu: MeloToon {
    get { MeloToon(rawValue: UserDefaults.standard.string(forKey: sleutel) ?? "") ?? .gewoon }
    set { UserDefaults.standard.set(newValue.rawValue, forKey: sleutel) }
  }
  var naam: String {
    switch self {
    case .gewoon: L("Gewoon", "Normal")
    case .kort: L("Kort", "Short")
    case .warm: L("Warm", "Warm")
    case .zakelijk: L("Zakelijk", "Businesslike")
    }
  }
  var aanwijzing: String {
    switch self {
    case .gewoon: ""
    case .kort: L("\n\n(Aanwijzing voor Melo: antwoord kort, hooguit drie zinnen.)", "\n\n(Note for Melo: answer briefly, three sentences at most.)")
    case .warm: L("\n\n(Aanwijzing voor Melo: antwoord warm en persoonlijk, als een goede vriend.)", "\n\n(Note for Melo: answer warmly and personally, like a good friend.)")
    case .zakelijk: L("\n\n(Aanwijzing voor Melo: antwoord zakelijk en to the point, zonder emoji.)", "\n\n(Note for Melo: answer in a businesslike way, to the point, no emoji.)")
    }
  }
}
