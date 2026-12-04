// Recepten zoeken en tonen als kaarten met een foto (31 okt: "ik wil dan gwn dat ie een paar lekkere recepten geeft.
// en zelf filtert op gezond, ongezond etc. hoeveel calorieën kan er ook wel bij. en gwn meteen zoeken en een antwoord in de
// melo app. met plaatjes erbij van het eten"). Eerst vroeg Melo terug ("Wat is je favoriete gerecht?"): zoeken was bij recepten
// uit (Zoeker.zelfMaken), en het model verzint geen echte recepten met kcal.
//
// Zo werkt het, zonder het model:
// - De app herkent een receptvraag (isVraag) en haalt de wensen eruit: gezond, onder N kcal, snel, vegetarisch, zoet.
// - De iPhone zoekt zelf in DuckDuckGo (DuckDuckGo.swift) naar recepten op leukerecepten.nl, en anders op het hele web. Alleen
//   de zoekterm gaat weg ("recept pasta gezond"), nooit het gesprek of Over jou.
// - Daarna opent de iPhone de receptpagina's zelf, zoals Safari, en leest het recept dat de site voor zoekmachines in de pagina
//   zet (schema.org/Recipe): naam, foto, kcal per portie, verzadigd vet, suiker, tijd en trefwoorden. De foto komt van de
//   receptsite zelf. Die sites zien het IP-adres van de iPhone, zoals wanneer je ze zelf opent.
// - Gezond of minder gezond rekent de app uit de voedingswaarden per portie (label); niets verzonnen. Staan er geen kcal op
//   de pagina, dan zegt de kaart dat niet, en bij een kcal-wens valt dat recept af.
#if MELO_ZOEKEN
import SwiftUI
import NaturalLanguage

enum Recepten {
  struct Wens: Equatable {
    var woorden: [String] = []
    var gezond = false
    var maxKcal: Int?
    var maxMinuten: Int?
    var vega = false
    var zoet = false
    /// Niet in het recept: je allergieën (Over jou, dit gesprek) en wat je nu uitsluit ("zonder noten"). Klanttest 1 nov.
    var vermijd: [String] = []
    /// Een vraag over één gerecht ("hoe maak ik lasagne", "wat is VNV en hoe maak je het"): één recept met foto, de stappen
    /// en meteen de boodschappen. Alleen als een gevonden recept ook zo heet; anders gaat de vraag gewoon naar Melo.
    var gerecht = false
  }

  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  static let vraagPatroon = rx(#"(?<!\p{L})(?:recept|recepten|receptje|recipe|recipes|rezept|rezepte)(?!\p{L})|wat (?:zal|moet|kan|ga|zullen|kunnen) (?:ik|we|wij) (?:vanavond |vandaag |morgen |eens )?(?:eten|koken|maken)|wat eten we|wat (?:zal|kan) ik maken met|(?:idee|ideeën|inspiratie) voor (?:het )?(?:avondeten|eten|lunch|ontbijt|diner)|what (?:should|can|could|shall) (?:i|we) (?:cook|make|eat)|dinner ideas|was (?:soll|kann) ich (?:heute )?(?:kochen|essen)|(?<!\p{L})(?:gezonde?|lekkere?|snelle?|makkelijke?|simpele?|lichte?|vegetarische?|vega|goedkope?|eiwitrijke?)\s+(?:avondeten|avondmaaltijd|diner|lunch|ontbijt|maaltijd|gerecht|hoofdgerecht|toetje|dessert|maaltijden|gerechten)(?!\p{L})|(?<!\p{L})(?:geef|noem|zoek|bedenk|verzin|tip|tips|suggestie|suggesties|idee|ideeën)\b[^.!?]{0,30}?(?<!\p{L})(?:avondeten|avondmaaltijd|maaltijd|gerecht|hoofdgerecht|lunch|ontbijt|diner|toetje|dessert)(?!\p{L})|(?:avondeten|maaltijd|gerecht|lunch|ontbijt|diner)\s+(?:met|zonder)\s+[^.!?]{0,40}(?:onder|minder dan|max(?:imaal)?)\s*\d{3,4}\s*(?:kcal|calorie)|(?<!\p{L})(?:healthy|quick|easy|cheap)\s+(?:dinner|lunch|breakfast|meal)s?(?!\p{L})|(?:gesundes?|schnelles?|leichtes?)\s+(?:abendessen|mittagessen|frühstück|gericht)"#)
  /// Niet zoeken: een recept dat er al staat ("reken dit recept om", een geplakt recept) of een boodschappenlijst.
  static let nietZoeken = rx(#"(?<!\p{L})(?:dit|deze|het vorige|dat|this|that|dieses) (?:recept|recipe|rezept)|reken .{0,40}om|omrekenen|boodschappenlijst|shopping list|einkaufsliste|ingrediëntenlijst|schrijf (?:een|mijn|m'n)|write (?:a|my)|(?<!\p{L})(?:ik had|we hadden|gegeten|ik at|we aten|i had|we had)(?!\p{L})|(?<!\p{L})(?:bereid|prepare|bereite)\w* (?:ik|je|jij|we|wij|u|men|i|you|ich) (?:me|mij|mezelf|je|jezelf|ons|zich|myself|yourself|mich)(?!\p{L})|(?<!\p{L})prepar\w* (?:myself|yourself|ourselves|me|us|for (?:a|an|the|my|your) (?:interview|exam|test|meeting|presentation|talk|job))(?!\p{L})|(?<!\p{L})(?:eten|eat|essen) (?:voor|na|tijdens|bij|before|after|during|vor|nach|während) (?!(?:het |de |een |a |the |dem |der |den |zum |'s )?(?:ontbijt|lunch|avondeten|avond|diner|middageten|middag|breakfast|dinner|supper|tonight|frühstück|mittagessen|abendessen|gasten|guests|gäste|feest|party|verjaardag|birthday|kerst|christmas|weihnachten)(?!\p{L}))(?:het |de |een |a |the |dem |der |den |zum )?\p{L}+"#)

  /// Hoe maak je één gerecht (1 nov, de maker met een screenshot van de actieknop: "hier moet een foto komen. geen text van het
  /// gerecht"). Eerst ging zo'n vraag naar het model, dat een tekst schreef (en "VNV" een snack van aardappelpuree noemde).
  static let gerechtPatroon = rx(#"hoe (?:maak|bak|kook|bereid|braad|grill) (?:ik|je|jij|we|wij|u|men)(?!\p{L})|how (?:do|can|should) (?:i|you|we) (?:make|cook|bake|prepare)|how to (?:make|cook|bake|prepare)|wie (?:mache|koche|backe|bereite) ich|wie (?:macht|kocht|backt) man"#)
  /// Wat je ook "maakt" maar geen eten is: dan niet zoeken.
  static let geenEten = rx(#"(?<!\p{L})(?:afspraak|afspraken|back-?up|screenshot|schermafbeelding|account|website|site|app|foto|foto's|video|filmpje|cv|brief|mail|e-mail|bericht|presentatie|excel|tabel|pdf|bestand|lijst|planning|rooster|begroting|budget|wachtwoord|qr|code|kopie|ruimte|tijd|geld|vrienden|indruk|keuze|einde|plan|grap|muziek|beat|tekening|appointment|password|file|money|friends|termin|datei|geld|zeit)(?!\p{L})"#)
  static func isGerecht(_ t: String) -> Bool {
    treft(gerechtPatroon, t) && !treft(geenEten, t) && !wens(t).woorden.isEmpty
  }

  /// Is dit een vraag om recepten? Lange berichten (een geplakt recept) niet.
  static func isVraag(_ t: String) -> Bool {
    t.count <= 200 && (treft(vraagPatroon, t) || isGerecht(t)) && !treft(nietZoeken, t)
  }

  /// Woorden die over de vraag gaan, niet over het gerecht.
  static let stopwoorden: Set<String> = [
    "zoek", "zoeken", "vind", "geef", "noem", "stuur", "laat", "zien", "een", "paar", "aantal", "drie", "twee", "recept", "recepten", "receptje",
    "dat", "die", "dit", "lekker", "lekkere", "heerlijk", "heerlijke", "goed", "goede", "leuk", "leuke", "makkelijk", "makkelijke", "simpel",
    "simpele", "is", "om", "zo", "te", "eten", "gezond", "gezonde", "onder", "kcal", "calorieën", "calorie", "calorieen", "caloriearm",
    "caloriearme", "weinig", "minder", "dan", "max", "maximaal", "tot", "met", "voor", "wat", "ik", "we", "wij", "kan", "kun", "zal", "moet",
    "ga", "maken", "koken", "vanavond", "vandaag", "morgen", "me", "mij", "je", "jij", "melo", "iets", "snel", "snelle", "vlug", "vegetarisch",
    "vegetarische", "vega", "vegan", "veganistisch", "veganistische", "zonder", "vlees", "de", "het", "en", "of", "in", "op", "van", "graag",
    "alsjeblieft", "aub", "please", "heb", "hebben", "zin", "nog", "eens", "even", "wil", "willen", "ongezond", "ongezonde", "per", "portie",
    "minuten", "min", "binnen", "idee", "ideeën", "inspiratie", "recipe", "recipes", "healthy", "quick", "easy", "a", "an", "the", "some",
    "few", "under", "below", "calories", "give", "find", "search", "for", "me", "good", "nice", "tasty", "vegetarian", "what", "should",
    "can", "could", "cook", "make", "eat", "tonight", "rezept", "rezepte", "gesund", "gesunde", "schnell", "schnelle", "vegetarisch",
    "vegetarische", "ein", "paar", "unter", "kalorien", "lecker", "leckere", "such", "gib", "mir", "was", "soll", "kochen", "essen", "heute",
    "hoe", "maak", "maakt", "bak", "bakken", "kook", "bereid", "bereiden", "braad", "grill", "men", "zelf", "thuis", "eigenlijk", "precies",
    "lekkerste", "beste", "echte", "how", "you", "and", "prepare", "bake", "best", "wie", "mache", "macht", "koche", "kocht", "backe",
    "backt", "bereite", "man", "und", "ist", "een", "nou", "toch", "hem", "haar", "ze",
  ]

  static let allergieWoorden: Set<String> = ["allergisch", "allergie", "allergieën", "allergic", "allergy", "allergisch", "intolerant",
    "geen", "ben", "heb", "zijn", "kan", "niet", "tegen", "mag", "notenvrij", "glutenvrij", "lactosevrij", "vrij", "free", "ohne", "without"]

  static func wens(_ t: String) -> Wens {
    let l = t.lowercased()
    var w = Wens()
    w.gezond = treft(rx(#"(?<!on)gezond|healthy|(?<!un)gesund|(?<!\p{L})fit(?!\p{L})|licht(?:e)? (?:maaltijd|gerecht)"#), l)
    if let m = rx(#"(?:onder|minder dan|max(?:imaal)?\.?|tot|hooguit|under|below|less than|unter|bis)\s*(\d{3,4})\s*(?:kcal|calorie|kalorien|cal\b)"#).firstMatch(in: l, range: NSRange(l.startIndex..., in: l)),
       let r = Range(m.range(at: 1), in: l) { w.maxKcal = Int(l[r]) }
    else if let m = rx(#"(\d{3,4})\s*(?:kcal|calorie|kalorien)"#).firstMatch(in: l, range: NSRange(l.startIndex..., in: l)),
            let r = Range(m.range(at: 1), in: l) { w.maxKcal = Int(l[r]) }
    else if treft(rx(#"weinig calorie|caloriearm|low[- ]cal|kalorienarm|licht(?:e)? (?:maaltijd|gerecht)"#), l) { w.maxKcal = 450 }
    if let m = rx(#"(?:binnen|in|onder|within|under|in)\s*(\d{1,3})\s*(?:min|minuten|minutes)"#).firstMatch(in: l, range: NSRange(l.startIndex..., in: l)),
       let r = Range(m.range(at: 1), in: l) { w.maxMinuten = Int(l[r]) }
    else if treft(rx(#"(?<!\p{L})(?:snel|snelle|vlug|quick|fast|schnell|schnelle)(?!\p{L})"#), l) { w.maxMinuten = 30 }
    w.vega = treft(rx(#"vega|vegetari|zonder vlees|plantaardig|meatless|vegan"#), l)
    w.zoet = treft(rx(#"taart|dessert|toetje|nagerecht|gebak|koek|cake|brownie|bak(?:ken|recept)|zoet|ontbijt|smoothie|cookie|kuchen|nachtisch|saus|dip|dressing|kruiden|marinade|drank|cocktail|jam"#), l)
    w.vermijd = Allergie.herken(t).vermijd
    // Een allergeen is geen zoekwoord: "zonder noten" zocht juist op "noten" (klanttest 1 nov).
    w.woorden = l.split(whereSeparator: { !$0.isLetter }).map(String.init)
      .filter { $0.count >= 3 && !stopwoorden.contains($0) && !allergieWoorden.contains($0) && Set(Allergie.sleutels(in: $0)).isDisjoint(with: w.vermijd) }
    // Een gerecht noemen is genoeg: ook een toetje of saus mag dan ("hoe maak ik tiramisu").
    if treft(gerechtPatroon, l) && !treft(vraagPatroon, l) { w.gerecht = true; w.zoet = true }
    return w
  }

  /// De zoekterm: alleen de woorden over het gerecht en de wensen, hooguit 8 woorden (Zoeken.kort).
  static func term(_ w: Wens) -> String {
    // Zonder gerecht in de vraag zoals de site zijn overzichten noemt ("vegetarische snelle recepten", "gezonde recepten"):
    // dan zijn de recepten op dat overzicht al gefilterd. Met "recept avondeten vegetarisch snel" kwamen er algemene
    // overzichten en bleef er bijna niets over (31 okt).
    var bijv: [String] = []
    if w.vega { bijv.append("vegetarische") }
    if w.gezond || w.maxKcal != nil { bijv.append("gezonde") }
    if w.maxMinuten != nil { bijv.append("snelle") }
    if w.woorden.isEmpty {
      return Zoeken.kort((bijv + ["recepten"] + (bijv.isEmpty && !w.zoet ? ["avondeten"] : [])).joined(separator: " "))
    }
    var t = ["recept"] + w.woorden.prefix(4)
    if w.gezond || w.maxKcal != nil { t.append("gezond") }
    if w.vega { t.append("vegetarisch") }
    if w.maxMinuten != nil { t.append("snel") }
    return Zoeken.kort(t.joined(separator: " "))
  }

  /// De zoekterm in de taal van Melo, voor wie Melo niet in het Nederlands gebruikt (testerfeedback 17 nov: een Engelse
  /// iPhone kreeg een Nederlands recept van leukerecepten.nl in een Engelse lijst). L() geeft de vertaling uit de tabel.
  static func termInTaal(_ w: Wens) -> String {
    var t = [L("recept", "recipe", "Rezept")] + w.woorden.prefix(4)
    if w.gezond || w.maxKcal != nil { t.append(L("gezond", "healthy", "gesund")) }
    if w.vega { t.append(L("vegetarisch", "vegetarian", "vegetarisch")) }
    if w.maxMinuten != nil { t.append(L("snel", "quick", "schnell")) }
    if w.woorden.isEmpty && !w.zoet { t.append(L("avondeten", "dinner", "Abendessen")) }
    return Zoeken.kort(t.joined(separator: " "))
  }

  /// In welke taal een recept geschreven is (naam, ingrediënten en stappen samen). Nil als het niet zeker is.
  static func taal(van p: Recept) -> MeloTaal? {
    let tekst = ([p.naam] + (p.ingredienten ?? []) + (p.stappen ?? [])).joined(separator: "\n")
    guard tekst.count >= 40 else { return nil }
    let h = NLLanguageRecognizer()
    h.languageConstraints = Array(MeloTaal.herkenbaar.keys)
    h.processString(tekst)
    guard let (l, kans) = h.languageHypotheses(withMaximum: 1).first, kans >= 0.6 else { return nil }
    return MeloTaal.herkenbaar[l]
  }
  /// Staat dit recept in de taal van Melo (of is dat niet te zeggen)?
  static func inTaal(_ p: Recept, _ t: MeloTaal = MeloTaal.nu) -> Bool { taal(van: p).map { $0 == t } ?? true }

  enum Uitkomst { case gevonden([Recept]), bijna([Recept]), geenPassend, geenVerbinding }

  /// Zoeken, pagina's lezen, filteren. Eerst leukerecepten.nl (daar staan kcal en vet per portie bij), dan het hele web.
  static func zoek(_ w: Wens) async -> (uitkomst: Uitkomst, term: String, bronnen: [ZoekResultaat]) {
    // Alleen in het Nederlands eerst leukerecepten.nl; in een andere taal meteen het web in die taal.
    let taal = MeloTaal.nu
    let term = taal == .nl ? term(w) : termInTaal(w)
#if DEBUG
    if await MainActor.run(body: { Proef.args.contains("-receptProef") }) { return (.gevonden(proef(w)), term, []) }
#endif
    let sessie = await ZoekDienst.sessie
    let land = MeloRegio.code
    var adressen: [String] = []
    var gelukt = false
    if taal == .nl, let r = try? await DuckDuckGo.zoek("site:leukerecepten.nl " + term, taal: "nl", land: land, max: 10, sessie: sessie, perSite: false) {
      gelukt = true
      let alle = r.map(\.adres).filter { $0.contains("leukerecepten.nl/") }
      adressen += alle.filter(isReceptAdres)
      // Vaak vindt DuckDuckGo een overzicht ("gezonde-recepten-avondeten"): daarop staan links naar losse recepten. Hooguit
      // twee overzichten; de recepten erop door elkaar, zodat je niet elke keer dezelfde drie krijgt.
      // Geen blogs of categorieën: daar staan artikelen, geen losse recepten (light-recepten, 31 okt).
      let overzichten = alle.filter { a in !isReceptAdres(a) && !a.contains("eetschemas.") && !a.contains("/category/") && !a.contains("/blogs/")
        && URL(string: a).map { $0.path.count > 1 } == true }
      // Bij een kcal-wens meer recepten lezen: onder 500 kcal valt op een gewoon overzicht het grootste deel af.
      let perOverzicht = w.maxKcal != nil ? 12 : w.gezond || w.vega || w.maxMinuten != nil ? 8 : 6
      for o in overzichten.prefix(w.maxKcal != nil || w.gezond || w.vega || w.maxMinuten != nil ? 3 : 2) {
        adressen += await links(o, sessie: sessie).shuffled().prefix(perOverzicht)
      }
    }
    adressen = adressen.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    let gelezen = await lees(Array(adressen.prefix(w.maxKcal != nil ? 24 : w.gezond || w.vega || w.maxMinuten != nil ? 16 : 10)), sessie: sessie)
    var gevonden = filter(gelezen, w)
    var bijna: [Recept] = []
    if gevonden.count < 3, let r = try? await DuckDuckGo.zoek(term, taal: MeloRegels.taal, land: land, max: taal == .nl ? 6 : 10, sessie: sessie) {
      gelukt = true
      let nieuw = r.map(\.adres).filter { a in !adressen.contains(a) && !a.contains("leukerecepten.nl") }
      adressen += nieuw
      let meer = await lees(nieuw, sessie: sessie)
      gevonden += filter(meer, w)
      bijna = gelezen + meer
    } else { bijna = gelezen }
    var gezien = Set<String>()
    gevonden = gevonden.filter { gezien.insert($0.naam.lowercased()).inserted }
    // Recepten in de taal van Melo eerst; een recept in een andere taal alleen als er niets anders is (dan vertaalt
    // kaartenAlsTekst het, Recepten.inJouwTaal).
    gevonden = gevonden.filter { inTaal($0, taal) } + gevonden.filter { !inTaal($0, taal) }
    let bronnen = gevonden.prefix(3).map { ZoekResultaat(titel: $0.naam, adres: $0.adres, tekst: "") }
    if !gelukt { return (.geenVerbinding, term, []) }
    if gevonden.isEmpty, w.gerecht { return (.geenPassend, term, []) }
    if gevonden.isEmpty {
      // Niets past precies: de lichtste die wel bij de rest passen (vega, niet zoet), met een eerlijke zin erboven.
      var los = w; los.maxKcal = nil; los.gezond = false; los.maxMinuten = nil
      let dichtbij = filter(bijna, los).filter { $0.kcal != nil }.sorted { ($0.kcal ?? 0) < ($1.kcal ?? 0) }
      return (dichtbij.isEmpty ? .geenPassend : .bijna(Array(dichtbij.prefix(3))), term, [])
    }
    return (.gevonden(Array(gevonden.prefix(3))), term, Array(bronnen))
  }

  /// Een los recept op leukerecepten.nl: /recepten/<naam>/.
  static func isReceptAdres(_ a: String) -> Bool { a.range(of: #"leukerecepten\.nl/recepten/[a-z0-9-]+/?$"#, options: .regularExpression) != nil }

  /// De links naar losse recepten op een overzichtspagina van leukerecepten.nl.
  static func links(_ adres: String, sessie: URLSession) async -> [String] {
    guard let u = URL(string: adres) else { return [] }
    var r = URLRequest(url: u); r.setValue("Melo", forHTTPHeaderField: "User-Agent")
    guard let (d, a) = try? await sessie.data(for: r), (a as? HTTPURLResponse)?.statusCode == 200, let html = String(data: d, encoding: .utf8) else { return [] }
    let ns = html as NSString
    var uit: [String] = []
    for m in rx(#"href="(https://www\.leukerecepten\.nl/recepten/[a-z0-9-]+/)""#).matches(in: html, range: NSRange(location: 0, length: ns.length)) {
      let l = ns.substring(with: m.range(at: 1))
      if !uit.contains(l) { uit.append(l) }
    }
    return uit
  }

  /// Heet dit recept naar het gerecht uit de vraag? "lasagne" past bij "Lasagne bolognese", "vnv" bij "VNV".
  static func naamPast(_ naam: String, _ w: Wens) -> Bool {
    let n = naam.lowercased()
    return w.woorden.contains { n.contains($0) || ($0.count >= 6 && n.contains($0.prefix(5))) }
  }

  /// Alleen recepten die bij de wensen passen; gezonde eerst als je dat vroeg.
  static func filter(_ r: [Recept], _ w: Wens) -> [Recept] {
    r.filter { p in
      if w.gerecht, !naamPast(p.naam, w) { return false }
      if let m = w.maxKcal { guard let k = p.kcal, k <= m else { return false } }
      if w.gezond, p.label != .gezond { return false }
      if w.vega, !p.vega { return false }
      if !w.zoet, p.zoet { return false }
      if let m = w.maxMinuten, let min = p.minuten, min > m { return false }
      // Een allergeen erin, of onbekend wat erin zit: weg. Nooit "de lichtste" met noten bij een notenallergie.
      if !w.vermijd.isEmpty { guard let a = p.allergenen, Set(a).isDisjoint(with: w.vermijd) else { return false } }
      return true
    }
  }

  /// De pagina's tegelijk ophalen; wat geen recept is, valt af.
  static func lees(_ adressen: [String], sessie: URLSession) async -> [Recept] {
    await withTaskGroup(of: (Int, Recept?).self) { g in
      for (i, a) in adressen.enumerated() {
        g.addTask {
          guard let u = URL(string: a) else { return (i, nil) }
          var r = URLRequest(url: u)
          r.setValue("Melo", forHTTPHeaderField: "User-Agent")
          r.setValue(MeloTaal.nu.rawValue, forHTTPHeaderField: "Accept-Language")
          guard let (d, ant) = try? await sessie.data(for: r), (ant as? HTTPURLResponse)?.statusCode == 200,
                let html = String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1) else { return (i, nil) }
          return (i, recept(html, adres: a))
        }
      }
      var uit: [(Int, Recept)] = []
      for await (i, r) in g { if let r { uit.append((i, r)) } }
      return uit.sorted { $0.0 < $1.0 }.map(\.1)
    }
  }

  // MARK: de pagina lezen

  /// Het recept uit de JSON-LD van de pagina (schema.org/Recipe), ook binnen @graph.
  static func recept(_ html: String, adres: String) -> Recept? {
    let blok = try! NSRegularExpression(pattern: #"<script[^>]*application/ld\+json[^>]*>(.*?)</script>"#, options: [.caseInsensitive, .dotMatchesLineSeparators])
    let ns = html as NSString
    for m in blok.matches(in: html, options: [], range: NSRange(location: 0, length: ns.length)) {
      let json = ns.substring(with: m.range(at: 1))
      guard let d = json.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) else { continue }
      if let r = zoekRecept(o), let p = maak(r, adres: adres) { return p }
    }
    return nil
  }

  private static func zoekRecept(_ o: Any) -> [String: Any]? {
    if let d = o as? [String: Any] {
      let t = d["@type"]
      if (t as? String) == "Recipe" || (t as? [String])?.contains("Recipe") == true { return d }
      for v in d.values { if let r = zoekRecept(v) { return r } }
    } else if let l = o as? [Any] {
      for v in l { if let r = zoekRecept(v) { return r } }
    }
    return nil
  }

  private static func tekst(_ v: Any?) -> String {
    if let s = v as? String { return s }
    if let l = v as? [Any] { return l.map { tekst($0) }.joined(separator: ", ") }
    return ""
  }

  static func getal(_ s: String) -> Double? {
    guard let m = rx(#"(\d+(?:[.,]\d+)?)"#).firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let r = Range(m.range(at: 1), in: s) else { return nil }
    return Double(s[r].replacingOccurrences(of: ",", with: "."))
  }

  /// "PT1H15M", "P0DT0H15M" → 75, 15.
  static func minuten(_ s: String) -> Int? {
    guard s.hasPrefix("P") else { return nil }
    var totaal = 0, getal = "", inTijd = false
    for c in s.dropFirst() {
      if c == "T" { inTijd = true; continue }
      if c.isNumber { getal.append(c); continue }
      let n = Int(getal) ?? 0; getal = ""
      switch c { case "D": totaal += n * 1440; case "H": totaal += n * 60; case "M" where inTijd: totaal += n; default: break }
    }
    return totaal > 0 ? totaal : nil
  }

  private static func beeld(_ v: Any?) -> String? {
    if let s = v as? String { return s }
    if let d = v as? [String: Any] { return d["url"] as? String }
    if let l = v as? [Any] { return l.lazy.compactMap { beeld($0) }.first }
    return nil
  }

  static func maak(_ r: [String: Any], adres: String) -> Recept? {
    var naam = DuckDuckGo.platteTekst(tekst(r["name"])).replacingOccurrences(of: #"\s+recept$"#, with: "", options: [.regularExpression, .caseInsensitive])
    // Een overzichtspagina ("Hoofdgerechten") heeft soms ook een Recipe zonder ingrediënten: geen recept.
    guard !naam.isEmpty, let ingr = r["recipeIngredient"] as? [Any], ingr.count >= 2 else { return nil }
    // Een overzicht met ook een Recipe erin (uitpaulineskeuken.nl/hoofdgerechten heet "Hoofdgerechten"). Niet op het pad
    // letten: bij leukerecepten.nl heet /recepten/bloemkool-curry/ ook gewoon "Bloemkool curry".
    if naam.lowercased().hasSuffix("recepten") || naam.lowercased().hasSuffix("gerechten") { return nil }
    let voeding = r["nutrition"] as? [String: Any]
    // kcal, geen kJ: "185 kcal energie", "520 kcal", "520". Alleen kJ: omrekenen.
    var kcal: Int?
    if let c = voeding.map({ tekst($0["calories"]) }), let n = getal(c) {
      kcal = c.lowercased().contains("kj") && !c.lowercased().contains("kcal") ? Int(n / 4.184) : Int(n)
    }
    if let k = kcal, k < 20 || k > 3000 { kcal = nil }
    let verzadigd = voeding.flatMap { getal(tekst($0["saturatedFatContent"])) }
    let suiker = voeding.flatMap { getal(tekst($0["sugarContent"])) }
    let trefwoorden = [tekst(r["keywords"]), tekst(r["recipeCategory"]), tekst(r["suitableForDiet"])].joined(separator: " ").lowercased()
    let min = minuten(tekst(r["totalTime"])) ?? {
      let a = minuten(tekst(r["prepTime"])) ?? 0, b = minuten(tekst(r["cookTime"])) ?? 0
      return a + b > 0 ? a + b : nil
    }()
    // "Lasagne bolognese: makkelijk zelf maken" → "Lasagne bolognese": de naam, zonder de zin van de site erachter.
    if let r = naam.range(of: #"\s*(?::|\s[-–|])\s+"#, options: .regularExpression), naam.distance(from: naam.startIndex, to: r.lowerBound) >= 4 {
      naam = String(naam[..<r.lowerBound])
    }
    naam = naam.replacingOccurrences(of: #"\s+recept\W*$"#, with: "", options: [.regularExpression, .caseInsensitive])
    var p = Recept(naam: String(naam.prefix(80)), adres: adres, beeld: beeld(r["image"]), kcal: kcal, minuten: min)
    p.ingredienten = ingr.map { DuckDuckGo.platteTekst(tekst($0)) }.filter { !$0.isEmpty }.prefix(40).map { String($0.prefix(120)) }
    let st = stappen(r["recipeInstructions"])
    p.stappen = st.isEmpty ? nil : Array(st.prefix(30))
    let pt = DuckDuckGo.platteTekst(tekst(r["recipeYield"]).components(separatedBy: ", ").first ?? "")
    p.porties = pt.isEmpty ? nil : String(pt.prefix(40))
    p.label = label(kcal: kcal, verzadigd: verzadigd, suiker: suiker, trefwoorden: trefwoorden)
    // Allergenen uit de naam en elke ingrediëntregel ("75 g cashewnoten" in Kip siam, klanttest 1 nov).
    p.allergenen = Allergie.bevat([naam] + ingr.map { tekst($0) }, Allergie.soorten.map(\.sleutel))
    // Vegetarisch volgens de site, behalve als er vlees of vis in de naam of de ingrediënten staat zonder "vega" ervoor
    // (leukerecepten.nl noemt "Wraps met kip saté" vegan, 31 okt).
    let inhoud = (naam + " " + tekst(r["recipeIngredient"])).lowercased()
    let vlees = rx(#"(?<!vega |vegetarische |vegan |plantaardige |vegetarisch )(?<!\p{L})(?:kip|kipfilet|kippendij|vlees|gehakt|spek|spekjes|ham|bacon|worst|rookworst|chorizo|salami|rund|biefstuk|varken|lam|kalkoen|eend|zalm|tonijn|vis|kabeljauw|garnalen|mosselen|ansjovis|chicken|beef|pork|fish|shrimp)(?!\p{L})"#)
    p.vega = treft(rx(#"vegetari|vegan|vega(?!\p{L})"#), trefwoorden) && !treft(vlees, inhoud)
    // Geen maaltijd: zoet, drinken, of iets voor erbij (een kruidenmix gaf "snel vegetarisch recept", 31 okt).
    // Zoet en drinken uit de trefwoorden; iets voor erbij alleen uit de categorie, als heel woord ("kruidige" en "roomsaus"
    // zijn gewoon maaltijden).
    let categorie = tekst(r["recipeCategory"]).lowercased()
    p.zoet = treft(rx(#"bak|dessert|taart|toetje|nagerecht|gebak|koek|zoet|snoep|drank|cocktail"#), trefwoorden)
      || treft(rx(#"(?<!\p{L})(?:kruiden|kruidenmix|kruidenmixen|sauzen|saus|dressings?|basisrecepten|basis|marinades?|jam|dips?|spreads?)(?!\p{L})"#), categorie)
      || treft(rx(#"(?<!\p{L})(?:kruiden|kruidenmix|dressing|marinade)(?!\p{L})"#), naam.lowercased())   // "Cajun kruiden" zonder categorie
    return p
  }

  /// De stappen: tekst, een lijst teksten, HowToStep ({"text"}) of HowToSection (met itemListElement).
  static func stappen(_ v: Any?) -> [String] {
    if let s = v as? String {
      return s.components(separatedBy: .newlines).map(DuckDuckGo.platteTekst).filter { $0.count > 2 }
    }
    if let d = v as? [String: Any] {
      if let l = d["itemListElement"] { return stappen(l) }
      return [DuckDuckGo.platteTekst((d["text"] as? String) ?? (d["name"] as? String) ?? "")].filter { $0.count > 2 }
    }
    if let l = v as? [Any] { return l.flatMap { stappen($0) } }
    return []
  }

  /// Gezond, gemiddeld of minder gezond, per portie. Ruwe grenzen naar het Voedingscentrum (een hoofdmaaltijd ~500–700 kcal):
  /// gezond ≤ 600 kcal, ≤ 6 g verzadigd vet, ≤ 15 g suiker; minder gezond > 800 kcal, > 10 g verzadigd vet of > 30 g suiker.
  /// Zonder voedingswaarden: alleen "gezond" als de site het zelf zo noemt, anders geen label.
  static func label(kcal: Int?, verzadigd: Double?, suiker: Double?, trefwoorden: String) -> Recept.Label? {
    if kcal == nil && verzadigd == nil && suiker == nil { return trefwoorden.contains("gezond") || trefwoorden.contains("healthy") ? .gezond : nil }
    if (kcal ?? 0) > 800 || (verzadigd ?? 0) > 10 || (suiker ?? 0) > 30 { return .minderGezond }
    if (kcal ?? 0) <= 600 && (verzadigd ?? 0) <= 6 && (suiker ?? 0) <= 15 { return .gezond }
    return .gemiddeld
  }

  // MARK: de zin boven de kaarten

  /// Bij een allergie: zeggen dat er rekening mee is gehouden, en dat je zelf nog kijkt (een site kan iets vergeten).
  static func allergieZin(_ w: Wens) -> String {
    guard !w.vermijd.isEmpty else { return "" }
    let n = Allergie.namen(w.vermijd)
    return L(" Allemaal zonder \(n). Kijk voor de zekerheid zelf ook even naar de ingrediënten.",
             " All without \(n). To be safe, check the ingredients yourself too.",
             " Alle ohne \(n). Prüf zur Sicherheit auch selbst die Zutaten.")
  }

  /// Wat Melo zegt: bij één gerecht het recept in het kort met de boodschappen eronder (1 nov: "zet ook meteen
  /// boodschappen als artefact dat je meteen alles ready hebt voor bij de supermarkt"). Die lijst staat dan ook bij
  /// Artefacten (Gedeeld/Artefacten.swift: boodschappenKop). Anders de zin boven de kaarten.
  static func antwoord(_ u: Uitkomst, _ w: Wens) -> String {
    guard w.gerecht, case .gevonden(let r) = u, let p = r.first else { return zin(u, w) }
    var z = L("Zo maak je **\(p.naam)**", "Here’s how to make **\(p.naam)**", "So machst du **\(p.naam)**")
    if let pt = p.porties { z += " (\(porties(pt)))" }
    z += L(". Tik op de foto voor de stappen.", ". Tap the photo for the steps.", ". Tippe auf das Foto für die Schritte.") + allergieZin(w)
    if let i = p.ingredienten, !i.isEmpty {
      z += "\n\n**" + L("Boodschappen voor \(p.naam)", "Shopping list for \(p.naam)", "Einkaufsliste für \(p.naam)") + "**\n"
        + i.map { "• " + $0 }.joined(separator: "\n")
    }
    return z
  }

  /// "één recept", "een recept voor vanavond", "a recipe", "ein Rezept": je wilt er één, helemaal (5 nov, een taak gaf drie links).
  static let eenRecept = try! NSRegularExpression(pattern: #"\b(één|een|1|a|one|ein|eins)\s+(lekker\w*\s+|makkelijk\w*\s+|snel\w*\s+|gezond\w*\s+)?(recept|gerecht|recipe|dish|rezept|gericht)\b"#, options: [.caseInsensitive])
  /// "voor 4 personen", "for 4 people", "für 4 Personen".
  static func personen(_ t: String) -> Int? {
    guard let m = try? NSRegularExpression(pattern: #"(\d{1,2})\s*(personen|pers\b|mensen|people|persons|servings|personen)"#, options: [.caseInsensitive])
            .firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let r = Range(m.range(at: 1), in: t) else { return nil }
    return Int(t[r])
  }

  /// Het hele recept als tekst (een taak, Opdrachten): naam, voor hoeveel, ingrediënten, stappen en de bron. Nil zonder
  /// ingrediënten of stappen (dan is er niets heel te tonen).
  static func heel(_ p: Recept, voor gevraagd: Int? = nil) -> String? {
    guard var i = p.ingredienten, !i.isEmpty, let s = p.stappen, !s.isEmpty else { return nil }
    // Je vroeg om 2 personen en het recept is voor 4: de hoeveelheden omrekenen (testerfeedback 17 nov: "This recipe serves 4;
    // for 2 people, adjust the amounts"). Alleen het getal vooraan een regel; "snufje", "naar smaak" en dergelijke blijven.
    var p = p
    var van: Int?
    if let g = gevraagd, g > 0, let pt = p.porties.flatMap({ Int($0) }), pt > 0, pt != g {
      i = i.map { ReceptSchaal.schaal($0, Double(g) / Double(pt)) }
      p.porties = String(g); van = pt
    }
    var kop = "**\(p.naam)**"
    let delen = [p.porties.map(porties), p.minuten.map { L("\($0) min", "\($0) min", "\($0) Min.") }].compactMap { $0 }
    if !delen.isEmpty { kop += " (" + delen.joined(separator: " · ") + ")" }
    var z = kop
    if let pt = van, let g = gevraagd {
      z += "\n" + L("Omgerekend van \(pt) naar \(g) personen.", "Scaled from \(pt) to \(g) people.", "Umgerechnet von \(pt) auf \(g) Personen.")
    }
    z += "\n\n**" + L("Ingrediënten", "Ingredients", "Zutaten") + "**\n" + i.map { "• " + $0 }.joined(separator: "\n")
    z += "\n\n**" + L("Zo maak je het", "How to make it", "So geht’s") + "**\n" + s.enumerated().map { "\($0.offset + 1). " + $0.element }.joined(separator: "\n")
    return z + "\n\n" + L("Bron: ", "Source: ", "Quelle: ") + p.adres
  }

  /// Een recept in een andere taal dan die van Melo (soms is er niets in jouw taal): naam, ingrediënten en stappen vertaald
  /// met Vertaal (alleen de opdracht te vertalen, App/Vertaal.swift). Lukt een deel niet, dan blijft dat deel zoals het was.
  @MainActor static func inJouwTaal(_ p: Recept) async -> Recept {
    let doel = MeloTaal.nu
    guard let bron = taal(van: p), bron != doel else { return p }
    var q = p
    if let n = await Vertaal.vertaal(p.naam, naar: doel.naam), !n.contains("\n") { q.naam = n }
    func lijst(_ l: [String]?) async -> [String]? {
      guard let l, !l.isEmpty else { return l }
      guard let v = await Vertaal.vertaal(l.joined(separator: "\n"), naar: doel.naam) else { return l }
      let regels = v.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        .map { $0.replacingOccurrences(of: #"^(?:[•\-*]\s*|\d+[.)]\s+)"#, with: "", options: .regularExpression) }
      return regels.count == l.count ? regels : l
    }
    q.ingredienten = await lijst(p.ingredienten)
    q.stappen = await lijst(p.stappen)
    return q
  }

  /// "4" → "4 personen"; "4 stuks" of "1 cake" blijft zoals de site het zegt.
  static func porties(_ p: String) -> String {
    Int(p).map { L("\($0) personen", "serves \($0)", "für \($0) Personen") } ?? p
  }

  static func zin(_ u: Uitkomst, _ w: Wens) -> String {
    switch u {
    case .geenVerbinding:
      return L("Zoeken lukte nu niet (geen verbinding, of DuckDuckGo wilde even niet). Probeer het zo nog eens.",
               "Searching didn’t work right now (no connection, or DuckDuckGo refused for a moment). Try again in a bit.",
               "Die Suche hat gerade nicht geklappt (keine Verbindung, oder DuckDuckGo wollte kurz nicht). Versuch es gleich noch einmal.")
    case .geenPassend:
      return L("Ik vond geen recepten die aan alles voldoen. Probeer het met minder wensen, of noem een gerecht.",
               "I didn’t find recipes that match everything. Try fewer wishes, or name a dish.",
               "Ich habe keine Rezepte gefunden, die alles erfüllen. Versuch es mit weniger Wünschen, oder nenne ein Gericht.")
    case .bijna:
      return L("Precies wat je vroeg vond ik niet. Dit zijn de lichtste recepten die ik vond; de kcal staan erbij.",
               "I didn’t find exactly what you asked for. These are the lightest recipes I found; the kcal are shown.",
               "Genau das habe ich nicht gefunden. Das sind die leichtesten Rezepte, die ich gefunden habe; die kcal stehen dabei.") + allergieZin(w)
    case .gevonden(let r):
      let aantal = [L("Eén", "One", "Ein"), L("Twee", "Two", "Zwei"), L("Drie", "Three", "Drei")][min(r.count, 3) - 1]
      // "Eén gezond recept", "twee gezonde recepten" (het recept: enkelvoud zonder -e).
      let een = r.count == 1
      var bijv: [String] = []
      if w.gezond { bijv.append(een ? L("gezond", "healthy", "gesundes") : L("gezonde", "healthy", "gesunde")) }
      if w.maxMinuten != nil { bijv.append(een ? L("snel", "quick", "schnelles") : L("snelle", "quick", "schnelle")) }
      if w.vega { bijv.append(een ? L("vegetarisch", "vegetarian", "vegetarisches") : L("vegetarische", "vegetarian", "vegetarische")) }
      let woord = r.count == 1 ? L("recept", "recipe", "Rezept") : L("recepten", "recipes", "Rezepte")
      var z = ([aantal] + bijv + [woord]).joined(separator: " ")
      if let k = w.maxKcal { z += L(" onder \(k) kcal", " under \(k) kcal", " unter \(k) kcal") }
      return z + L(". Tik op een kaart voor het hele recept.", ". Tap a card for the full recipe.", ". Tippe auf eine Karte für das ganze Rezept.") + allergieZin(w)
    }
  }

#if DEBUG
  static let herkenProef = [
    "Zoek een recept dat lekker is om zo te eten", "gezond recept onder 500 kcal", "wat zal ik vanavond eten?", "snel vegetarisch recept",
    "wat kan ik maken met kip en rijst", "reken dit recept om voor 6 personen", "maak een boodschappenlijst voor lasagne",
    "goede pizza in Utrecht", "wat is Café de Klos in Amsterdam", "koffie in de buurt", "sushi in rotterdam",
    "Is koffie in de ochtend slecht?", "Wat is Apple Intelligence", "Wat is de hoofdstad van Frankrijk?", "hoe lang rijden naar het restaurant",
    "Waar is het Rijksmuseum", "Hoeveel suiker zit er in ijs", "Hoe maak ik lasagne?", "wat is VNV en hoe maak ik het",
    "how do I make pad thai", "Wie mache ich Gulasch?", "hoe maak ik een afspraak bij de huisarts", "hoe maak ik een back-up van mijn iPhone",
    "hoe maak ik indruk op mijn baas", "hoe bak ik pannenkoeken", "Ik ging gisteren naar een restaurant in Utrecht en het was slecht", "Wat is Café de Klos in Amsterdam?", "Waar ligt Vondelpark",
  ]
  /// Proef in de simulator zonder netwerk (-receptProef): vaste recepten, foto's uit het netwerk als dat er is.
  static func proef(_ w: Wens) -> [Recept] {
    filter([Recept(naam: "Bananenbrood", adres: "https://www.leukerecepten.nl/recepten/bananenbrood-recept/", beeld: "https://www.leukerecepten.nl/app/uploads/2021/08/bananenbrood-nw.jpg", kcal: 185, minuten: 60, label: .gezond, vega: true)], w)
  }
#endif
}

// MARK: weergave

/// Een foto van het web, opgehaald zonder cookies of cache (ZoekDienst.sessie), en kort onthouden zolang de app open is.
struct WebBeeld: View {
  let adres: String?
  @State private var plaatje: UIImage?
  private static let geheugen = NSCache<NSString, UIImage>()

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    // Overlay en niet ZStack: zo bepaalt het plaatje (scaledToFill) niet de maat van de kaart.
    Rectangle().fill(Color(.tertiarySystemFill))
      .overlay {
        if let plaatje { Image(uiImage: plaatje).resizable().scaledToFill().transition(.opacity) }
        else { Image(systemName: "fork.knife").font(.system(size: meeschalend(22))).foregroundStyle(.tertiary) }
      }
      .clipped()
    .task(id: adres) {
      guard let a = adres, let u = URL(string: a) else { return }
      if let p = Self.geheugen.object(forKey: a as NSString) { plaatje = p; return }
      var r = URLRequest(url: u); r.setValue("Melo", forHTTPHeaderField: "User-Agent")
      guard let (d, _) = try? await ZoekDienst.sessie.data(for: r), let p = UIImage(data: d) else { return }
      let klein = p.preparingThumbnail(of: CGSize(width: 600, height: 600 * p.size.height / max(p.size.width, 1))) ?? p
      Self.geheugen.setObject(klein, forKey: a as NSString)
      withAnimation(Beweging.snel) { plaatje = klein }
    }
  }
}

/// De recepten onder het antwoord: kaarten naast elkaar om door te vegen, elk met foto, kcal, tijd en label.
struct ReceptKaarten: View {
  let recepten: [Recept]
  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(alignment: .top, spacing: 12) {
        ForEach(recepten, id: \.self) { ReceptKaart(r: $0) }
      }
      .padding(.horizontal, 20)
    }
    .padding(.horizontal, -20)
    .scrollClipDisabled()
    .accessibilityIdentifier("receptKaarten")
  }
}

struct ReceptKaart: View {
  let r: Recept
  @Environment(\.openURL) private var open
  @State private var blad = false
  /// Groeien (15 nov, App/Groei.swift): wat je aantikt groeit uit tot het scherm dat opengaat.
  @Namespace private var groei

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    // Met ingrediënten het hele recept in Melo (ReceptBlad); een oud bewaard recept zonder: de site.
    Button { if r.ingredienten?.isEmpty == false { blad = true } else if let u = URL(string: r.adres) { open(u) } } label: {
      VStack(alignment: .leading, spacing: 0) {
        WebBeeld(adres: r.beeld).frame(width: 250, height: 150)
        VStack(alignment: .leading, spacing: 6) {
          Text(r.naam).font(.system(size: meeschalend(16), weight: .semibold)).lineLimit(2, reservesSpace: true)
            .multilineTextAlignment(.leading).foregroundStyle(Color(.label))
          HStack(spacing: 6) {
            if let l = r.label { LabelPil(label: l) }
            if r.vega { Image(systemName: "leaf.fill").font(.system(size: meeschalend(15))).foregroundStyle(.green).accessibilityLabel(L("Vegetarisch", "Vegetarian", "Vegetarisch")) }
            Spacer(minLength: 0)
          }
          Text(Self.regel(r)).font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel)).lineLimit(1)
        }
        .padding(12)
      }
      .frame(width: 250, alignment: .leading)
      .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.background))
      .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("receptKaart")
    .groeiBron("recept", in: groei, hoek: 18)
    .sheet(isPresented: $blad) { ReceptBlad(r: r).groeitUit("recept", in: groei).presentationDragIndicator(.visible) }
  }

  /// "± 520 kcal per portie · 30 min · leukerecepten.nl"
  static func regel(_ r: Recept) -> String {
    var d: [String] = []
    if let k = r.kcal { d.append(L("\(k) kcal p.p.", "\(k) kcal per serving", "\(k) kcal p. P.")) }
    if let m = r.minuten { d.append(m >= 60 ? "\(m / 60) u" + (m % 60 > 0 ? " \(m % 60)" : "") : "\(m) min") }
    if let u = URL(string: r.adres), let s = GezochtRegel.site(u) { d.append(s) }
    return d.joined(separator: " · ")
  }
}

/// Het hele recept in Melo (1 nov: "als je meer wil weten dan info over hoe je het maakt etc en het recept van het
/// gerecht"): de foto, wat je nodig hebt, de stappen, en met één tik de boodschappen in Herinneringen, voor in de supermarkt.
struct ReceptBlad: View {
  let r: Recept
  @Environment(\.openURL) private var open
  @State private var gezet: String?

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        WebBeeld(adres: r.beeld).frame(height: 260).frame(maxWidth: .infinity)
        VStack(alignment: .leading, spacing: 22) {
          VStack(alignment: .leading, spacing: 8) {
            Text(r.naam).font(.system(size: meeschalend(28), weight: .semibold)).tracking(-0.3)
            HStack(spacing: 6) {
              if let l = r.label { LabelPil(label: l) }
              Text(([r.porties.map(Recepten.porties)].compactMap { $0 } + [ReceptKaart.regel(r)]).filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.system(size: meeschalend(14))).foregroundStyle(.secondary).lineLimit(2)
            }
          }
          if let i = r.ingredienten, !i.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
              Text(L("Boodschappen", "Shopping list", "Einkaufsliste")).font(.system(size: meeschalend(20), weight: .semibold))
              ForEach(Array(i.enumerated()), id: \.offset) { _, regel in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                  Circle().fill(Color.primary.opacity(0.35)).frame(width: 5, height: 5).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1 }
                  Text(regel).font(.system(size: meeschalend(16)))
                }
              }
              Button { Task { await zetBoodschappen(i) } } label: {
                Label(gezet ?? L("Zet in Herinneringen", "Add to Reminders", "In Erinnerungen"), systemImage: gezet == nil ? "checklist" : "checkmark")
                  .font(.system(size: meeschalend(16), weight: .semibold))
                  .frame(maxWidth: .infinity).frame(height: 46)
                  .foregroundStyle(Color(.systemBackground)).background(Capsule().fill(Color.primary))
              }
              .buttonStyle(.plain).disabled(gezet != nil).padding(.top, 4)
              .accessibilityIdentifier("boodschappenInHerinneringen")
            }
          }
          if let s = r.stappen, !s.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
              Text(L("Zo maak je het", "How to make it", "So geht’s")).font(.system(size: meeschalend(20), weight: .semibold))
              ForEach(Array(s.enumerated()), id: \.offset) { n, stap in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                  Text("\(n + 1)").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(MeloGezicht.blauw).frame(width: 22, alignment: .leading)
                  Text(stap).font(.system(size: meeschalend(16)))
                }
              }
            }
          }
          if let u = URL(string: r.adres) {
            Button { open(u) } label: {
              Label(L("Op \(GezochtRegel.site(u) ?? "de site")", "On \(GezochtRegel.site(u) ?? "the site")", "Auf \(GezochtRegel.site(u) ?? "der Website")"), systemImage: "safari")
                .font(.system(size: meeschalend(15)))
            }
            .padding(.bottom, 30)
          }
        }
        .padding(20)
      }
    }
    .ignoresSafeArea(edges: .top)
    .accessibilityIdentifier("receptBlad")
  }

  /// Elk ingrediënt een herinnering, in de lijst Boodschappen als die er is (Vormen.zetLijst).
  private func zetBoodschappen(_ i: [String]) async {
    let v = Vorm(soort: .lijst, titel: L("Boodschappen", "Shopping", "Einkaufen"), items: i)
    do {
      let lijst = try await Vormen.zetLijst(v)
      gezet = lijst.map { L("Staat in \($0)", "Added to \($0)", "In \($0)") } ?? L("Staat in Herinneringen", "Added to Reminders", "In Erinnerungen")
    } catch {
      gezet = L("Melo mag niet in Herinneringen. Zet het aan in Instellingen › Melo.", "Melo can’t use Reminders. Turn it on in Settings › Melo.", "Melo darf nicht in Erinnerungen. Schalte es in Einstellungen › Melo ein.")
    }
  }
}

struct LabelPil: View {
  let label: Recept.Label
  /// Ook voor de kaart van Vraag Melo (Intenties.swift).
  static func tekst(_ l: Recept.Label) -> String {
    switch l {
    case .gezond: L("Gezond", "Healthy", "Gesund")
    case .gemiddeld: L("Gemiddeld", "Average", "Mittel")
    case .minderGezond: L("Minder gezond", "Less healthy", "Weniger gesund")
    }
  }
  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    let tekst = Self.tekst(label)
    let kleur: Color = switch label { case .gezond: .green; case .gemiddeld: .gray; case .minderGezond: .orange }
    Text(tekst).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(kleur)
      .padding(.horizontal, 8).padding(.vertical, 3)
      .background(Capsule().fill(kleur.opacity(0.14)))
  }
}
#endif
