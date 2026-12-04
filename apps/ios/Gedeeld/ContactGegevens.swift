import Foundation

// Wat de actiekaarten onder een antwoord tonen (5 nov bij de contactkaart: "vaker met deze dingen werken"). Een eigen
// bestand: MeloGesprek (ook in de extensies), Koppelingen en Connectors (alleen in de app) gebruiken het allemaal. Alleen feiten
// die de app zelf heeft (Contacten, Kaarten, Agenda, de connectors), nooit iets uit de tekst van het model.
// Kaarten: App/ContactKaart.swift (contact) en App/ActieKaarten.swift (route, afspraak, link).

/// Iemand uit Contacten (App/ContactKaart.swift): bellen, appen, kopiëren, en bij een adresvraag de route.
struct ContactKaartGegevens: Codable, Equatable, Sendable {
  /// Waar de vraag om ging: dat bepaalt de tweede regel en de knoppen.
  enum Doel: String, Codable, Sendable, Equatable { case nummer, adres, jarig }
  var naam: String; var telefoon: [String]; var mail: [String]
  var adres = ""
  var doel = Doel.nummer
  /// De tweede regel als die niet het nummer is: "Jarig op 12 mei".
  var regel: String? = nil

  /// Route naar het adres in Kaarten van Apple (zonder vervoer: Kaarten kiest zelf).
  var routeURL: URL? { doel == .adres ? KaartLinks.route(naarAdres: adres) : nil }
}

/// Reistijd uit Kaarten van Apple (Koppelingen.reisVast): waarheen, hoe lang, en de route met hetzelfde vervoer.
struct RouteKaartGegevens: Codable, Equatable, Sendable {
  enum Vervoer: String, Codable, Sendable { case auto, lopen, fiets, ov }
  var naam: String
  var adres: String
  var minuten: Int
  var km: String
  var vervoer: Vervoer
  var breedte: Double
  var lengte: Double
  /// Vertrekpunt als het niet "hier" is ("vanaf het Concertgebouw", Rit.swift, 9 nov). Nil: vanaf waar je bent.
  var vanBreedte: Double? = nil
  var vanLengte: Double? = nil
  /// Bij een afspraak uit Agenda (13 nov, "Hoe laat moet ik weg?"): titel, begin en wanneer je weg moet (begin − reistijd
  /// − 5 min, Koppelingen.reis). Optioneel, zodat bewaarde gesprekken van vóór 13 nov blijven laden.
  var afspraak: String? = nil
  var begin: Date? = nil
  var weg: Date? = nil

  /// Coördinaten altijd met een punt ("52.370216,4.895168"), ook als de telefoon in het Nederlands staat.
  static func punt(_ breedte: Double, _ lengte: Double) -> String {
    String(format: "%.6f,%.6f", locale: Locale(identifier: "en_US_POSIX"), breedte, lengte)
  }

  /// Google Maps (13 nov: "Maps #2 en 9292/NS in top 20"). Deze universele link opent de app als die er staat, anders
  /// de site. Alleen het doel (en een eigen vertrekpunt) gaat mee, pas als jij tikt.
  var googleURL: URL? {
    let modus: String
    switch vervoer { case .auto: modus = "driving"; case .lopen: modus = "walking"; case .fiets: modus = "bicycling"; case .ov: modus = "transit" }
    var c = URLComponents(string: "https://www.google.com/maps/dir/")!
    var q = [URLQueryItem(name: "api", value: "1")]
    if let vanBreedte, let vanLengte { q.append(URLQueryItem(name: "origin", value: Self.punt(vanBreedte, vanLengte))) }
    q += [URLQueryItem(name: "destination", value: Self.punt(breedte, lengte)), URLQueryItem(name: "travelmode", value: modus)]
    c.queryItems = q
    return c.url
  }

  /// Bij ov ook 9292 en NS. Hun reisplanners hebben geen gedocumenteerde link met een doel erin (de NS-planner leest zijn
  /// adres in de browser, 9292 heeft geen openbare vorm voor coördinaten), dus openen we de lege planner. Het adres staat
  /// op de kaart, met Kopieer adres ernaast. https://9292.nl/reisadvies stuurt door naar /reisplanner (gecontroleerd 13 nov).
  var ovPlanners: [(naam: String, url: URL)] {
    guard vervoer == .ov else { return [] }
    return [("9292", URL(string: "https://9292.nl/reisplanner")!), ("NS", URL(string: "https://www.ns.nl/reisplanner/")!)]
  }

  /// Wat de knop onder de kaart doet: een seintje op het moment van vertrek, of "je moet nu weg". Nil zonder afspraak, en
  /// ook als de afspraak al begonnen is (een bewaard gesprek van gisteren zegt dan niet meer "je moet nu weg").
  enum Vertrek: Equatable { case nu, seintje(Date) }
  static func vertrek(weg: Date?, begin: Date?, nu: Date) -> Vertrek? {
    guard let weg else { return nil }
    if let begin, begin <= nu { return nil }
    return weg <= nu ? .nu : .seintje(weg)
  }

  /// Apple Kaarten: dirflg d (auto), w (lopen), r (ov). Fietsen heeft geen dirflg; de app opent dan Kaarten met
  /// MKLaunchOptionsDirectionsModeCycling (App/ActieKaarten.swift) en dit is de terugval.
  var dirflg: String { switch vervoer { case .auto: "d"; case .lopen: "w"; case .ov: "r"; case .fiets: "b" } }
  var url: URL? {
    var c = URLComponents(string: "maps://")!
    c.queryItems = [URLQueryItem(name: "daddr", value: "\(breedte),\(lengte)"), URLQueryItem(name: "dirflg", value: dirflg)]
    if let vanBreedte, let vanLengte { c.queryItems?.insert(URLQueryItem(name: "saddr", value: "\(vanBreedte),\(vanLengte)"), at: 0) }
    return c.url
  }
}

/// Een afspraak uit Agenda (dagoverzicht, verzet, afgezegd): titel, dag en tijd, plek, en "Open in Agenda".
struct AfspraakKaartGegevens: Codable, Equatable, Sendable {
  var titel: String
  var begin: Date
  var eind: Date
  var heleDag = false
  var plek = ""
  /// Afgezegd: de titel doorgestreept; Agenda opent op die dag.
  var afgezegd = false
  /// calshow:<seconden sinds 2001>: Agenda opent op dat moment.
  var url: URL? { URL(string: "calshow:\(Int(begin.timeIntervalSinceReferenceDate))") }

  /// Hooguit vijf kaarten; meer: alleen de lijst in de tekst.
  static let hooguit = 5
  static func voor(_ a: [AfspraakKaartGegevens]) -> [AfspraakKaartGegevens] { a.count <= hooguit ? a : [] }
}

/// Iets uit een connector met een link: een bestand (OneDrive, Dropbox), een pull request of issue (GitHub), een mail (Outlook).
struct LinkKaartGegevens: Codable, Equatable, Sendable {
  enum Soort: String, Codable, Sendable { case bestand, pullRequest, issue, mail, pakket }   // pakket: App/Pakketten.swift (13 nov)
  var soort: Soort
  var titel: String
  var regel: String
  /// Alleen https; leeg = geen knop (bijvoorbeeld een mail zonder webLink).
  var link: String
  /// Herkomst.verdacht: een opdracht aan een AI in de naam of tekst. Dan de waarschuwing op de kaart en de link nooit op de
  /// zwarte hoofdknop.
  var verdacht = false
  /// Mail (8 nov): wie je antwoordt en vanaf welk adres. Leeg bij een systeemadres of een verdachte mail: dan geen knop.
  /// Optioneel, zodat bewaarde gesprekken van vóór 8 nov blijven laden.
  var antwoordAan: String? = nil
  var antwoordVan: String? = nil
  /// Onderwerp en begin van de mail, voor het antwoord dat het model op het toestel voorstelt als je op de knop tikt.
  var antwoordOver: String? = nil
  var url: URL? {
    guard let u = URL(string: link), u.scheme?.lowercased() == "https", u.host != nil else { return nil }
    return u
  }
  static let hooguit = 6
}

enum KaartLinks {
  /// Route naar een adres (tekst) in Kaarten van Apple.
  static func route(naarAdres a: String) -> URL? {
    let schoon = a.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !schoon.isEmpty else { return nil }
    var c = URLComponents(string: "maps://")!
    c.queryItems = [URLQueryItem(name: "daddr", value: schoon)]
    return c.url
  }
}
