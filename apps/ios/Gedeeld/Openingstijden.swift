// Openingstijden zoals Google ze geeft (7 nov 2026, de maker met een screenshot van Google: "tot hoelaat is skins open amsterdam
// … een vraag zoals dit wordt zo perfect beantwoord. dat moeten wij natuurlijk ook gwn kunnen", en "het moet wel gwn in elk
// land werken").
//
// Zo werkt het, zonder het model en zonder server van Kamelo (App/OpeningstijdenZoek.swift):
// 1. De app herkent de vraag (vraag): "tot hoe laat is Skins open in Amsterdam", "what time does Apple Regent Street close",
//    "Öffnungszeiten Dallmayr München", "horaires Fnac Paris", "is de Hema in Utrecht nu open".
// 2. Kaarten van Apple zoekt de vestigingen, wereldwijd: naam, adres, telefoon, site en tijdzone.
// 3. Het toestel leest de site van de winkel zelf en haalt de tijden eruit (lees): schema.org openingHours in JSON-LD of
//    microdata, de wereldwijde standaard waar ook Google zijn tijden vandaan haalt, en anders een rij dagen met tijden in de
//    tekst, in zes talen. Staat het niet op de site, dan zoekt DuckDuckGo vanaf het toestel de pagina van die vestiging.
// 4. Open of dicht reken je uit in de tijdzone van de winkel (stand), niet die van je telefoon.
// Niets verzonnen: zonder gevonden tijden zegt Melo dat eerlijk en wijst naar Kaarten. Alleen Foundation (toets-openingstijden).
import Foundation

/// Een week: per weekdag (1 = zondag … 7 = zaterdag, zoals Calendar) de blokken in minuten na middernacht. Een dag die er
/// niet in staat is onbekend; een lege lijst is dicht. Een blok tot na middernacht heeft dicht > 1440.
struct Week: Equatable, Sendable, Codable {
  var dagen: [Int: [Blok]] = [:]
  struct Blok: Equatable, Sendable, Codable { var open: Int; var dicht: Int }
  var leeg: Bool { dagen.isEmpty }
  /// Genoeg om op te bouwen: minstens vijf dagen bekend (een losse "maandag 10:00" in een tekst is geen week).
  var bruikbaar: Bool { dagen.count >= 5 }
}

/// Wat een pagina zegt over één vestiging: de tijden en, als het erbij staat, het adres en de naam.
struct Vestiging: Equatable, Sendable {
  var week: Week
  var adres = ""
  var naam = ""
}

enum Openingstijden {
  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  // MARK: de vraag

  /// Zinnen die naar openingstijden vragen, met wat eromheen weg moet om de naam over te houden. Nederlands, Engels, Duits,
  /// Frans, Spaans en Italiaans.
  static let vraagRx = rx(#"(?<!\p{L})(openingstijden|openingsuren|tot hoe ?laat|hoe ?laat (gaat|is|sluit|opent|open)|wanneer (gaat|is|sluit|opent)|is .{2,60} (nu |vandaag |morgen |zondag |zaterdag |op zondag |op zaterdag )?(open|geopend|dicht|gesloten)|open (op|vandaag|morgen|nu)|opening hours|opening times|hours of|what time (does|is)|when does .{2,60} (open|close)|is .{2,60} open (now|today|tomorrow|on)|öffnungszeiten|wann (hat|öffnet|schließt|schliesst)|hat .{2,60} (offen|geöffnet)|horaires?|à quelle heure|a quelle heure|est-ce que .{2,60} (ouvert|fermé)|horario|a qué hora|a que hora|está abierto|orari|a che ora|horários?|que horas|funcionamento|está aberto|açılış saatleri|çalışma saatleri|kaçta|kaça kadar|açık mı)(?!\p{L})|(?<!how many )(?<!\p{L})hours(?!\p{L})"#)
  /// Vervoer en je eigen diensten: nooit openingstijden.
  static let geenWinkel = rx(#"(?<!\p{L})(trein\w*|treinen|train|trains|zug|züge|intercity|sprinter|vlucht\w*|flight\w*|pull ?requests?|pr's|prs|issues?|github|dropbox|onedrive|e-?mail\w*|mail\w*|inbox|agenda|calendar|jarig|verjaardag\w*|birthday|geburtstag|anniversaire|cumpleaños|compleanno|trouwdag|anniversary|jahrestag)(?!\p{L})"#)
  /// Woorden die weg moeten om de naam en de plaats over te houden.
  static let vulRx = rx(#"(?<![\p{L}-])(openingstijden|openingsuren|van|tot|hoe|laat|hoelaat|gaat|is|zijn|sluit|sluiten|opent|open|geopend|dicht|gesloten|wanneer|nu|vandaag|morgen|vanavond|op|de|het|een|in|te|zondag|zaterdag|maandag|dinsdag|woensdag|donderdag|vrijdag|weet|je|jij|u|kun|kan|wat|zijn|die|opening|hours|of|the|a|what|time|does|do|when|close|closes|closing|now|today|tomorrow|on|at|until|till|sunday|saturday|öffnungszeiten|wann|hat|haben|öffnet|schließt|schliesst|offen|geöffnet|heute|morgen|der|die|das|am|bis|horaires|horaire|à|a|quelle|heure|est-ce|que|ouvert|ouverte|fermé|fermée|aujourd'hui|le|la|les|du|horario|horarios|qué|que|hora|está|abierto|hoy|el|los|abre|abren|cierra|cierran|ouvre|ferme|apre|chiude|orari|orario|che|ora|aperto|oggi|il|horário|horários|horarios|que|horas|funcionamento|aberto|abre|fecha|hoje|açılış|saatleri|çalışma|kaçta|kaça|kadar|açık|mı|bugün|kijk|kijken|zoek|check|naar|buurt|dichtbij|hier|hoek|near|me|nearby|nähe|please|graag|even|eens|effe)(?![\p{L}-])|[?!.,]"#)

  /// "in de buurt", "near me": zoeken rond waar je bent.
  static func inDeBuurt(_ t: String) -> Bool { treft(rx(#"in de buurt|dichtbij|om de hoek|near me|nearby|close by|in der nähe|près d'ici|cerca de mí"#), t) }

  /// De naam en plaats uit een vraag naar openingstijden ("skins amsterdam"), of nil als het geen vraag naar openingstijden is.
  static func vraag(_ tekst: String) -> String? {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    guard t.count <= 140, treft(vraagRx, t) else { return nil }
    // Een trein, vlucht of je eigen gegevens zijn geen winkel (basis-toets 15 nov): "Hoe laat gaat de trein van Utrecht naar
    // Amsterdam?" zonder NS verbonden en "welke pull requests staan open op github" werden een zoektocht naar openingstijden.
    guard !treft(geenWinkel, t) else { return nil }
    // Persoonlijke tijden zijn geen openingstijden: "tot hoe laat moet ik werken", "hoe laat is mijn afspraak".
    guard !treft(rx(#"(?<!\p{L})(ik|mijn|me|mij|we|wij|ons|onze|my|i|we|our|ich|mein|meine|wir|unser|je|mon|ma|nous|yo|mi|nosotros|io)(?!\p{L})"#), t.replacingOccurrences(of: "kan je", with: "").replacingOccurrences(of: "weet je", with: "").replacingOccurrences(of: "kun je", with: "")) || treft(rx(#"(?<!\p{L})(openingstijden|opening hours|hours|öffnungszeiten|horaires|horario|horário|orari|açılış saatleri)(?!\p{L})"#), t) else { return nil }
    let zonder = t.replacingOccurrences(of: "opening times", with: " ", options: .caseInsensitive)
    let rest = vulRx.stringByReplacingMatches(in: zonder, range: NSRange(zonder.startIndex..., in: zonder), withTemplate: " ")
      .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    guard rest.count >= 2, rest.split(separator: " ").count <= 6 else { return nil }
    return rest
  }

  // MARK: lezen

  /// Alle vestigingen met tijden op een pagina: eerst JSON-LD, dan microdata, dan een rij dagen in de tekst.
  static func lees(_ html: String) -> [Vestiging] {
    let ld = jsonLD(html).filter { $0.week.bruikbaar }
    if !ld.isEmpty { return ld }
    let md = microdata(html).filter { $0.week.bruikbaar }
    if !md.isEmpty { return md }
    let w = uitTekst(platteTekst(html))
    return w.bruikbaar ? [Vestiging(week: w)] : []
  }

  static let dagCodes: [String: Int] = ["su": 1, "mo": 2, "tu": 3, "we": 4, "th": 5, "fr": 6, "sa": 7,
    "sunday": 1, "monday": 2, "tuesday": 3, "wednesday": 4, "thursday": 5, "friday": 6, "saturday": 7,
    "sun": 1, "mon": 2, "tue": 3, "wed": 4, "thu": 5, "fri": 6, "sat": 7]

  static func dag(_ s: String) -> Int? {
    let k = s.lowercased().components(separatedBy: "/").last!.trimmingCharacters(in: .whitespaces)
    return dagCodes[k]
  }

  /// "09:00", "9:00", "09:00:00", "0900" → minuten. "24:00" mag (= 1440).
  static func minuten(_ s: String) -> Int? {
    let d = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ".", with: ":").replacingOccurrences(of: "h", with: ":")
    let delen = d.split(separator: ":")
    if delen.count >= 2, let u = Int(delen[0]), let m = Int(delen[1].prefix(2)), (0...24).contains(u), (0...59).contains(m) { return u * 60 + m }
    if delen.count == 1, d.count == 4, let x = Int(d), x / 100 <= 24, x % 100 < 60 { return x / 100 * 60 + x % 100 }
    if delen.count == 1, let u = Int(d), (0...24).contains(u) { return u * 60 }
    return nil
  }

  /// Een blok; "23:59" is middernacht (Apple Fifth Avenue: 00:00–23:59 = dag en nacht open).
  static func blok(_ open: Int, _ dicht: Int) -> Week.Blok {
    let d = dicht == 1439 ? 1440 : dicht
    return Week.Blok(open: open, dicht: d <= open ? d + 1440 : d)
  }

  /// "Mo-Fr 09:00-18:00", "Mo,We 10:00-12:00,13:00-17:00", "Su off", "Mo-Su 00:00-24:00" (schema.org openingHours).
  static func leesRegel(_ regel: String, in w: inout Week) {
    for stuk in regel.components(separatedBy: CharacterSet(charactersIn: ";|")) {
      let s = stuk.trimmingCharacters(in: .whitespaces)
      // OpenStreetMap: "24/7" is dag en nacht open.
      if s == "24/7" { for d in 1...7 { w.dagen[d] = [Week.Blok(open: 0, dicht: 1440)] }; continue }
      guard let r = rx(#"^([A-Za-z]{2,9}(?:\s*[-,]\s*[A-Za-z]{2,9})*)\s+(.+)$"#).firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
            let a = Range(r.range(at: 1), in: s), let b = Range(r.range(at: 2), in: s) else { continue }
      var dagen: [Int] = []
      for deel in s[a].split(separator: ",") {
        let ab = deel.split(separator: "-").map { String($0).trimmingCharacters(in: .whitespaces) }
        if ab.count == 2, let x = dag(ab[0]), let y = dag(ab[1]) { var d = x; while true { dagen.append(d); if d == y { break }; d = d % 7 + 1 } }
        else if let x = dag(ab[0]) { dagen.append(x) }
      }
      let tijden = String(s[b]).lowercased()
      var blokken: [Week.Blok] = []
      if ["off", "closed", "gesloten"].contains(tijden) { blokken = [] }
      else {
        for t in tijden.split(separator: ",") {
          let ab = t.split(separator: "-").map(String.init)
          guard ab.count == 2, let o = minuten(ab[0]), let c = minuten(ab[1]) else { continue }
          blokken.append(blok(o, c))
        }
        if blokken.isEmpty { continue }
      }
      for d in dagen { w.dagen[d] = ((w.dagen[d] ?? []).filter { _ in !blokken.isEmpty } + blokken).reduce(into: []) { if !$0.contains($1) { $0.append($1) } } }
    }
  }

  // JSON-LD

  static func jsonLD(_ html: String) -> [Vestiging] {
    var uit: [Vestiging] = []
    let r = rx(#"<script[^>]*application/ld\+json[^>]*>([\s\S]*?)</script>"#)
    for m in r.matches(in: html, range: NSRange(html.startIndex..., in: html)) {
      guard let b = Range(m.range(at: 1), in: html), let data = String(html[b]).trimmingCharacters(in: .whitespacesAndNewlines).data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data) else { continue }
      loop(json, &uit)
    }
    return uit
  }

  static func loop(_ x: Any, _ uit: inout [Vestiging]) {
    if let lijst = x as? [Any] { lijst.forEach { loop($0, &uit) }; return }
    guard let d = x as? [String: Any] else { return }
    var w = Week()
    if let s = d["openingHours"] as? String { leesRegel(s, in: &w) }
    if let l = d["openingHours"] as? [String] { l.forEach { leesRegel($0, in: &w) } }
    let specs = (d["openingHoursSpecification"] as? [[String: Any]]) ?? ((d["openingHoursSpecification"] as? [String: Any]).map { [$0] } ?? [])
    for s in specs where s["validFrom"] == nil && s["validThrough"] == nil {
      let dagen = ((s["dayOfWeek"] as? [String]) ?? ((s["dayOfWeek"] as? String).map { [$0] } ?? [])).compactMap(dag)
      if let o = (s["opens"] as? String).flatMap(minuten), let c = (s["closes"] as? String).flatMap(minuten) {
        for dg in dagen { w.dagen[dg, default: []].append(o == c && o == 0 ? Week.Blok(open: 0, dicht: 1440) : blok(o, c)) }
      } else { for dg in dagen where w.dagen[dg] == nil { w.dagen[dg] = [] } }
    }
    if !w.leeg {
      for (k, b) in w.dagen { w.dagen[k] = b.reduce(into: []) { if !$0.contains($1) { $0.append($1) } } }
      var v = Vestiging(week: w)
      if let a = d["address"] as? [String: Any] { v.adres = [a["streetAddress"], a["addressLocality"]].compactMap { $0 as? String }.joined(separator: ", ") }
      else if let a = d["address"] as? String { v.adres = a }
      v.naam = d["name"] as? String ?? ""
      uit.append(v)
    }
    for (k, waarde) in d where k != "openingHoursSpecification" { if waarde is [Any] || waarde is [String: Any] { loop(waarde, &uit) } }
  }

  // Microdata

  static func microdata(_ html: String) -> [Vestiging] {
    // Per blok met een eigen itemtype (Store, Restaurant, LocalBusiness …), zodat een pagina met alle winkels niet alles mengt.
    let delen = html.components(separatedBy: "itemscope")
    var uit: [Vestiging] = []
    var huidig: Vestiging? = nil
    let uren = rx(#"itemprop=["']openingHours["'][^>]*?content=["']([^"']+)["']|content=["']([^"']+)["'][^>]*?itemprop=["']openingHours["']"#)
    let straat = rx(#"itemprop=["']streetAddress["'][^>]*>([^<]{3,80})<"#)
    for deel in delen {
      let type = deel.prefix(200).range(of: #"schema.org/(\w+)"#, options: .regularExpression).map { String(deel.prefix(200)[$0]) } ?? ""
      let bijzaak = ["PostalAddress", "OpeningHoursSpecification", "GeoCoordinates", "Brand", "Offer", "ImageObject", "Organization", "Rating", "AggregateRating", "ContactPoint"].contains { type.hasSuffix($0) }
      if !type.isEmpty && !bijzaak { if let h = huidig, !h.week.leeg { uit.append(h) }; huidig = Vestiging(week: Week()) }
      guard huidig != nil else { continue }
      for m in uren.matches(in: deel, range: NSRange(deel.startIndex..., in: deel)) {
        let r = Range(m.range(at: 1), in: deel) ?? Range(m.range(at: 2), in: deel)
        if let r { leesRegel(String(deel[r]), in: &huidig!.week) }
      }
      if huidig!.adres.isEmpty, let m = straat.firstMatch(in: deel, range: NSRange(deel.startIndex..., in: deel)), let r = Range(m.range(at: 1), in: deel) {
        huidig!.adres = String(deel[r]).trimmingCharacters(in: .whitespacesAndNewlines).split(whereSeparator: \.isWhitespace).joined(separator: " ")
      }
    }
    if let h = huidig, !h.week.leeg { uit.append(h) }
    return uit
  }

  // Tekst

  /// Dagnamen in zes talen, met afkortingen.
  static let dagNamen: [(String, Int)] = [
    ("maandag", 2), ("dinsdag", 3), ("woensdag", 4), ("donderdag", 5), ("vrijdag", 6), ("zaterdag", 7), ("zondag", 1),
    ("monday", 2), ("tuesday", 3), ("wednesday", 4), ("thursday", 5), ("friday", 6), ("saturday", 7), ("sunday", 1),
    ("montag", 2), ("dienstag", 3), ("mittwoch", 4), ("donnerstag", 5), ("freitag", 6), ("samstag", 7), ("sonntag", 1),
    ("lundi", 2), ("mardi", 3), ("mercredi", 4), ("jeudi", 5), ("vendredi", 6), ("samedi", 7), ("dimanche", 1),
    ("lunes", 2), ("martes", 3), ("miércoles", 4), ("miercoles", 4), ("jueves", 5), ("viernes", 6), ("sábado", 7), ("sabado", 7), ("domingo", 1),
    ("lunedì", 2), ("lunedi", 2), ("martedì", 3), ("martedi", 3), ("mercoledì", 4), ("mercoledi", 4), ("giovedì", 5), ("giovedi", 5), ("venerdì", 6), ("venerdi", 6), ("sabato", 7), ("domenica", 1),
    ("ma", 2), ("di", 3), ("wo", 4), ("do", 5), ("vr", 6), ("za", 7), ("zo", 1),
    ("mon", 2), ("tue", 3), ("wed", 4), ("thu", 5), ("fri", 6), ("sat", 7), ("sun", 1),
    ("mo", 2), ("di", 3), ("mi", 4), ("do", 5), ("fr", 6), ("sa", 7), ("so", 1),
  ]
  static let dicht = #"gesloten|closed|geschlossen|ferm[ée]|cerrado|chiuso"#

  /// Een rij "Maandag 11:00 - 18:00 … Zondag gesloten", ook "ma t/m vr 9:00–18:00", "Mon–Fri 9am–6pm",
  /// "Montag - Donnerstag, Samstag ab 09:30 Uhr bis 19:00 Uhr" (Dallmayr) en met de tijd vóór de dagen:
  /// "9:00 a.m. to 6:00 p.m. Monday, Thursday, Saturday and Sunday … Closed Tuesday" (Louvre, 7 nov). Beide volgordes worden
  /// gelezen; de lezing die de meeste dagen dekt wint (gelijk: dag eerst). Alleen een groep die dicht bij elkaar staat telt,
  /// zodat een losse zin elders op de pagina geen week verzint.
  static func uitTekst(_ tekst: String) -> Week {
    let a = lezing(tekst, tijdEerst: false), b = lezing(tekst, tijdEerst: true)
    return b.dagen.count > a.dagen.count ? b : a
  }

  static func lezing(_ tekst: String, tijdEerst: Bool) -> Week {
    let naam = "(?:" + dagNamen.map(\.0).sorted { $0.count > $1.count }.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|") + #")\.?"#
    let reeksSep = #"\s*(?:-|–|—|t/m|tot en met|t\.m\.|to|bis|à|a|al|until|through)\s*"#
    let lijstSep = #"\s*(?:,|&|\+|und|en|and|et|y|e)\s*"#
    let groep = naam + "(?:" + reeksSep + naam + ")?" + "(?:" + lijstSep + naam + "(?:" + reeksSep + naam + ")?)*"
    let t = #"(?:ab|vanaf|van|from|von|de|dalle|desde)?\s*(\d{1,2}(?:[:.h]\d{2})?)\s*(uur|uhr|u|h|am|pm|a\.m\.|p\.m\.)?"#
    let tSep = #"\s*(?:-|–|—|tot|to|bis|à|a|al|until|till)\s*"#
    let blokRx = t + tSep + t
    let tijden = #"("# + blokRx + #"(?:\s*(?:,|en|and|und|et|y|e|/)\s*"# + blokRx + #")?|"# + dicht + #")"#
    let reeks = tijdEerst
      ? #"(?<!\p{L})"# + tijden + #"\s*:?\s*(?:on\s+|le\s+|op\s+|am\s+)?("# + groep + ")"
      : #"(?<!\p{L})("# + groep + #")\s*:?\s*"# + tijden
    let r = rx(reeks)
    let blokR = rx(blokRx)
    let naamR = rx(#"(?<!\p{L})"# + naam + "(?:" + reeksSep + naam + ")?")
    let laag = tekst.lowercased()
    func nummer(_ s: String) -> Int? { let k = s.trimmingCharacters(in: CharacterSet(charactersIn: ". ")); return dagNamen.first { $0.0 == k }?.1 }
    func stuk(_ x: String, _ m: NSTextCheckingResult, _ i: Int) -> String? { Range(m.range(at: i), in: x).map { String(x[$0]) } }
    func min(_ waarde: String?, _ achter: String?) -> Int? {
      guard let v = waarde, var x = minuten(v) else { return nil }
      if let a = achter, a.hasPrefix("p"), x < 720 { x += 720 }
      if let a = achter, a.hasPrefix("a"), x == 720 { x = 0 }
      return x
    }
    // Per treffer: de dagen en de blokken, met waar hij staat.
    var treffers: [(plek: NSRange, dagen: [Int], blokken: [Week.Blok])] = []
    for m in r.matches(in: laag, range: NSRange(laag.startIndex..., in: laag)) {
      let gi = tijdEerst ? m.numberOfRanges - 1 : 1
      guard let g = stuk(laag, m, gi), let tekstTijden = stuk(laag, m, tijdEerst ? 1 : 2) else { continue }
      var dagen: [Int] = []
      for d in naamR.matches(in: g, range: NSRange(g.startIndex..., in: g)) {
        let s = stuk(g, d, 0)!
        let namen = s.components(separatedBy: CharacterSet(charactersIn: "-–—")).flatMap { $0.components(separatedBy: " t/m ") }
          .flatMap { $0.components(separatedBy: " bis ") }.flatMap { $0.components(separatedBy: " to ") }.flatMap { $0.components(separatedBy: " tot en met ") }
          .map { $0.trimmingCharacters(in: .whitespaces) }.compactMap(nummer)
        guard let van = namen.first else { continue }
        let tot = namen.count > 1 ? namen.last! : van
        var x = van
        while true { if !dagen.contains(x) { dagen.append(x) }; if x == tot || dagen.count > 7 { break }; x = x % 7 + 1 }
      }
      var blokken: [Week.Blok] = []
      if !treft(rx("^(?:" + dicht + ")$"), tekstTijden.trimmingCharacters(in: .whitespaces)) {
        for bm in blokR.matches(in: tekstTijden, range: NSRange(tekstTijden.startIndex..., in: tekstTijden)) {
          if let o = min(stuk(tekstTijden, bm, 1), stuk(tekstTijden, bm, 2)), let c = min(stuk(tekstTijden, bm, 3), stuk(tekstTijden, bm, 4)) { blokken.append(blok(o, c)) }
        }
        if blokken.isEmpty { continue }
      }
      if !dagen.isEmpty { treffers.append((m.range, dagen, blokken)) }
    }
    // Groepen treffers die dicht bij elkaar staan (≤ 160 tekens ertussen); de groep met de meeste dagen telt.
    var groepen: [[(plek: NSRange, dagen: [Int], blokken: [Week.Blok])]] = []
    for x in treffers {
      if let laatste = groepen.last?.last, x.plek.location - (laatste.plek.location + laatste.plek.length) <= 160 { groepen[groepen.count - 1].append(x) }
      else { groepen.append([x]) }
    }
    var beste = Week()
    for g in groepen {
      var w = Week()
      // De eerste rij telt (een feestdagenlijst eronder overschrijft niets).
      for x in g { for d in x.dagen where w.dagen[d] == nil { w.dagen[d] = x.blokken } }
      if w.dagen.count > beste.dagen.count { beste = w }
    }
    return beste
  }

  static func platteTekst(_ html: String) -> String {
    var s = html.replacingOccurrences(of: #"<(script|style)[\s\S]*?</\1>"#, with: " ", options: .regularExpression)
    s = s.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
    for (a, b) in [("&nbsp;", " "), ("&amp;", "&"), ("&ndash;", "–"), ("&mdash;", "—"), ("&#8211;", "–"), ("&#39;", "'"), ("&quot;", "\"")] { s = s.replacingOccurrences(of: a, with: b) }
    return s.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }

  /// Links op een pagina die bij een vestiging horen: zelfde site, en de straat of plaats in de link of de linktekst.
  static func vestigingLinks(_ html: String, basis: URL, woorden: [String]) -> [URL] {
    let w = woorden.map { $0.lowercased().folding(options: .diacriticInsensitive, locale: nil) }.filter { $0.count >= 4 }
    guard !w.isEmpty else { return [] }
    var uit: [URL] = []
    let r = rx(#"<a\s[^>]*href=["']([^"'#]+)["'][^>]*>([\s\S]{0,300}?)</a>"#)
    for m in r.matches(in: html, range: NSRange(html.startIndex..., in: html)) {
      guard let h = Range(m.range(at: 1), in: html), let u = URL(string: String(html[h]), relativeTo: basis)?.absoluteURL,
            u.host?.replacingOccurrences(of: "www.", with: "") == basis.host?.replacingOccurrences(of: "www.", with: "") else { continue }
      let tekst = (u.absoluteString + " " + platteTekst(Range(m.range(at: 2), in: html).map { String(html[$0]) } ?? "")).lowercased()
        .folding(options: .diacriticInsensitive, locale: nil).replacingOccurrences(of: "-", with: " ")
      if w.contains(where: { tekst.contains($0) }), !uit.contains(u) { uit.append(u) }
    }
    return Array(uit.prefix(4))
  }

  // MARK: open of dicht

  enum Stand: Equatable { case open(tot: Int, dag: Int), dicht(opent: Int?, dag: Int?, vandaag: Bool), onbekend }

  /// Nu open (en tot wanneer), of dicht en wanneer weer open. In de tijdzone van de winkel.
  static func stand(_ w: Week, nu: Date, tijdzone: TimeZone) -> Stand {
    var k = Calendar(identifier: .gregorian); k.timeZone = tijdzone
    let wd = k.component(.weekday, from: nu)
    let min = k.component(.hour, from: nu) * 60 + k.component(.minute, from: nu)
    // Gisteren tot na middernacht?
    let gisteren = (wd + 5) % 7 + 1
    if let b = w.dagen[gisteren]?.first(where: { $0.dicht > 1440 && min < $0.dicht - 1440 }) { return .open(tot: b.dicht - 1440, dag: wd) }
    guard let vandaag = w.dagen[wd] else { return .onbekend }
    if let b = vandaag.first(where: { $0.open <= min && min < $0.dicht }) { return .open(tot: b.dicht % 1440 == 0 && b.dicht == 1440 ? 1440 : b.dicht % 1440, dag: wd) }
    if let b = vandaag.filter({ $0.open > min }).min(by: { $0.open < $1.open }) { return .dicht(opent: b.open, dag: wd, vandaag: true) }
    for i in 1...7 {
      let d = (wd - 1 + i) % 7 + 1
      if let b = w.dagen[d]?.min(by: { $0.open < $1.open }) { return .dicht(opent: b.open, dag: d, vandaag: false) }
    }
    return .dicht(opent: nil, dag: nil, vandaag: false)
  }

  static func klok(_ m: Int) -> String { m >= 1440 && m % 1440 == 0 ? "24:00" : String(format: "%02d:%02d", (m / 60) % 24, m % 60) }
  static func dagNaam(_ d: Int, kort: Bool = false) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale
    let namen = kort ? f.shortWeekdaySymbols! : f.weekdaySymbols!
    return namen[d - 1]
  }
  static func blokken(_ b: [Week.Blok]?) -> String {
    guard let b else { return "–" }
    if b.isEmpty { return L("gesloten", "closed", "geschlossen") }
    if b.count == 1, b[0].open == 0, b[0].dicht >= 1440 { return L("hele dag open", "open 24 hours", "24 Stunden geöffnet") }
    return b.map { klok($0.open) + "–" + klok($0.dicht) }.joined(separator: ", ")
  }

  /// "open · tot 18:00", "dicht · opent om 12:00", "dicht · opent ma 11:00".
  static func standTekst(_ s: Stand) -> String {
    switch s {
    case .open(let tot, _): return tot == 1440 ? L("Open · tot middernacht", "Open · until midnight", "Geöffnet · bis Mitternacht") : L("Open · tot \(klok(tot))", "Open · until \(klok(tot))", "Geöffnet · bis \(klok(tot))")
    case .dicht(let o?, _, true): return L("Dicht · opent om \(klok(o))", "Closed · opens at \(klok(o))", "Geschlossen · öffnet um \(klok(o))")
    case .dicht(let o?, let d?, false): return L("Dicht · opent \(dagNaam(d, kort: true)) \(klok(o))", "Closed · opens \(dagNaam(d, kort: true)) \(klok(o))", "Geschlossen · öffnet \(dagNaam(d, kort: true)) \(klok(o))")
    case .dicht: return L("Dicht", "Closed", "Geschlossen")
    case .onbekend: return L("Tijden van vandaag onbekend", "Today’s hours unknown", "Heutige Zeiten unbekannt")
    }
  }

  /// De week van maandag tot zondag (of zondag eerst waar dat zo is), met gelijke dagen achter elkaar samen niet: per dag één
  /// regel, zoals Google en Apple Kaarten, zodat vandaag vet kan.
  static func volgorde() -> [Int] {
    let eerste = Calendar.current.firstWeekday
    return (0..<7).map { (eerste - 1 + $0) % 7 + 1 }
  }

  /// Hoort de naam op een pagina van een andere site bij deze winkel? Zelfde begin, zonder lidwoorden en tekens. Zo telt
  /// Tod's in El Corte Inglés niet als El Corte Inglés (proef 7 nov), en een pagina zonder naam evenmin.
  static func naamPast(_ v: Vestiging, naam: String) -> Bool {
    func n(_ s: String) -> String {
      s.lowercased().folding(options: .diacriticInsensitive, locale: nil).split { !$0.isLetter && !$0.isNumber }
        .filter { !["the", "de", "het", "el", "la", "le", "les", "los", "der", "die", "das", "cafeteria", "restaurant", "store", "shop"].contains(String($0)) }.joined()
    }
    let hun = n(v.naam), ons = n(naam)
    guard hun.count >= 3, ons.count >= 3 else { return false }
    let kort = min(hun.count, ons.count, 8)
    return hun.prefix(kort) == ons.prefix(kort)
  }

  /// Hoort deze vestiging op de pagina bij dit adres uit Kaarten? Op straatnaam, zonder hoofdletters en accenten.
  static func past(_ v: Vestiging, straat: String?, plaats: String?) -> Bool {
    func n(_ s: String) -> String { s.lowercased().folding(options: .diacriticInsensitive, locale: nil) }
    guard let s = straat, s.count >= 3, !v.adres.isEmpty else { return false }
    // Straat zonder huisnummer ("Gelderlandplein 12-14" → "gelderlandplein"), ook als het nummer vooraan staat ("123 Main St").
    let kaal = n(v.adres).components(separatedBy: ",").first!.components(separatedBy: CharacterSet.decimalDigits).joined(separator: " ")
      .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    return n(v.adres).contains(n(s)) || (kaal.count >= 4 && n(s).contains(kaal))
  }
}

/// Een vestiging zoals Melo hem toont (App/OpeningstijdenKaart.swift): uit Kaarten van Apple, met de tijden van de eigen site.
struct OpenPlek: Codable, Equatable, Identifiable, Sendable {
  var naam: String
  /// "Gelderlandplein 12-14, Amsterdam"
  var adres: String
  /// De straat, als korte naam van de vestiging ("Gelderlandplein").
  var straat: String
  var week: Week?
  /// Waar de tijden vandaan komen ("skins.nl") en de pagina.
  var bron: String = ""
  var bronURL: URL? = nil
  var telefoon: String? = nil
  var site: URL? = nil
  var breedte: Double = 0
  var lengte: Double = 0
  /// Tijdzone van de winkel (TimeZone.identifier); open of dicht reken je daarin uit.
  var tijdzone: String = TimeZone.current.identifier
  var id: String { naam + "|" + adres }
  var zone: TimeZone { TimeZone(identifier: tijdzone) ?? .current }
  func stand(nu: Date = Date()) -> Openingstijden.Stand { week.map { Openingstijden.stand($0, nu: nu, tijdzone: zone) } ?? .onbekend }
}

extension Openingstijden {
  /// De zin boven de kaarten. Alleen wat gevonden is; zonder tijden een eerlijke zin en de weg naar Kaarten.
  static func zin(_ plekken: [OpenPlek], term: String, nu: Date = Date()) -> String {
    let met = plekken.filter { $0.week != nil }
    guard !met.isEmpty else {
      return plekken.count == 1
        ? L("Ik vond \(plekken[0].naam) in Kaarten, maar de openingstijden staan niet op hun site. Tik op de kaart: in Kaarten staan ze vaak wel.", "I found \(plekken[0].naam) in Maps, but the opening hours aren’t on their website. Tap the card: Maps often has them.", "Ich habe \(plekken[0].naam) in Karten gefunden, aber die Öffnungszeiten stehen nicht auf der Website. Tippe auf die Karte: In Karten stehen sie oft.")
        : L("Ik vond \(plekken.count) vestigingen in Kaarten, maar de openingstijden staan niet op hun site. Tik op een kaart: in Kaarten staan ze vaak wel.", "I found \(plekken.count) locations in Maps, but the opening hours aren’t on their website. Tap a card: Maps often has them.", "Ich habe \(plekken.count) Filialen in Karten gefunden, aber die Öffnungszeiten stehen nicht auf der Website. Tippe auf eine Karte: In Karten stehen sie oft.")
    }
    func wanneer(_ p: OpenPlek) -> String {
      switch p.stand(nu: nu) {
      case .open(let tot, _): return tot == 1440 ? L("vandaag open tot middernacht", "open until midnight today", "heute bis Mitternacht geöffnet") : L("vandaag open tot \(klok(tot))", "open until \(klok(tot)) today", "heute bis \(klok(tot)) geöffnet")
      case .dicht(let o?, _, true): return L("nu dicht en gaat om \(klok(o)) open", "closed now and opens at \(klok(o))", "jetzt geschlossen und öffnet um \(klok(o))")
      case .dicht(let o?, let d?, false): return L("nu dicht en gaat \(dagNaam(d)) om \(klok(o)) weer open", "closed now and opens \(dagNaam(d)) at \(klok(o))", "jetzt geschlossen und öffnet am \(dagNaam(d)) um \(klok(o))")
      case .dicht: return L("dicht", "closed", "geschlossen")
      case .onbekend: return L("vandaag niet bekend", "unknown today", "heute nicht bekannt")
      }
    }
    if met.count == 1 && plekken.count == 1 { return L("\(met[0].naam) is \(wanneer(met[0])).", "\(met[0].naam) is \(wanneer(met[0])).", "\(met[0].naam) ist \(wanneer(met[0])).") }
    // Meer vestigingen: één zin, de lijst eronder zegt de rest (zoals Google).
    let naam = met[0].naam
    let open = met.compactMap { p -> Int? in if case .open(let tot, _) = p.stand(nu: nu) { return tot }; return nil }
    let tijden = Array(Set(open)).sorted().map(klok)
    let of = tijden.count == 1 ? tijden[0] : tijden.dropLast().joined(separator: ", ") + L(" of ", " or ", " oder ") + (tijden.last ?? "")
    // Niet van elke vestiging tijden: zeg hoeveel er wel open zijn, van hoeveel (Target Brooklyn, 7 nov: "All 2" bij 4 rijen).
    if met.count < plekken.count {
      if open.isEmpty { return L("Van de \(plekken.count) vestigingen van \(naam) is er nu geen open waarvan ik de tijden vond.", "None of the \(plekken.count) \(naam) locations with known hours is open now.", "Von den \(plekken.count) Filialen von \(naam) ist keine mit bekannten Zeiten jetzt geöffnet.") }
      return L("\(open.count) van de \(plekken.count) vestigingen van \(naam) zijn nu open, tot \(of). Van de rest vond ik geen tijden.", "\(open.count) of \(plekken.count) \(naam) locations are open now, until \(of). I couldn’t find hours for the rest.", "\(open.count) von \(plekken.count) Filialen von \(naam) sind jetzt geöffnet, bis \(of). Für die anderen fand ich keine Zeiten.")
    }
    if open.isEmpty { return L("Alle \(met.count) vestigingen van \(naam) zijn nu dicht. Hieronder zie je wanneer ze weer opengaan.", "All \(met.count) \(naam) locations are closed now. Below you can see when they open again.", "Alle \(met.count) Filialen von \(naam) sind jetzt geschlossen. Unten siehst du, wann sie wieder öffnen.") }
    if open.count == met.count {
      return tijden.count == 1
        ? L("Alle \(met.count) vestigingen van \(naam) zijn vandaag open tot \(of).", "All \(met.count) \(naam) locations are open until \(of) today.", "Alle \(met.count) Filialen von \(naam) haben heute bis \(of) geöffnet.")
        : L("\(naam) is vandaag open tot \(of), per vestiging verschillend.", "\(naam) is open until \(of) today, depending on the location.", "\(naam) hat heute bis \(of) geöffnet, je nach Filiale.")
    }
    return L("\(open.count) van de \(met.count) vestigingen van \(naam) zijn nu open, tot \(of).", "\(open.count) of \(met.count) \(naam) locations are open now, until \(of).", "\(open.count) von \(met.count) Filialen von \(naam) sind jetzt geöffnet, bis \(of).")
  }
}

// MARK: OpenStreetMap

extension Openingstijden {
  /// OpenStreetMap via Nominatim: één zoekvraag met naam, straat en plaats, met extratags (daarin staat opening_hours).
  /// Grote ketens bouwen hun site met JavaScript of weren apps (Target, Walmart, Uniqlo, 7 nov); in OpenStreetMap staan hun
  /// tijden vaak wel. De Overpass-servers zaten die dag allemaal vol; Nominatim antwoordde binnen 0,3 s. Regels van
  /// Nominatim: een eigen User-Agent en hooguit één verzoek per seconde (App/OpeningstijdenZoek.swift wacht daarop).
  /// Alleen naam en adres van de winkel gaan mee, niets over jou. Vrije data (ODbL).
  static func osmVerzoek(naam: String, straat: String?, plaats: String?) -> URLRequest? {
    guard naam.count >= 2 else { return nil }
    var c = URLComponents(string: "https://nominatim.openstreetmap.org/search")!
    c.queryItems = [URLQueryItem(name: "q", value: [naam, straat, plaats].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")),
                    URLQueryItem(name: "format", value: "jsonv2"), URLQueryItem(name: "extratags", value: "1"), URLQueryItem(name: "limit", value: "3")]
    guard let u = c.url else { return nil }
    var r = URLRequest(url: u)
    r.setValue("Melo/1.1 (+https://kamelo.eu; hello@kamelo.eu)", forHTTPHeaderField: "User-Agent")
    r.timeoutInterval = 6
    return r
  }

  /// De tijden uit het antwoord: alleen een plek binnen 150 meter van wat Kaarten vond, en waarvan de naam met dezelfde
  /// woorden begint, of de eerste treffer is ("ユニクロ" voor Uniqlo Ginza wel, "Pop Dog Kanyon" voor Kanyon niet).
  static func osmLees(_ data: Data, naam: String, breedte: Double, lengte: Double) -> Week? {
    guard let lijst = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return nil }
    func n(_ s: String) -> String { s.lowercased().folding(options: .diacriticInsensitive, locale: nil).filter { $0.isLetter || $0.isNumber } }
    for (i, x) in lijst.enumerated() {
      guard let oh = (x["extratags"] as? [String: Any])?["opening_hours"] as? String,
            let la = (x["lat"] as? String).flatMap(Double.init), let lo = (x["lon"] as? String).flatMap(Double.init) else { continue }
      // Afstand in meters (plat genoeg op 150 m).
      let dy = (la - breedte) * 111_320, dx = (lo - lengte) * 111_320 * cos(breedte * .pi / 180)
      guard (dx * dx + dy * dy).squareRoot() <= 150 else { continue }
      let hun = n(x["name"] as? String ?? ""), ons = n(naam)
      guard i == 0 || (!hun.isEmpty && !ons.isEmpty && (hun.hasPrefix(ons) || ons.hasPrefix(hun))) else { continue }
      var w = Week(); leesRegel(oh, in: &w)
      if w.bruikbaar { return w }
    }
    return nil
  }
}
