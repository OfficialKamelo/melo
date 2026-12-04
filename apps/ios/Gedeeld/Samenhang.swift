// Dingen aan elkaar koppelen (29 nov 2026: "'de factuur', die mail en die afspraak horen bij elkaar. Dat past goed bij
// de nieuwe geheugenkaart."). Idee uit Laya (github.com/aayushch/laya, alleen het idee, geen code): entity linking.
//
// Code, geen model. Uit elk ding (mail, afspraak, bestand, feit) haalt Melo kenmerken:
// - nummer: factuur-, order-, klant- of dossiernummer ("F-2026-0042", "factuurnummer 88123");
// - bedrag: "€ 89,50", "89,50 euro", "EUR 89.50" (in centen);
// - bedrijf: het domein van de afzender of genodigde ("noreply@mail.vattenfall.nl" → vattenfall), niet bij gmail, outlook enz.;
//   en daarna ook die naam als woord in een ander ding ("Monteur Vattenfall" in je agenda);
// - persoon: het mailadres van een mens (afzender of genodigde).
// Twee dingen horen bij elkaar als:
// - sterk: zelfde nummer; of zelfde bedrijf én zelfde bedrag;
// - middel: zelfde bedrijf binnen 21 dagen; of zelfde persoon binnen 7 dagen bij een mail en een afspraak.
// Alleen een bedrag, of alleen een bedrijf ver uit elkaar, is geen verband (€ 10 komt overal voor).
// Nooit bewaard: IBAN, kaartnummers, wachtwoorden en de hele tekst van een mail. Wel: titel, soort, datum, kenmerken.
// De verbanden gaan naar de geheugenkaart (canvas v167: knopen, groepen, "Hangt samen met") en naar AllesZoeken (een
// treffer neemt zijn sterke verbanden mee). Alleen Foundation. Zelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-laya.sh.
import Foundation

enum DingSoort: String, Codable, Sendable, CaseIterable { case mail, factuur, afspraak, bestand, feit }

struct Kenmerk: Hashable, Codable, Sendable {
  enum Soort: String, Codable, Sendable { case nummer, bedrag, bedrijf, persoon }
  var soort: Soort
  var waarde: String
}

/// Wat Melo van een ding onthoudt voor de kaart: geen hele tekst.
struct Ding: Codable, Equatable, Identifiable, Sendable {
  var id: String          // zelfde sleutel als in AllesZoeken (bron:id)
  var soort: DingSoort
  var titel: String
  var datum: Date?
  var kenmerken: Set<Kenmerk>
}

struct Verband: Codable, Equatable, Hashable, Sendable {
  enum Sterkte: Int, Codable, Sendable, Comparable {
    case middel = 1, sterk = 2
    static func < (a: Sterkte, b: Sterkte) -> Bool { a.rawValue < b.rawValue }
  }
  var a: String
  var b: String
  var sterkte: Sterkte
  /// Waarom, kort, voor "Hangt samen met": "Zelfde factuurnummer 2026-0042".
  var reden: String
}

enum Samenhang {
  // MARK: kenmerken

  static let ibanRe = try! NSRegularExpression(pattern: "\\b[A-Z]{2}\\d{2}(?:\\s?[A-Z0-9]{4}){2,7}(?:\\s?[A-Z0-9]{1,3})?\\b", options: [.caseInsensitive])
  /// 13-19 cijfers, eventueel met spaties of streepjes per 4: een betaalkaart. Wordt eruit gehaald, nooit een kenmerk.
  static let kaartRe = try! NSRegularExpression(pattern: "\\b(?:\\d[ -]?){12,18}\\d\\b")
  static let nummerNaWoordRe = try! NSRegularExpression(pattern:
    "(?<!\\p{L})(?:factuur|factuurnummer|factuurnr|nota|invoice|rechnung|rechnungsnummer|order|ordernummer|bestelling|bestelnummer|bestellnummer|klantnummer|kundennummer|customer|referentie|reference|kenmerk|dossier|dossiernummer|ticket|zaaknummer|polis|polisnummer|contract|contractnummer)\\s*(?:nr\\.?|nummer|no\\.?|number|nummer:|#)?\\s*[:.#]?\\s*(?:(?:is|was|ist|lautet|=)\\s+)?((?=[A-Z\\-/.]*\\d)[A-Z0-9][A-Z0-9\\-/.]{2,24}[A-Z0-9])",
    options: [.caseInsensitive])
  /// Een los nummer met letters en cijfers ("F-2026-0042", "INV-88123", "NL-4471-X"): minstens 4 cijfers en een letter of streep.
  static let losNummerRe = try! NSRegularExpression(pattern: "(?<![\\p{L}\\d])[A-Z]{1,5}[-/]?\\d{2,}(?:[-/]\\d+)*(?![\\p{L}\\d])")
  /// Een bedrag: "1.250,00" (met punten per duizend) of "89,50" / "89.50" / "89".
  static let getal = "\\d{1,3}(?:\\.\\d{3})+(?:,\\d{1,2})?|\\d+(?:[.,]\\d{1,2})?(?!\\d)"
  static let bedragRe = try! NSRegularExpression(pattern:
    "(?:€|eur\\b|euro\\b)\\s?(\(getal))|(\(getal))\\s?(?:€|eur\\b|euro\\b)", options: [.caseInsensitive])
  static let adresRe = try! NSRegularExpression(pattern: "[A-Z0-9._%+-]+@([A-Z0-9-]+\\.)+[A-Z]{2,}", options: [.caseInsensitive])
  static let factuurRe = try! NSRegularExpression(pattern:
    "(?<!\\p{L})(factuur|facturen|nota|invoice|rechnung|betaalverzoek|aanmaning|herinnering betaling|payment due|zahlungserinnerung)",
    options: [.caseInsensitive])

  /// Mailadressen van een maildienst voor iedereen: daar zit geen bedrijf achter.
  static let vrijeDomeinen: Set<String> = ["gmail", "googlemail", "outlook", "hotmail", "live", "msn", "icloud", "me", "mac", "yahoo",
    "kpnmail", "kpnplanet", "ziggo", "xs4all", "planet", "home", "hetnet", "chello", "zeelandnet", "telfort", "online", "proton",
    "protonmail", "pm", "gmx", "web", "t-online", "aol", "mail", "fastmail", "hey", "tutanota", "tuta", "posteo", "telenet", "skynet"]
  /// Delen van een domein die niets zeggen ("mail.vattenfall.nl", "noreply.bol.com", "e.ing.nl").
  static let ruisDelen: Set<String> = ["mail", "email", "e", "em", "news", "nieuws", "info", "noreply", "no-reply", "service", "mailing",
    "bounce", "post", "www", "notifications", "notify", "accounts", "account", "billing", "facturen", "factuur", "klantenservice", "my", "mijn"]
  /// Maildiensten die ook een bedrijf met eigen facturen zijn.
  static let providerBedrijven: Set<String> = ["ziggo", "xs4all", "telfort", "zeelandnet", "telenet", "skynet"]
  /// Het deel voor de @ van een bedrijfsadres.
  static let serviceLokaal = ["klantenservice", "service", "info", "factuur", "facturen", "billing", "support", "klant", "contact", "nieuwsbrief", "news"]
  /// Tweede niveau dat bij het land hoort: "bbc.co.uk" → bbc.
  static let landDelen: Set<String> = ["co", "com", "org", "net", "gov", "ac"]

  static func uitgeknipt(_ t: String) -> String {
    var s = t
    for re in [ibanRe, kaartRe] {
      s = re.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: " ")
    }
    return s
  }

  /// Het bedrijf achter een mailadres, of nil (vrije maildienst, of geen adres).
  static func bedrijf(_ adres: String) -> String? {
    guard let at = adres.lastIndex(of: "@") else { return nil }
    let domein = adres[adres.index(after: at)...].lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "> \t"))
    var delen = domein.split(separator: ".").map(String.init)
    guard delen.count >= 2 else { return nil }
    delen.removeLast()                                       // nl, com, de
    if delen.count >= 2, let l = delen.last, landDelen.contains(l) { delen.removeLast() }
    guard let kern = delen.last, kern.count >= 2, !ruisDelen.contains(kern) else { return nil }
    if vrijeDomeinen.contains(kern) {
      // Ziggo, KPN, Telenet: zowel een maildienst voor klanten als een bedrijf. Een service-adres ("klantenservice@ziggo.nl",
      // "noreply@ziggo.nl") is het bedrijf; "jan@ziggo.nl" is een mens.
      let lokaal = adres[..<at].lowercased()
      guard providerBedrijven.contains(kern), isAutomatisch(adres) || serviceLokaal.contains(where: { lokaal.hasPrefix($0) }) else { return nil }
    }
    return kern
  }

  static func normaalNummer(_ s: String) -> String {
    s.uppercased().filter { $0.isLetter || $0.isNumber }
  }

  /// "89,50" → 8950; "1.250" → 125000; "1.250,00" → 125000; "89.50" → 8950.
  static func centen(_ s: String) -> Int? {
    var t = s.replacingOccurrences(of: "euro", with: "", options: .caseInsensitive)
      .replacingOccurrences(of: "eur", with: "", options: .caseInsensitive)
      .replacingOccurrences(of: "€", with: "")
      .filter { !$0.isWhitespace }
    if t.contains(",") {
      t = t.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
    } else if let p = t.lastIndex(of: "."), t.distance(from: p, to: t.endIndex) == 4 {
      t = t.replacingOccurrences(of: ".", with: "")             // "1.250" is duizend tweehonderdvijftig
    }
    guard t.first?.isNumber == true, let d = Double(t), d >= 1, d < 10_000_000 else { return nil }   // onder € 1 zegt niets
    return Int((d * 100).rounded())
  }

  /// Alle kenmerken van een ding. `adressen`: afzender en genodigden (de app geeft ze los mee; ze staan vaak niet in de tekst).
  static func kenmerken(titel: String, tekst: String, adressen: [String] = []) -> Set<Kenmerk> {
    let t = uitgeknipt(titel + "\n" + String(tekst.prefix(4_000)))
    let ns = t as NSString
    let heel = NSRange(location: 0, length: ns.length)
    var uit = Set<Kenmerk>()
    for m in nummerNaWoordRe.matches(in: t, range: heel) {
      let n = normaalNummer(ns.substring(with: m.range(at: 1)))
      if n.filter(\.isNumber).count >= 3 { uit.insert(Kenmerk(soort: .nummer, waarde: n)) }
    }
    for m in losNummerRe.matches(in: t, range: heel) {
      let ruw = ns.substring(with: m.range)
      let n = normaalNummer(ruw)
      // Minstens 4 cijfers; geen postcode-achtig "AB12" en geen jaartal met letters ervoor ("Q2026" telt wel).
      if n.filter(\.isNumber).count >= 4 { uit.insert(Kenmerk(soort: .nummer, waarde: n)) }
    }
    for m in bedragRe.matches(in: t, range: heel) {
      let r = m.range(at: 1).location != NSNotFound ? m.range(at: 1) : m.range(at: 2)
      guard r.location != NSNotFound, let c = centen(ns.substring(with: r)) else { continue }   // onder € 1 zegt niets
      uit.insert(Kenmerk(soort: .bedrag, waarde: String(c)))
    }
    var alleAdressen = adressen
    for m in adresRe.matches(in: t, range: heel) { alleAdressen.append(ns.substring(with: m.range)) }
    for a in alleAdressen {
      guard let r = adresRe.firstMatch(in: a, range: NSRange(a.startIndex..., in: a)) else { continue }
      let adres = (a as NSString).substring(with: r.range).lowercased()
      guard !eigenAdressen.contains(adres) else { continue }      // je eigen adres staat in elke afspraak: geen verband
      if let b = bedrijf(adres) { uit.insert(Kenmerk(soort: .bedrijf, waarde: b)) }
      else if !isAutomatisch(adres) { uit.insert(Kenmerk(soort: .persoon, waarde: adres)) }
    }
    return uit
  }

  /// Je eigen mailadressen (kleine letters), gezet door de app uit je gekoppelde mailboxen.
  nonisolated(unsafe) static var eigenAdressen: Set<String> = []

  static func isAutomatisch(_ adres: String) -> Bool {
    let lokaal = adres.split(separator: "@").first.map { $0.lowercased() } ?? ""
    return ["noreply", "no-reply", "donotreply", "do-not-reply", "mailer-daemon", "postmaster", "notifications", "notification"].contains { lokaal.hasPrefix($0) }
  }

  /// Een mail of bestand dat een factuur is: het woord én een bedrag.
  static func isFactuur(titel: String, tekst: String, kenmerken: Set<Kenmerk>) -> Bool {
    let t = titel + "\n" + String(tekst.prefix(2_000))
    return factuurRe.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil && kenmerken.contains { $0.soort == .bedrag }
  }

  /// Maakt een ding van een mail, afspraak, bestand of feit. Een mail of bestand met "factuur" en een bedrag wordt een factuur.
  static func ding(id: String, soort: DingSoort, titel: String, tekst: String, datum: Date?, adressen: [String] = []) -> Ding {
    let k = kenmerken(titel: titel, tekst: tekst, adressen: adressen)
    var s = soort
    if (soort == .mail || soort == .bestand), isFactuur(titel: titel, tekst: tekst, kenmerken: k) { s = .factuur }
    return Ding(id: id, soort: s, titel: String(titel.prefix(120)), datum: datum, kenmerken: k)
  }

  // MARK: verbanden

  static let bedrijfDagen: Double = 21, persoonDagen: Double = 7

  /// Bedrijven die in een ander ding als woord voorkomen ("Monteur Vattenfall"): die krijgen het bedrijfskenmerk erbij.
  /// `bekend`: bedrijven die uit een mailadres kwamen (alleen die; anders wordt elk woord een bedrijf).
  static func metBedrijfsnamen(_ d: Ding, bekend: Set<String>) -> Ding {
    var d = d
    let woorden = Set(AllesZoeken.plat(d.titel).split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init))
    for b in bekend where b.count >= 3 && woorden.contains(b) { d.kenmerken.insert(Kenmerk(soort: .bedrijf, waarde: b)) }
    return d
  }

  static func dagen(_ a: Date?, _ b: Date?) -> Double? {
    guard let a, let b else { return nil }
    return abs(a.timeIntervalSince(b)) / 86_400
  }

  /// Het verband tussen twee dingen, of nil.
  static func verband(_ x: Ding, _ y: Ding) -> Verband? {
    guard x.id != y.id else { return nil }
    let nx = Set(x.kenmerken.filter { $0.soort == .nummer }.map(\.waarde))
    let ny = Set(y.kenmerken.filter { $0.soort == .nummer }.map(\.waarde))
    if let n = nx.intersection(ny).sorted().first {
      return Verband(a: x.id, b: y.id, sterkte: .sterk, reden: L("Zelfde nummer \(n)", "Same number \(n)", "Gleiche Nummer \(n)"))
    }
    let bx = Set(x.kenmerken.filter { $0.soort == .bedrijf }.map(\.waarde))
    let by = Set(y.kenmerken.filter { $0.soort == .bedrijf }.map(\.waarde))
    if let b = bx.intersection(by).sorted().first {
      let naam = b.prefix(1).uppercased() + b.dropFirst()
      let gx = Set(x.kenmerken.filter { $0.soort == .bedrag }.map(\.waarde))
      let gy = Set(y.kenmerken.filter { $0.soort == .bedrag }.map(\.waarde))
      if let g = gx.intersection(gy).first, let c = Int(g) {
        let bedrag = String(format: "€ %ld,%02ld", c / 100, c % 100)
        return Verband(a: x.id, b: y.id, sterkte: .sterk,
                       reden: L("\(naam), zelfde bedrag \(bedrag)", "\(naam), same amount \(bedrag)", "\(naam), gleicher Betrag \(bedrag)"))
      }
      if let d = dagen(x.datum, y.datum), d <= bedrijfDagen {
        return Verband(a: x.id, b: y.id, sterkte: .middel, reden: naam)
      }
    }
    let px = Set(x.kenmerken.filter { $0.soort == .persoon }.map(\.waarde))
    let py = Set(y.kenmerken.filter { $0.soort == .persoon }.map(\.waarde))
    if let p = px.intersection(py).sorted().first, x.soort != y.soort, x.soort == .afspraak || y.soort == .afspraak,
       let d = dagen(x.datum, y.datum), d <= persoonDagen {
      return Verband(a: x.id, b: y.id, sterkte: .middel, reden: L("Zelfde persoon (\(p))", "Same person (\(p))", "Gleiche Person (\(p))"))
    }
    return nil
  }

  /// Alle verbanden tussen de dingen. Eerst krijgen dingen de bekende bedrijfsnamen uit hun titel erbij. Per paar één verband.
  /// Kwadratisch, maar de kaart houdt hooguit `SamenhangOpslag.maximum` dingen en alleen paren die een kenmerk delen worden
  /// vergeleken.
  static func verbanden(_ dingen: [Ding]) -> (dingen: [Ding], verbanden: [Verband]) {
    let bekend = Set(dingen.flatMap { $0.kenmerken.filter { $0.soort == .bedrijf }.map(\.waarde) })
    let ds = dingen.map { metBedrijfsnamen($0, bekend: bekend) }
    var perKenmerk: [Kenmerk: [Int]] = [:]
    for (i, d) in ds.enumerated() {
      for k in d.kenmerken where k.soort != .bedrag { perKenmerk[k, default: []].append(i) }
    }
    var paren = Set<[Int]>()
    for (_, l) in perKenmerk where l.count >= 2 && l.count <= 200 {
      for i in l.indices { for j in l.indices where j > i { paren.insert([l[i], l[j]]) } }
    }
    var uit: [Verband] = []
    for p in paren.sorted(by: { $0[0] != $1[0] ? $0[0] < $1[0] : $0[1] < $1[1] }) {
      if let v = verband(ds[p[0]], ds[p[1]]) { uit.append(v) }
    }
    return (ds, uit)
  }

  /// "Hangt samen met": de verwante dingen van één ding, sterk eerst, dan de nieuwste.
  static func verwant(_ id: String, dingen: [Ding], verbanden: [Verband]) -> [(ding: Ding, verband: Verband)] {
    let perId = Dictionary(dingen.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    let l: [(ding: Ding, verband: Verband)] = verbanden.compactMap { v in
      if v.a == id, let d = perId[v.b] { return (ding: d, verband: v) }
      if v.b == id, let d = perId[v.a] { return (ding: d, verband: v) }
      return nil
    }
    return l.sorted { x, y in
      if x.verband.sterkte != y.verband.sterkte { return x.verband.sterkte > y.verband.sterkte }
      return (x.ding.datum ?? .distantPast) > (y.ding.datum ?? .distantPast)
    }
  }

  // MARK: zoeken

  /// Treffers aanvullen met hun sterke verbanden ("de factuur van Vattenfall" → ook de afspraak met de monteur).
  /// Een verband komt direct onder zijn treffer, met een iets lagere score, en alleen als het er nog niet in zat.
  static func metVerbanden(_ treffers: [AllesTreffer], dingen: [Ding], verbanden: [Verband], stukVoor: (Ding) -> ZoekStuk?,
                           max: Int = AllesZoeken.maxTreffers + 3) -> [AllesTreffer] {
    var uit: [AllesTreffer] = []
    var gezien = Set(treffers.map(\.stuk.sleutel))
    for t in treffers {
      uit.append(t)
      for (d, v) in verwant(t.stuk.sleutel, dingen: dingen, verbanden: verbanden) where v.sterkte == .sterk {
        guard uit.count < max, !gezien.contains(d.id), let s = stukVoor(d) else { continue }
        gezien.insert(d.id)
        uit.append(AllesTreffer(stuk: s, score: t.score * 0.9, waarom: [.verband]))
      }
    }
    return Array(uit.prefix(max))
  }

  // MARK: de geheugenkaart

  /// De vijf groepen van de geheugenkaart (canvas v167).
  enum Groep: String, Codable, Sendable, CaseIterable { case werk, gezin, planning, zoWilJeHet, thuis }

  struct Knoop: Codable, Equatable, Identifiable, Sendable {
    enum Soort: String, Codable, Sendable { case ding, bedrijf, persoon }
    var id: String
    var label: String
    var soort: Soort
    var dingSoort: DingSoort?
    var groep: Groep?
    /// Hoe groot de knoop op de kaart is: het aantal lijnen (minstens 1).
    var gewicht: Int
  }
  struct Lijn: Codable, Equatable, Sendable { var a: String; var b: String; var sterk: Bool; var reden: String }
  struct Kaart: Codable, Equatable, Sendable { var knopen: [Knoop]; var lijnen: [Lijn] }

  /// In welke groep een ding hoort. `werkDomeinen`: de bedrijven van je eigen werkadressen (dan hoort hun mail bij Werk).
  static func groep(_ d: Ding, werkDomeinen: Set<String>) -> Groep? {
    if d.kenmerken.contains(where: { $0.soort == .bedrijf && werkDomeinen.contains($0.waarde) }) { return .werk }
    switch d.soort {
    case .afspraak: return .planning
    case .factuur: return .thuis
    case .mail, .bestand, .feit: return nil   // de kaart kiest zelf (of Over jou weet het: Gezin, Zo wil je het)
    }
  }

  /// De kaart: een knoop per ding, een knoop per bedrijf dat in 2+ dingen voorkomt, en de lijnen. Geen persoonsknopen voor
  /// losse adressen (de kaart laat mensen uit Over jou zien, niet elk mailadres).
  static func kaart(_ dingen: [Ding], werkDomeinen: Set<String> = []) -> Kaart {
    let (ds, vs) = verbanden(dingen)
    var tel: [String: Int] = [:]
    for d in ds { for k in d.kenmerken where k.soort == .bedrijf { tel[k.waarde, default: 0] += 1 } }
    let bedrijven = tel.filter { $0.value >= 2 }.keys.sorted()
    var lijnen = vs.map { Lijn(a: $0.a, b: $0.b, sterk: $0.sterkte == .sterk, reden: $0.reden) }
    for d in ds {
      for k in d.kenmerken where k.soort == .bedrijf && bedrijven.contains(k.waarde) {
        lijnen.append(Lijn(a: d.id, b: "bedrijf:" + k.waarde, sterk: false, reden: ""))
      }
    }
    var graad: [String: Int] = [:]
    for l in lijnen { graad[l.a, default: 0] += 1; graad[l.b, default: 0] += 1 }
    var knopen = ds.map { d in
      Knoop(id: d.id, label: d.titel, soort: .ding, dingSoort: d.soort, groep: groep(d, werkDomeinen: werkDomeinen), gewicht: max(1, graad[d.id] ?? 0))
    }
    for b in bedrijven {
      let id = "bedrijf:" + b
      knopen.append(Knoop(id: id, label: b.prefix(1).uppercased() + b.dropFirst(), soort: .bedrijf, dingSoort: nil,
                          groep: werkDomeinen.contains(b) ? .werk : .thuis, gewicht: max(1, graad[id] ?? 0)))
    }
    return Kaart(knopen: knopen, lijnen: lijnen)
  }
}

/// De dingen op dit toestel, voor de kaart en het zoeken. Alleen titel, soort, datum en kenmerken; geen hele tekst.
@MainActor final class SamenhangOpslag: ObservableObject {
  static let gedeeld = SamenhangOpslag()
  static let maximum = 2_000
  @Published private(set) var dingen: [Ding] = []
  @Published private(set) var verbanden: [Verband] = []

  /// In een toets of droogloop: niets op schijf.
  nonisolated(unsafe) static var alleenInGeheugen = ProcessInfo.processInfo.environment["MELO_TOETS"] != nil
    || ProcessInfo.processInfo.arguments.contains(where: { ["-droog", "-toets1000", "-connectorNep", "-taakNep", "-opruimen"].contains($0) })
    || ProcessInfo.processInfo.environment["MELO_ZONDER_VENSTER"] != nil
    || NSClassFromString("XCTestCase") != nil

  private static var bestand: URL {
    let map = URL.applicationSupportDirectory
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    return map.appending(path: "melo-samenhang.json")
  }

  init(laden: Bool = true) {
    guard laden, !Self.alleenInGeheugen, let d = try? Data(contentsOf: Self.bestand),
          let l = try? JSONDecoder().decode([Ding].self, from: d) else { return }
    dingen = l
    herbereken()
  }

  /// Nieuwe of bijgewerkte dingen (zelfde id = vervangen). De oudste vallen eraf boven het maximum.
  func voegToe(_ nieuw: [Ding]) {
    guard !nieuw.isEmpty else { return }
    let ids = Set(nieuw.map(\.id))
    dingen.removeAll { ids.contains($0.id) }
    dingen.append(contentsOf: nieuw)
    if dingen.count > Self.maximum {
      dingen.sort { ($0.datum ?? .distantPast) < ($1.datum ?? .distantPast) }
      dingen.removeFirst(dingen.count - Self.maximum)
    }
    herbereken()
    bewaar()
  }

  /// "Vergeet dit" op de kaart (met Zet terug: de app houdt het ding even vast en roept voegToe opnieuw).
  @discardableResult func vergeet(_ id: String) -> Ding? {
    guard let i = dingen.firstIndex(where: { $0.id == id }) else { return nil }
    let d = dingen.remove(at: i)
    herbereken()
    bewaar()
    return d
  }

  func wisAlles() {
    dingen = []; verbanden = []
    if Droog.aan { return }   // proef: alleen in het geheugen
    try? FileManager.default.removeItem(at: Self.bestand)
  }

  func verwant(_ id: String) -> [(ding: Ding, verband: Verband)] { Samenhang.verwant(id, dingen: dingen, verbanden: verbanden) }
  func kaart(werkDomeinen: Set<String> = []) -> Samenhang.Kaart { Samenhang.kaart(dingen, werkDomeinen: werkDomeinen) }

  private func herbereken() {
    let r = Samenhang.verbanden(dingen)
    verbanden = r.verbanden
  }

  private func bewaar() {
    guard !Self.alleenInGeheugen, !Droog.aan, let d = try? JSONEncoder().encode(dingen) else { return }
    #if os(iOS)
    try? d.write(to: Self.bestand, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    #else
    try? d.write(to: Self.bestand, options: .atomic)   // op de Mac geeft bestandsbeveiliging fout 513 buiten de container (16 nov)
    #endif
  }
}
