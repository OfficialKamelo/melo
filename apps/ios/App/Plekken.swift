// Restaurants en plekken als kaarten met een foto (31 okt: "als ik iets over restaurants of plekken vraag … dan moeten
// er plaatjes bij van het desbetreffende restaurant"). De maker koos Apple Kaarten boven Google Maps (31 okt): gratis, geen
// sleutel, geen server van Kamelo.
//
// Zo werkt het, zonder het model:
// - De app herkent een vraag naar een plek (isVraag): "goede pizza in Utrecht", "wat is Café de Klos in Amsterdam",
//   "koffie in de buurt".
// - Kaarten van Apple zoekt (MKLocalSearch). Alleen de zoekwoorden gaan naar Apple ("pizza Utrecht"), en bij "in de buurt"
//   ook ongeveer waar je bent, net als wanneer je zelf in Kaarten zoekt. Niets via Kamelo.
// - Op de kaart: naam, soort, adres en een straatfoto van Look Around (anders een kaartje). Tik: de plaatskaart van Apple,
//   met openingstijden en, waar Apple ze heeft, beoordelingen en foto's. Die kan de app zelf niet uitlezen en ze zijn er
//   niet bij elke plek; de kaart belooft dus "openingstijden en meer", en nooit "de beste".
#if MELO_ZOEKEN
import SwiftUI
import MapKit

@MainActor enum Plekken {
  static func rx(_ p: String) -> NSRegularExpression { Recepten.rx(p) }
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { Recepten.treft(r, t) }

  /// Soorten plekken. "café" en "bar" alleen als los woord ("barbecue" niet).
  static let soortWoord = #"restaurant|restaurants|eetcaf[eé]|caf[eé]|caf[eé]s|bar|bars|kroeg|pizzeria|pizza|sushi|ramen|burger|burgers|hamburger|koffie|coffee|lunchroom|lunch|brunch|ontbijt|brasserie|bistro|terras|terrasje|bakker|bakkerij|ijssalon|ijs|snackbar|friet|patat|shoarma|kebab|indiaas|thais|chinees|italiaans|mexicaans|japans|grieks|vietnamees|surinaams|indonesisch|steakhouse|wijnbar|cocktailbar|museum|musea|park|hotel|hotels|bioscoop|strand|speeltuin|zwembad|dierentuin|markt|winkel|supermarkt|apotheek|tankstation|kapper|sportschool|gym|bakery|ice cream|coffee shop|museum|beach"#
  static let soortRx = rx(#"(?<!\p{L})(?:"# + soortWoord + #")(?!\p{L})"#)
  /// Waar: een plaatsnaam met een hoofdletter na "in/bij" (hoofdlettergevoelig, anders telt "koffie in de ochtend" ook), een
  /// grote stad in kleine letters, of "in de buurt".
  static let waar = try! NSRegularExpression(pattern: #"(?<!\p{L})(?:in|bij|rond|near|te|im|en)\s+\p{Lu}"#)
  static let stadKlein = rx(#"(?<!\p{L})(?:in|bij|rond|te)\s+(amsterdam|rotterdam|utrecht|den haag|eindhoven|groningen|tilburg|almere|breda|nijmegen|haarlem|arnhem|zwolle|leiden|maastricht|delft|amersfoort|den bosch|enschede|apeldoorn|het centrum)(?!\p{L})"#)
  /// De plaatsnaam na "in/bij" (met een hoofdletter), voor de zoekregio.
  static let stadNaam = try! NSRegularExpression(pattern: #"(?<!\p{L})(?:in|bij|rond|te|near|im|en)\s+(\p{Lu}[\p{L}-]*(?:\s+\p{Lu}[\p{L}-]*)?)"#)
  /// Een vraag of verzoek, geen verhaal ("Ik ging gisteren naar een restaurant in Utrecht en het was slecht").
  static let vraagVorm = rx(#"\?|^\s*(?:zoek|waar|wat|welk|welke|ken je|weet je|tips?|aanrader|goede?|beste|leuke?|lekkere?|ik zoek|ik wil|ik heb zin|heb je|geef|noem|is er|zijn er|find|where|best|good|any)(?!\p{L})"#)
  static let buurt = rx(#"in de buurt|dichtbij|om de hoek|near me|nearby|in der nähe|(?<!\p{L})hier in(?!\p{L})"#)
  /// "Wat is Café de Klos in Amsterdam", "waar ligt de Efteling": een naam met een hoofdletter.
  static let naamVraag = try! NSRegularExpression(pattern: #"^\s*(?i:wat is|wat weet je (?:van|over)|ken je|waar (?:is|ligt|zit)|what is|where is|was ist|wo ist)\s+((?:de |het |the )?\p{Lu}[\p{L}'’&.-]*(?:\s+(?:de|het|van|der|den|’t|'t|en|&|\p{Lu}[\p{L}'’&.-]*))*)(?:\s+(?:in|te|aan|bij|in)\s+(\p{Lu}[\p{L}-]*(?:\s+\p{Lu}[\p{L}-]*)?))?\s*\??\s*$"#)
  /// Andere routes gaan voor: reistijd, recepten, plannen, iets maken.
  static let nietHier = rx(#"recept|recipe|rezept|hoe (?:lang|laat)|reistijd|route|rijden|fietsen|lopen naar|hoe kom ik|herinner|agenda|afspraak|plan |schrijf|vertaal|maak een"#)

  static func isVraag(_ t: String) -> Bool {
    guard t.count <= 160, !treft(nietHier, t) else { return false }
    let soort = treft(soortRx, t) && (treft(waar, t) || treft(stadKlein, t) || treft(buurt, t)) && (treft(vraagVorm, t) || t.split(separator: " ").count <= 6)
    return soort || naam(t) != nil
  }

  /// De naam en de stad uit een naamvraag.
  static func naam(_ t: String) -> (naam: String, stad: String?)? {
    let ns = t as NSString
    guard let m = naamVraag.firstMatch(in: t, range: NSRange(location: 0, length: ns.length)), m.range(at: 1).location != NSNotFound else { return nil }
    let n = ns.substring(with: m.range(at: 1))
    let stad = m.range(at: 2).location != NSNotFound ? ns.substring(with: m.range(at: 2)) : nil
    // Alleen één woord zonder stad ("Wat is Bitcoin"): geen plekvraag.
    if stad == nil && !n.contains(" ") { return nil }
    return (n, stad)
  }

  static let vulwoorden: Set<String> = ["goede", "goed", "beste", "best", "leuke", "leuk", "lekkere", "lekker", "fijne", "gezellige", "zoek",
    "zoeken", "vind", "ik", "een", "paar", "wat", "waar", "kan", "kun", "je", "jij", "is", "zijn", "er", "tips", "tip", "aanraders", "voor",
    "naar", "toe", "gaan", "eten", "drinken", "heb", "zin", "in", "de", "het", "buurt", "hier", "dichtbij", "om", "hoek", "bij", "rond",
    "weet", "over", "van", "ken", "ligt", "zit", "een", "the", "a", "good", "best", "nice", "where", "can", "i", "find", "near", "me",
    "nearby", "some", "what", "places", "plekken", "plek", "plekjes", "plekje", "?", "melo", "geef", "noem", "mij", "me", "nog"]

  /// De zoekwoorden voor Kaarten: "goede pizza in Utrecht" → "pizza Utrecht". Voor een naam: "Café de Klos Amsterdam".
  static func zoekterm(_ t: String) -> (term: String, inDeBuurt: Bool, eenNaam: Bool) {
    if let n = naam(t) { return ([n.naam, n.stad].compactMap { $0 }.joined(separator: " "), false, true) }
    let buurt = treft(rx(#"in de buurt|dichtbij|om de hoek|hier(?!\p{L})|near me|nearby|in der nähe"#), t)
    let w = t.split(whereSeparator: { !$0.isLetter && $0 != "’" && $0 != "'" && $0 != "-" }).map(String.init)
      .filter { !vulwoorden.contains($0.lowercased()) }
    return (Zoeken.kort(w.joined(separator: " ")), buurt, false)
  }

  /// De stad uit de vraag: "goede pizza in Utrecht" → Utrecht, "sushi in rotterdam" → rotterdam. "Het centrum" telt niet.
  static func stad(_ t: String) -> String? {
    if let n = naam(t) { return n.stad }
    let ns = t as NSString
    for r in [stadNaam, stadKlein] {
      if let m = r.firstMatch(in: t, range: NSRange(location: 0, length: ns.length)) {
        let s = ns.substring(with: m.range(at: 1))
        return s.lowercased() == "het centrum" ? nil : s
      }
    }
    return nil
  }

  private static var regios: [String: MKCoordinateRegion] = [:]
  /// Waar die stad ligt, met voorrang voor Nederland (Nederland eerst; een simulator in de VS vond anders "Utrecht" in New York).
  static func regio(van stad: String) async -> MKCoordinateRegion? {
    if let r = regios[stad.lowercased()] { return r }
    Verstuurd.noteer(.ophalen)   // Kaarten of Weer van Apple (App/Verstuurd.swift)
    let v = MKLocalSearch.Request()
    v.naturalLanguageQuery = stad
    v.resultTypes = .address
    v.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 52.2, longitude: 5.3), latitudinalMeters: 400_000, longitudinalMeters: 400_000)
    guard let plek = try? await MKLocalSearch(request: v).start().mapItems.first else { return nil }
    let r = MKCoordinateRegion(center: plek.location.coordinate, latitudinalMeters: 15_000, longitudinalMeters: 15_000)
    regios[stad.lowercased()] = r
    return r
  }

  enum Uitkomst { case gevonden([Plek]), niets, geenLocatie, mislukt }

  static func zoek(_ t: String) async -> (uitkomst: Uitkomst, term: String) {
    let (term, buurt, eenNaam) = zoekterm(t)
    guard !term.isEmpty else { return (.niets, term) }
    Verstuurd.noteer(.ophalen)   // Kaarten of Weer van Apple (App/Verstuurd.swift)
    let r = MKLocalSearch.Request()
    r.naturalLanguageQuery = term
    r.resultTypes = .pointOfInterest
    // Een genoemde stad bepaalt waar Kaarten zoekt, en de stad gaat uit de zoekwoorden: "goede pizza in Utrecht" gaf in een
    // simulator in de VS een pizzeria aan New Utrecht Ave in New York (31 okt).
    if let s = stad(t), let regio = await regio(van: s) {
      let zonder = term.split(separator: " ").filter { w in !s.lowercased().split(separator: " ").contains(Substring(w.lowercased())) }.joined(separator: " ")
      if !zonder.isEmpty { r.naturalLanguageQuery = zonder }
      r.region = regio
      r.regionPriority = .required
    } else if buurt {
      guard let hier = await Koppelingen.hier() else { return (.geenLocatie, term) }
      r.region = MKCoordinateRegion(center: hier.coordinate, latitudinalMeters: 3000, longitudinalMeters: 3000)
    } else if eenNaam && naam(t)?.stad == nil {
      // Een naam zonder stad ("Waar is het Rijksmuseum"): alleen in de buurt (150 km), anders in Nederland. Zonder deze grens
      // gaf "Wat is Apple Intelligence" een winkel in Caïro (31 okt).
      let midden = await Koppelingen.hier()?.coordinate ?? CLLocationCoordinate2D(latitude: 52.2, longitude: 5.3)
      r.region = MKCoordinateRegion(center: midden, latitudinalMeters: 300_000, longitudinalMeters: 300_000)
      r.regionPriority = .required
    } else if let l = await Koppelingen.hier() {
      // Zonder stad in de vraag: in de buurt van waar je bent. Met een stad zoekt Kaarten in die stad.
      r.region = MKCoordinateRegion(center: l.coordinate, latitudinalMeters: 20000, longitudinalMeters: 20000)
    }
    do {
      let items = try await MKLocalSearch(request: r).start().mapItems
      // Een naam ("Café de Klos"): alleen als Kaarten echt die plek vond, anders is het geen plekvraag ("Apple Intelligence").
      if eenNaam, let eerste = items.first, !lijkt(eerste.name ?? "", op: naam(t)?.naam ?? term) { return (.niets, term) }
      let plekken = items.prefix(eenNaam ? 1 : 3).map(plek)
      return (plekken.isEmpty ? .niets : .gevonden(Array(plekken)), term)
    } catch let e as MKError where e.code == .placemarkNotFound {
      return (.niets, term)
    } catch {
      return (.mislukt, term)
    }
  }

  /// Staan de echte woorden van de naam (zonder "de", "het", "café") in wat Kaarten vond? Zonder accenten.
  static func lijkt(_ gevonden: String, op gevraagd: String) -> Bool {
    let schoon = { (s: String) in s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
    let g = schoon(gevonden)
    let woorden = schoon(gevraagd).split(whereSeparator: { !$0.isLetter }).map(String.init)
      .filter { $0.count >= 3 && !["het", "the", "cafe", "restaurant", "hotel", "bar", "van", "der", "den"].contains($0) }
    // Alle woorden: "Apple Intelligence" is niet "Apple Utrecht".
    return !woorden.isEmpty && woorden.allSatisfy { g.contains($0) }
  }

  static func plek(_ i: MKMapItem) -> Plek {
    let c = i.location.coordinate
    return Plek(naam: i.name ?? "", soort: i.pointOfInterestCategory.flatMap(soort), adres: i.address?.shortAddress ?? i.address?.fullAddress,
                breedte: c.latitude, lengte: c.longitude, id: i.identifier?.rawValue, telefoon: i.phoneNumber, site: i.url?.absoluteString)
  }

  static func soort(_ c: MKPointOfInterestCategory) -> String? {
    let namen: [MKPointOfInterestCategory: (String, String, String)] = [
      .restaurant: ("Restaurant", "Restaurant", "Restaurant"), .cafe: ("Café", "Café", "Café"), .bakery: ("Bakkerij", "Bakery", "Bäckerei"),
      .nightlife: ("Bar", "Bar", "Bar"), .brewery: ("Brouwerij", "Brewery", "Brauerei"), .winery: ("Wijnbar", "Winery", "Weinbar"),
      .museum: ("Museum", "Museum", "Museum"), .park: ("Park", "Park", "Park"), .hotel: ("Hotel", "Hotel", "Hotel"),
      .foodMarket: ("Supermarkt", "Food market", "Supermarkt"), .store: ("Winkel", "Store", "Geschäft"), .beach: ("Strand", "Beach", "Strand"),
      .movieTheater: ("Bioscoop", "Cinema", "Kino"), .zoo: ("Dierentuin", "Zoo", "Zoo"), .pharmacy: ("Apotheek", "Pharmacy", "Apotheke"),
      .fitnessCenter: ("Sportschool", "Gym", "Fitnessstudio"), .amusementPark: ("Pretpark", "Amusement park", "Freizeitpark"),
    ]
    return namen[c].map { L($0.0, $0.1, $0.2) }
  }

  static func zin(_ u: Uitkomst, term: String) -> String {
    switch u {
    case .gevonden(let p) where p.count == 1:
      let waar = p[0].adres.map { ", \($0)" } ?? ""
      return L("\(p[0].naam)\(waar). Tik op de kaart voor openingstijden en meer uit Kaarten.",
               "\(p[0].naam)\(waar). Tap the card for opening hours and more from Maps.",
               "\(p[0].naam)\(waar). Tippe auf die Karte für Öffnungszeiten und mehr aus Karten.")
    case .gevonden(let p):
      return L("\(p.count == 2 ? "Twee" : "Drie") plekken uit Kaarten voor “\(term)”. Tik op een kaart voor openingstijden en meer.",
               "\(p.count == 2 ? "Two" : "Three") places from Maps for “\(term)”. Tap a card for opening hours and more.",
               "\(p.count == 2 ? "Zwei" : "Drei") Orte aus Karten für „\(term)“. Tippe auf eine Karte für Öffnungszeiten und mehr.")
    case .niets:
      return L("Kaarten vond niets voor “\(term)”. Staat de naam of de stad goed?", "Maps found nothing for “\(term)”. Is the name or city right?", "Karten hat nichts für „\(term)“ gefunden. Stimmt der Name oder die Stadt?")
    case .geenLocatie:
      return L("Ik weet niet waar je bent. Zet in Instellingen › Melo de locatie aan, of noem de stad erbij.", "I don’t know where you are. Turn on location in Settings › Melo, or add the city.", "Ich weiß nicht, wo du bist. Schalte in Einstellungen › Melo den Standort ein, oder nenne die Stadt.")
    case .mislukt:
      return L("Kaarten gaf nu geen antwoord (geen verbinding?). Probeer het zo nog eens.", "Maps didn’t answer right now (no connection?). Try again in a bit.", "Karten hat gerade nicht geantwortet (keine Verbindung?). Versuch es gleich noch einmal.")
    }
  }

  /// De plek terug als MKMapItem: met het id van Apple (dan opent de echte plaatskaart), anders op naam en plaats.
  static func item(_ p: Plek) async -> MKMapItem {
    if let id = p.id, let mid = MKMapItem.Identifier(rawValue: id), let i = try? await MKMapItemRequest(mapItemIdentifier: mid).mapItem { return i }
    let i = MKMapItem(location: CLLocation(latitude: p.breedte, longitude: p.lengte), address: nil)
    i.name = p.naam
    return i
  }
}

// MARK: weergave

extension Plekken {
  /// Een straatfoto van Look Around, en anders een kaartje met een speld. Ook voor de kaart van Vraag Melo (Intenties.swift).
  @MainActor static func plaatje(_ plek: Plek) async -> UIImage? {
    let maat = CGSize(width: 500, height: 300)
    let item = await item(plek)
    var p: UIImage?
    if let scene = try? await MKLookAroundSceneRequest(mapItem: item).scene {
      let o = MKLookAroundSnapshotter.Options(); o.size = maat
      p = try? await MKLookAroundSnapshotter(scene: scene, options: o).snapshot.image
    }
    if p == nil {
      let o = MKMapSnapshotter.Options()
      o.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: plek.breedte, longitude: plek.lengte), latitudinalMeters: 400, longitudinalMeters: 400)
      o.size = maat
      o.pointOfInterestFilter = .includingAll
      if let s = try? await MKMapSnapshotter(options: o).start() {
        let pt = s.point(for: CLLocationCoordinate2D(latitude: plek.breedte, longitude: plek.lengte))
        p = UIGraphicsImageRenderer(size: maat).image { _ in
          s.image.draw(at: .zero)
          let speld = UIImage(systemName: "mappin.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 30, weight: .semibold))?
            .withTintColor(.systemRed, renderingMode: .alwaysOriginal)
          speld?.draw(at: CGPoint(x: pt.x - 15, y: pt.y - 15))
        }
      }
    }
    return p
  }
}

/// Een straatfoto van Look Around, en anders een kaartje met een speld.
struct PlekBeeld: View {
  let plek: Plek
  @State private var plaatje: UIImage?
  @State private var kaart = false
  private static let geheugen = NSCache<NSString, UIImage>()

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    // Overlay en niet ZStack: zo bepaalt het plaatje (scaledToFill) niet de maat van de kaart.
    Rectangle().fill(Color(.tertiarySystemFill))
      .overlay {
        if let plaatje { Image(uiImage: plaatje).resizable().scaledToFill().transition(.opacity) }
        else { Image(systemName: "mappin.and.ellipse").font(.system(size: meeschalend(22))).foregroundStyle(.tertiary) }
      }
      .clipped()
    .task(id: plek) {
      let sleutel = "\(plek.breedte),\(plek.lengte)" as NSString
      if let p = Self.geheugen.object(forKey: sleutel) { plaatje = p; return }
      let p = await Plekken.plaatje(plek)
      guard let p else { return }
      Self.geheugen.setObject(p, forKey: sleutel)
      withAnimation(Beweging.snel) { plaatje = p }
    }
  }
}

struct PlekKaarten: View {
  let plekken: [Plek]
  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    Group {
      if plekken.count == 1 { PlekKaart(p: plekken[0], breed: true) }
      else {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(alignment: .top, spacing: 12) { ForEach(plekken, id: \.self) { PlekKaart(p: $0, breed: false) } }
            .padding(.horizontal, 20)
        }
        .padding(.horizontal, -20)
        .scrollClipDisabled()
      }
    }
    .accessibilityIdentifier("plekKaarten")
  }
}

struct PlekKaart: View {
  let p: Plek
  let breed: Bool
  @State private var gekozen: MKMapItem?

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    let b: CGFloat = breed ? 320 : 250
    VStack(alignment: .leading, spacing: 0) {
      Button { Task { gekozen = await Plekken.item(p) } } label: {
        VStack(alignment: .leading, spacing: 0) {
          PlekBeeld(plek: p).frame(width: b, height: breed ? 180 : 150)
          VStack(alignment: .leading, spacing: 4) {
            Text(p.naam).font(.system(size: meeschalend(16), weight: .semibold)).lineLimit(1).foregroundStyle(Color(.label))
            Text([p.soort, p.adres].compactMap { $0 }.joined(separator: " · ")).font(.system(size: meeschalend(15)))
              .foregroundStyle(Color(.secondaryLabel)).lineLimit(2, reservesSpace: !breed).multilineTextAlignment(.leading)
            // Wat Apple heeft: openingstijden, en vaak beoordelingen en foto’s; niet bij elke plek (31 okt, Café de Klos).
            Label(L("Openingstijden en meer", "Opening hours and more", "Öffnungszeiten und mehr"), systemImage: "clock")
              .font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(MeloGezicht.blauw)
          }
          .padding(.horizontal, 12).padding(.top, 10)
        }
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("plekKaart")
      HStack(spacing: 8) {
        Button { Task { (await Plekken.item(p)).openInMaps() } } label: {
          Label(L("Kaarten", "Maps", "Karten"), systemImage: "map.fill").font(.system(size: meeschalend(14), weight: .semibold))
            .foregroundStyle(Color(uiColor: .systemBackground)).padding(.horizontal, 14).frame(height: 34)
            .background(Capsule().fill(Color(uiColor: .label)))
        }
        .accessibilityIdentifier("plekKaartenKnop")
        if let t = p.telefoon, let u = URL(string: "tel:" + t.filter { $0.isNumber || $0 == "+" }) {
          Link(destination: u) {
            Image(systemName: "phone.fill").font(.system(size: meeschalend(14))).foregroundStyle(Color(.label))
              .frame(width: 34, height: 34).background(Circle().fill(Color(.tertiarySystemFill)))
          }
          .accessibilityLabel(L("Bel", "Call", "Anrufen"))
        }
        if let s = p.site, let u = URL(string: s) {
          Link(destination: u) {
            Image(systemName: "safari").font(.system(size: meeschalend(14))).foregroundStyle(Color(.label))
              .frame(width: 34, height: 34).background(Circle().fill(Color(.tertiarySystemFill)))
          }
          .accessibilityLabel(L("Website", "Website", "Website"))
        }
        Spacer(minLength: 0)
      }
      .buttonStyle(.plain)
      .padding(12)
    }
    .frame(width: b, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.background))
    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
    .mapItemDetailSheet(item: $gekozen)
  }
}
#endif
