// Van A naar B op een tijd (9 nov: "iemand zegt gwn: moet vanaf concertgebouw naar centraal om 9:00", "dat moet werken",
// "geen thuis station of werk station"). De app vindt beide plekken in Kaarten van Apple en rekent met MKDirections uit hoe
// laat je weg moet om er op tijd te zijn (of hoe laat je er bent als je om die tijd vertrekt). Zonder vervoer erbij: ov.
// Alles via Kaarten van Apple, niets via Kamelo. De treinvraag met NS ("trein van Utrecht naar Amsterdam") gaat vóór.
import Foundation
import MapKit

enum Rit {
  /// Zelfde namen als RouteKaartGegevens.Vervoer op de iPhone; dit bestand staat ook in melo-mac (zonder routekaart).
  enum Vervoer: String, Equatable, Sendable { case auto, lopen, fiets, ov }
  struct Vraag: Equatable {
    var van: String, naar: String
    var uur: Int?, minuut: Int?
    var morgen: Bool, dagen: Int
    var aankomst: Bool          // "om 9:00 bij Centraal" (standaard) of "vertrek om 9:00"
    var vervoer: Vervoer
  }

  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  /// "vanaf het Concertgebouw naar Centraal", "from X to Y", "von X nach Y". Het tweede stuk stopt voor de tijd of een woord.
  private static let vanNaar = rx(#"(?<!\p{L})(?:van|vanaf|vanuit|from|von)\s+(.+?)\s+(?:naar|to|nach|zum|zur)\s+(.+?)(?=\s+(?:om|rond|voor|vóór|uiterlijk|at|by|um|bis|morgen|vandaag|vanavond|vanmiddag|tomorrow|today|heute|met|by|mit|en|and|und|half|kwart|overmorgen|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|monday|tuesday|wednesday|thursday|friday|saturday|sunday|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag)(?!\p{L})|\s*[?.!,]|\s*$)"#)
  /// Iets dat op reizen wijst; zonder dit en zonder tijd is "van X naar Y" iets anders (vertalen, verhuizen, omrekenen).
  private static let reiswoord = rx(#"(?<!\p{L})(moet|moeten|ga|gaan|kom|komen|reis|reizen|route|rijden|fietsen|lopen|ov|tram|bus|metro|trein|vertrek|vertrekken|weg|onderweg|need to|have to|get|go|going|travel|route|drive|ride|walk|leave|muss|fahren|komme|gehe|reise)(?!\p{L})"#)
  /// Geen rit: vertalen, omrekenen, verhuizen van spullen, een periode ("van maandag naar dinsdag").
  private static let geenRit = rx(#"(?<!\p{L})(vertaal|vertaling|translate|übersetz|engels|english|nederlands|dutch|duits|german|frans|french|spaans|spanish|celsius|fahrenheit|euro|dollar|pond|kilo|km/u|mph|graden|degrees|procent|percent|bestand|file|map|folder|tabblad|tab|account|abonnement|subscription|maandag naar|week naar|verplaats (?:de|het|mijn) (?:afspraak|vergadering))(?!\p{L})"#)
  private static let vertrekWoord = rx(#"(?<!\p{L})(vertrek|vertrekken|weg om|ga om|leave at|leaving at|depart|departing|losfahren|abfahrt|los um)(?!\p{L})"#)
  private static let tijdRx = rx(#"(?<!\p{L})(?:om|rond|voor|vóór|uiterlijk|at|by|um|bis)\s+(\d{1,2})(?:[:.](\d{2}))?(?:\s*(?:uur|u|h))?(?!\d)"#)

  static func herken(_ t: String) -> Vraag? {
    let r = NSRange(t.startIndex..., in: t)
    guard t.count < 160, let m = vanNaar.firstMatch(in: t, range: r),
          let a = Range(m.range(at: 1), in: t), let b = Range(m.range(at: 2), in: t),
          geenRit.firstMatch(in: t, range: r) == nil else { return nil }
    var (uur, minuut): (Int?, Int?) = (nil, nil)
    if let tm = tijdRx.firstMatch(in: t, range: r), let u = Range(tm.range(at: 1), in: t) {
      uur = Int(t[u]); minuut = Range(tm.range(at: 2), in: t).flatMap { Int(t[$0]) } ?? 0
    }
    // "om half 9", "kwart over 8", "kwart voor 9" (half 9 = 8:30). Gaat vóór "om 9", want "om half 9" bevat geen "om 9".
    let l = t.lowercased()
    func getal(_ p: String) -> Int? {
      guard let m = rx(p).firstMatch(in: l, range: NSRange(l.startIndex..., in: l)), let r = Range(m.range(at: 1), in: l) else { return nil }
      return Int(l[r])
    }
    if let h = getal(#"(?<!\p{L})(?:om|rond|voor|vóór|uiterlijk)\s+half\s+(\d{1,2})(?!\d)"#) { uur = h - 1; minuut = 30 }
    else if let h = getal(#"(?<!\p{L})kwart\s+over\s+(\d{1,2})(?!\d)"#) { uur = h; minuut = 15 }
    else if let h = getal(#"(?<!\p{L})kwart\s+voor\s+(\d{1,2})(?!\d)"#) { uur = h - 1; minuut = 45 }
    if let h = uur, h < 12, l.range(of: #"('s avonds|s avonds|'s middags|vanavond|vanmiddag|\bpm\b|abends|nachmittags)"#, options: .regularExpression) != nil { uur = h + 12 }
    if let u = uur, !(0...23).contains(u) { uur = nil; minuut = nil }
    guard uur != nil || reiswoord.firstMatch(in: t, range: r) != nil else { return nil }
    func schoon(_ x: Substring) -> String {
      String(x).replacingOccurrences(of: #"\s+(?i:op de fiets|met de fiets|met de auto|met het ov|met de tram|met de bus|met de metro|met de trein|lopend|te voet|on foot|by bike|by car|by bus|by tram|by train|mit dem rad|mit dem auto|zu fuß)$"#, with: "", options: .regularExpression)
        .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        .replacingOccurrences(of: #"^(?i:het|de|the|der|die|das|station)\s+"#, with: "", options: .regularExpression)
    }
    let van = schoon(t[a]), naar = schoon(t[b])
    guard van.count >= 2, naar.count >= 2, van.lowercased() != naar.lowercased() else { return nil }
    let k = t.lowercased()
    // Het vervoer uit de hele zin ("naar de Uithof op de fiets"); niets gezegd: in de stad met het ov (Kaarten kiest dan tram,
    // metro, bus of trein en het lopen ertussen).
    func heeft(_ p: String) -> Bool { rx(p).firstMatch(in: k, range: NSRange(k.startIndex..., in: k)) != nil }
    let vervoer: Vervoer =
      heeft(#"(?<!\p{L})(fiets\w*|op de fiets|ov-fiets|bike|biking|cycle|cycling|fahrrad|mit dem rad|radfahren)(?!\p{L})"#) ? .fiets
      : heeft(#"(?<!\p{L})(lopen|lopend|loop|te voet|wandel\w*|walk|walking|on foot|zu fuß|laufen|gehen)(?!\p{L})"#) ? .lopen
      : heeft(#"(?<!\p{L})(auto|rijden|car|drive|driving|mit dem auto)(?!\p{L})"#) ? .auto : .ov
    let morgen = rx(#"(?<!\p{L})(morgen|tomorrow)(?!\p{L})"#).firstMatch(in: k, range: NSRange(k.startIndex..., in: k)) != nil && !k.contains("overmorgen")
    return Vraag(van: van, naar: naar, uur: uur, minuut: minuut, morgen: morgen, dagen: dagen(l),
                 aankomst: vertrekWoord.firstMatch(in: t, range: r) == nil, vervoer: vervoer)
  }

  /// Hoeveel dagen vooruit: "overmorgen" 2, een weekdag de eerstvolgende (vandaag telt niet), anders 0.
  static func dagen(_ l: String, nu: Date = Date(), kal: Calendar = .current) -> Int {
    if l.range(of: #"(?<!\p{L})(overmorgen|day after tomorrow|übermorgen)(?!\p{L})"#, options: .regularExpression) != nil { return 2 }
    let namen = [["zondag", "sunday", "sonntag"], ["maandag", "monday", "montag"], ["dinsdag", "tuesday", "dienstag"], ["woensdag", "wednesday", "mittwoch"],
                 ["donderdag", "thursday", "donnerstag"], ["vrijdag", "friday", "freitag"], ["zaterdag", "saturday", "samstag"]]
    for (i, n) in namen.enumerated() where n.contains(where: { l.range(of: "(?<!\\p{L})\($0)(?!\\p{L})", options: .regularExpression) != nil }) {
      let vandaag = kal.component(.weekday, from: nu) - 1
      let d = (i - vandaag + 7) % 7
      return d == 0 ? 7 : d
    }
    return 0
  }

  /// Het moment: vandaag (of morgen als het al voorbij is), "morgen", of de dag die genoemd werd.
  static func moment(_ v: Vraag, nu: Date, kal: Calendar = .current) -> Date? {
    guard let u = v.uur else { return nil }
    let extra = v.dagen > 0 ? v.dagen : v.morgen ? 1 : 0
    guard let dag = kal.date(byAdding: .day, value: extra, to: nu),
          var m = kal.date(bySettingHour: u, minute: v.minuut ?? 0, second: 0, of: dag) else { return nil }
    if extra == 0, m < nu { m = kal.date(byAdding: .day, value: 1, to: m) ?? m }
    return m
  }

  /// Een plek in Kaarten, dichtbij een punt (eerst 25 km, dan heel Nederland en omgeving).
  static func vind(_ naam: String, bij: CLLocationCoordinate2D, dichtstbij: Bool = false) async -> MKMapItem? {
    for straal in [25_000.0, 400_000.0] {
      Koppelingen.opInternet?()   // Kaarten of Weer van Apple: telt als "via internet" (App/Verstuurd.swift)
      let z = MKLocalSearch.Request(); z.naturalLanguageQuery = naam
      z.region = MKCoordinateRegion(center: bij, latitudinalMeters: straal, longitudinalMeters: straal)
      // Meerdere treffers ("De Uithof" in Utrecht en in Harmelen): de dichtstbijzijnde.
      let punt = CLLocation(latitude: bij.latitude, longitude: bij.longitude)
      guard let items = try? await MKLocalSearch(request: z).start().mapItems, !items.isEmpty else { continue }
      // Het vertrekpunt: de beste treffer van Kaarten. De bestemming: de dichtstbijzijnde bij het vertrekpunt.
      return dichtstbij ? items.min { $0.location.distance(from: punt) < $1.location.distance(from: punt) } : items.first
    }
    Koppelingen.opInternet?()   // Kaarten of Weer van Apple: telt als "via internet" (App/Verstuurd.swift)
    return try? await MKGeocodingRequest(addressString: naam)?.mapItems.first
  }

  static func km(_ meters: Double) -> String {
    let g = NumberFormatter(); g.locale = Locale(identifier: MeloTaal.nu.rawValue); g.maximumFractionDigits = 1
    return g.string(from: (meters / 1000) as NSNumber) ?? ""
  }
  static func duur(_ min: Int) -> String {
    let u = min / 60, m = min % 60
    let minuten = L("\(m) \(m == 1 ? "minuut" : "minuten")", "\(m) \(m == 1 ? "minute" : "minutes")", "\(m) \(m == 1 ? "Minute" : "Minuten")")
    if u == 0 { return minuten }
    let uur = L("\(u) uur", "\(u) \(u == 1 ? "hour" : "hours")", "\(u) \(u == 1 ? "Stunde" : "Stunden")")
    return m == 0 ? uur : uur + L(" en ", " and ", " und ") + minuten
  }

  @MainActor static func waarJeBent() async -> CLLocationCoordinate2D? {
    // Alleen als Melo de locatie al mag: geen vraag om toestemming midden in een reisvraag over twee andere plekken.
    let s = CLLocationManager().authorizationStatus
    #if os(iOS)
    guard s == .authorizedWhenInUse || s == .authorizedAlways else { return nil }
    #else
    guard s == .authorizedAlways || s == .authorized else { return nil }
    #endif
    return await Koppelingen.hier()?.coordinate
  }

  static func vast(_ zin: String, nu: Date = Date()) async -> KoppelActie? {
    guard let v = herken(zin) else { return nil }
    // Zonder locatie: midden in Nederland zoeken (Melo begint in Nederland, 28 okt).
    let hier = await waarJeBent() ?? CLLocationCoordinate2D(latitude: 52.2, longitude: 5.3)
    // "vanaf hier", "van huis": waar je nu bent, als Melo dat mag weten.
    let hierWoord = ["hier", "thuis", "huis", "here", "home", "zuhause", "hause"].contains(v.van.lowercased())
    if hierWoord, await waarJeBent() == nil {
      return KoppelActie(tekst: L("Ik weet niet waar je nu bent: locatie staat uit voor Melo. Noem de plek waar je vertrekt, of zet locatie aan bij Instellingen › Privacy › Locatievoorzieningen.",
                                  "I don’t know where you are: location is off for Melo. Name the place you leave from, or turn on location in Settings › Privacy › Location Services.",
                                  "Ich weiß nicht, wo du bist: Ortung ist für Melo aus. Nenn den Startort oder schalte die Ortung unter Einstellungen › Datenschutz › Ortungsdienste ein."))
    }
    let vanItem: MKMapItem? = hierWoord ? MKMapItem(location: CLLocation(latitude: hier.latitude, longitude: hier.longitude), address: nil) : await vind(v.van, bij: hier)
    guard let van = vanItem else { return KoppelActie(tekst: L("Kaarten vindt \"\(v.van)\" niet. Probeer een adres of een andere naam.", "Maps can’t find \"\(v.van)\". Try an address or another name.", "Karten findet \"\(v.van)\" nicht. Versuch eine Adresse oder einen anderen Namen.")) }
    // De bestemming dicht bij het vertrekpunt: "Centraal" vanaf het Concertgebouw is Amsterdam Centraal.
    guard let naar = await vind(v.naar, bij: van.location.coordinate, dichtstbij: true) else { return KoppelActie(tekst: L("Kaarten vindt \"\(v.naar)\" niet. Probeer een adres of een andere naam.", "Maps can’t find \"\(v.naar)\". Try an address or another name.", "Karten findet \"\(v.naar)\" nicht. Versuch eine Adresse oder einen anderen Namen.")) }
    Koppelingen.opInternet?()   // Kaarten of Weer van Apple: telt als "via internet" (App/Verstuurd.swift)
    let r = MKDirections.Request()
    r.source = van; r.destination = naar
    r.transportType = v.vervoer == .ov ? .transit : v.vervoer == .lopen ? .walking : v.vervoer == .fiets ? .cycling : .automobile
    let tijd = moment(v, nu: nu)
    if let tijd { if v.aankomst { r.arrivalDate = tijd } else { r.departureDate = tijd } } else { r.departureDate = nu }
    let vanNaam = hierWoord ? L("hier", "here", "hier") : (van.name ?? "").isEmpty ? v.van : van.name!, naarNaam = (naar.name ?? "").isEmpty ? v.naar : naar.name!
    guard let eta = try? await MKDirections(request: r).calculateETA() else {
      return KoppelActie(tekst: L("Kaarten kan nu geen route van \(vanNaam) naar \(naarNaam) uitrekenen. Probeer het zo nog eens, of met ander vervoer.",
                                  "Maps can’t work out a route from \(vanNaam) to \(naarNaam) right now. Try again in a moment, or another way of travelling.",
                                  "Karten kann gerade keine Route von \(vanNaam) nach \(naarNaam) berechnen. Versuch es gleich noch einmal oder mit einem anderen Verkehrsmittel."))
    }
    let min = max(1, Int((eta.expectedTravelTime / 60).rounded()))
    let f = DateFormatter(); f.locale = Locale(identifier: MeloTaal.nu.rawValue); f.timeStyle = .short; f.dateStyle = .none
    let weg = f.string(from: eta.expectedDepartureDate), aan = f.string(from: eta.expectedArrivalDate)
    let hoe: String = switch v.vervoer {
    case .ov: L("met het ov", "by public transport", "mit Öffis")
    case .lopen: L("lopend", "on foot", "zu Fuß")
    case .fiets: L("op de fiets", "by bike", "mit dem Rad")
    case .auto: L("met de auto", "by car", "mit dem Auto")
    }
    let morgen = Calendar.current.isDateInTomorrow(eta.expectedDepartureDate)
    var tekst = morgen
      ? L("Morgen vertrek je om **\(weg)** vanaf \(vanNaam), dan ben je om **\(aan)** bij \(naarNaam).",
          "Tomorrow, leave \(vanNaam) at **\(weg)** and you’re at \(naarNaam) at **\(aan)**.",
          "Morgen fährst du um **\(weg)** ab \(vanNaam) los, dann bist du um **\(aan)** bei \(naarNaam).")
      : L("Vertrek om **\(weg)** vanaf \(vanNaam), dan ben je om **\(aan)** bij \(naarNaam).",
          "Leave \(vanNaam) at **\(weg)** and you’re at \(naarNaam) at **\(aan)**.",
          "Fahr um **\(weg)** ab \(vanNaam) los, dann bist du um **\(aan)** bei \(naarNaam).")
    tekst += " " + L("Dat is \(duur(min)) \(hoe).", "That’s \(duur(min)) \(hoe).", "Das sind \(duur(min)) \(hoe).")
    if tijd == nil { tekst += " " + L("Zeg een tijd erbij, dan reken ik terug.", "Add a time and I’ll work back from it.", "Sag eine Uhrzeit dazu, dann rechne ich zurück.") }
    let c = naar.location.coordinate, s = van.location.coordinate
    #if os(iOS)
    var kaart = RouteKaartGegevens(naam: naarNaam, adres: naar.address?.shortAddress ?? naar.address?.fullAddress ?? "", minuten: min,
                                   km: km(eta.distance), vervoer: RouteKaartGegevens.Vervoer(rawValue: v.vervoer.rawValue) ?? .ov,
                                   breedte: c.latitude, lengte: c.longitude)
    kaart.vanBreedte = s.latitude; kaart.vanLengte = s.longitude
    return KoppelActie(tekst: tekst, route: kaart)
    #else
    // Op de Mac geen routekaart: een link die Kaarten opent met dezelfde route en hetzelfde vervoer.
    let vlag = switch v.vervoer { case .auto: "d"; case .lopen: "w"; case .ov: "r"; case .fiets: "b" }
    let link = "maps://?saddr=\(s.latitude),\(s.longitude)&daddr=\(c.latitude),\(c.longitude)&dirflg=\(vlag)"
    // Zonder vet: met ** tekent rich.js het antwoord (Formules.swift), en dat maakt van de link gewone tekst.
    return KoppelActie(tekst: tekst.replacingOccurrences(of: "**", with: "") + "\n\n[" + L("Open de route in Kaarten", "Open the route in Maps", "Route in Karten öffnen") + "](\(link))")
    #endif
  }
}
