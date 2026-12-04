// Openingstijden zoeken op het toestel (7 nov 2026: "tot hoelaat is skins open amsterdam … dat moeten wij natuurlijk
// ook gwn kunnen", "het moet wel gwn in elk land werken"). Lezen en rekenen: Gedeeld/Openingstijden.swift. Kaart:
// App/OpeningstijdenKaart.swift.
//
// Per vestiging, in deze volgorde, tot er tijden zijn:
// 1. Kaarten van Apple zoekt de naam (wereldwijd) en geeft naam, adres, telefoon, site en tijdzone. Apple geeft apps de
//    openingstijden zelf niet; die staan alleen in de app Kaarten.
// 2. De site uit Kaarten: tijden van die vestiging (schema.org of een rij dagen in de tekst).
// 3. Links op die site met de straat van de vestiging erin ("/boutiques/…-Gelderlandplein").
// 4. OpenStreetMap (Nominatim): naam en adres, met opening_hours, binnen 150 m van de plek uit Kaarten; ketens als Target,
//    Walmart en Uniqlo bouwen hun site met JavaScript of weren apps, maar staan daar wel (proef 7 nov).
// 5. DuckDuckGo vanaf het toestel: naam, straat en plaats, en dan de pagina's die het vindt.
// Alleen de zoekterm gaat naar Apple en DuckDuckGo, naam en plek naar OpenStreetMap; de site van de winkel ziet een gewoon bezoek van dit toestel. Niets via
// Kamelo, geen cookies. Alles samen hooguit ~12 seconden.
#if MELO_ZOEKEN
import Foundation
import MapKit

@MainActor enum OpeningstijdenZoek {
  static let sessie: URLSession = {
    let c = URLSessionConfiguration.ephemeral
    c.httpCookieStorage = nil; c.httpShouldSetCookies = false; c.urlCache = nil
    c.timeoutIntervalForRequest = 6; c.timeoutIntervalForResource = 8; c.waitsForConnectivity = false
    return URLSession(configuration: c.metWaarnemer())
  }()

  /// Vestigingen die bij de naam passen (hooguit 4), elk met de tijden als die te vinden zijn. Leeg: Kaarten vond niets.
  static func zoek(_ term: String, buurt: Bool = false) async -> [OpenPlek] {
    Verstuurd.noteer(.ophalen)   // Kaarten of Weer van Apple (App/Verstuurd.swift)
    let r = MKLocalSearch.Request(); r.naturalLanguageQuery = term; r.resultTypes = .pointOfInterest
    // "in de buurt": alleen rond waar je bent (iPhone van Robin, 7 nov: "Albert Heijn openingstijden in de buurt"). Anders
    // eerst rond jou, als voorkeur (zonder plaats koos Kaarten soms iets ver weg: "MoMA" werd Soesterberg).
    if let hier = await Koppelingen.hier() {
      r.region = MKCoordinateRegion(center: hier.coordinate, latitudinalMeters: buurt ? 5000 : 80_000, longitudinalMeters: buurt ? 5000 : 80_000)
      if buurt { r.regionPriority = .required }
    }
    guard let items = try? await MKLocalSearch(request: r).start().mapItems, !items.isEmpty else { return [] }
    // "skins amsterdam" geeft in Kaarten één vestiging, "skins" ze allemaal (7 nov). Dus ook de naam zonder de plaats, en
    // daarvan alleen wat in die plaats ligt.
    var alle = kies(items, term: term)
    let plaatsen = Set(items.compactMap { $0.placemark.locality?.lowercased() })
    let woorden = term.split(separator: " ").map(String.init)
    let naam = woorden.filter { !plaatsen.contains($0.lowercased()) }
    if naam.count < woorden.count, !naam.isEmpty {
      Verstuurd.noteer(.ophalen)   // Kaarten of Weer van Apple (App/Verstuurd.swift)
      let r2 = MKLocalSearch.Request(); r2.naturalLanguageQuery = naam.joined(separator: " "); r2.resultTypes = .pointOfInterest
      r2.region = r.region
      let plaats = Set(woorden.filter { plaatsen.contains($0.lowercased()) }.map { $0.lowercased() })
      for i in (try? await MKLocalSearch(request: r2).start().mapItems) ?? [] where plaats.contains(i.placemark.locality?.lowercased() ?? "") {
        if !alle.contains(where: { $0.placemark.coordinate.distance(to: i.placemark.coordinate) < 40 }) { alle.append(i) }
      }
      alle = kies(alle, term: term)
    }
    // Eerst los van MKMapItem (dat is niet Sendable), dan de vestigingen tegelijk.
    let passend = alle.prefix(4).map(Gevonden.init)
    // Hooguit vier tegelijk (async let; een TaskGroup op de main actor laat de compiler van Xcode 26.5 struikelen).
    async let a = plek(passend, 0)
    async let b = plek(passend, 1)
    async let c = plek(passend, 2)
    async let d = plek(passend, 3)
    return await [a, b, c, d].compactMap { $0 }
  }

  static func plek(_ lijst: [Gevonden], _ i: Int) async -> OpenPlek? { i < lijst.count ? await plek(lijst[i]) : nil }

  /// Items waarvan de naam een woord met de vraag deelt ("Skins Cosmetics" bij "skins amsterdam"); anders het eerste.
  static func kies(_ items: [MKMapItem], term: String) -> [MKMapItem] {
    func woorden(_ s: String) -> Set<String> { Set(s.lowercased().folding(options: .diacriticInsensitive, locale: nil).split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.count >= 3 }) }
    // De plaats telt niet mee ("amsterdam" in "skins amsterdam" past bij elk hotel in Amsterdam).
    let vraag = woorden(term).subtracting(items.flatMap { woorden([$0.placemark.locality, $0.placemark.subLocality, $0.placemark.administrativeArea].compactMap { $0 }.joined(separator: " ")) })
    let goed = items.filter { !woorden($0.name ?? "").isDisjoint(with: vraag) }
    return goed.isEmpty ? [items[0]] : goed
  }

  /// Wat we van een MKMapItem nodig hebben.
  struct Gevonden: Sendable {
    var naam: String, url: URL?, straat: String?, nummer: String?, plaats: String?, telefoon: String?, breedte: Double, lengte: Double, tijdzone: String
    init(_ i: MKMapItem) {
      let m = i.placemark
      naam = i.name ?? ""; url = i.url; straat = m.thoroughfare; nummer = m.subThoroughfare; plaats = m.locality; telefoon = i.phoneNumber
      breedte = m.coordinate.latitude; lengte = m.coordinate.longitude; tijdzone = i.timeZone?.identifier ?? TimeZone.current.identifier
    }
  }

  static func plek(_ item: Gevonden) async -> OpenPlek {
    let straat = item.straat ?? ""
    let adres = [[straat, item.nummer].compactMap { $0 }.joined(separator: " "), item.plaats ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
    var p = OpenPlek(naam: item.naam, adres: adres, straat: straat, telefoon: item.telefoon, site: item.url,
                     breedte: item.breedte, lengte: item.lengte, tijdzone: item.tijdzone)
    if let (w, u) = await tijden(item) { p.week = w; p.bronURL = u; p.bron = (u.host ?? "").replacingOccurrences(of: "www.", with: "") }
    return p
  }

  /// De tijden van deze vestiging en de pagina waar ze staan.
  static func tijden(_ item: Gevonden) async -> (Week, URL)? {
    let straat = item.straat
    let plaats = item.plaats
    // Op de site zelf, en de pagina's van die site met de straat erin.
    if let site = item.url, let html = await haal(site) {
      if let w = kies(Openingstijden.lees(html), straat: straat, plaats: plaats, specifiek: site.path.count > 1) { return (w, site) }
      for u in Openingstijden.vestigingLinks(html, basis: site, woorden: [straat].compactMap { $0 }) {
        if let h = await haal(u), let w = kies(Openingstijden.lees(h), straat: straat, plaats: plaats, specifiek: true) { return (w, u) }
      }
    }
    // OpenStreetMap (Nominatim): naam en adres, en dan de plek op dezelfde coördinaten.
    if let r = Openingstijden.osmVerzoek(naam: item.naam, straat: straat, plaats: plaats) {
      await wachtOpNominatim()
      if let (data, a) = try? await sessie.data(for: r), (a as? HTTPURLResponse)?.statusCode == 200,
         let w = Openingstijden.osmLees(data, naam: item.naam, breedte: item.breedte, lengte: item.lengte) {
        return (w, URL(string: "https://www.openstreetmap.org/#map=19/\(item.breedte)/\(item.lengte)")!)
      }
    }
    // DuckDuckGo vanaf het toestel.
    let term = [item.naam, straat, plaats].compactMap { $0 }.joined(separator: " ") + " " + L("openingstijden", "opening hours", "Öffnungszeiten")
    guard let r = try? await DuckDuckGo.zoek(term, taal: MeloRegels.taal, land: MeloRegio.code, max: 4, sessie: ZoekDienst.sessie) else { return nil }
    let merk = item.url?.host?.replacingOccurrences(of: "www.", with: "")
    for z in r.prefix(4) {
      guard let u = URL(string: z.adres), let h = await haal(u) else { continue }
      // Een pagina van de winkel zelf mag ook zonder adres; een andere site alleen als het adres klopt.
      let eigen = merk != nil && u.host?.hasSuffix(merk!) == true
      // Een andere site: de naam op de pagina moet bij de winkel horen (anders gaf El Corte Inglés de tijden van Tod's).
      let vs = Openingstijden.lees(h).filter { eigen || Openingstijden.naamPast($0, naam: item.naam) }
      if let w = kies(vs, straat: straat, plaats: plaats, specifiek: eigen) { return (w, u) }
    }
    return nil
  }

  /// De vestiging op deze pagina die bij de straat past. Eén vestiging zonder adres alleen als de pagina over deze ene gaat.
  static func kies(_ vs: [Vestiging], straat: String?, plaats: String?, specifiek: Bool) -> Week? {
    if let v = vs.first(where: { Openingstijden.past($0, straat: straat, plaats: plaats) }) { return v.week }
    if specifiek, vs.count == 1, vs[0].adres.isEmpty { return vs[0].week }
    return nil
  }

  /// Nominatim vraagt hooguit één verzoek per seconde; vier vestigingen tegelijk wachten hier op hun beurt.
  private static var volgendeNominatim = Date.distantPast
  static func wachtOpNominatim() async {
    let nu = Date()
    let beurt = max(nu, volgendeNominatim)
    volgendeNominatim = beurt.addingTimeInterval(1.1)
    if beurt > nu { try? await Task.sleep(for: .seconds(beurt.timeIntervalSince(nu))) }
  }

  static func haal(_ u: URL) async -> String? {
    guard u.scheme == "https" || u.scheme == "http" else { return nil }
    var r = URLRequest(url: u)
    r.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
    r.setValue(MeloRegels.taal + ",en;q=0.8", forHTTPHeaderField: "Accept-Language")
    guard let (data, a) = try? await sessie.data(for: r), (a as? HTTPURLResponse)?.statusCode == 200, data.count < 4_000_000 else { return nil }
    return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
  }
}

extension CLLocationCoordinate2D {
  /// Afstand in meters.
  func distance(to o: CLLocationCoordinate2D) -> Double { CLLocation(latitude: latitude, longitude: longitude).distance(from: CLLocation(latitude: o.latitude, longitude: o.longitude)) }
}
#endif
