// De taal van Melo (27 okt 2026: "zorg ook dat ik de app kan vertalen naar alle talen"). Melo spreekt elke taal die
// het model van Apple op het apparaat doet: SystemLanguageModel.default.supportedLanguages, gemeten op macOS 26.7.1.
// Nederlands, Engels en Duits staan zoals altijd in de code: L(nl, en, de). Voor de andere talen zoekt L() het Engels op in
// Talen/<taal>.lproj/Melo.strings; die tabellen maakt vertalen/maak.py uit vertalen/vertaald/<taal>.json (plan: vertalen/PLAN.md).
// Hetzelfde bestand in Melo voor iPhone (Gedeeld/Talen.swift) en Melo voor Mac (Talen.swift): pas ze samen aan.
// Toets: sh toets-talen.sh.
import Foundation
import NaturalLanguage

/// De eerste taal uit de talen van het apparaat die Melo spreekt, anders Engels. Kies je in Instellingen een eigen taal voor
/// Melo, dan staat die vooraan. Locale.preferredLanguages, niet Locale.current: dat is in een toetsenbord de taal van de
/// bundel (proef 16 okt).
enum MeloTaal: String, Sendable, CaseIterable {
  case nl, en, de, fr, es, it, pt, da, sv, nb, tr, ja, ko, zh, vi
  /// De taal van Melo: die van de vraag waar Melo nu aan werkt (`vraag`), anders die van het apparaat.
  static var nu: MeloTaal { vraag ?? toestel }

  /// De taal van de vraag, alleen tijdens het werk aan dat antwoord (Chat.stuur zet hem met `$vraag.withValue`): wat de app
  /// zelf schrijft (verdelen, agenda, de rekening-kop, het vangnet) komt dan in de taal van de vraag, en de knoppen en
  /// schermen blijven in de taal van het apparaat. Een iPhone in het Engels met een Nederlandse vraag gaf "€84.60 split 6
  /// ways" en "Tomorrow (Sunday…)" (iPhone 15 Pro, 31 okt). Alleen nl, en en de: die staan in de code, zonder vertaaltabel.
  @TaskLocal static var vraag: MeloTaal?

  /// De taal van een vraag als die zeker is, anders nil. Eerst alleen nl, en en de (de taalherkenning van het apparaat, beperkt
  /// tot die drie, had elke korte vraag goed: "Hoi, wie ben jij?", "Plan mijn week", "Wie spät ist es?"; "Hallo" en "ok"
  /// blijven twijfel). Sinds 16 nov (hele markt) alle 15 talen van Melo: een Franse vraag op een Engelse iPhone krijgt de
  /// kaarten en vaste zinnen in het Frans. Talen die op elkaar lijken (Deens, Noors, Zweeds, Nederlands) en korte vragen in
  /// een andere taal dan nl, en, de of die van het apparaat tellen pas vanaf vier woorden.
  static func van(_ vraag: String) -> MeloTaal? {
    let woorden = vraag.split(whereSeparator: { !$0.isLetter }).count
    let azie = vraag.unicodeScalars.contains { (0x3040...0x30FF).contains($0.value) || (0xAC00...0xD7AF).contains($0.value) || (0x4E00...0x9FFF).contains($0.value) }
    guard woorden >= 2 || (azie && vraag.count >= 4) else { return nil }
    let herken = NLLanguageRecognizer()
    herken.languageConstraints = Array(herkenbaar.keys)
    herken.processString(vraag)
    guard let (taal, kans) = herken.languageHypotheses(withMaximum: 1).first, kans >= 0.9, let m = herkenbaar[taal] else { return nil }
    if [.nl, .en, .de].contains(m) || m == toestel || azie || woorden >= 4 { return m }
    return nil
  }
  static let herkenbaar: [NLLanguage: MeloTaal] = [.dutch: .nl, .english: .en, .german: .de, .french: .fr, .spanish: .es, .italian: .it,
    .portuguese: .pt, .danish: .da, .swedish: .sv, .norwegian: .nb, .turkish: .tr, .japanese: .ja, .korean: .ko, .simplifiedChinese: .zh, .vietnamese: .vi]

  /// De taal van Melo: wat je zelf koos (welkomscherm of Instellingen › Taal en land, 17 nov), anders die van het apparaat.
  static var toestel: MeloTaal { gekozen ?? apparaat }
  /// Zelf gekozen; nil = de taal van het apparaat.
  static var gekozen: MeloTaal? { UserDefaults.standard.string(forKey: gekozenSleutel).flatMap(MeloTaal.init(rawValue:)) }
  static let gekozenSleutel = "meloTaal"
  /// Kiezen: Melo praat meteen in die taal; de knoppen van iOS zelf (Annuleer, datums) volgen bij de volgende start
  /// (AppleLanguages, dezelfde instelling als Instellingen › Apps › Melo › Taal). Nil: terug naar de taal van het apparaat.
  static func kies(_ t: MeloTaal?) {
    let d = UserDefaults.standard
    if let t {
      d.set(t.rawValue, forKey: gekozenSleutel)
      d.set([t == .zh ? "zh-Hans" : t.rawValue], forKey: "AppleLanguages")
    } else {
      d.removeObject(forKey: gekozenSleutel); d.removeObject(forKey: "AppleLanguages")
    }
  }
  /// De naam in de taal zelf, voor de taalknop ("Nederlands", "Deutsch", "日本語").
  var eigenNaam: String {
    switch self {
    case .nl: "Nederlands"
    case .en: "English"
    case .de: "Deutsch"
    case .fr: "Français"
    case .es: "Español"
    case .it: "Italiano"
    case .pt: "Português"
    case .da: "Dansk"
    case .sv: "Svenska"
    case .nb: "Norsk"
    case .tr: "Türkçe"
    case .ja: "日本語"
    case .ko: "한국어"
    case .zh: "中文"
    case .vi: "Tiếng Việt"
    }
  }

  /// De eerste taal van het apparaat die Melo spreekt, anders Engels.
  static let apparaat: MeloTaal = {
    for t in Locale.preferredLanguages {
      let code = Locale.Language(identifier: t).languageCode?.identifier ?? String(t.prefix(2))
      if let taal = MeloTaal(rawValue: code) { return taal }
      if code == "no" || code == "nn" { return .nb }
    }
    return .en
  }()

  /// Voor datums, tijden en getallen in de taal van Melo.
  var locale: Locale { Locale(identifier: id) }
  /// Taal en land, zoals de spraakherkenning en de stemmen ze willen ("fr-FR").
  var spraak: String { id.replacingOccurrences(of: "_", with: "-") }
  private var id: String {
    switch self {
    case .nl: "nl_NL"
    case .en: "en_US"
    case .de: "de_DE"
    case .fr: "fr_FR"
    case .es: "es_ES"
    case .it: "it_IT"
    case .pt: "pt_BR"
    case .da: "da_DK"
    case .sv: "sv_SE"
    case .nb: "nb_NO"
    case .tr: "tr_TR"
    case .ja: "ja_JP"
    case .ko: "ko_KR"
    case .zh: "zh_CN"
    case .vi: "vi_VN"
    }
  }
  /// De naam in het Engels, voor de regels van het model ("Always answer in French").
  var naam: String {
    switch self {
    case .nl: "Dutch"
    case .en: "English"
    case .de: "German"
    case .fr: "French"
    case .es: "Spanish"
    case .it: "Italian"
    case .pt: "Portuguese"
    case .da: "Danish"
    case .sv: "Swedish"
    case .nb: "Norwegian"
    case .tr: "Turkish"
    case .ja: "Japanese"
    case .ko: "Korean"
    case .zh: "Chinese"
    case .vi: "Vietnamese"
    }
  }
  /// Schrijft deze taal 1,5 (komma) of 1.5 (punt)? Rekenen leest 1,000 dan anders.
  var decimaleKomma: Bool { locale.decimalSeparator == "," }
  /// Heeft de taal meer tokens per woord nodig dan Engels of Nederlands? Met 220 stopten Duitse antwoorden midden in een
  /// woord (21 okt); voor de nieuwe talen nemen we dezelfde ruimte als Duits.
  var meerTokens: Bool { self != .nl && self != .en }
}

/// Een tekst in de taal van Melo: Nederlands, Engels, Duits (in die volgorde, zoals overal in de code). Andere talen: de
/// vertaling van het Engels uit de tabel, of het Engels als die er niet is.
func L(_ nl: String, _ en: String, _ de: String) -> String {
  switch MeloTaal.nu {
  case .nl: nl
  case .en: en
  case .de: de
  default: Vertaling.van(en)
  }
}

/// Twee talen (Melo voor Mac, en gedeelde bestanden). Duits en de andere talen komen uit de tabel.
func L(_ nl: String, _ en: String) -> String {
  switch MeloTaal.nu {
  case .nl: nl
  case .en: en
  default: Vertaling.van(en)
  }
}

/// De vertaaltabel van de taal van Melo. De sleutel is het Engels. Een tekst met een tussenvoegsel staat er als sjabloon
/// in ("%@ photos", in het Spaans "%@ fotos"): L() krijgt het ingevulde Engels ("3 photos"), zoekt het sjabloon
/// dat erop past en zet de tussenvoegsels in de vertaling. %1$@ en %2$@ mogen de volgorde omdraaien.
enum Vertaling {
  static func van(_ en: String) -> String {
    let taal = MeloTaal.nu
    if let v = tabel(taal)[en] { return v }
    return opslag.haal(taal.rawValue + "|" + en) { _ in
      let r = NSRange(en.startIndex..., in: en)
      for (rx, doel) in sjablonen(taal) {
        guard let m = rx.firstMatch(in: en, range: r) else { continue }
        let delen = (1..<m.numberOfRanges).map { Range(m.range(at: $0), in: en).map { String(en[$0]) } ?? "" }
        return invullen(doel, delen)
      }
      return en
    }
  }

  /// "%2$@ en %1$@" met ["a", "b"] = "b en a"; "%@ en %@" = "a en b".
  static func invullen(_ doel: String, _ delen: [String]) -> String {
    var uit = "", volgende = 0, i = doel.startIndex
    while i < doel.endIndex {
      if doel[i] == "%" {
        let rest = doel[doel.index(after: i)...]
        if rest.hasPrefix("@") {
          uit += volgende < delen.count ? delen[volgende] : ""; volgende += 1
          i = doel.index(i, offsetBy: 2); continue
        }
        if let n = rest.first?.wholeNumberValue, rest.dropFirst().hasPrefix("$@") {
          uit += n - 1 < delen.count && n > 0 ? delen[n - 1] : ""
          i = doel.index(i, offsetBy: 4); continue
        }
      }
      uit.append(doel[i]); i = doel.index(after: i)
    }
    return uit
  }

  /// De tabel van de taal van Melo nu (die van de vraag, anders van het apparaat). Per taal één keer geladen (16 nov: eerder één
  /// tabel voor de hele app, van de taal die als eerste gevraagd werd).
  static var tabel: [String: String] { tabel(MeloTaal.nu) }
  static func tabel(_ t: MeloTaal) -> [String: String] { tabellen.haal(t) { laad($0.rawValue) } }

  /// De tabel van een taal: uit de app (Talen/<taal>.lproj), of voor een toets zonder bundel uit de map in MELO_TALEN.
  static func laad(_ code: String) -> [String: String] {
    let taal = code == "zh" ? "zh-Hans" : code
    var url = Bundle.main.url(forResource: "Melo", withExtension: "strings", subdirectory: nil, localization: taal)
    if url == nil, let map = ProcessInfo.processInfo.environment["MELO_TALEN"] {
      url = URL(fileURLWithPath: map).appendingPathComponent("\(taal).lproj/Melo.strings")
    }
    guard let url, let d = NSDictionary(contentsOf: url) as? [String: String] else { return [:] }
    return d
  }

  /// Sjablonen met de meeste vaste tekst eerst: "%@ photos found" gaat voor "%@ found".
  static func sjablonen(_ t: MeloTaal) -> [(NSRegularExpression, String)] { regels.haal(t) { maakSjablonen(tabel($0)) } }
  static var sjablonen: [(NSRegularExpression, String)] { sjablonen(MeloTaal.nu) }
  static func maakSjablonen(_ tabel: [String: String]) -> [(NSRegularExpression, String)] { tabel
    .filter { $0.key.contains("%@") }
    .sorted { $0.key.replacingOccurrences(of: "%@", with: "").count > $1.key.replacingOccurrences(of: "%@", with: "").count }
    .compactMap { sleutel, doel in
      let p = sleutel.components(separatedBy: "%@").map(NSRegularExpression.escapedPattern(for:)).joined(separator: "(.*?)")
      return (try? NSRegularExpression(pattern: "^" + p + "$", options: [.dotMatchesLineSeparators])).map { ($0, doel) }
    }
  }

  private static let tabellen = PerTaal<[String: String]>()
  private static let regels = PerTaal<[(NSRegularExpression, String)]>()
  private final class PerTaal<T>: @unchecked Sendable {
    private let slot = NSLock()
    private var d: [MeloTaal: T] = [:]
    func haal(_ t: MeloTaal, _ maak: (MeloTaal) -> T) -> T {
      slot.lock(); defer { slot.unlock() }
      if let x = d[t] { return x }
      let x = maak(t); d[t] = x; return x
    }
  }

  /// Ingevulde teksten die al eens opgezocht zijn: SwiftUI vraagt dezelfde tekst bij elke tekening.
  private static let opslag = Opslag()
  private final class Opslag: @unchecked Sendable {
    private let slot = NSLock()
    private var gezien: [String: String] = [:]
    func haal(_ en: String, _ maak: (String) -> String) -> String {
      let sleutel = MeloTaal.nu.rawValue + "|" + en   // per taal: na een andere taal kiezen niet de oude vertaling
      slot.lock(); let oud = gezien[sleutel]; slot.unlock()
      if let oud { return oud }
      let nieuw = maak(en)
      slot.lock(); if gezien.count > 2000 { gezien.removeAll() }; gezien[sleutel] = nieuw; slot.unlock()
      return nieuw
    }
  }
}

/// De woorden die je typt of zegt als opdracht aan Melo, in alle 15 talen (17 nov 2026, "fix alle talen"): terugdraaien,
/// het verslag van Remote control en ja of nee op een voorstel. De vertaalde zinnen ("Typ terug om het terug te draaien",
/// "App ‘verslag’ …") noemen precies het woord uit `terug` en `verslag`. Een woord telt alleen als het hele bericht is
/// ("ik kom terug" draait niets terug). Elke taal telt altijd, ook buiten de taal van het apparaat: je typt in WhatsApp
/// misschien in een andere taal dan je Mac. Toets: sh toets-opdrachtwoorden.sh.
enum Opdrachtwoord {
  /// Het woord om iets terug te draaien, zoals de app het noemt.
  static let terug: [MeloTaal: String] = [.nl: "terug", .en: "undo", .de: "rückgängig", .fr: "annuler", .es: "deshacer", .it: "annulla",
    .pt: "desfazer", .da: "fortryd", .sv: "ångra", .nb: "angre", .tr: "geri al", .ja: "取り消し", .ko: "취소", .zh: "撤销", .vi: "hoàn tác"]
  /// Het woord voor het verslag van vandaag (Remote control in WhatsApp).
  static let verslag: [MeloTaal: String] = [.nl: "verslag", .en: "report", .de: "bericht", .fr: "rapport", .es: "informe", .it: "resoconto",
    .pt: "relatório", .da: "rapport", .sv: "rapport", .nb: "rapport", .tr: "rapor", .ja: "報告", .ko: "보고", .zh: "报告", .vi: "báo cáo"]
  /// Ja en nee op een voorstel, per taal (een paar vormen).
  static let ja: [MeloTaal: [String]] = [.nl: ["ja"], .en: ["yes"], .de: ["ja"], .fr: ["oui"], .es: ["sí", "si"], .it: ["sì", "si"],
    .pt: ["sim"], .da: ["ja"], .sv: ["ja"], .nb: ["ja"], .tr: ["evet"], .ja: ["はい"], .ko: ["네", "예"], .zh: ["是", "好", "好的"], .vi: ["có", "vâng", "đồng ý"]]
  static let nee: [MeloTaal: [String]] = [.nl: ["nee"], .en: ["no"], .de: ["nein"], .fr: ["non"], .es: ["no"], .it: ["no"],
    .pt: ["não", "nao"], .da: ["nej"], .sv: ["nej"], .nb: ["nei"], .tr: ["hayır", "hayir"], .ja: ["いいえ"], .ko: ["아니요", "아니오", "아니"],
    .zh: ["不", "不要", "不用"], .vi: ["không"]]

  /// Het bericht zonder hoofdletters, spaties en leestekens eromheen ("Annulla!" → "annulla", "取り消し。" → "取り消し").
  static func kaal(_ t: String) -> String {
    t.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " .!?,。！？、↩️👍‘’'\"“”«»「」").union(.whitespacesAndNewlines))
  }
  static func isTerug(_ t: String) -> Bool { let k = kaal(t); return terug.values.contains(k) }
  static func isVerslag(_ t: String) -> Bool { let k = kaal(t); return verslag.values.contains(k) }
  static func isJa(_ t: String) -> Bool { let k = kaal(t); return ja.values.contains { $0.contains(k) } }
  static func isNee(_ t: String) -> Bool { let k = kaal(t); return nee.values.contains { $0.contains(k) } }
}

/// Herkennen in de nieuwe talen (27 okt). De kaarten (Vorm.swift) en koppelingen (Koppelingen.swift) kennen de woorden van
/// nl, en en de. Voor Frans, Spaans, Italiaans, Portugees, Deens, Zweeds en Noors zet deze lijst de vaste woorden eerst om
/// naar Engels: dagen, vandaag en morgen, tijden, "herinner me", "koop", familie. De rest van de zin blijft zoals jij hem
/// typte, dus de titel van de kaart staat in jouw taal. Sinds 16 nov ook afspraken in alle 15 talen, Turks, Japans, Koreaans,
/// Chinees en Vietnamees erbij (`afspraken`, hieronder).
enum Herkenning {
  static func naarEngels(_ t: String) -> String {
    let regels = (afspraken[MeloTaal.nu] ?? []) + (lijsten[MeloTaal.nu] ?? [])
    guard !regels.isEmpty else { return t }
    var uit = t
    for (rx, door) in regels { uit = rx.stringByReplacingMatches(in: uit, range: NSRange(uit.startIndex..., in: uit), withTemplate: door) }
    return uit.replacingOccurrences(of: "\\s{2,}", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
  }

  /// Een woord of zin, met grenzen eromheen (geen letter ervoor of erna). "~" ervoor: het patroon zoals het is.
  private static func maak(_ paren: [(String, String)]) -> [(NSRegularExpression, String)] {
    paren.compactMap { p, door in
      let patroon = p.hasPrefix("~") ? String(p.dropFirst()) : "(?<!\\p{L})(?:" + p + ")(?!\\p{L})"
      return (try? NSRegularExpression(pattern: patroon, options: [.caseInsensitive])).map { ($0, door) }
    }
  }

  /// Tijden: "15h30", "15h", "kl. 9", "klokken 9".
  private static let uren: [(String, String)] = [
    ("~(?<![\\p{L}\\d])(\\d{1,2})\\s?h\\s?(\\d{2})(?!\\d)", "$1:$2"), ("~(?<![\\p{L}\\d])(\\d{1,2})\\s?h(?!\\p{L})", "$1:00"),
    ("~(?<!\\p{L})(?:kl\\.?|klokken|klockan)\\s*(\\d{1,2})", "at $1"),
  ]

  static let lijsten: [MeloTaal: [(NSRegularExpression, String)]] = [
    .fr: maak(uren + [
      ("rappelle-moi de|rappelle-moi d'|rappelle moi de|n'oublie pas de|rappelle-moi|rappelle moi", "remind me"), ("~(?<!\\p{L})d(?:e |')(?=\\p{L}+(?:er|ir|re)(?!\\p{L}))", "to "),
      ("après-demain|apres-demain", "day after tomorrow"), ("aujourd'hui|aujourd’hui", "today"), ("ce soir", "tonight"), ("ce matin", "this morning"), ("cet après-midi", "this afternoon"),
      ("demain matin", "tomorrow morning"), ("demain soir", "tomorrow evening"), ("demain", "tomorrow"),
      ("la semaine prochaine", "next week"), ("cette semaine", "this week"),
      ("(lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche) prochain", "next $1"),
      ("lundi", "monday"), ("mardi", "tuesday"), ("mercredi", "wednesday"), ("jeudi", "thursday"), ("vendredi", "friday"), ("samedi", "saturday"), ("dimanche", "sunday"),
      ("tous les jours|chaque jour", "every day"), ("toutes les semaines|chaque semaine", "every week"), ("tous les mois|chaque mois", "every month"),
      ("tous les|toutes les|chaque", "every"), ("le matin", "in the morning"), ("le soir", "in the evening"),
      ("~(?<!\\p{L})à (?=\\d)", "at "), ("chez", "at"), ("avec", "with"), ("et", "and"),
      ("acheter|achète|achete", "buy"), ("liste de courses|courses", "groceries"), ("liste", "list"),
      ("rendez-vous|rdv", "appointment"), ("ajoute|planifie", "add"),
      ("qui", "who"), ("quand|pourquoi|comment|quel|quelle|où|est-ce que|peux-tu|combien", "what"),
      ("anniversaire", "birthday"), ("numéro de téléphone|numéro|téléphone", "phone"), ("adresse", "address"), ("habite", "lives"),
      ("maman|mère", "mom"), ("papa|père", "dad"), ("grand-mère|mamie", "grandma"), ("grand-père|papi", "grandpa"), ("frère", "brother"), ("sœur|soeur", "sister"),
      ("joue|mets", "play"), ("photo de|photo d'|photo du|photo des", "photo of"), ("trouve|cherche", "find"),
    ]),
    .es: maak(uren + [
      ("recuérdame que|recuerdame que|no olvides", "remind me to"), ("recuérdame|recuerdame", "remind me"),
      ("pasado mañana", "day after tomorrow"), ("mañana por la mañana", "tomorrow morning"), ("mañana por la tarde", "tomorrow afternoon"), ("mañana por la noche", "tomorrow evening"),
      ("por la mañana", "in the morning"), ("por la tarde", "in the afternoon"), ("por la noche", "in the evening"),
      ("esta noche", "tonight"), ("esta tarde", "this afternoon"), ("hoy", "today"), ("mañana|manana", "tomorrow"),
      ("la semana que viene|la próxima semana|la proxima semana", "next week"), ("esta semana", "this week"),
      ("(?:el |este )?(?:próximo|proximo) (lunes|martes|miércoles|miercoles|jueves|viernes|sábado|sabado|domingo)", "next $1"),
      ("(lunes|martes|miércoles|miercoles|jueves|viernes|sábado|sabado|domingo) que viene", "next $1"), ("(?:el|este) (lunes|martes|miércoles|miercoles|jueves|viernes|sábado|sabado|domingo)", "$1"),
      ("lunes", "monday"), ("martes", "tuesday"), ("miércoles|miercoles", "wednesday"), ("jueves", "thursday"), ("viernes", "friday"), ("sábado|sabado", "saturday"), ("domingo", "sunday"),
      ("todos los días|todos los dias|cada día|cada dia", "every day"), ("todas las semanas|cada semana", "every week"), ("todos los meses|cada mes", "every month"),
      ("todos los|todas las|cada", "every"),
      ("a las (?=\\d)|a la (?=\\d)", "at "), ("con", "with"), ("y", "and"), ("en", "at"),
      ("comprar", "buy"), ("lista de la compra|la compra", "groceries"), ("lista", "list"),
      ("cita", "appointment"), ("añade|anade|agenda|programa", "add"),
      ("quién|quien", "who"), ("cuándo|cuando|por qué|cómo|cuál|cual|dónde|donde|puedes|cuánto|cuanto", "what"),
      ("cumpleaños|cumpleanos", "birthday"), ("número de teléfono|número|numero|teléfono|telefono", "phone"), ("dirección|direccion", "address"), ("vive", "lives"),
      ("mamá|mama|madre", "mom"), ("papá|papa|padre", "dad"), ("abuela", "grandma"), ("abuelo", "grandpa"), ("hermano", "brother"), ("hermana", "sister"),
      ("pon|reproduce", "play"), ("foto de", "photo of"), ("busca|encuentra", "find"),
    ]),
    .it: maak(uren + [
      ("ricordami di|ricordami che|non dimenticare di", "remind me to"), ("ricordami", "remind me"),
      ("dopodomani", "day after tomorrow"), ("oggi", "today"), ("stasera", "tonight"), ("stamattina|stamani", "this morning"), ("oggi pomeriggio", "this afternoon"),
      ("domani mattina", "tomorrow morning"), ("domani sera", "tomorrow evening"), ("domani", "tomorrow"),
      ("la prossima settimana|settimana prossima", "next week"), ("questa settimana", "this week"),
      ("(lunedì|lunedi|martedì|martedi|mercoledì|mercoledi|giovedì|giovedi|venerdì|venerdi|sabato|domenica) prossimo", "next $1"), ("prossimo", "next"),
      ("lunedì|lunedi", "monday"), ("martedì|martedi", "tuesday"), ("mercoledì|mercoledi", "wednesday"), ("giovedì|giovedi", "thursday"), ("venerdì|venerdi", "friday"), ("sabato", "saturday"), ("domenica", "sunday"),
      ("ogni giorno|tutti i giorni", "every day"), ("ogni settimana|tutte le settimane", "every week"), ("ogni mese|tutti i mesi", "every month"),
      ("ogni|tutti i|tutte le", "every"), ("di mattina", "in the morning"), ("di sera", "in the evening"),
      ("~(?<!\\p{L})(?:alle|all'|all’)\\s?(?=\\d)", "at "), ("~(?<!\\p{L})di (?=\\p{L}+(?:are|ere|ire)(?!\\p{L}))", "to "), ("da", "at"), ("con", "with"), ("e", "and"),
      ("comprare|compra", "buy"), ("lista della spesa|spesa", "groceries"), ("lista", "list"),
      ("appuntamento", "appointment"), ("aggiungi|pianifica", "add"),
      ("chi", "who"), ("quando|perché|perche|quale|dove|puoi|quanto", "what"),
      ("compleanno", "birthday"), ("numero di telefono|numero|telefono", "phone"), ("indirizzo", "address"), ("abita|vive", "lives"),
      ("mamma|madre", "mom"), ("papà|papa|padre", "dad"), ("nonna", "grandma"), ("nonno", "grandpa"), ("fratello", "brother"), ("sorella", "sister"),
      ("metti|riproduci", "play"), ("foto di|foto del|foto della", "photo of"), ("trova|cerca", "find"),
    ]),
    .pt: maak(uren + [
      ("me lembre de|me lembra de|lembre-me de|me lembre que|não esqueça de|nao esqueca de", "remind me to"), ("me lembre|me lembra|lembre-me", "remind me"),
      ("depois de amanhã|depois de amanha", "day after tomorrow"), ("hoje à noite|hoje a noite", "tonight"), ("hoje", "today"),
      ("amanhã de manhã|amanha de manha", "tomorrow morning"), ("amanhã à noite|amanha a noite", "tomorrow evening"), ("amanhã|amanha", "tomorrow"),
      ("semana que vem|próxima semana|proxima semana", "next week"), ("esta semana|essa semana", "this week"),
      ("(segunda|terça|terca|quarta|quinta|sexta)(?:-feira| feira)", "$1"),
      ("(?:na |no )?(?:próxima|proxima|próximo|proximo) (segunda|terça|terca|quarta|quinta|sexta|sábado|sabado|domingo)", "next $1"),
      ("(?:na|no|nesta|neste|esta|este) (segunda|terça|terca|quarta|quinta|sexta|sábado|sabado|domingo)", "$1"),
      ("segunda", "monday"), ("terça|terca", "tuesday"), ("quarta", "wednesday"), ("quinta", "thursday"), ("sexta", "friday"), ("sábado|sabado", "saturday"), ("domingo", "sunday"),
      ("todo dia|todos os dias|cada dia", "every day"), ("toda semana|todas as semanas|cada semana", "every week"), ("todo mês|todo mes|todos os meses|cada mês", "every month"),
      ("todo|toda|todos os|todas as|cada", "every"), ("de manhã|de manha", "in the morning"), ("à noite|a noite", "in the evening"),
      ("~(?<!\\p{L})(?:às|as|à)\\s(?=\\d)", "at "), ("~(?<!\\p{L})de (?=\\p{L}+(?:ar|er|ir)(?!\\p{L}))", "to "), ("com", "with"), ("e", "and"), ("no|na|em", "at"),
      ("comprar|compre", "buy"), ("lista de compras|compras", "groceries"), ("lista", "list"),
      ("consulta|compromisso", "appointment"), ("adicione|agende|marque", "add"),
      ("quem", "who"), ("quando|por que|qual|onde|pode|quanto", "what"),
      ("aniversário|aniversario", "birthday"), ("número de telefone|número|numero|telefone|celular", "phone"), ("endereço|endereco", "address"), ("mora", "lives"),
      ("mãe|mae|mamãe", "mom"), ("pai|papai", "dad"), ("avó|vovó", "grandma"), ("avô|vovô", "grandpa"), ("irmão|irmao", "brother"), ("irmã|irma", "sister"),
      ("toque|coloque", "play"), ("foto de|foto do|foto da", "photo of"), ("encontre|procure|ache", "find"),
    ]),
    .da: maak(uren + nordisk + [
      ("mind mig om at|påmind mig om at|husk at", "remind me to"), ("i overmorgen|overmorgen", "day after tomorrow"), ("i dag", "today"), ("i aften", "tonight"),
      ("i morgen tidlig", "tomorrow morning"), ("i morgen", "tomorrow"), ("næste uge", "next week"), ("denne uge", "this week"), ("næste", "next"),
      ("hver dag", "every day"), ("hver uge", "every week"), ("hver måned", "every month"), ("hver", "every"),
      ("køb|købe", "buy"), ("indkøbsliste|indkøb", "groceries"), ("liste", "list"), ("aftale", "appointment"), ("tilføj", "add"),
      ("hvem", "who"), ("hvornår|hvorfor|hvordan|hvilken|hvor|kan du|hvad", "what"),
      ("fødselsdag", "birthday"), ("telefonnummer|nummer", "phone"), ("adresse", "address"), ("bor", "lives"),
      ("mor", "mom"), ("far", "dad"), ("bror", "brother"), ("søster", "sister"),
      ("spil|afspil", "play"), ("billede af|foto af", "photo of"), ("find", "find"),
    ]),
    .sv: maak(uren + nordisk + [
      ("påminn mig om att|påminn mig att|kom ihåg att", "remind me to"), ("i övermorgon|övermorgon", "day after tomorrow"), ("i dag|idag", "today"), ("i kväll|ikväll", "tonight"),
      ("i morgon bitti|imorgon bitti", "tomorrow morning"), ("i morgon|imorgon", "tomorrow"), ("nästa vecka", "next week"), ("denna vecka|den här veckan", "this week"), ("nästa", "next"),
      ("varje dag", "every day"), ("varje vecka", "every week"), ("varje månad", "every month"), ("varje", "every"),
      ("köp|köpa", "buy"), ("inköpslista|handla", "groceries"), ("lista", "list"), ("möte|tid hos", "appointment"), ("lägg till", "add"),
      ("vem", "who"), ("när|varför|hur|vilken|kan du|vad", "what"),
      ("födelsedag", "birthday"), ("telefonnummer|nummer", "phone"), ("adress", "address"), ("bor", "lives"),
      ("mamma|mor", "mom"), ("pappa|far", "dad"), ("bror", "brother"), ("syster", "sister"),
      ("spela", "play"), ("bild på|foto på", "photo of"), ("hitta", "find"),
    ]),
    .nb: maak(uren + nordisk + [
      ("minn meg på å|påminn meg om å|husk å", "remind me to"), ("i overmorgen|overmorgen", "day after tomorrow"), ("i dag", "today"), ("i kveld", "tonight"),
      ("i morgen tidlig", "tomorrow morning"), ("i morgen", "tomorrow"), ("neste uke", "next week"), ("denne uken", "this week"), ("neste", "next"),
      ("hver dag", "every day"), ("hver uke", "every week"), ("hver måned", "every month"), ("hver", "every"),
      ("kjøp|kjøpe", "buy"), ("handleliste|handle", "groceries"), ("liste", "list"), ("avtale", "appointment"), ("legg til", "add"),
      ("hvem", "who"), ("når|hvorfor|hvordan|hvilken|hvor|kan du|hva", "what"),
      ("bursdag|fødselsdag", "birthday"), ("telefonnummer|nummer", "phone"), ("adresse", "address"), ("bor", "lives"),
      ("mamma|mor", "mom"), ("pappa|far", "dad"), ("bror", "brother"), ("søster", "sister"),
      ("spill", "play"), ("bilde av|foto av", "photo of"), ("finn", "find"),
    ]),
  ]

  /// Dagen in het Deens, Zweeds en Noors, en "met", "en", "bij".
  private static let nordisk: [(String, String)] = [
    ("på mandag|mandag|måndag", "monday"), ("på tirsdag|tirsdag|tisdag", "tuesday"), ("på onsdag|onsdag", "wednesday"), ("på torsdag|torsdag", "thursday"),
    ("på fredag|fredag", "friday"), ("på lørdag|lørdag|lördag", "saturday"), ("på søndag|søndag|söndag", "sunday"),
    ("med", "with"), ("og|och", "and"), ("hos", "at"),
  ]

  // MARK: afspraken in alle talen (16 nov 2026)

  // De taaltoets van 16 nov (harnas/TAALTOETS-UITSLAG.md): buiten nl, en en de werd een afspraak bijna nooit een kaart, en
  // Japans, Koreaans en Chinees 0 van 10. Deze regels gaan vóór de lijsten hierboven en zetten datum, tijd, duur en "herinner
  // me" / "zet in mijn agenda" om naar het Engels dat Vormen.herken kent ("next week tuesday", "4/12", "from 10:00 to 11:30",
  // "quarter past 4", "in two weeks", "on the last day of the month"). De titel blijft in jouw taal. Toets:
  // sh toets-typkaart-talen.sh (de afspraakzinnen van de taaltoets, zonder model).

  /// De maanden in het Engels, in de volgorde januari … december.
  private static let maandEn = ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december"]
  private static func maanden(_ namen: [String]) -> [(String, String)] { zip(namen, maandEn).map { ($0, $1) } }
  private static let maandRx = maandEn.joined(separator: "|")
  /// "4 de diciembre" → "4 december", "le 26 november" → "26 november" (na de maanden).
  private static let datumLos: [(String, String)] = [
    ("~(?<!\\p{L})(\\d{1,2})\\.? de (" + maandRx + ")(?!\\p{L})", "$1 $2"),
    ("~(?<!\\p{L})(?:le|el|il|a|o|no|na|dia|den|the) (?=\\d{1,2}\\.? (?:" + maandRx + ")(?!\\p{L}))", ""),
  ]
  /// "uur:minuut" van 1 of 2 cijfers: "7:5" → "7:05".
  private static let kort: [(String, String)] = [("~(?<!\\d)(\\d{1,2}):(\\d)(?!\\d)", "$1:0$2")]
  /// "half acht" in het Deens, Zweeds en Noors ("halv otte", "halv åtta") is 7:30, zoals in het Nederlands: "half 8".
  private static func halv(_ getallen: [String]) -> [(String, String)] {
    getallen.enumerated().map { ("halv \($1)", "half \($0 + 1)") } + [("~(?<!\\p{L})halv (\\d{1,2})(?!\\d)", "half $1")]
  }
  /// Woorden in de Aziatische schriften staan los: na het omzetten de partikels aan het begin van een stuk weg.
  private static func losPartikel(_ p: String) -> (String, String) { ("~(^|\\s)(?:" + p + ")+(?=\\S)", "$1") }

  static let afspraken: [MeloTaal: [(NSRegularExpression, String)]] = [
    .fr: maak(maanden(["janvier", "février|fevrier", "mars", "avril", "mai", "juin", "juillet", "août|aout", "septembre", "octobre", "novembre", "décembre|decembre"]) + datumLos + [
      ("~(?<![\\p{L}\\d])(\\d{1,2})\\s?h(?:eures?)?\\s+et quart(?!\\p{L})", "quarter past $1"), ("~(?<![\\p{L}\\d])(\\d{1,2})\\s?h(?:eures?)?\\s+et demie(?!\\p{L})", "half past $1"),
      ("~(?<![\\p{L}\\d])(\\d{1,2})\\s?h(?:eures?)?\\s+moins (?:le )?quart(?!\\p{L})", "quarter to $1"),
      ("~(?<![\\p{L}\\d])(\\d{1,2})\\s?h\\s?(\\d{2})(?!\\d)", "$1:$2"), ("~(?<![\\p{L}\\d])(\\d{1,2})\\s?h(?:eures?)?(?!\\p{L})", "$1:00"),
      ("~(?<!\\p{L})de (\\d{1,2}:\\d{2}) à (\\d{1,2}:\\d{2})", "from $1 to $2"),
      ("~(?<!\\p{L})(?:le )?(lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche) (?:de la semaine prochaine|prochain de la semaine)", "next week $1"),
      ("~(?<!\\p{L})le (?=(?:lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche)(?!\\p{L}))", ""),
      ("dans une semaine", "in a week"), ("dans deux semaines", "in two weeks"), ("dans trois semaines", "in three weeks"), ("~(?<!\\p{L})dans (\\d{1,2}) semaines", "in $1 weeks"),
      ("dans deux jours", "in two days"), ("~(?<!\\p{L})dans (\\d{1,2}) jours", "in $1 days"),
      ("(?:le )?dernier jour du mois", "on the last day of the month"),
      ("du soir|le soir", "in the evening"), ("du matin", "in the morning"), ("de l'après-midi|de l’après-midi", "in the afternoon"),
      ("~(?<!\\p{L})à (?=quarter|half)", "at "),
      ("~^(?:mets|ajoute|note|inscris)(?=.*(?:agenda|calendrier))", "put"), ("dans mon agenda|à mon agenda|dans l'agenda|dans mon calendrier|à mon calendrier", "in my calendar"),
    ]),
    .es: maak(maanden(["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre|setiembre", "octubre", "noviembre", "diciembre"]) + datumLos + [
      ("~(?<!\\p{L})(?:a las |a la )?(\\d{1,2}) y media(?!\\p{L})", "at half past $1"), ("~(?<!\\p{L})(?:a las |a la )?(\\d{1,2}) y cuarto(?!\\p{L})", "at quarter past $1"),
      ("~(?<!\\p{L})(?:a las |a la )?(\\d{1,2}) menos cuarto(?!\\p{L})", "at quarter to $1"),
      ("~(?<!\\p{L})(?:de|desde) (?:las |la )?(\\d{1,2}:\\d{2}) (?:a|hasta) (?:las |la )?(\\d{1,2}:\\d{2})", "from $1 to $2"),
      ("~(?<!\\p{L})(?:el )?(lunes|martes|miércoles|miercoles|jueves|viernes|sábado|sabado|domingo) de la (?:semana que viene|próxima semana|proxima semana)", "next week $1"),
      ("dentro de una semana|en una semana", "in a week"), ("dentro de dos semanas|en dos semanas", "in two weeks"), ("dentro de tres semanas|en tres semanas", "in three weeks"),
      ("~(?<!\\p{L})(?:dentro de|en) (\\d{1,2}) semanas", "in $1 weeks"), ("dentro de dos días|en dos días", "in two days"), ("~(?<!\\p{L})(?:dentro de|en) (\\d{1,2}) días", "in $1 days"),
      ("(?:el )?último día del mes|ultimo dia del mes", "on the last day of the month"),
      ("de la tarde|de la noche", "in the evening"), ("de la mañana", "in the morning"),
      ("~(?<=\\d|month|tomorrow|today) que (?=\\p{L})", " to "),
      ("~^(?:pon|añade|anade|apunta|mete|agrega)(?=.*(?:agenda|calendario))", "put"), ("en mi agenda|a mi agenda|en mi calendario|al calendario|en el calendario", "in my calendar"),
    ]),
    .it: maak(maanden(["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"]) + datumLos + [
      ("~(?<!\\p{L})(?:alle |all'|all’)?(\\d{1,2}) e mezz[ao](?!\\p{L})", "at half past $1"), ("~(?<!\\p{L})(?:alle |all'|all’)?(\\d{1,2}) e (?:un )?quarto(?!\\p{L})", "at quarter past $1"),
      ("~(?<!\\p{L})(?:alle |all'|all’)?(\\d{1,2}) meno (?:un )?quarto(?!\\p{L})", "at quarter to $1"),
      ("~(?<!\\p{L})(?:dalle|da) (\\d{1,2}(?::\\d{2})?) (?:alle|a) (\\d{1,2}(?::\\d{2})?)(?![\\d:])", "from $1 to $2"),
      ("~(?<!\\p{L})(lunedì|lunedi|martedì|martedi|mercoledì|mercoledi|giovedì|giovedi|venerdì|venerdi|sabato|domenica) della (?:prossima settimana|settimana prossima)", "next week $1"),
      ("tra una settimana|fra una settimana", "in a week"), ("tra due settimane|fra due settimane", "in two weeks"), ("tra tre settimane|fra tre settimane", "in three weeks"),
      ("~(?<!\\p{L})(?:tra|fra) (\\d{1,2}) settimane", "in $1 weeks"), ("tra due giorni|fra due giorni", "in two days"), ("~(?<!\\p{L})(?:tra|fra) (\\d{1,2}) giorni", "in $1 days"),
      ("l'ultimo giorno del mese|l’ultimo giorno del mese|ultimo giorno del mese", "on the last day of the month"),
      ("di pomeriggio|del pomeriggio", "in the afternoon"), ("~(?<!\\p{L})il (?=\\d)", ""),
      ("~^(?:metti|aggiungi|segna|inserisci)(?=.*(?:agenda|calendario))", "put"), ("nella mia agenda|in agenda|nel mio calendario|nel calendario|in calendario", "in my calendar"),
    ]),
    .pt: maak(maanden(["janeiro", "fevereiro", "março|marco", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]) + datumLos + [
      ("lembra-me de|lembra me de|lembra-me que", "remind me to"), ("lembra-me|lembra me", "remind me"),
      ("~(?<!\\p{L})(?:às |as |à )?(\\d{1,2}) e meia(?!\\p{L})", "at half past $1"), ("~(?<!\\p{L})(?:às |as |à )?(\\d{1,2}) e (?:um )?quarto(?!\\p{L})", "at quarter past $1"),
      ("~(?<!\\p{L})(?:às |as |à )?(\\d{1,2}) menos (?:um )?quarto(?!\\p{L})", "at quarter to $1"),
      ("~(?<!\\p{L})(?:das|de) (\\d{1,2}(?::\\d{2})?) (?:às|as|a|até) (\\d{1,2}(?::\\d{2})?)(?![\\d:])", "from $1 to $2"),
      ("~(?<!\\p{L})(?:na |no )?(segunda|terça|terca|quarta|quinta|sexta|sábado|sabado|domingo)(?:-feira| feira)? da (?:próxima semana|proxima semana|semana que vem)", "next week $1"),
      ("daqui a uma semana|em uma semana|dentro de uma semana", "in a week"), ("daqui a duas semanas|em duas semanas|dentro de duas semanas", "in two weeks"),
      ("daqui a três semanas|em três semanas", "in three weeks"), ("~(?<!\\p{L})(?:daqui a|em|dentro de) (\\d{1,2}) semanas", "in $1 weeks"),
      ("daqui a dois dias|em dois dias", "in two days"), ("~(?<!\\p{L})(?:daqui a|em|dentro de) (\\d{1,2}) dias", "in $1 days"),
      ("(?:no |o )?último dia do mês|ultimo dia do mes", "on the last day of the month"),
      ("da noite|à noite|a noite", "in the evening"), ("da tarde", "in the afternoon"), ("da manhã|da manha", "in the morning"),
      ("~^(?:põe|poe|coloca|adiciona|marca|mete)(?=.*(?:agenda|calendário|calendario))", "put"), ("na minha agenda|na agenda|no meu calendário|no meu calendario|no calendário", "in my calendar"),
    ]),
    .da: maak([("mind mig om|påmind mig om", "remind me")] + maanden(["januar", "februar", "marts", "april", "maj", "juni", "juli", "august", "september", "oktober", "november", "december"]) + datumLos
      + halv(["et", "to", "tre", "fire", "fem", "seks", "syv", "otte", "ni", "ti", "elleve", "tolv"]) + nordiskAfspraak + [
      ("~(?<!\\p{L})(mandag|tirsdag|onsdag|torsdag|fredag|lørdag|søndag) (?:i )?(?:næste|naeste) uge", "next week $1"),
      ("om en uge", "in a week"), ("om to uger", "in two weeks"), ("om tre uger", "in three weeks"), ("~(?<!\\p{L})om (\\d{1,2}) uger", "in $1 weeks"), ("om to dage", "in two days"),
      ("(?:på |den )?sidste dag i måneden", "on the last day of the month"), ("om aftenen|i aften", "in the evening"), ("om morgenen", "in the morning"),
      ("~^(?:sæt|saet|læg|laeg|tilføj|skriv)(?: ind)?(?=.*kalender)", "put"), ("i min kalender|i kalenderen", "in my calendar"),
    ]),
    .sv: maak([("påminn mig om|påminn mig", "remind me")] + maanden(["januari", "februari", "mars", "april", "maj", "juni", "juli", "augusti", "september", "oktober", "november", "december"]) + datumLos
      + halv(["ett", "två", "tre", "fyra", "fem", "sex", "sju", "åtta", "nio", "tio", "elva", "tolv"]) + nordiskAfspraak + [
      ("~(?<!\\p{L})(måndag|tisdag|onsdag|torsdag|fredag|lördag|söndag) (?:i )?nästa vecka", "next week $1"),
      ("om en vecka", "in a week"), ("om två veckor", "in two weeks"), ("om tre veckor", "in three weeks"), ("~(?<!\\p{L})om (\\d{1,2}) veckor", "in $1 weeks"), ("om två dagar", "in two days"),
      ("(?:på |den )?sista dagen i månaden", "on the last day of the month"), ("på kvällen|i kväll|ikväll", "in the evening"), ("på morgonen", "in the morning"),
      ("~^(?:lägg in|lägg till|skriv in|sätt in)(?=.*kalender)", "put"), ("i min kalender|i kalendern", "in my calendar"),
    ]),
    .nb: maak([("minn meg på|påminn meg om", "remind me")] + maanden(["januar", "februar", "mars", "april", "mai", "juni", "juli", "august", "september", "oktober", "november", "desember"]) + datumLos
      + halv(["ett", "to", "tre", "fire", "fem", "seks", "sju", "åtte", "ni", "ti", "elleve", "tolv"]) + nordiskAfspraak + [
      ("~(?<!\\p{L})(mandag|tirsdag|onsdag|torsdag|fredag|lørdag|søndag) (?:i )?neste uke", "next week $1"),
      ("om en uke", "in a week"), ("om to uker", "in two weeks"), ("om tre uker", "in three weeks"), ("~(?<!\\p{L})om (\\d{1,2}) uker", "in $1 weeks"), ("om to dager", "in two days"),
      ("(?:på |den )?siste dag i måneden", "on the last day of the month"), ("om kvelden|i kveld", "in the evening"), ("om morgenen", "in the morning"),
      ("~^(?:legg inn|legg til|skriv inn|sett inn)(?=.*kalender)", "put"), ("i kalenderen min|i min kalender|i kalenderen", "in my calendar"),
    ]),
    .tr: maak(maanden(["ocak", "şubat|subat", "mart", "nisan", "mayıs|mayis", "haziran", "temmuz", "ağustos|agustos", "eylül|eylul", "ekim", "kasım|kasim", "aralık|aralik"]) + [
      ("~^(.+?)\\s+(?:takvim|ajanda)\\p{L}*\\s+ekle\\p{L}*[.!]?$", "put $1 in my calendar"),
      ("~^(.+?)\\s+hatırlat\\p{L}*[.!]?$", "remind me $1"),
      ("~(?<=\\d)['’]\\p{L}+", ""), ("~(?<!\\p{L})(\\d{1,2}) buçuk\\p{L}*", "half past $1"), ("~(?<!\\p{L})(\\d{1,2}) çeyrek geçe", "quarter past $1"),
      ("~(?<!\\p{L})(\\d{1,2}) çeyrek kala", "quarter to $1"),
      ("~(?<!\\p{L})(\\d{1,2}:\\d{2})\\s*(?:-|–)\\s*(\\d{1,2}:\\d{2})(?:\\s+arası\\p{L}*)?", "from $1 to $2"),
      ("~(?<!\\p{L})saat (?=\\d)", "at "),
      ("yarından sonra|öbür gün|obur gun", "day after tomorrow"), ("yarın|yarin", "tomorrow"), ("bugün|bugun", "today"),
      ("gelecek hafta|haftaya|önümüzdeki hafta|onumuzdeki hafta", "next week"),
      ("pazartesi", "monday"), ("salı|sali", "tuesday"), ("çarşamba|carsamba", "wednesday"), ("perşembe|persembe", "thursday"), ("cumartesi", "saturday"),
      ("cuma", "friday"), ("pazar", "sunday"),
      ("akşam|aksam", "in the evening"), ("sabah", "in the morning"), ("öğleden sonra|ogleden sonra", "in the afternoon"),
      ("bir hafta sonra", "in a week"), ("iki hafta sonra|İki hafta sonra", "in two weeks"), ("üç hafta sonra|Üç hafta sonra", "in three weeks"),
      ("~(?<!\\p{L})(\\d{1,2}) hafta sonra", "in $1 weeks"), ("iki gün sonra|İki gün sonra", "in two days"),
      ("ayın son günü|ayin son gunu|ay sonu", "on the last day of the month"),
    ]),
    .ja: maak([
      ("~^(.+?)(?:を|と|よう(?:に)?)?(?:リマインドして|リマインド|思い出させて)(?:ください|くれ)?[。!！]?$", "remind me $1"),
      ("~^(.+?)(?:を)?(?:予定|カレンダー|スケジュール)に(?:入れて|追加して|登録して)(?:ください|くれ)?[。!！]?$", "put $1 in my calendar"),
      ("~(\\d{1,2})月(\\d{1,2})日(?:の)?", " $2/$1 "),
      ("~明後日(?:の)?|あさって(?:の)?", " day after tomorrow "), ("~明日(?:の)?|あした(?:の)?", " tomorrow "), ("~今日(?:の)?", " today "),
      ("~来週(?:の)?", " next week "),
      ("~月曜(?:日)?(?:の)?", " monday "), ("~火曜(?:日)?(?:の)?", " tuesday "), ("~水曜(?:日)?(?:の)?", " wednesday "), ("~木曜(?:日)?(?:の)?", " thursday "),
      ("~金曜(?:日)?(?:の)?", " friday "), ("~土曜(?:日)?(?:の)?", " saturday "), ("~日曜(?:日)?(?:の)?", " sunday "),
      ("~(\\d{1,2})時半", "$1:30"), ("~(\\d{1,2})時(\\d{1,2})分", "$1:$2"), ("~(\\d{1,2})時(?!\\d)", "$1:00"),
      ("~(\\d{1,2})週間後(?:の)?", " in $1 weeks "), ("~(\\d{1,2})日後(?:の)?", " in $1 days "),
      ("~今月の最後の日(?:に)?|月末(?:に)?", " on the last day of the month "),
      ("~(?:夜|晩|夕方)(?:の)?", " in the evening "), ("~午後(?:の)?", " in the afternoon "), ("~(?:朝|午前)(?:の)?", " in the morning "),
    ] + kort + [
      ("~(\\d{1,2}:\\d{2})\\s*(?:から|〜|~|-)\\s*(\\d{1,2}:\\d{2})\\s*(?:まで)?", " from $1 to $2 "), ("~(?<![\\d:])(\\d{1,2}:\\d{2})(?![\\d:])", " $1 "),
      losPartikel("の|に|で|を|は|から|まで"),
    ]),
    .ko: maak([
      ("~^(.+?)(?:하라고|라고|고)?\\s*(?:알려\\s?줘|알려\\s?주세요|리마인드해\\s?줘|상기시켜\\s?줘)(?:요)?[.!]?$", "remind me $1"),
      ("~^(.+?)(?:을|를)?\\s*(?:일정|캘린더|달력)에\\s*(?:넣어|추가해|등록해)\\s?(?:줘|주세요)(?:요)?[.!]?$", "put $1 in my calendar"),
      ("~(\\d{1,2})월\\s*(\\d{1,2})일(?:에)?", " $2/$1 "),
      ("~(?<!\\p{L})모레(?:에)?", " day after tomorrow "), ("~(?<!\\p{L})내일(?:에)?", " tomorrow "), ("~(?<!\\p{L})오늘(?:은)?", " today "),
      ("~다음\\s?주(?:에)?", " next week "),
      ("~월요일(?:에)?", " monday "), ("~화요일(?:에)?", " tuesday "), ("~수요일(?:에)?", " wednesday "), ("~목요일(?:에)?", " thursday "),
      ("~금요일(?:에)?", " friday "), ("~토요일(?:에)?", " saturday "), ("~일요일(?:에)?", " sunday "),
      ("~(\\d{1,2})시\\s*반", "$1:30"), ("~(\\d{1,2})시\\s*(\\d{1,2})분", "$1:$2"), ("~(\\d{1,2})시(?!\\s*\\d)", "$1:00"),
      ("~(\\d{1,2})\\s?주\\s?(?:뒤|후)(?:에)?", " in $1 weeks "), ("~(\\d{1,2})\\s?일\\s?(?:뒤|후)(?:에)?", " in $1 days "),
      ("~이번\\s?달\\s?마지막\\s?날(?:에)?|월말(?:에)?", " on the last day of the month "),
      ("~(?:저녁|밤)(?=\\s*\\d)", " in the evening "), ("~오후(?=\\s*\\d)", " in the afternoon "), ("~(?:아침|오전)(?=\\s*\\d)", " in the morning "),
    ] + kort + [
      ("~(\\d{1,2}:\\d{2})\\s*부터\\s*(\\d{1,2}:\\d{2})\\s*까지", " from $1 to $2 "), ("~(?<=\\d)(?:에|부터|까지)(?!\\p{L})", ""),
    ]),
    .zh: maak([
      ("~^把(.+?)(?:加到|加入|放到|放进|添加到)(?:我的)?(?:日历|日程|行事历)(?:里|上|中)?[。!！]?$", "put $1 in my calendar"),
      ("~^(.+?)(?:加到|加入|添加到)(?:我的)?(?:日历|日程)(?:里|上|中)?[。!！]?$", "put $1 in my calendar"),
      ("~^(.*?)提醒我(.+)$", "remind me $1 $2"),
      ("~(\\d{1,2})月(\\d{1,2})[日号](?:的)?", " $2/$1 "),
      ("~后天|後天", " day after tomorrow "), ("~明天", " tomorrow "), ("~今天", " today "),
      ("~下(?=周|週|星期|个星期|礼拜)(?:个)?", " next week "),
      ("~(?:星期|周|週|礼拜)一", " monday "), ("~(?:星期|周|週|礼拜)二", " tuesday "), ("~(?:星期|周|週|礼拜)三", " wednesday "), ("~(?:星期|周|週|礼拜)四", " thursday "),
      ("~(?:星期|周|週|礼拜)五", " friday "), ("~(?:星期|周|週|礼拜)六", " saturday "), ("~(?:星期|周|週|礼拜)[日天]", " sunday "),
      ("~十二(?=点|點)", "12"), ("~十一(?=点|點)", "11"), ("~十(?=点|點)", "10"), ("~一(?=点|點)", "1"), ("~[二两](?=点|點)", "2"), ("~三(?=点|點)", "3"), ("~四(?=点|點)", "4"),
      ("~五(?=点|點)", "5"), ("~六(?=点|點)", "6"), ("~七(?=点|點)", "7"), ("~八(?=点|點)", "8"), ("~九(?=点|點)", "9"),
      ("~[两二](?=周|週|个星期|個星期)", "2"), ("~三(?=周|週|个星期)", "3"), ("~一(?=周|週|个星期)", "1"),
      ("~(\\d{1,2})[点點]半", "$1:30"), ("~(\\d{1,2})[点點]一刻", "$1:15"), ("~(\\d{1,2})[点點]三刻", "$1:45"), ("~(\\d{1,2})[点點](\\d{1,2})分?", "$1:$2"),
      ("~(\\d{1,2})[点點](?:钟|鐘)?", "$1:00"),
      ("~(\\d{1,2})(?:周|週|个星期|個星期)(?:后|後|以后)(?:的)?", " in $1 weeks "), ("~(\\d{1,2})天(?:后|後)(?:的)?", " in $1 days "),
      ("~(?:在)?(?:这个月|這個月|本月)(?:的)?最后一天|(?:在)?月底", " on the last day of the month "),
      ("~晚上|傍晚", " in the evening "), ("~下午", " in the afternoon "), ("~早上|上午", " in the morning "),
    ] + kort + [
      ("~(\\d{1,2}:\\d{2})\\s*(?:到|至|-|–)\\s*(\\d{1,2}:\\d{2})", " from $1 to $2 "), ("~(?<![\\d:])(\\d{1,2}:\\d{2})(?![\\d:])", " $1 "),
      losPartikel("的|在|和|跟|给|把"),
    ]),
    .vi: maak([
      ("~^(?:thêm|ghi|đặt|cho)\\s+(.+?)\\s+vào (?:lịch|lịch hẹn)(?: của tôi| của mình| giúp tôi)?[.!]?$", "put $1 in my calendar"),
      ("nhắc tôi|nhắc mình|nhắc nhở tôi|nhắc em", "remind me"),
      ("~(?<!\\p{L})ngày (\\d{1,2}) tháng (\\d{1,2})(?!\\d)", "$1/$2"),
      ("ngày kia|ngày mốt", "day after tomorrow"), ("ngày mai", "tomorrow"), ("hôm nay", "today"),
      ("thứ hai", "monday"), ("thứ ba", "tuesday"), ("thứ tư", "wednesday"), ("thứ năm", "thursday"), ("thứ sáu", "friday"), ("thứ bảy", "saturday"), ("chủ nhật", "sunday"),
      ("tuần sau|tuần tới", "next week"),
      ("~(?<!\\p{L})(\\d{1,2}) giờ rưỡi", "$1:30"), ("~(?<!\\p{L})(\\d{1,2}) giờ (\\d{1,2})(?:\\s*phút)?(?!\\d)", "$1:$2"), ("~(?<!\\p{L})(\\d{1,2}) giờ", "$1:00"),
      ("~(\\d{1,2}:\\d{2}) (?:tối|chiều)(?!\\p{L})", "$1 in the evening"), ("~(\\d{1,2}:\\d{2}) sáng(?!\\p{L})", "$1 in the morning"),
      ("~(?<!\\p{L})từ (\\d{1,2}:\\d{2}) (?:đến|tới) (\\d{1,2}:\\d{2})", "from $1 to $2"),
      ("một tuần nữa|sau một tuần", "in a week"), ("hai tuần nữa|sau hai tuần", "in two weeks"), ("ba tuần nữa|sau ba tuần", "in three weeks"),
      ("~(?<!\\p{L})(\\d{1,2}) tuần nữa", "in $1 weeks"), ("hai ngày nữa", "in two days"),
      ("(?:vào )?ngày cuối (?:cùng )?(?:của )?tháng", "on the last day of the month"),
      ("lúc", "at"), ("vào", "on"),
    ] + kort),
  ]
  /// Terug naar jouw taal in de titel van de kaart: "with", "and" en "appointment" kwamen uit de lijsten hierboven
  /// ("Rendez-vous avec Lotte", niet "Appointment with Lotte").
  static func terug(_ s: String) -> String {
    let woorden: [String: String]
    switch MeloTaal.nu {
    case .fr: woorden = ["with": "avec", "and": "et", "appointment": "rendez-vous"]
    case .es: woorden = ["with": "con", "and": "y", "appointment": "cita"]
    case .it: woorden = ["with": "con", "and": "e", "appointment": "appuntamento"]
    case .pt: woorden = ["with": "com", "and": "e", "appointment": "consulta"]
    case .da: woorden = ["with": "med", "and": "og", "appointment": "aftale"]
    case .sv: woorden = ["with": "med", "and": "och", "appointment": "möte"]
    case .nb: woorden = ["with": "med", "and": "og", "appointment": "avtale"]
    default: return s
    }
    var uit = s
    for (en, eigen) in woorden {
      uit = uit.replacingOccurrences(of: "(?<!\\p{L})" + en + "(?!\\p{L})", with: eigen, options: .regularExpression)
      uit = uit.replacingOccurrences(of: "(?<!\\p{L})" + en.prefix(1).uppercased() + en.dropFirst() + "(?!\\p{L})", with: eigen.prefix(1).uppercased() + eigen.dropFirst(), options: .regularExpression)
    }
    return uit
  }

  /// "kvart over 4", "kvart i 8", "klokken halv otte" (Deens, Zweeds, Noors), en "at" / "att" / "å" voor een werkwoord.
  private static let nordiskAfspraak: [(String, String)] = [
    ("~(?<!\\p{L})kvart (?:over|över) (\\d{1,2})(?!\\d)", "quarter past $1"), ("~(?<!\\p{L})kvart (?:i|på|før) (\\d{1,2})(?!\\d)", "quarter to $1"),
    ("~(?<!\\p{L})(?:klokken|klokka|klockan|kl\\.?)\\s+(?=half|quarter)", "at "),
    ("~(?<!\\p{L})(?:den )(?=\\d{1,2}\\.)", ""),
    ("~(?<!\\p{L})på (?=(?:mandag|måndag|tirsdag|tisdag|onsdag|torsdag|fredag|lørdag|lördag|søndag|söndag)(?!\\p{L}))", ""),
    ("~(?<!\\p{L})(?:at|att|å) (?=\\p{L}+[ea](?!\\p{L}))", "to "),
  ]
}

// MARK: Droog (14 nov 2026)

/// De toets van 1000 op Robin's eigen iPhone (harnas/toets1000, TOETS1000-PLAN.md). Twee standen, alleen in Debug:
/// - `-droog`: de app schrijft niets naar buiten zijn proefmap. Geen agenda, herinneringen, wekkers, meldingen, notities,
///   Melo-map, Over jou, bewaarde gesprekken, Watch, iCloud, Opdrachten of voorlezen, en nepcontacten.
/// - `-opruimen` (14 nov: "gebruik ze maar echt.. als je alles maar gwn goed terug zet"): agenda, herinneringen,
///   wekkers, notities, Melo-map, gesprekken, meldingen en Over jou zijn echt, maar alles wat de proef maakt gaat in het
///   journaal (Gedeeld/Proefjournaal.swift) en wordt na elk gesprek weggehaald; Over jou en Gesprekken komen na elk deel byte
///   voor byte terug. Watch, iCloud, Opdrachten, voorlezen, tips, Proactief en Contacten schrijven blijven nep.
/// Elk schrijfpad kijkt hiernaar; harnas/toets1000/check-droog.mjs controleert dat. In Release is alles uit en staan de
/// vlaggen niet in het binary (App Store 2.5.19).
enum Droog {
  enum Soort: String { case afspraak, herinnering, wekker, bestand, gesprek, melding }
#if DEBUG
  /// Een proef loopt (droog of opruimen): wat nooit echt mag, is nep.
  static let aan = ProcessInfo.processInfo.arguments.contains("-droog") || opruimen
  /// Echte gegevens, met journaal en terugzetten.
  static let opruimen = ProcessInfo.processInfo.arguments.contains("-opruimen")
  /// Wat in -opruimen echt mag (agenda, wekker, notities, Melo-map, gesprekken, meldingen, Over jou) is alleen in -droog nep.
  static var nep: Bool { aan && !opruimen }
  /// Waar de proef schrijft wat anders in de Melo-map of in Notities kwam: Caches, nergens zichtbaar.
  static var map: URL {
    let u = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appending(path: "toets1000-droog", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
    return u
  }
  /// Het journaal (App/Proef.swift zet deze); nil buiten -opruimen.
  nonisolated(unsafe) static var journaal: ((Soort, String) -> Void)?
  nonisolated(unsafe) static var inJournaalHaak: ((Soort, String) -> Bool)?
  nonisolated(unsafe) static var origineelHaak: ((String) -> Void)?
  nonisolated(unsafe) static var echtePaden: [String] = []
  /// Iets wat de proef net maakte: in het journaal, zodat het na het gesprek weer weggaat.
  static func noteer(_ s: Soort, _ id: String) { if opruimen { journaal?(s, id) } }
  /// Een bestaand bestand dat de proef gaat aanvullen: eerst de oude inhoud apart.
  static func bewaarOrigineel(_ pad: String) { if opruimen { origineelHaak?(pad) } }
  /// Mag de proef dit bestaande ding veranderen of weghalen? Buiten een proef altijd; in -droog nooit; in -opruimen alleen
  /// als de proef het zelf maakte.
  static func mag(_ s: Soort, _ id: String) -> Bool { !aan || (opruimen && inJournaalHaak?(s, id) == true) }
  /// Een lijstbestand dat in -opruimen echt geschreven mag worden (de map Gesprekken: die komt na elk deel terug).
  static func echtPad(_ url: URL) -> Bool { opruimen && echtePaden.contains { url.path.hasPrefix($0) } }
#else
  static let aan = false, opruimen = false, nep = false
  static var map: URL { FileManager.default.temporaryDirectory }
  static func noteer(_ s: Soort, _ id: String) {}
  static func bewaarOrigineel(_ pad: String) {}
  static func mag(_ s: Soort, _ id: String) -> Bool { true }
  static func echtPad(_ url: URL) -> Bool { false }
#endif
}
