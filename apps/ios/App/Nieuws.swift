// Actueel nieuws (9 nov 2026: "https://www.headliner.nl dit is goed om als nieuws toe te voegen voor in de melo app..
// dat we het actuele nieuws kunnen bijhouden"). Ontwerp en keuze: docs/melo-ios/NIEUWS.md.
//
// Waarom niet Headliner zelf: headliner.nl is een verzamelsite (koppen van 1250+ bronnen) zonder RSS, API of voorwaarden voor
// hergebruik, en robots.txt sluit de doorklikscripts uit. We halen het nieuws daarom bij de bron, net als Headliner: de
// openbare RSS-feeds van de NOS. Een kop, een regel uitleg en een link naar het artikel, met de NOS als bron.
//
// Privacy, zoals Recepten en DuckDuckGo: de iPhone haalt de feed zelf op, zonder relay en zonder Kamelo ertussen. Er gaat geen
// zoekterm, geen gesprek en niets uit Over jou mee: elke Melo vraagt precies dezelfde feed op. Filteren op je onderwerp
// ("nieuws over de verkiezingen") gebeurt op de iPhone. De NOS ziet het IP-adres van de iPhone, zoals bij de NOS-app.
// Geen cookies, geen cache op schijf, User-Agent "Melo". De koppen blijven tien minuten in het geheugen.
//
// Zo werkt het, zonder het model (het model weet niets van vandaag en zou nieuws verzinnen):
// - De app herkent een nieuwsvraag (isVraag): "wat is het nieuws", "laatste nieuws over Ajax", "sportnieuws", "what's in the news".
// - Rubriek uit de vraag (sport, economie, tech, politiek, binnenland, buitenland), anders algemeen.
// - Onderwerp ("over de verkiezingen") filtert de koppen; vindt dat niets, dan zegt Melo dat eerlijk en toont het laatste nieuws.
// - Het antwoord: hooguit zes koppen met tijd en link, daaronder "Bron: NOS". Tik op een kop opent het artikel.
#if MELO_ZOEKEN
import Foundation

enum Nieuws {
  struct Kop: Equatable, Hashable {
    let titel: String, adres: String, tekst: String, tijd: Date?
    /// De foto uit de feed (<enclosure> of <media:content>), voor Je nieuws (29 nov).
    var foto: String? = nil
  }

  enum Rubriek: String, CaseIterable {
    case algemeen, binnenland, buitenland, politiek, economie, tech, sport
    /// Openbare RSS-feeds van de NOS (https://nos.nl/feeds).
    var feed: URL {
      URL(string: self == .sport ? "https://feeds.nos.nl/nossportalgemeen"
                                 : "https://feeds.nos.nl/nosnieuws\(rawValue == "tech" ? "tech" : rawValue)")!
    }
    var naam: String {
      switch self {
      case .algemeen: L("het nieuws", "the news", "die Nachrichten")
      case .binnenland: L("het binnenlandse nieuws", "Dutch news", "die Inlandsnachrichten")
      case .buitenland: L("het buitenlandse nieuws", "world news", "die Auslandsnachrichten")
      case .politiek: L("het politieke nieuws", "political news", "die Politiknachrichten")
      case .economie: L("het economische nieuws", "business news", "die Wirtschaftsnachrichten")
      case .tech: L("het technieuws", "tech news", "die Technachrichten")
      case .sport: L("het sportnieuws", "sports news", "die Sportnachrichten")
      }
    }
  }

  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  static let vraagPatroon = rx(#"(?<!\p{L})(?:het |laatste |actuele? |recente? |belangrijkste )?(?:nieuws|sportnieuws|technieuws|nieuwtjes|headlines?|koppen|krantenkoppen)(?!\p{L})|wat (?:is er|gebeurt er|speelt er|is er gebeurd)(?: vandaag| nu)? in (?:nederland|de wereld|het land)|(?<!\p{L})(?:the |latest |today's |todays )?(?:news|headlines)(?!\p{L})|what'?s happening in the world|(?<!\p{L})(?:nachrichten|schlagzeilen)(?!\p{L})"#)
  /// Geen vraag om koppen: nieuws over jezelf, een nieuwsbrief schrijven, "goed nieuws!".
  static let nietNieuws = rx(#"(?<!\p{L})(?:nieuwsbrief|nieuwsbrieven|newsletter|goed nieuws|slecht nieuws|good news|bad news|groot nieuws|nieuws voor je|ik heb nieuws|heb je nieuws|nieuws van (?:mij|ons|jou)|schrijf|write|schreib|vertaal|translate|samenvatting van (?:dit|deze)|dit nieuws|this news|nieuwsgierig)"#)

  /// Is dit een vraag om actueel nieuws? Lange berichten (een geplakt artikel) niet.
  static func isVraag(_ t: String) -> Bool {
    t.count <= 160 && treft(vraagPatroon, t) && !treft(nietNieuws, t)
  }

  static func rubriek(_ t: String) -> Rubriek {
    let l = t.lowercased()
    let woorden: [(Rubriek, [String])] = [
      (.sport, ["sport", "sportnieuws", "voetbal", "eredivisie", "formule 1", "f1", "wielrennen", "schaatsen", "tennis", "football", "fußball", "fussball"]),
      (.tech, ["tech", "technieuws", "technologie", "technology", "technik", "ai", "computer"]),
      (.economie, ["economie", "economisch", "beurs", "geld", "business", "economy", "wirtschaft", "börse"]),
      (.politiek, ["politiek", "politieke", "kabinet", "tweede kamer", "verkiezing", "verkiezingen", "politics", "politik"]),
      (.buitenland, ["buitenland", "buitenlandse", "wereld", "internationaal", "world", "international", "ausland", "welt"]),
      (.binnenland, ["binnenland", "binnenlandse", "nederland", "nederlandse", "netherlands", "dutch", "niederlande", "inland"]),
    ]
    for (r, w) in woorden where w.contains(where: { treftWoord($0, l) }) { return r }
    return .algemeen
  }

  static func treftWoord(_ w: String, _ t: String) -> Bool {
    treft(rx(#"(?<![\p{L}\p{N}])"# + NSRegularExpression.escapedPattern(for: w) + #"(?![\p{L}\p{N}])"#), t)
  }

  /// Woorden over de vraag zelf, niet over het onderwerp.
  static let stopwoorden: Set<String> = [
    "wat", "is", "er", "het", "de", "een", "laatste", "actuele", "actueel", "recente", "recent", "belangrijkste", "nieuws", "nieuwtjes",
    "sportnieuws", "technieuws", "headlines", "headline", "koppen", "krantenkoppen", "vandaag", "nu", "gisteren", "deze", "week", "over",
    "van", "in", "op", "met", "voor", "geef", "me", "mij", "laat", "zien", "vertel", "toon", "noem", "melo", "kun", "je", "jij", "kan",
    "wil", "ik", "graag", "even", "eens", "zijn", "gebeurt", "gebeurd", "speelt", "nederland", "wereld", "land", "sport", "tech", "economie",
    "politiek", "binnenland", "buitenland", "binnenlandse", "buitenlandse", "politieke", "the", "news", "latest", "today", "todays", "today's",
    "what", "whats", "what's", "about", "on", "show", "tell", "give", "me", "happening", "world", "nachrichten", "schlagzeilen", "die",
    "neuesten", "über", "zeig", "mir", "heute", "nos", "headliner", "en", "of", "and", "or", "und", "oder",
  ]

  /// Het onderwerp: wat er na "over"/"about"/"über" staat, anders de woorden die niet over de vraag gaan.
  static func onderwerp(_ t: String) -> [String] {
    let l = t.lowercased()
    var deel = l
    for w in [" over ", " about ", " on ", " über ", " omtrent ", " rond "] {
      if let r = l.range(of: w, options: .backwards) { deel = String(l[r.upperBound...]); break }
    }
    return deel.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "-" }).map(String.init)
      .filter { $0.count >= 2 && !stopwoorden.contains($0) }
  }

  // MARK: Ophalen

  /// Kort geheugen per rubriek, zodat "en het sportnieuws?" niet steeds opnieuw ophaalt.
  @MainActor private static var bewaard: [Rubriek: (tijd: Date, koppen: [Kop])] = [:]

  static let sessie: URLSession = {
    let c = URLSessionConfiguration.ephemeral
    c.httpCookieStorage = nil; c.httpShouldSetCookies = false; c.urlCache = nil
    c.timeoutIntervalForRequest = 10
    return URLSession(configuration: c.metWaarnemer())
  }()

  @MainActor static func haal(_ r: Rubriek, nu: Date = Date()) async -> [Kop]? {
    if let b = bewaard[r], nu.timeIntervalSince(b.tijd) < 600 { return b.koppen }
    var v = URLRequest(url: r.feed)
    v.setValue("Melo", forHTTPHeaderField: "User-Agent")
    guard let (data, a) = try? await sessie.data(for: v), (a as? HTTPURLResponse)?.statusCode == 200 else { return nil }
    let k = lees(data)
    if !k.isEmpty { bewaard[r] = (nu, k) }
    return k
  }

  /// RSS 2.0 lezen: item → title, link, description, pubDate. HTML uit de beschrijving gaat eruit.
  static func lees(_ data: Data) -> [Kop] {
    let l = RSSLezer(); let p = XMLParser(data: data); p.delegate = l; p.parse()
    return l.koppen
  }

  static let datumLezer: DateFormatter = {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"; return f
  }()

  static func kaal(_ s: String) -> String {
    var t = s.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
    for (a, b) in ["&amp;": "&", "&quot;": "\"", "&#39;": "'", "&apos;": "'", "&lt;": "<", "&gt;": ">", "&nbsp;": " "] {
      t = t.replacingOccurrences(of: a, with: b)
    }
    return t.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  final class RSSLezer: NSObject, XMLParserDelegate {
    var koppen: [Kop] = []
    private var inItem = false, veld = "", titel = "", adres = "", tekst = "", datum = "", foto = ""
    func parser(_ p: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
      if e == "item" { inItem = true; titel = ""; adres = ""; tekst = ""; datum = ""; foto = "" }
      // De foto: de eerste afbeelding van het item, alleen via https.
      if inItem, foto.isEmpty, ["enclosure", "media:content", "media:thumbnail"].contains(e), let u = attributes["url"], u.hasPrefix("https://"),
         (attributes["type"] ?? "image/").hasPrefix("image/") || e == "media:thumbnail" { foto = u }
      veld = e
    }
    func parser(_ p: XMLParser, foundCharacters s: String) { voegToe(s) }
    func parser(_ p: XMLParser, foundCDATA d: Data) { voegToe(String(data: d, encoding: .utf8) ?? "") }
    private func voegToe(_ s: String) {
      guard inItem else { return }
      switch veld { case "title": titel += s; case "link": adres += s; case "description": tekst += s; case "pubDate": datum += s; default: break }
    }
    func parser(_ p: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName: String?) {
      if e == "item" {
        inItem = false
        let a = adres.trimmingCharacters(in: .whitespacesAndNewlines), t = Nieuws.kaal(titel)
        if !t.isEmpty, a.hasPrefix("https://") {
          koppen.append(Kop(titel: t, adres: a, tekst: Nieuws.kaal(tekst), tijd: Nieuws.datumLezer.date(from: datum.trimmingCharacters(in: .whitespacesAndNewlines)),
                            foto: foto.isEmpty ? nil : foto))
        }
      }
      veld = ""
    }
  }

  // MARK: Kiezen en antwoorden

  enum Uitkomst: Equatable { case gevonden([Kop]), nietsOver([Kop]), geenVerbinding }

  /// Koppen die over het onderwerp gaan (alle woorden in kop of uitleg); zonder onderwerp de nieuwste.
  static func kies(_ koppen: [Kop], onderwerp: [String], max: Int = 6) -> Uitkomst {
    let nieuwste = koppen.sorted { ($0.tijd ?? .distantPast) > ($1.tijd ?? .distantPast) }
    guard !onderwerp.isEmpty else { return .gevonden(Array(nieuwste.prefix(max))) }
    let passend = nieuwste.filter { k in
      let tekst = (k.titel + " " + k.tekst).lowercased()
      return onderwerp.allSatisfy { w in tekst.contains(w) || (w.count >= 5 && tekst.contains(String(w.dropLast()))) }
    }
    return passend.isEmpty ? .nietsOver(Array(nieuwste.prefix(max))) : .gevonden(Array(passend.prefix(max)))
  }

  @MainActor static func zoek(_ vraag: String) async -> (Uitkomst, Rubriek) {
    let r = rubriek(vraag), o = onderwerp(vraag)
    // Met een onderwerp zoeken we ook in het algemene nieuws: "nieuws over Ajax" staat niet altijd in de sportfeed.
    var koppen = await haal(r) ?? []
    if !o.isEmpty, r != .algemeen, case .nietsOver = kies(koppen, onderwerp: o) { koppen += await haal(.algemeen) ?? [] }
    if koppen.isEmpty { return (.geenVerbinding, r) }
    var gezien = Set<String>()
    return (kies(koppen.filter { gezien.insert($0.adres).inserted }, onderwerp: o), r)
  }

  static func tijd(_ d: Date?, nu: Date = Date()) -> String {
    guard let d else { return "" }
    let f = DateFormatter(); f.locale = Locale.current
    f.dateFormat = Calendar.current.isDate(d, inSameDayAs: nu) ? "HH:mm" : "d MMM HH:mm"
    return f.string(from: d)
  }

  /// Markdown-links in één bericht (Chat toont inline Markdown): kop, tijd, eerste zin van de uitleg. Zonder lijsttekens.
  static func antwoord(_ u: Uitkomst, _ r: Rubriek, onderwerp: [String], nu: Date = Date()) -> String {
    func lijst(_ k: [Kop]) -> String {
      k.map { k in
        let zin = k.tekst.split(separator: ".", maxSplits: 1).first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? ""
        let t = tijd(k.tijd, nu: nu)
        let titel = k.titel.replacingOccurrences(of: "[", with: "(").replacingOccurrences(of: "]", with: ")")
        // Geen "• " vooraan: dan tekent rich.js het antwoord (Formule.opmaak) en die toont links als ruwe tekst. Als gewone
        // tekst zijn de koppen tikbare links (simulator 9 nov).
        return "[\(titel)](\(k.adres))" + (t.isEmpty ? "" : " · \(t)") + (zin.isEmpty || zin.count > 160 ? "" : "\n\(zin).")
      }.joined(separator: "\n\n")
    }
    let bron = L("Bron: NOS. Melo haalde alleen de nieuwsfeed op; je vraag ging niet mee.",
                 "Source: NOS (Dutch). Melo only fetched the news feed; your question wasn't sent.",
                 "Quelle: NOS (niederländisch). Melo hat nur den Nachrichten-Feed geladen; deine Frage wurde nicht gesendet.")
    let o = onderwerp.joined(separator: " ")
    switch u {
    case .gevonden(let k):
      let kop = o.isEmpty ? L("Dit is \(r.naam) van nu:", "Here's \(r.naam) right now:", "Das sind \(r.naam) von jetzt:")
                          : L("Dit staat er nu in het nieuws over \(o):", "Here's what's in the news about \(o):", "Das steht gerade in den Nachrichten über \(o):")
      return kop + "\n\n" + lijst(k) + "\n\n" + bron
    case .nietsOver(let k):
      return L("Over \(o) staat nu niets in \(r.naam) van de NOS. Dit is het laatste nieuws:",
               "There's nothing about \(o) in the NOS feed right now. Here's the latest:",
               "Zu \(o) steht gerade nichts im NOS-Feed. Das sind die neuesten Meldungen:") + "\n\n" + lijst(k) + "\n\n" + bron
    case .geenVerbinding:
      return L("Het nieuws ophalen lukte niet. Is er internet? Probeer het zo nog eens.",
               "I couldn't fetch the news. Are you online? Try again in a moment.",
               "Die Nachrichten konnten nicht geladen werden. Bist du online? Versuch es gleich noch einmal.")
    }
  }

  // MARK: als kaarten (3 dec: "dit is geen mooi antwoord… moet meer zoals bij news")

  /// De zin boven de kaarten: kort, zonder lijst. Met een onderwerp zonder treffers: eerlijk dat er niets over was.
  static func kop(_ u: Uitkomst, _ r: Rubriek, onderwerp: [String]) -> String {
    let o = onderwerp.joined(separator: " ")
    if case .nietsOver = u {
      return L("Over \(o) staat nu niets in \(r.naam) van de NOS. Dit speelt er wel:", "There's nothing about \(o) in the NOS feed right now. This is what's happening:",
               "Zu \(o) steht gerade nichts im NOS-Feed. Das passiert gerade:")
    }
    return o.isEmpty ? L("Dit speelt er vandaag:", "Here's what's happening today:", "Das passiert heute:")
                     : L("Dit staat er in het nieuws over \(o):", "Here's the news about \(o):", "Das steht in den Nachrichten über \(o):")
  }

  /// Zinnen om de herkenning te toetsen (toets-nieuws.sh), net als Recepten.herkenProef.
  static let herkenProef: [(String, Bool)] = [
    ("Wat is het nieuws?", true), ("Laatste nieuws over de verkiezingen", true), ("Geef me het sportnieuws", true),
    ("Wat gebeurt er vandaag in de wereld", true), ("What's in the news today?", true), ("Zeig mir die Nachrichten", true),
    ("Wat zijn de krantenkoppen", true), ("Schrijf een nieuwsbrief voor mijn klanten", false), ("Ik heb goed nieuws!", false),
    ("Ik ben nieuwsgierig naar je mening", false), ("Vat dit nieuws samen: …", false), ("Hoe laat is het?", false),
  ]
}
#endif
