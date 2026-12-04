// Reizen en reserveringen (7 nov 2026: "oke we moeten meer worden zoals muse.. plan flights en trips, maak
// reservations"; daarna koos hij: iPhone, nu bouwen). Docs: docs/melo-ios/REIZEN.md in ~/KAMELO.
//
// Zo werkt het, zonder het model en zonder server van Kamelo:
// - De app herkent een verzoek (herken): "plan een weekend Barcelona van 14 tot 16 nov met z'n tweeën", "zoek een vlucht
//   naar Rome op 20 december", "boek een hotel in Parijs voor 3 nachten vanaf 12 dec", "reserveer een tafel bij De Kas
//   vrijdag om half 8 voor 4".
// - Melo zet kaarten klaar (kaarten): vlucht, trein, hotel, restaurant en "zet in je agenda". Elke knop opent de site of app
//   van Google Vluchten, Skyscanner, Booking.com, NS International of Apple Kaarten met datum, plaats en aantal personen al
//   ingevuld. Boeken en betalen doe je daar zelf. Melo boekt en betaalt nooit (anders dan Meta Muse, docs/strategie/MUSE-31OKT.md).
// - Er gaat niets naar een site voordat jij op een knop tikt; dan gaat alleen wat in de link staat (bestemming, data, aantal).
// Alleen Foundation: dit bestand zit ook in de extensies (project.yml, Gedeeld) en in toets-reizen.swift.
import Foundation

struct ReisVraag: Equatable {
  enum Soort: String { case reis, vlucht, hotel, tafel, ticket }
  var soort: Soort
  /// Bestemming (reis, vlucht, hotel) of de stad van het restaurant. Nil: Melo vraagt waarheen.
  var naar: Reizen.Stad?
  var van: Reizen.Stad = Reizen.amsterdam
  /// Of "van" in de zin stond (anders: Amsterdam, en dat staat op de kaart).
  var vanGenoemd = false
  var heen: Date?
  var terug: Date?
  var personen: Int?
  var uur: Int?
  var minuut = 0
  /// Het restaurant ("De Kas") bij tafel, of de plek bij kaartjes ("Rijksmuseum").
  var restaurant: String?
  /// "met de trein" in de zin: dan geen vluchtkaart bij een reis.
  var trein = false
}

struct ReisKaartGegevens: Codable, Equatable, Identifiable, Sendable {
  enum Soort: String, Codable, Sendable { case vlucht, trein, hotel, tafel, agenda, ticket }
  var soort: Soort
  var titel: String
  var regel: String
  var knop: String
  var url: URL?
  var tweedeKnop: String? = nil
  var tweedeURL: URL? = nil
  /// Tekst om te kopiëren (een reserveringsbericht voor het restaurant).
  var kopieer: String? = nil
  /// Telefoonnummer van het restaurant (App/ReisKaart.swift vult het in via Kaarten van Apple).
  var telefoon: String? = nil
  /// Voor de agendakaart.
  var begin: Date? = nil
  var eind: Date? = nil
  var heleDag = true
  var agendaTitel = ""
  var plek = ""
  /// Voor de vorm van de kaart (App/ReisKaart.swift): van en naar met codes, heen, terug, reizigers, nachten.
  var van = ""
  var naar = ""
  var vanCode = ""
  var naarCode = ""
  var vertrek: Date? = nil
  var retour: Date? = nil
  var personen = 1
  var nachten: Int? = nil
  /// Het uur van de tafel ("19:30").
  var tijd: String? = nil
  /// Met de plek erbij (17 nov): twee vestigingen met dezelfde naam zijn twee kaarten.
  var id: String { soort.rawValue + "|" + titel + (soort == .tafel ? "|" + plek : "") }
}

enum Reizen {
  struct Stad: Equatable, Sendable {
    /// Zoals Melo hem noemt, in het Nederlands ("Parijs").
    var naam: String
    /// Voor de links ("Paris"): Booking.com en Google Vluchten.
    var engels: String
    /// Vliegveld of stadscode (IATA, "PAR" voor alle velden van Parijs). Leeg: niet per vliegtuig of onbekend.
    var code = ""
    /// Code bij Skyscanner (soms anders: "lond", "pari"). Leeg: geen Skyscanner-knop.
    var sky = ""
    /// Met de trein te doen vanuit Nederland (NS International).
    var trein = false
    /// In Nederland: geen vluchtkaart.
    var binnenland = false
  }

  static let amsterdam = Stad(naam: "Amsterdam", engels: "Amsterdam", code: "AMS", sky: "ams", binnenland: true)

  /// Steden die Nederlanders het meest zoeken, met de Nederlandse en Engelse namen. Andere bestemmingen werken ook (de naam
  /// met een hoofdletter na "naar" of "in"), alleen zonder Skyscanner-knop.
  static let steden: [([String], Stad)] = [
    (["amsterdam", "schiphol"], amsterdam),
    (["eindhoven"], Stad(naam: "Eindhoven", engels: "Eindhoven", code: "EIN", sky: "ein", binnenland: true)),
    (["rotterdam"], Stad(naam: "Rotterdam", engels: "Rotterdam", code: "RTM", sky: "rtm", binnenland: true)),
    (["groningen"], Stad(naam: "Groningen", engels: "Groningen", code: "GRQ", sky: "grq", binnenland: true)),
    (["maastricht"], Stad(naam: "Maastricht", engels: "Maastricht", code: "MST", sky: "mst", binnenland: true)),
    (["utrecht"], Stad(naam: "Utrecht", engels: "Utrecht", binnenland: true)),
    (["den haag", "the hague"], Stad(naam: "Den Haag", engels: "The Hague", binnenland: true)),
    (["barcelona"], Stad(naam: "Barcelona", engels: "Barcelona", code: "BCN", sky: "bcn")),
    (["madrid"], Stad(naam: "Madrid", engels: "Madrid", code: "MAD", sky: "mad")),
    (["malaga", "málaga"], Stad(naam: "Málaga", engels: "Malaga", code: "AGP", sky: "agp")),
    (["valencia"], Stad(naam: "Valencia", engels: "Valencia", code: "VLC", sky: "vlc")),
    (["sevilla", "seville"], Stad(naam: "Sevilla", engels: "Seville", code: "SVQ", sky: "svq")),
    (["alicante"], Stad(naam: "Alicante", engels: "Alicante", code: "ALC", sky: "alc")),
    (["mallorca", "palma"], Stad(naam: "Mallorca", engels: "Palma de Mallorca", code: "PMI", sky: "pmi")),
    (["ibiza"], Stad(naam: "Ibiza", engels: "Ibiza", code: "IBZ", sky: "ibz")),
    (["tenerife"], Stad(naam: "Tenerife", engels: "Tenerife", code: "TFS", sky: "tfs")),
    (["gran canaria"], Stad(naam: "Gran Canaria", engels: "Gran Canaria", code: "LPA", sky: "lpa")),
    (["lissabon", "lisbon"], Stad(naam: "Lissabon", engels: "Lisbon", code: "LIS", sky: "lis")),
    (["porto"], Stad(naam: "Porto", engels: "Porto", code: "OPO", sky: "opo")),
    (["faro", "algarve"], Stad(naam: "Faro", engels: "Faro", code: "FAO", sky: "fao")),
    (["parijs", "paris"], Stad(naam: "Parijs", engels: "Paris", code: "PAR", sky: "pari", trein: true)),
    (["nice"], Stad(naam: "Nice", engels: "Nice", code: "NCE", sky: "nce")),
    (["londen", "london"], Stad(naam: "Londen", engels: "London", code: "LON", sky: "lond", trein: true)),
    (["edinburgh"], Stad(naam: "Edinburgh", engels: "Edinburgh", code: "EDI", sky: "edi")),
    (["dublin"], Stad(naam: "Dublin", engels: "Dublin", code: "DUB", sky: "dub")),
    (["brussel", "brussels"], Stad(naam: "Brussel", engels: "Brussels", trein: true)),
    (["antwerpen", "antwerp"], Stad(naam: "Antwerpen", engels: "Antwerp", trein: true)),
    (["berlijn", "berlin"], Stad(naam: "Berlijn", engels: "Berlin", code: "BER", sky: "ber", trein: true)),
    (["keulen", "köln", "cologne"], Stad(naam: "Keulen", engels: "Cologne", trein: true)),
    (["münchen", "munchen", "munich"], Stad(naam: "München", engels: "Munich", code: "MUC", sky: "muc")),
    (["hamburg"], Stad(naam: "Hamburg", engels: "Hamburg", code: "HAM", sky: "ham", trein: true)),
    (["rome", "rom"], Stad(naam: "Rome", engels: "Rome", code: "ROM", sky: "rome")),
    (["milaan", "milan"], Stad(naam: "Milaan", engels: "Milan", code: "MIL", sky: "mila")),
    (["venetië", "venetie", "venice"], Stad(naam: "Venetië", engels: "Venice", code: "VCE", sky: "vce")),
    (["florence", "firenze"], Stad(naam: "Florence", engels: "Florence", code: "FLR", sky: "flr")),
    (["napels", "naples"], Stad(naam: "Napels", engels: "Naples", code: "NAP", sky: "nap")),
    (["praag", "prague"], Stad(naam: "Praag", engels: "Prague", code: "PRG", sky: "prg")),
    (["wenen", "vienna"], Stad(naam: "Wenen", engels: "Vienna", code: "VIE", sky: "vie")),
    (["boedapest", "budapest"], Stad(naam: "Boedapest", engels: "Budapest", code: "BUD", sky: "bud")),
    (["krakau", "krakow", "kraków"], Stad(naam: "Krakau", engels: "Krakow", code: "KRK", sky: "krk")),
    (["kopenhagen", "copenhagen"], Stad(naam: "Kopenhagen", engels: "Copenhagen", code: "CPH", sky: "cph", trein: true)),
    (["stockholm"], Stad(naam: "Stockholm", engels: "Stockholm", code: "STO", sky: "stoc")),
    (["oslo"], Stad(naam: "Oslo", engels: "Oslo", code: "OSL", sky: "osl")),
    (["zürich", "zurich"], Stad(naam: "Zürich", engels: "Zurich", code: "ZRH", sky: "zrh")),
    (["genève", "geneve", "geneva"], Stad(naam: "Genève", engels: "Geneva", code: "GVA", sky: "gva")),
    (["athene", "athens"], Stad(naam: "Athene", engels: "Athens", code: "ATH", sky: "ath")),
    (["kreta", "heraklion"], Stad(naam: "Kreta", engels: "Heraklion", code: "HER", sky: "her")),
    (["istanbul"], Stad(naam: "Istanbul", engels: "Istanbul", code: "IST", sky: "ista")),
    (["new york"], Stad(naam: "New York", engels: "New York", code: "NYC", sky: "nyca")),
    (["marrakech", "marrakesh"], Stad(naam: "Marrakech", engels: "Marrakech", code: "RAK", sky: "rak")),
    (["curaçao", "curacao"], Stad(naam: "Curaçao", engels: "Curacao", code: "CUR", sky: "cur")),
    (["bali"], Stad(naam: "Bali", engels: "Bali", code: "DPS", sky: "dps")),
  ]

  // MARK: herkennen

  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  static func groepen(_ r: NSRegularExpression, _ t: String) -> [String?]? {
    guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else { return nil }
    return (1..<m.numberOfRanges).map { i in Range(m.range(at: i), in: t).map { String(t[$0]) } }
  }

  static let b = #"(?<!\p{L})"#, e = #"(?!\p{L})"#
  /// Een verzoek: iets regelen, niet een verhaal of een losse vraag.
  static let verzoek = rx(b + #"(plan|plannen|regel|regelen|boek|boeken|reserveer|reserveren|organiseer|organiseren|zoek|zoeken|vind|kun je|kan je|kunt u|wil|willen|wil graag|zet .* klaar|help|book|plan me|find|reserve|need|nodig)"# + e)
  static let tafelWoord = rx(b + #"(tafel|tafeltje|tabel|tafle|tabble|restaurant|diner|dineren|etentje|uit eten|lunchen|lunch|brunch|table|dinner)"# + e)
  static let reserveerWoord = rx(b + #"(reserveer|reserveren|reservering|boek|boeken|regel|regelen|book|reserve|reservation)"# + e)
  static let hotelWoord = rx(b + #"(hotel|hotels|hotelkamer|overnachting|overnachtingen|overnachten|slaapplek|airbnb|accommodatie|verblijf|appartement|hostel)"# + e)
  /// Kaartjes voor een museum, concert, voorstelling of attractie (7 nov, iPhone van Robin: "Haal voor mij een ticket voor
  /// Rijksmuseum 12 december" werd een afspraak).
  static let ticketWoord = rx(b + #"(ticket|tickets|kaartje|kaartjes|entree|entreekaart|entreekaarten|toegangskaart|toegangskaarten|toegangsbewijs|kaarten voor|plaatsen voor|karten für|billets?)"# + e)
  static let koopWoord = rx(b + #"(haal|halen|koop|kopen|boek|boeken|regel|regelen|reserveer|reserveren|bestel|bestellen|scoor|get|buy|book|order|grab|kaufen|buchen|acheter|réserver|wil|willen|want)"# + e)
  static let vluchtWoord = rx(b + #"(vlucht|vluchten|vliegen|vlieg|vliegticket|vliegtickets|vliegtuig|flight|flights|fly)"# + e)
  static let reisWoord = rx(b + #"(reis|reisje|trip|tripje|stedentrip|citytrip|weekend|weekendje|vakantie|vakantietje|uitje|week weg|trip to|holiday|getaway)"# + e)
  /// Vluchtstatus en reisvragen die geen boeking zijn: die gaan naar de chat (docs/melo-ios/VLUCHTEN.md).
  static let geenBoeking = rx(b + #"(mijn vlucht|vertraagd|vertraging|op tijd|gate|geland|landt|hoe lang|hoeveel uur|duurt|hoe ver|bagage|handbagage|koffer|meenemen|visum|paspoort|inchecken|check in|was|waren|ging|gingen|hebben gehad|vond ik|tips voor|wat te doen|bezienswaardigheden)"# + e + #"|\b[a-z]{2}\s?\d{3,4}\b"#)

  static let maanden: [(String, Int)] = [
    ("januari", 1), ("jan", 1), ("january", 1), ("februari", 2), ("feb", 2), ("february", 2), ("maart", 3), ("mrt", 3), ("march", 3), ("mar", 3),
    ("april", 4), ("apr", 4), ("mei", 5), ("may", 5), ("juni", 6), ("jun", 6), ("june", 6), ("juli", 7), ("jul", 7), ("july", 7),
    ("augustus", 8), ("aug", 8), ("august", 8), ("september", 9), ("sept", 9), ("sep", 9), ("oktober", 10), ("okt", 10), ("october", 10), ("oct", 10),
    ("november", 11), ("nov", 11), ("december", 12), ("dec", 12),
  ]
  static let maandRx = maanden.map(\.0).joined(separator: "|")
  static let getallen: [String: Int] = ["een": 1, "één": 1, "twee": 2, "drie": 3, "vier": 4, "vijf": 5, "zes": 6, "zeven": 7, "acht": 8, "negen": 9, "tien": 10, "elf": 11, "twaalf": 12, "veertien": 14, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6]
  static let getalRx = #"(\d{1,2}|een|één|twee|drie|vier|vijf|zes|zeven|acht|negen|tien|elf|twaalf|veertien|two|three|four|five|six)"#
  static func getal(_ s: String?) -> Int? { s.flatMap { Int($0) ?? getallen[$0.lowercased()] } }

  /// Wat voor verzoek, en alles wat erin staat. Nil: geen reis of reservering (dan gaat de zin gewoon verder).
  static func herken(_ tekst: String, nu: Date = Date()) -> ReisVraag? {
    let t = tekst.lowercased().replacingOccurrences(of: "’", with: "'")
    guard !treft(geenBoeking, t) else { return nil }
    let soort: ReisVraag.Soort
    let verzoekt = treft(verzoek, t)
    // "plan een etentje bij Rijks" is een reservering; "plan een lunch met Sanne" is een afspraak (die gaat naar plan).
    if treft(ticketWoord, t) && treft(koopWoord, t) && !treft(vluchtWoord, t) && !treft(rx(b + #"(trein|treinkaartje|train|ov|bus|tram|metro)"# + e), t) && !treft(rx(b + #"(ticket|tickets|kaartje|kaartjes)\s+naar"#), t) {
      soort = .ticket
    } else if treft(tafelWoord, t) && (treft(reserveerWoord, t) || treft(rx(b + #"(tafel|tafeltje|tabel|table)\s+(voor|bij|for)"#), t) || restaurant(tekst) != nil) && !treft(hotelWoord, t) && !treft(vluchtWoord, t) {
      soort = .tafel
    } else if treft(vluchtWoord, t) && !treft(reisWoord, t) {
      soort = .vlucht
    } else if treft(reisWoord, t) && (verzoekt || treft(rx(b + #"weekend(je)?\s+\p{L}"#), t)) {
      soort = .reis
    } else if treft(hotelWoord, t) && (treft(rx(b + #"(boek|boeken|reserveer|reserveren|regel|regelen|nodig|nacht|nachten|book|night|nights|overnachten)"# + e), t) || (verzoekt && heeftDatum(t))) {
      soort = .hotel
    } else if treft(vluchtWoord, t) {
      soort = .reis
    } else { return nil }

    var v = ReisVraag(soort: soort)
    v.trein = treft(rx(b + #"(met de trein|per trein|trein|by train|train)"# + e), t)
    if let (van, naar) = steden(tekst) { v.van = van ?? amsterdam; v.vanGenoemd = van != nil; v.naar = naar }
    if soort == .tafel {
      // Ook met een kleine letter ("book a tabel for two at troef amsterdam"); een bekende stad aan het eind is de plaats.
      if let r = restaurant(tekst) ?? restaurant(tekst, los: true) { (v.restaurant, v.naar) = zonderStad(r, v.naar) }
    }
    if soort == .ticket, let p = plekVoorTicket(tekst) { (v.restaurant, v.naar) = zonderStad(p, v.naar) }
    // Een vlucht of reis zonder bestemming en zonder verzoek is te vaag ("vliegen is slecht voor het klimaat"). Zonder
    // bestemming alleen bij echt regelen ("plan een reis"), niet bij "ik wil dit weekend naar mijn ouders".
    if v.naar == nil && v.restaurant == nil && !treft(rx(b + #"(plan|plannen|regel|regelen|boek|boeken|reserveer|reserveren|organiseer|organiseren|zoek|zoeken|book|find)"# + e), t) { return nil }
    let (heen, terug) = data(t, soort: soort, nu: nu)
    v.heen = heen; v.terug = terug
    v.personen = personen(t)
    zetTijd(&v, t)
    if soort == .tafel, v.heen == nil, treft(rx(b + #"(vanavond|tonight|vanmiddag)"# + e), t) { v.heen = Calendar.current.startOfDay(for: nu) }
    return v
  }

  static func zetTijd(_ v: inout ReisVraag, _ t: String) {
    guard let (u, m) = tijd(t) else { return }
    // Een etentje "om half 8" is 19:30, niet 7:30. Ontbijt en brunch blijven in de ochtend.
    v.uur = v.soort == .tafel && u < 12 && !treft(rx(b + #"(ontbijt|brunch|ochtend|breakfast|am)"# + e), t) ? u + 12 : u
    v.minuut = m
  }

  /// Een kort antwoord op Melo's vraag of een bijsturing na de kaarten: "14 tot 16 november", "met z'n drieën", "om 20:00",
  /// "naar Rome", "bij De Kas". Nil als er niets nieuws in staat (dan gaat de zin gewoon verder).
  static func aanvulling(_ tekst: String, op v: ReisVraag, nu: Date = Date()) -> ReisVraag? {
    let t = tekst.lowercased().replacingOccurrences(of: "’", with: "'")
    guard t.split(separator: " ").count <= 14, !treft(geenBoeking, t), herken(tekst, nu: nu) == nil else { return nil }
    var n = v, iets = false
    let (h, r) = data(t, soort: v.soort, nu: nu)
    if let h {
      // Zelfde lengte als eerst, als alleen een nieuwe vertrekdag genoemd is.
      let duur = v.heen.flatMap { a in v.terug.map { Calendar.current.dateComponents([.day], from: a, to: $0).day ?? 0 } }
      n.heen = h; n.terug = r ?? (v.soort == .hotel && v.heen == nil ? r : duur.flatMap { Calendar.current.date(byAdding: .day, value: $0, to: h) } ?? r)
      iets = true
    }
    if let p = personen(t) { n.personen = p; iets = true }
    if tijd(t) != nil { zetTijd(&n, t); iets = true }
    if v.soort == .tafel, let naam = restaurant(tekst) { n.restaurant = naam; iets = true }
    if let (van, naar) = steden(tekst) {
      if let naar { n.naar = naar; iets = true }
      if let van { n.van = van; n.vanGenoemd = true; iets = true }
    }
    if treft(rx(b + #"(met de trein|per trein|by train)"# + e), t) { n.trein = true; iets = true }
    if v.soort == .tafel, n.heen == nil, treft(rx(b + #"(vanavond|tonight)"# + e), t) { n.heen = Calendar.current.startOfDay(for: nu); iets = true }
    return iets && n != v ? n : nil
  }

  static func heeftDatum(_ t: String) -> Bool {
    treft(rx(#"\d{1,2}\s*(?:"# + maandRx + #")"# + e), t) || treft(rx(b + #"(morgen|overmorgen|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|weekend|nachten|nacht|volgende week)"# + e), t)
  }

  /// Een stad uit de tabel, op zijn naam (hele woorden).
  static func stad(_ naam: String) -> Stad? {
    let n = naam.lowercased().trimmingCharacters(in: .whitespaces)
    return steden.first { $0.0.contains(n) }?.1
  }

  /// Vertrek en bestemming. "van(uit) X naar Y", "naar Y", "in Y", of een bekende stad ergens in de zin ("weekend barcelona").
  static func steden(_ tekst: String) -> (Stad?, Stad?)? {
    let laag = tekst.lowercased()
    var van: Stad? = nil, naar: Stad? = nil
    // Bekende steden met hun plek in de zin, de langste naam eerst ("gran canaria" voor "canaria").
    var gevonden: [(Range<String.Index>, Stad)] = []
    for (namen, s) in steden {
      for n in namen.sorted(by: { $0.count > $1.count }) {
        if let r = laag.range(of: n, options: [], range: nil), (r.lowerBound == laag.startIndex || !laag[laag.index(before: r.lowerBound)].isLetter),
           (r.upperBound == laag.endIndex || !laag[r.upperBound].isLetter), !gevonden.contains(where: { $0.0.overlaps(r) }) {
          gevonden.append((r, s)); break
        }
      }
    }
    func ervoor(_ r: Range<String.Index>) -> String { String(laag[laag.startIndex..<r.lowerBound]).trimmingCharacters(in: .whitespaces) }
    for (r, s) in gevonden.sorted(by: { $0.0.lowerBound < $1.0.lowerBound }) {
      let voor = ervoor(r)
      if voor.hasSuffix(" van") || voor.hasSuffix(" vanuit") || voor.hasSuffix(" vanaf") || voor.hasSuffix(" from") || voor == "van" || voor == "vanuit" { van = s }
      else if naar == nil { naar = s }
    }
    // Een andere bestemming, met een hoofdletter: "naar Bergamo", "in Sintra".
    if naar == nil, let g = groepen(try! NSRegularExpression(pattern: #"(?<!\p{L})(?:naar|in|to|nach)\s+(\p{Lu}[\p{L}'-]+(?:\s+\p{Lu}[\p{L}'-]+)?)"#), tekst), let n = g[0] {
      let schoon = n.trimmingCharacters(in: .punctuationCharacters)
      if !["De", "Het", "Een", "The"].contains(schoon) { naar = stad(schoon) ?? Stad(naam: schoon, engels: schoon) }
    }
    if van == nil && naar == nil { return nil }
    if van == naar { van = nil }
    return (van, naar)
  }

  /// "troef amsterdam" → ("Troef", Amsterdam): een bekende stad aan het eind wordt de plaats; de naam met hoofdletters.
  static func zonderStad(_ naam: String, _ naar: Stad?) -> (String, Stad?) {
    var woorden = naam.split(separator: " ").map(String.init)
    var plaats = naar
    for n in [2, 1] where woorden.count > n {
      let staart = woorden.suffix(n).joined(separator: " ")
      if let s = stad(staart) { plaats = plaats ?? s; woorden.removeLast(n); break }
    }
    let netjes = woorden.map { w in w.first.map { $0.isLowercase ? $0.uppercased() + w.dropFirst() : w } ?? w }.joined(separator: " ")
    return (netjes, plaats)
  }

  /// De plek bij kaartjes: "ticket voor Rijksmuseum 12 december", "tickets for the Van Gogh Museum on Friday",
  /// "kaartjes voor de Efteling", "2 kaartjes voor Coldplay in de Johan Cruijff ArenA".
  static func plekVoorTicket(_ tekst: String) -> String? {
    let stop = #"(?=\s+(?:op|on|om|at|voor|for|met|with|morgen|overmorgen|vanavond|vandaag|tomorrow|tonight|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|monday|tuesday|wednesday|thursday|friday|saturday|sunday|volgende|deze|next|this|in\s+(?:januari|februari|maart|april|mei|juni|juli|augustus|september|oktober|november|december))(?!\p{L})|\s+\d|[,.?!]|$)"#
    let r = try! NSRegularExpression(pattern: #"(?<!\p{L})(?:ticket|tickets|kaartje|kaartjes|entree|entreekaarten?|toegangskaarten?|kaarten|plaatsen|karten|billets?)\s+(?:voor|for|to|bij|van|für|pour|naar)\s+(?:het|de|the|een|a|den|die|das|le|la|les)?\s*(.+?)"# + stop, options: [.caseInsensitive])
    guard let g = groepen(r, tekst), var n = g[0]?.trimmingCharacters(in: .whitespaces), !n.isEmpty, n.count <= 50 else { return nil }
    // "voor mij" is geen plek.
    if ["mij", "me", "ons", "us", "mich", "uns", "moi"].contains(n.lowercased()) { return nil }
    n = n.replacingOccurrences(of: #"^(?:mij|me|ons|us)\s+(?:voor|for)\s+(?:het|de|the)?\s*"#, with: "", options: [.regularExpression, .caseInsensitive])
    return n
  }

  /// "bij De Kas", "bij restaurant Rijks in Amsterdam": de naam tot het volgende stuk van de zin. `los`: ook met een kleine
  /// letter ("at troef amsterdam"), maar niet bij iemand thuis ("bij mijn moeder").
  static func restaurant(_ tekst: String, los: Bool) -> String? {
    let stop = #"(?=\s+(?:op|om|voor|met|morgen|overmorgen|vanavond|vandaag|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|volgende|deze|this|on|at|for|tomorrow|tonight|with)(?!\p{L})|[,.?!]|$)"#
    guard los, let g = groepen(try! NSRegularExpression(pattern: #"(?<!\p{L})(?:bij|at)\s+(?:(?:restaurant|het restaurant)\s+)?(.+?)"# + stop, options: [.caseInsensitive]), tekst),
          let n = g[0]?.trimmingCharacters(in: .whitespaces), n.count >= 2, n.count <= 40, n.split(separator: " ").count <= 4 else { return nil }
    let eerste = n.split(separator: " ").first.map { $0.lowercased() } ?? ""
    guard !["mijn", "m'n", "my", "je", "jouw", "your", "ons", "onze", "our", "home", "thuis", "huis", "de", "het", "the", "een", "a", "his", "her", "zijn", "haar"].contains(eerste) else { return nil }
    return n
  }

  /// "bij De Kas", "bij restaurant Rijks in Amsterdam": de naam tot het volgende stuk van de zin.
  static func restaurant(_ tekst: String) -> String? {
    let stop = #"(?=\s+(?:in|op|om|voor|met|morgen|overmorgen|vanavond|vandaag|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|volgende|deze|this|on|at|for|tomorrow|tonight)(?!\p{L})|[,.?!]|$)"#
    guard let g = groepen(try! NSRegularExpression(pattern: #"(?<!\p{L})(?:bij|at)\s+(?:(?:restaurant|het restaurant)\s+)?(.+?)"# + stop), tekst), var n = g[0] else { return nil }
    n = n.trimmingCharacters(in: .whitespaces)
    // Een naam begint met een hoofdletter ("De Kas") of met 't ("'t Schiereiland"); "at 6 PM" is een tijd, geen restaurant.
    guard let eerste = n.first, eerste.isUppercase || n.hasPrefix("'t "), n.count <= 40 else { return nil }
    return n
  }

  /// Heen en terug. Alles op het begin van de dag; jaar: het eerstvolgende.
  static func data(_ t: String, soort: ReisVraag.Soort, nu: Date) -> (Date?, Date?) {
    let k = Calendar.current
    let vandaag = k.startOfDay(for: nu)
    func maand(_ s: String?) -> Int? { s.flatMap { m in maanden.first { $0.0 == m.lowercased() }?.1 } }
    func dag(_ d: Int, _ m: Int) -> Date? {
      var c = k.dateComponents([.year], from: vandaag); c.month = m; c.day = d
      guard var x = k.date(from: c) else { return nil }
      if x < vandaag { x = k.date(byAdding: .year, value: 1, to: x)! }
      return x
    }
    let tot = #"\s*(?:tot\s+en\s+met|tot|t/m|t\.m\.|-|–|en|until|to)\s*"#
    var heen: Date? = nil, terug: Date? = nil
    // 14 nov tot 2 dec
    if let g = groepen(rx(#"(\d{1,2})\s*("# + maandRx + #")\.?"# + tot + #"(\d{1,2})\s*("# + maandRx + #")"# + e), t),
       let d1 = getal(g[0]), let m1 = maand(g[1]), let d2 = getal(g[2]), let m2 = maand(g[3]) {
      heen = dag(d1, m1); terug = heen.flatMap { h in dag(d2, m2).map { $0 < h ? k.date(byAdding: .year, value: 1, to: $0)! : $0 } }
    // 14 tot 16 nov
    } else if let g = groepen(rx(#"(\d{1,2})"# + tot + #"(\d{1,2})\s*("# + maandRx + #")"# + e), t),
              let d1 = getal(g[0]), let d2 = getal(g[1]), let m = maand(g[2]) {
      heen = dag(d1, m); terug = dag(d2, m)
      if let h = heen, let r = terug, r < h { terug = k.date(byAdding: .month, value: 1, to: r) }
    // 14 nov (en nog een losse datum: terug)
    } else {
      let r = rx(#"(\d{1,2})\s*("# + maandRx + #")"# + e)
      let alle = r.matches(in: t, range: NSRange(t.startIndex..., in: t)).compactMap { m -> Date? in
        guard let a = Range(m.range(at: 1), in: t), let b = Range(m.range(at: 2), in: t), let d = Int(t[a]), let mm = maand(String(t[b])) else { return nil }
        return dag(d, mm)
      }
      heen = alle.first; if alle.count > 1 { terug = alle[1] }
    }
    let dagen = ["zondag": 1, "maandag": 2, "dinsdag": 3, "woensdag": 4, "donderdag": 5, "vrijdag": 6, "zaterdag": 7,
                 "sunday": 1, "monday": 2, "tuesday": 3, "wednesday": 4, "thursday": 5, "friday": 6, "saturday": 7]
    let dagRx = dagen.keys.joined(separator: "|")
    func volgende(_ wd: Int, na: Date) -> Date { k.nextDate(after: k.date(byAdding: .day, value: -1, to: na)!, matching: DateComponents(weekday: wd), matchingPolicy: .nextTime)! }
    if heen == nil {
      if treft(rx(b + #"overmorgen"# + e), t) { heen = k.date(byAdding: .day, value: 2, to: vandaag) }
      else if treft(rx(b + #"(morgen|tomorrow)"# + e), t) { heen = k.date(byAdding: .day, value: 1, to: vandaag) }
      else if treft(rx(b + #"(vandaag|vanavond|today|tonight)"# + e), t) { heen = vandaag }
      else if let g = groepen(rx(b + #"(?:van\s+|from\s+)?("# + dagRx + #")"# + tot + #"("# + dagRx + #")"# + e), t), let a = g[0], let z = g[1], let wa = dagen[a], let wz = dagen[z] {
        heen = volgende(wa, na: vandaag); terug = volgende(wz, na: heen!)
      } else if let g = groepen(rx(b + #"(volgende|aanstaande|komende|next)?\s*("# + dagRx + #")"# + e), t), let d = g[1], let w = dagen[d] {
        heen = volgende(w, na: vandaag)
        if g[0] == "volgende" || g[0] == "next", k.dateComponents([.day], from: vandaag, to: heen!).day! < 3 { heen = k.date(byAdding: .day, value: 7, to: heen!) }
      } else if treft(rx(b + #"(weekend|weekendje)"# + e), t) {
        // Het eerstvolgende weekend: vrijdag tot zondag. Op zaterdag of zondag is dat het volgende, behalve bij "dit weekend"
        // (dan vandaag tot zondag). "Volgend weekend": een week na het eerstvolgende.
        let wd = k.component(.weekday, from: vandaag)
        let alInWeekend = wd == 7 || wd == 1
        var vr = alInWeekend && treft(rx(b + #"(dit|this)\s+weekend"#), t) ? vandaag : volgende(6, na: vandaag)
        if treft(rx(b + #"(volgend|volgende|next)\s+weekend"#), t) && !alInWeekend { vr = k.date(byAdding: .day, value: 7, to: vr)! }
        heen = vr
        terug = volgende(1, na: k.date(byAdding: .day, value: 1, to: vr)!)
        if treft(rx(b + #"lang\s+weekend"#), t) { terug = k.date(byAdding: .day, value: 1, to: terug!) }
      } else if treft(rx(b + #"(volgende week|next week)"# + e), t) { heen = volgende(2, na: k.date(byAdding: .day, value: 1, to: vandaag)!) }
    }
    // Duur: "3 nachten", "4 dagen", "een week", "weekje".
    if terug == nil, let h = heen {
      if let g = groepen(rx(b + getalRx + #"\s+(nacht|nachten|night|nights)"# + e), t), let n = getal(g[0]) { terug = k.date(byAdding: .day, value: n, to: h) }
      else if let g = groepen(rx(b + getalRx + #"\s+(dag|dagen|days)"# + e), t), let n = getal(g[0]), n > 1 { terug = k.date(byAdding: .day, value: n - 1, to: h) }
      else if let g = groepen(rx(b + getalRx + #"\s+(week|weken|weeks)"# + e), t), let n = getal(g[0]) { terug = k.date(byAdding: .day, value: 7 * n, to: h) }
      else if treft(rx(b + #"(weekje|a week)"# + e), t) { terug = k.date(byAdding: .day, value: 7, to: h) }
    }
    // Een hotel zonder einde: één nacht. Een tafel heeft geen terug.
    if soort == .tafel || soort == .ticket { terug = nil }
    else if soort == .hotel, terug == nil, let h = heen { terug = k.date(byAdding: .day, value: 1, to: h) }
    return (heen, terug)
  }

  /// Hoeveel personen. Nil: niet gezegd.
  static func personen(_ t: String) -> Int? {
    let zn = ["tweeën": 2, "tweeen": 2, "drieën": 3, "drieen": 3, "vieren": 4, "vijven": 5, "zessen": 6, "zevenen": 7, "achten": 8]
    if let g = groepen(rx(#"met\s+(?:z'n|zn|zijn|ons|onze)\s+("# + zn.keys.joined(separator: "|") + #")"#), t), let w = g[0] { return zn[w] }
    if let g = groepen(rx(b + getalRx + #"\s*(?:personen|persoon|pers\.?|mensen|man|volwassenen|people|persons|guests|gasten|kaartjes|kaartje|tickets|ticket|kaarten|karten|billets)"# + e), t), let n = getal(g[0]) { return n }
    if let g = groepen(rx(b + #"(?:voor|met|for)\s+"# + getalRx + #"(?![\p{L}\d])(?!\s*(?:nacht|nachten|dag|dagen|week|weken|uur|night|nights|days|weeks|"# + maandRx + #"))"#), t), let n = getal(g[0]), n < 30 { return n }
    if treft(rx(b + #"met\s+(mijn|m'n|me)\s+(vriendin|vriend|partner|vrouw|man|moeder|vader|zus|broer|moeder|date)"# + e), t) { return 2 }
    return nil
  }

  /// "om 19:30", "om 8 uur", "om half 8", "at 7".
  static func tijd(_ t: String) -> (Int, Int)? {
    if let g = groepen(rx(b + #"(?:om|at|rond)\s+half\s+"# + getalRx + e), t), let u = getal(g[0]), (1...12).contains(u) { return (u - 1, 30) }
    if let g = groepen(rx(b + #"(?:om|at|rond)\s+(\d{1,2})(?:[:.](\d{2}))?(?:\s*(?:uur|u|h|pm))?"# + e), t), let u = getal(g[0]), u < 24 {
      return (u, g[1].flatMap { Int($0) } ?? 0)
    }
    return nil
  }

  // MARK: kaarten

  static func iso(_ d: Date) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = Calendar(identifier: .gregorian); f.dateFormat = "yyyy-MM-dd"; return f.string(from: d) }
  static func kort(_ d: Date) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = Calendar(identifier: .gregorian); f.dateFormat = "yyMMdd"; return f.string(from: d) }
  static func link(_ basis: String, _ items: [(String, String?)]) -> URL? {
    var c = URLComponents(string: basis)
    c?.queryItems = items.compactMap { k, w in w.map { URLQueryItem(name: k, value: $0) } }
    return c?.url
  }

  /// "vr 14 nov – zo 16 nov", "vr 14 nov".
  static func wanneer(_ heen: Date?, _ terug: Date?) -> String? {
    guard let h = heen else { return nil }
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEEdMMM")
    return terug.map { f.string(from: h) + " – " + f.string(from: $0) } ?? f.string(from: h)
  }
  static func aantal(_ n: Int) -> String { n == 1 ? L("1 persoon", "1 person", "1 Person") : L("\(n) personen", "\(n) people", "\(n) Personen") }
  static func uur(_ v: ReisVraag) -> String? { v.uur.map { String(format: "%02d:%02d", $0, v.minuut) } }

  /// Google Vluchten met een zoekzin; vliegvelden met hun code, anders de Engelse naam.
  static func googleVluchten(_ v: ReisVraag, naar: Stad) -> URL? {
    var q = "Flights from \(v.van.code.isEmpty ? v.van.engels : v.van.code) to \(naar.code.isEmpty ? naar.engels : naar.code)"
    if let h = v.heen { q += " on \(iso(h))" }
    if let r = v.terug { q += " through \(iso(r))" } else if v.heen != nil { q += " one way" }
    if let p = v.personen, p > 1 { q += " \(p) adults" }
    return link("https://www.google.com/travel/flights", [("q", q), ("hl", MeloTaal.nu == .nl ? "nl" : "en"), ("curr", "EUR")])
  }
  /// Skyscanner: alleen met een code uit de tabel.
  static func skyscanner(_ v: ReisVraag, naar: Stad) -> URL? {
    guard !v.van.sky.isEmpty, !naar.sky.isEmpty else { return nil }
    var pad = "https://www.skyscanner.nl/transport/vluchten/\(v.van.sky)/\(naar.sky)/"
    if let h = v.heen { pad += kort(h) + "/"; if let r = v.terug { pad += kort(r) + "/" } }
    return link(pad, [("adultsv2", String(v.personen ?? 1)), ("cabinclass", "economy"), ("rtn", v.terug == nil ? "0" : "1")])
  }
  static func booking(_ v: ReisVraag, in s: Stad) -> URL? {
    link("https://www.booking.com/searchresults.html", [("ss", s.engels), ("checkin", v.heen.map(iso)), ("checkout", v.terug.map(iso)),
      ("group_adults", String(v.personen ?? 2)), ("no_rooms", "1"), ("group_children", "0"), ("lang", MeloTaal.nu == .nl ? "nl" : "en-gb")])
  }
  static func kaartenZoek(_ q: String) -> URL? { link("maps://", [("q", q)]) }
  static func zoekWeb(_ q: String) -> URL? { link("https://duckduckgo.com/", [("q", q)]) }

  /// Het bericht om naar het restaurant te sturen of voor te lezen aan de telefoon.
  static func reserveringsBericht(_ v: ReisVraag) -> String {
    let p = v.personen ?? 2
    var wanneerZin = ""
    if let h = v.heen {
      let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
      wanneerZin = L(" op ", " on ", " am ") + f.string(from: h)
    }
    if let u = uur(v) { wanneerZin += L(" om \(u)", " at \(u)", " um \(u)") }
    return L("Hallo, ik wil graag een tafel reserveren voor \(p) personen\(wanneerZin). Kan dat?",
             "Hello, I’d like to book a table for \(p)\(wanneerZin). Is that possible?",
             "Hallo, ich möchte gern einen Tisch für \(p) Personen\(wanneerZin) reservieren. Geht das?")
  }

  /// De kaarten bij een verzoek. Leeg als er een bestemming of restaurant ontbreekt (dan vraagt Melo, zie zin).
  static func kaarten(_ v: ReisVraag) -> [ReisKaartGegevens] {
    let k = Calendar.current
    var uit: [ReisKaartGegevens] = []
    let datum = wanneer(v.heen, v.terug)
    func regel(_ delen: String?...) -> String { delen.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ") }
    switch v.soort {
    case .tafel:
      guard v.restaurant != nil || v.naar != nil else { return [] }
      let naam = v.restaurant ?? L("Restaurant in \(v.naar!.naam)", "Restaurant in \(v.naar!.naam)", "Restaurant in \(v.naar!.naam)")
      let zoek = [v.restaurant, v.naar?.naam].compactMap { $0 }.joined(separator: " ")
      let wanneerTafel = [datum, uur(v)].compactMap { $0 }.joined(separator: " ")
      uit.append(ReisKaartGegevens(soort: .tafel, titel: naam, regel: regel(wanneerTafel, aantal(v.personen ?? 2)),
        knop: L("Open in Kaarten", "Open in Maps", "In Karten öffnen"), url: kaartenZoek(v.restaurant == nil ? "restaurant " + zoek : zoek),
        tweedeKnop: L("Zoek online", "Search online", "Online suchen"), tweedeURL: zoekWeb(zoek + L(" reserveren", " reservation", " reservieren")),
        kopieer: reserveringsBericht(v), plek: zoek, naar: v.naar?.naam ?? "", vertrek: v.heen, personen: v.personen ?? 2, tijd: uur(v)))
      if let h = v.heen, let u = v.uur, let begin = k.date(bySettingHour: u, minute: v.minuut, second: 0, of: h) {
        uit.append(ReisKaartGegevens(soort: .agenda, titel: L("In je agenda", "In your calendar", "In deinen Kalender"), regel: regel(wanneerTafel, naam),
          knop: L("Zet erin", "Add", "Eintragen"), url: nil, begin: begin, eind: begin.addingTimeInterval(2 * 3600), heleDag: false,
          agendaTitel: v.restaurant.map { L("Eten bij \($0)", "Dinner at \($0)", "Essen bei \($0)") } ?? L("Etentje", "Dinner", "Essen"), plek: zoek, tijd: uur(v)))
      }
    case .ticket:
      guard let plek = v.restaurant else { return [] }
      let zoek = [plek, v.naar?.naam].compactMap { $0 }.joined(separator: " ")
      let wanneerTicket = [datum, uur(v)].compactMap { $0 }.joined(separator: " ")
      uit.append(ReisKaartGegevens(soort: .ticket, titel: plek, regel: regel(wanneerTicket.isEmpty ? L("datum kies je op hun site", "pick the date on their site", "Datum wählst du auf der Seite") : wanneerTicket, aantal(v.personen ?? 1)),
        knop: L("Tickets", "Tickets", "Tickets"), url: kaartenZoek(zoek),
        tweedeKnop: L("Zoek", "Search", "Suchen"), tweedeURL: zoekWeb(zoek + " tickets" + (v.heen.map { " " + iso($0) } ?? "")),
        plek: zoek, naar: v.naar?.naam ?? "", vertrek: v.heen, personen: v.personen ?? 1, tijd: uur(v)))
      if let h = v.heen {
        let begin = v.uur.flatMap { k.date(bySettingHour: $0, minute: v.minuut, second: 0, of: h) } ?? h
        uit.append(ReisKaartGegevens(soort: .agenda, titel: L("In je agenda", "In your calendar", "In deinen Kalender"), regel: regel(wanneerTicket, plek),
          knop: L("Zet erin", "Add", "Eintragen"), url: nil, begin: begin, eind: v.uur == nil ? k.date(byAdding: .day, value: 1, to: h) : begin.addingTimeInterval(2 * 3600),
          heleDag: v.uur == nil, agendaTitel: plek, plek: zoek, tijd: uur(v)))
      }
    case .vlucht, .reis, .hotel:
      guard let naar = v.naar else { return [] }
      let wie = aantal(v.personen ?? (v.soort == .hotel ? 2 : 1))
      if v.soort != .hotel, !(v.soort == .reis && v.trein), !naar.binnenland || v.soort == .vlucht, naar != v.van {
        uit.append(ReisKaartGegevens(soort: .vlucht, titel: L("Vlucht naar \(naar.naam)", "Flight to \(naar.naam)", "Flug nach \(naar.naam)"),
          regel: regel(datum ?? L("datum kies je daar", "pick the dates there", "Datum wählst du dort"), wie, L("vanaf \(v.van.naam)", "from \(v.van.naam)", "ab \(v.van.naam)")),
          knop: "Google", url: googleVluchten(v, naar: naar),
          tweedeKnop: skyscanner(v, naar: naar) == nil ? nil : "Skyscanner", tweedeURL: skyscanner(v, naar: naar),
          van: v.van.naam, naar: naar.naam, vanCode: v.van.code, naarCode: naar.code, vertrek: v.heen, retour: v.terug, personen: v.personen ?? 1))
      }
      if v.soort == .reis, naar.trein || (v.trein && !naar.binnenland) {
        uit.append(ReisKaartGegevens(soort: .trein, titel: L("Trein naar \(naar.naam)", "Train to \(naar.naam)", "Zug nach \(naar.naam)"),
          regel: regel(datum, L("datum en tijd kies je daar", "pick date and time there", "Datum und Zeit wählst du dort")),
          knop: "NS International", url: URL(string: "https://www.nsinternational.com/"),
          van: v.van.naam, naar: naar.naam, vertrek: v.heen, retour: v.terug, personen: v.personen ?? 1))
      }
      if v.soort != .vlucht {
        let nachten = v.heen.flatMap { h in v.terug.map { k.dateComponents([.day], from: h, to: $0).day ?? 0 } }
        let nachtTekst = nachten.map { $0 == 1 ? L("1 nacht", "1 night", "1 Nacht") : L("\($0) nachten", "\($0) nights", "\($0) Nächte") }
        uit.append(ReisKaartGegevens(soort: .hotel, titel: L("Hotel in \(naar.naam)", "Hotel in \(naar.naam)", "Hotel in \(naar.naam)"),
          regel: regel(datum ?? L("data kies je daar", "pick the dates there", "Daten wählst du dort"), nachtTekst, aantal(v.personen ?? 2)),
          knop: "Booking.com", url: booking(v, in: naar), plek: naar.engels, naar: naar.naam, vertrek: v.heen, retour: v.terug, personen: v.personen ?? 2, nachten: nachten))
      }
      if let h = v.heen {
        let eind = v.terug.flatMap { k.date(byAdding: .day, value: 1, to: $0) } ?? k.date(byAdding: .day, value: 1, to: h)!
        let titel = v.soort == .vlucht ? L("Vlucht naar \(naar.naam)", "Flight to \(naar.naam)", "Flug nach \(naar.naam)")
          : v.soort == .hotel ? L("Hotel in \(naar.naam)", "Hotel in \(naar.naam)", "Hotel in \(naar.naam)")
          : L("Reis naar \(naar.naam)", "Trip to \(naar.naam)", "Reise nach \(naar.naam)")
        uit.append(ReisKaartGegevens(soort: .agenda, titel: L("In je agenda", "In your calendar", "In deinen Kalender"), regel: regel(datum, titel),
          knop: L("Zet erin", "Add", "Eintragen"), url: nil, begin: h, eind: eind, heleDag: true, agendaTitel: titel, plek: naar.naam))
      }
    }
    return uit
  }

  /// De zin boven de kaarten. Ontbreekt de bestemming, het restaurant of de datum, dan vraagt Melo ernaar.
  static func zin(_ v: ReisVraag) -> String {
    let datum = wanneer(v.heen, v.terug)
    let zelf = L("Boeken en betalen doe je daar zelf.", "You book and pay there yourself.", "Buchen und bezahlen machst du dort selbst.")
    switch v.soort {
    case .tafel:
      guard let naam = v.restaurant ?? v.naar.map({ L("een restaurant in \($0.naam)", "a restaurant in \($0.naam)", "ein Restaurant in \($0.naam)") }) else {
        return L("Bij welk restaurant, of in welke stad? Zeg het, dan zet ik de reservering klaar.", "Which restaurant, or which city? Tell me and I’ll set up the booking.", "Welches Restaurant, oder in welcher Stadt? Sag es mir, dann bereite ich die Reservierung vor.")
      }
      var z = L("Ik heb je reservering bij \(naam) klaargezet", "I’ve set up your booking at \(naam)", "Ich habe deine Reservierung bei \(naam) vorbereitet")
      if let d = datum { z += ", " + d; if let u = uur(v) { z += " " + u } }
      z += ". " + L("Tik op Reserveer, of bel en lees het bericht voor. ", "Tap Reserve, or call and read out the message. ", "Tippe auf Reservieren, oder ruf an und lies die Nachricht vor. ")
      if v.heen == nil || v.uur == nil { z += L("Welke dag en hoe laat? Dan zet ik het ook in je agenda.", "Which day and what time? Then I’ll add it to your calendar too.", "Welcher Tag und wie spät? Dann trage ich es auch in deinen Kalender ein.") }
      return z.trimmingCharacters(in: .whitespaces)
    case .ticket:
      guard let plek = v.restaurant else {
        return L("Waarvoor wil je kaartjes, en voor welke dag?", "Tickets for what, and for which day?", "Karten wofür, und für welchen Tag?")
      }
      var z = L("Ik heb je kaartjes voor \(plek) klaargezet", "I’ve set up your tickets for \(plek)", "Ich habe deine Karten für \(plek) vorbereitet")
      if let d = datum { z += ", " + d; if let u = uur(v) { z += " " + u } }
      z += ". " + L("Tik op Tickets: je koopt ze op hun eigen site, Melo betaalt niets.", "Tap Tickets: you buy them on their own site, Melo pays nothing.", "Tippe auf Tickets: Du kaufst sie auf ihrer eigenen Seite, Melo bezahlt nichts.")
      if v.heen == nil { z += " " + L("Voor welke dag?", "For which day?", "Für welchen Tag?") }
      return z
    case .vlucht, .reis, .hotel:
      guard let naar = v.naar else {
        return L("Waar wil je heen, en wanneer? Dan zet ik vluchten en een hotel klaar.", "Where do you want to go, and when? Then I’ll set up flights and a hotel.", "Wohin möchtest du, und wann? Dann bereite ich Flüge und ein Hotel vor.")
      }
      let wat = v.soort == .vlucht ? L("je vlucht naar \(naar.naam)", "your flight to \(naar.naam)", "deinen Flug nach \(naar.naam)")
        : v.soort == .hotel ? L("een hotel in \(naar.naam)", "a hotel in \(naar.naam)", "ein Hotel in \(naar.naam)")
        : L("je reis naar \(naar.naam)", "your trip to \(naar.naam)", "deine Reise nach \(naar.naam)")
      var z = L("Ik heb \(wat) klaargezet", "I’ve set up \(wat)", "Ich habe \(wat) vorbereitet")
      if let d = datum { z += ", " + d }
      z += ". " + L("Alles staat al ingevuld; ", "Everything is filled in; ", "Alles ist schon ausgefüllt; ") + zelf.prefix(1).lowercased() + zelf.dropFirst()
      if v.heen == nil { z += " " + L("Voor welke data? Zeg het, dan vul ik ze in.", "Which dates? Tell me and I’ll fill them in.", "Für welche Daten? Sag es mir, dann trage ich sie ein.") }
      else if v.personen == nil { z += " " + L("Met hoeveel personen ga je?", "How many people are going?", "Mit wie vielen Personen reist du?") }
      return z
    }
  }
}
