// Vluchten volgen (8 nov 2026, plan docs/melo-ios/VLUCHTEN.md; de maker hief de bouwstop voor proactief op). Alles hier is
// regels zonder netwerk, zodat toets-proactief.sh het op de Mac kan nakijken:
// - herken: een vluchtnummer in tekst ("KL1234", "kl 1234", "KLM1234", "HV 5131"), zonder valse treffers ("A4", "BTW 21").
// - vraag: "volg KL1234", "waar is KL1234", "is mijn vlucht op tijd" (dan zoekt de app in je agenda).
// - schiphol / adsb: de antwoorden van de Schiphol Public Flight API (via zoek.kamelo.eu/vlucht) en van adsb.lol (open data,
//   rechtstreeks vanaf het toestel) lezen. Kapot of leeg: nil, nooit een verzonnen stand.
// - wachtStap: na Volg meldt Melo elke verandering één keer (vertraging, gate, boarding, geannuleerd, geland) en stopt dan.
// Wat er van je toestel af gaat: alleen het vluchtnummer en de datum, pas nadat je op Volg tikte (App/VluchtKaart.swift).
import Foundation

struct VluchtNummer: Codable, Equatable, Hashable, Sendable {
  /// IATA-code van de maatschappij ("KL").
  var iata: String
  var nummer: Int
  var naam: String { "\(iata)\(nummer)" }
  /// De roepnaam die een vliegtuig uitzendt (ADS-B): ICAO-code plus nummer ("KLM1234"). Nil als de maatschappij niet in de
  /// tabel staat. Let op: niet elke vlucht zendt zo uit (KLM Cityhopper gebruikt vaak "KLC" met letters).
  var roepnaam: String? { Vlucht.icao[iata].map { "\($0)\(nummer)" } }
}

/// Wat de kaart en de meldingen laten zien. Elk veld kan leeg zijn: dan weet Melo het niet en zegt de kaart dat.
struct VluchtStand: Codable, Equatable, Sendable {
  enum Fase: String, Codable, Sendable { case gepland, vertraagd, boarding, gateDicht, vertrokken, inDeLucht, geland, geannuleerd, omgeleid, onbekend }
  enum Bron: String, Codable, Sendable { case agenda, schiphol, adsb }
  var nummer: VluchtNummer
  /// yyyy-MM-dd, de datum van vertrek zoals in de dienstregeling.
  var datum: String
  var van: String? = nil
  var naar: String? = nil
  var vertrekGepland: Date? = nil
  var vertrekVerwacht: Date? = nil
  var vertrekEcht: Date? = nil
  var aankomstGepland: Date? = nil
  var aankomstVerwacht: Date? = nil
  var aankomstEcht: Date? = nil
  var gate: String? = nil
  var terminal: String? = nil
  var fase: Fase = .onbekend
  var bronnen: [Bron] = []
  /// Wanneer Melo dit ophaalde: de kaart zegt "stand van 08:12".
  var opgehaald: Date
  var positie: VluchtPositie? = nil
  /// De registratie van het toestel ("PH-EXA"), van Schiphol. KLM Cityhopper zendt vaak een roepnaam als "KLC52G" uit, die
  /// niet uit het vluchtnummer volgt; met de registratie vindt Melo hem dan toch (adsb.lol /v2/reg, 8 nov).
  var registratie: String? = nil

  /// Vertraging in minuten (verwacht min gepland, vertrek eerst). 0 als het niet bekend is of op tijd.
  var vertraging: Int {
    if let g = vertrekGepland, let v = vertrekEcht ?? vertrekVerwacht { return max(0, Int((v.timeIntervalSince(g) / 60).rounded())) }
    if let g = aankomstGepland, let v = aankomstEcht ?? aankomstVerwacht { return max(0, Int((v.timeIntervalSince(g) / 60).rounded())) }
    return 0
  }
  var klaar: Bool { fase == .geland || fase == .geannuleerd || fase == .omgeleid }
}

struct VluchtPositie: Codable, Equatable, Sendable {
  var lat: Double
  var lon: Double
  /// Hoogte in voet; nil op de grond.
  var hoogte: Int?
  var grond: Bool
  var snelheid: Double?
  /// Hoe oud het signaal was toen adsb.lol antwoordde.
  var gezien: Date
}

/// Een gevolgde vlucht: wat je het laatst te horen kreeg, en welke meldingen al weg zijn (nooit twee keer dezelfde).
struct VluchtWacht: Codable, Equatable, Sendable {
  var stand: VluchtStand
  var gemeld: [String] = []
  var sinds: Date
}

enum VluchtVraag: Equatable, Sendable {
  /// Een vluchtnummer in de vraag. `dag`: 0 vandaag, 1 morgen, nil = niet gezegd (dan de agenda of vandaag).
  case nummer(VluchtNummer, dag: Int?)
  /// "Is mijn vlucht op tijd?": zonder nummer, de app zoekt in je agenda.
  case mijn(dag: Int?)
}

enum Vlucht {
  /// IATA → ICAO, eerst de maatschappijen die in Nederland vliegen (Schiphol, Eindhoven, Rotterdam), dan de grote
  /// overstapmaatschappijen. Bron: de codes zoals de maatschappijen ze zelf gebruiken (IATA/ICAO-registers).
  static let icao: [String: String] = [
    "KL": "KLM", "HV": "TRA", "AF": "AFR", "LH": "DLH", "BA": "BAW", "U2": "EZY", "EC": "EJU", "FR": "RYR", "DL": "DAL",
    "UA": "UAL", "AA": "AAL", "TK": "THY", "OR": "TFL", "VY": "VLG", "IB": "IBE", "SK": "SAS", "LX": "SWR", "OS": "AUA",
    "SN": "BEL", "EK": "UAE", "QR": "QTR", "EY": "ETD", "CX": "CPA", "SQ": "SIA", "W6": "WZZ", "PC": "PGT", "TP": "TAP",
    "AZ": "ITY", "LO": "LOT", "A3": "AEE", "EI": "EIN", "KQ": "KQA", "MS": "MSR", "AT": "RAM", "WK": "EDW", "DY": "NOZ",
    "D8": "IBK", "LG": "LGL", "BT": "BTI", "AY": "FIN", "JU": "ASL", "OU": "CTN", "XQ": "SXS", "X3": "TUI", "BY": "TOM",
    "CI": "CAL", "KE": "KAL", "JL": "JAL", "NH": "ANA", "CZ": "CSN", "MU": "CES", "CA": "CCA", "AC": "ACA", "WS": "WJA",
    "GA": "GIA", "MH": "MAS", "ET": "ETH", "SA": "SAA", "LA": "LAN", "AV": "AVA", "CM": "CMP", "UX": "AEA", "PS": "AUI",
    "BG": "BBC", "CY": "CYP", "RO": "ROT", "OK": "CSA", "JP": "ADR", "FB": "LZB", "HY": "UZB", "SU": "AFL", "G9": "ABY",
  ]
  static let iataVan: [String: String] = Dictionary(uniqueKeysWithValues: icao.map { ($0.value, $0.key) })
  /// Codes die ook een gewoon woord of afkorting zijn: alleen in hoofdletters, of met een vluchtwoord erbij.
  static let alsWoord: Set<String> = ["OR", "AT", "OK", "OS", "CA", "LA", "SA", "MS", "PS", "RO", "SU", "ET", "AA", "DL", "AC", "EC", "BY", "JP", "FB", "IB", "SN", "EI"]
  /// Met deze maatschappijen herkent Melo ook "kl 1234" zonder het woord vlucht.
  static let zeker: Set<String> = ["KL", "HV", "KLM", "TRA"]

  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  private static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// Code (2 of 3 tekens) plus 1 tot 4 cijfers, niet midden in een woord of getal. "kl 1234", "KL1234", "KLM 1234", "U2 1234".
  static let nummerRx = try! NSRegularExpression(pattern: #"(?<![\p{L}\d])([A-Za-z]{3}|[A-Za-z]{2}|[A-Za-z]\d|\d[A-Za-z])\s?(\d{1,4})(?![\d\p{L}])"#)
  static let vluchtWoord = rx(#"(?<!\p{L})(vlucht|vluchten|vliegtuig|toestel|flight|flights|plane|flug|flieger|volg|volgen|track|follow|verfolge|landt|landing|geland|gate|boarding|vertrek|departure|abflug|arrival|aankomst|ankunft)(?!\p{L})"#)
  static let mijnVlucht = rx(#"(?<!\p{L})(mijn|m'n|onze|my|our|mein|meinen|unser)\s+(vlucht|flight|flug)(?!\p{L})|(?<!\p{L})(vlucht|flight|flug)\s+(van|naar|morgen|vandaag|tomorrow|today|morgen|heute)(?!\p{L})"#)
  static let statusWoord = rx(#"(?<!\p{L})(op tijd|vertraagd|vertraging|geannuleerd|gate|boarding|waar is|hoe laat|landt|geland|vertrekt|status|volg|volgen|track|follow|on time|delayed|cancelled|canceled|where is|when does|land|landed|depart|pünktlich|verspätet|verspätung|annulliert|wo ist|verfolge|gelandet)(?!\p{L})"#)
  /// Boeken en zoeken is iets anders (Reizen.swift): "zoek een vlucht naar Málaga".
  static let boekWoord = rx(#"(?<!\p{L})(boek|boeken|zoek een|zoek vluchten|vliegticket|tickets?|goedkoop|goedkope|prijs|book|cheap|buchen|suche einen)(?!\p{L})"#)

  /// Het eerste vluchtnummer in de tekst, of nil. Codes die ook een woord zijn ("or 12", "at 5") alleen in hoofdletters of
  /// met een vluchtwoord; codes die niet in de tabel staan nooit ("BTW 21", "PSV 2", "A4").
  static func herken(_ tekst: String) -> VluchtNummer? {
    let woord = treft(vluchtWoord, tekst)
    for m in nummerRx.matches(in: tekst, range: NSRange(tekst.startIndex..., in: tekst)) {
      guard let a = Range(m.range(at: 1), in: tekst), let b = Range(m.range(at: 2), in: tekst), let n = Int(tekst[b]), n > 0 else { continue }
      let ruw = String(tekst[a]), code = ruw.uppercased()
      let iata: String
      if code.count == 3 { guard let i = iataVan[code] else { continue }; iata = i } else { guard icao[code] != nil else { continue }; iata = code }
      let hoofd = ruw == code
      // Een getal van één cijfer is bijna nooit een vlucht ("U2 3" kan, maar "KL 5" niet); vraag minstens 2 cijfers.
      guard tekst[b].count >= 2 else { continue }
      if alsWoord.contains(code) && !(hoofd && woord) { continue }
      if !hoofd && !woord && !zeker.contains(code) { continue }
      return VluchtNummer(iata: iata, nummer: n)
    }
    return nil
  }

  static func dag(_ t: String) -> Int? {
    if treft(rx(#"(?<!\p{L})(overmorgen|day after tomorrow|übermorgen)(?!\p{L})"#), t) { return 2 }
    if treft(rx(#"(?<!\p{L})(morgen|tomorrow)(?!\p{L})"#), t), !treft(rx(#"heute morgen|morgen früh am"#), t) { return 1 }
    if treft(rx(#"(?<!\p{L})(vandaag|vanavond|vanmiddag|vanochtend|today|tonight|heute)(?!\p{L})"#), t) { return 0 }
    return nil
  }

  /// Achteraf en rechten: "mijn vlucht kwam 4 uur te laat aan, waar heb ik recht op?" is geen vraag om te volgen.
  static let achteraf = rx(#"(?<!\p{L})(kwam|kwamen|was|waren|had|hadden|werd|gisteren|vorige week|recht op|compensatie|vergoeding|claim|klacht|refund|entitled|compensation|yesterday|entschädigung|erstattung|anspruch|gestern)(?!\p{L})"#)

  /// Een vraag over een vlucht die Melo kan volgen. Boekvragen (Reizen), vragen achteraf en vragen zonder status of
  /// nummer: nil.
  static func vraag(_ t: String) -> VluchtVraag? {
    guard t.count <= 200, !treft(boekWoord, t), !treft(achteraf, t) else { return nil }
    if let n = herken(t) {
      // Alleen een nummer ("KL1234"), of een nummer met een vraag over de stand of "volg".
      let kaal = t.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).count <= 9
      guard kaal || treft(statusWoord, t) || treft(vluchtWoord, t) else { return nil }
      return .nummer(n, dag: dag(t))
    }
    if treft(mijnVlucht, t), treft(statusWoord, t) || treft(rx(#"\?\s*$"#), t) { return .mijn(dag: dag(t)) }
    return nil
  }

  // MARK: bronnen lezen

  /// yyyy-MM-dd in de tijdzone van het toestel (de dag zoals jij hem in je agenda ziet).
  static func datum(_ d: Date, zone: TimeZone = .current) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; f.timeZone = zone
    return f.string(from: d)
  }

  /// Schiphol geeft tijden met tijdzone ("2026-11-09T07:30:00.000+01:00"); soms zonder milliseconden.
  static func tijd(_ s: Any?) -> Date? {
    guard let s = s as? String, !s.isEmpty else { return nil }
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let d = f.date(from: s) { return d }
    f.formatOptions = [.withInternetDateTime]
    return f.date(from: s)
  }

  /// De stand uit het antwoord van de Schiphol Public Flight API v4 (`flights`). Kiest de vlucht met dit nummer; een
  /// codeshare telt als hij `mainFlight` heeft. Nil bij een leeg of kapot antwoord.
  static func schiphol(_ data: Data, nummer: VluchtNummer, nu: Date) -> VluchtStand? {
    guard let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let lijst = j["flights"] as? [[String: Any]] else { return nil }
    let naam = nummer.naam
    func past(_ v: [String: Any]) -> Bool {
      let n = (v["flightName"] as? String ?? "").replacingOccurrences(of: " ", with: "").uppercased()
      let hoofd = (v["mainFlight"] as? String ?? "").replacingOccurrences(of: " ", with: "").uppercased()
      return n == naam || hoofd == naam || (v["codeshares"] as? [String: Any])?["codeshares"].flatMap { $0 as? [String] }?.contains(naam) == true
    }
    guard let v = lijst.first(where: past) else { return nil }
    let richting = (v["flightDirection"] as? String ?? "").uppercased()
    let bestemmingen = ((v["route"] as? [String: Any])?["destinations"] as? [String]) ?? []
    let gepland = tijd(v["scheduleDateTime"])
    var s = VluchtStand(nummer: nummer, datum: (v["scheduleDate"] as? String) ?? gepland.map { datum($0) } ?? "", opgehaald: nu)
    s.bronnen = [.schiphol]
    s.gate = (v["gate"] as? String).flatMap { $0.isEmpty ? nil : $0 }
    s.registratie = (v["aircraftRegistration"] as? String).flatMap { $0.isEmpty ? nil : $0.uppercased() }
    s.terminal = (v["terminal"] as? Int).map(String.init) ?? (v["terminal"] as? String)
    if richting == "D" {
      s.van = "AMS"; s.naar = bestemmingen.last
      s.vertrekGepland = gepland
      s.vertrekVerwacht = tijd(v["publicEstimatedOffBlockTime"])
      s.vertrekEcht = tijd(v["actualOffBlockTime"])
      s.aankomstGepland = nil
    } else {
      s.van = bestemmingen.first; s.naar = "AMS"
      s.aankomstGepland = gepland
      s.aankomstVerwacht = tijd(v["estimatedLandingTime"])
      s.aankomstEcht = tijd(v["actualLandingTime"])
    }
    let standen = ((v["publicFlightState"] as? [String: Any])?["flightStates"] as? [String]) ?? []
    s.fase = fase(standen, vertraagd: s.vertraging >= 15)
    return s
  }

  /// De codes van Schiphol (publicFlightState.flightStates). De belangrijkste wint: geannuleerd boven alles.
  static func fase(_ codes: [String], vertraagd: Bool) -> VluchtStand.Fase {
    let c = Set(codes.map { $0.uppercased() })
    if c.contains("CNX") { return .geannuleerd }
    if c.contains("DIV") { return .omgeleid }
    if !c.isDisjoint(with: ["LND", "FIB", "ARR"]) { return .geland }
    if !c.isDisjoint(with: ["AIR", "EXP", "FIR"]) { return .inDeLucht }
    if c.contains("DEP") { return .vertrokken }
    if !c.isDisjoint(with: ["GCL", "GTD"]) { return .gateDicht }
    if c.contains("BRD") { return .boarding }
    if c.contains("DEL") || vertraagd { return .vertraagd }
    if !c.isDisjoint(with: ["SCH", "GTO", "WIL", "GCH", "TOM"]) { return .gepland }
    return .onbekend
  }

  /// De positie uit adsb.lol (`/v2/callsign/<roepnaam>`). Een signaal ouder dan 2 minuten telt niet: dan is hij uit beeld.
  static func adsb(_ data: Data, roepnaam: String, nu: Date) -> VluchtPositie? { adsb(data, veld: "flight", waarde: roepnaam, nu: nu) }
  /// Hetzelfde op registratie (`/v2/reg/<registratie>`), zonder streepje vergeleken ("PH-EXA" = "PHEXA").
  static func adsb(_ data: Data, registratie: String, nu: Date) -> VluchtPositie? { adsb(data, veld: "r", waarde: registratie, nu: nu) }
  private static func adsb(_ data: Data, veld: String, waarde: String, nu: Date) -> VluchtPositie? {
    guard let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let lijst = j["ac"] as? [[String: Any]] else { return nil }
    func schoon(_ s: String) -> String { s.trimmingCharacters(in: .whitespaces).uppercased().replacingOccurrences(of: "-", with: "") }
    let doel = schoon(waarde)
    guard let a = lijst.first(where: { schoon($0[veld] as? String ?? "") == doel }),
          let lat = a["lat"] as? Double, let lon = a["lon"] as? Double else { return nil }
    let gezien = (a["seen_pos"] as? Double) ?? (a["seen"] as? Double) ?? 0
    guard gezien <= 120 else { return nil }
    let grond = (a["alt_baro"] as? String) == "ground"
    return VluchtPositie(lat: lat, lon: lon, hoogte: grond ? nil : (a["alt_baro"] as? Int) ?? (a["alt_baro"] as? Double).map { Int($0) },
                         grond: grond, snelheid: a["gs"] as? Double, gezien: nu.addingTimeInterval(-gezien))
  }

  /// Agenda, Schiphol en de positie samen. Schiphol wint voor tijden, gate en stand; de agenda vult aan; de positie zegt
  /// alleen "in de lucht" of "op de grond" als Schiphol niets weet.
  static func samen(agenda: VluchtStand?, schiphol: VluchtStand?, positie: VluchtPositie?, nummer: VluchtNummer, datum: String, nu: Date) -> VluchtStand {
    var s = schiphol ?? agenda ?? VluchtStand(nummer: nummer, datum: datum, opgehaald: nu)
    if let a = agenda, schiphol != nil {
      s.van = s.van ?? a.van; s.naar = s.naar ?? a.naar
      if s.vertrekGepland == nil { s.vertrekGepland = a.vertrekGepland }
      if s.aankomstGepland == nil { s.aankomstGepland = a.aankomstGepland }
      s.bronnen = [.agenda] + s.bronnen
    }
    s.opgehaald = nu
    if let p = positie {
      s.positie = p
      s.bronnen.append(.adsb)
      if schiphol == nil || s.fase == .onbekend || s.fase == .gepland || s.fase == .vertrokken || s.fase == .vertraagd {
        if !p.grond { s.fase = .inDeLucht }
        else if s.fase == .inDeLucht { s.fase = .geland }
      }
    } else if schiphol == nil, s.fase == .onbekend, agenda != nil {
      s.fase = .gepland
    }
    return s
  }

  // MARK: volgen

  /// Eén ronde: de nieuwe stand vergelijken met wat je al hoorde. Eén melding met alles wat nieuw is, of geen. Klaar
  /// (geland, geannuleerd, omgeleid, of meer dan 6 uur na de laatste bekende tijd): de wacht stopt (nil).
  /// `nieuw` nil: ophalen lukte niet; dan blijft alles zoals het was.
  static func wachtStap(_ w: VluchtWacht, nieuw: VluchtStand?, nu: Date) -> (wacht: VluchtWacht?, melding: String?) {
    let eind = [w.stand.aankomstEcht, w.stand.aankomstVerwacht, w.stand.aankomstGepland, w.stand.vertrekVerwacht.map { $0.addingTimeInterval(14 * 3600) },
                w.stand.vertrekGepland.map { $0.addingTimeInterval(14 * 3600) }].compactMap { $0 }.first
    guard let n = nieuw else {
      if let eind, nu > eind.addingTimeInterval(6 * 3600) { return (nil, nil) }
      if eind == nil, nu.timeIntervalSince(w.sinds) > 2 * 86400 { return (nil, nil) }
      return (w, nil)
    }
    var gemeld = w.gemeld, delen: [String] = []
    let naam = n.nummer.naam
    func een(_ sleutel: String, _ zin: String) { guard !gemeld.contains(sleutel) else { return }; gemeld.append(sleutel); delen.append(zin) }
    let oud = w.stand
    if n.fase == .geannuleerd { een("geannuleerd", L("\(naam) is geannuleerd.", "\(naam) is cancelled.", "\(naam) ist annulliert.")) }
    else if n.fase == .omgeleid { een("omgeleid", L("\(naam) wordt omgeleid naar een ander vliegveld.", "\(naam) is being diverted to another airport.", "\(naam) wird zu einem anderen Flughafen umgeleitet.")) }
    else if n.fase == .geland {
      let t = (n.aankomstEcht ?? n.aankomstVerwacht).map { L(" om \(uur($0))", " at \(uur($0))", " um \(uur($0))") } ?? ""
      een("geland", L("\(naam) is geland\(t).", "\(naam) has landed\(t).", "\(naam) ist gelandet\(t)."))
    } else {
      // Vertraging: een melding vanaf 15 minuten, en daarna alleen als hij 15 minuten of meer verschuift (beide kanten op).
      let v = n.vertraging, vorige = gemeld.compactMap { $0.hasPrefix("vertraging:") ? Int($0.dropFirst(11)) : nil }.last ?? 0
      if (v >= 15 && abs(v - vorige) >= 15) || (vorige >= 15 && v < 5) {
        gemeld.removeAll { $0.hasPrefix("vertraging:") }; gemeld.append("vertraging:\(v)")
        if v < 5 { delen.append(L("\(naam) is weer op tijd.", "\(naam) is back on time.", "\(naam) ist wieder pünktlich.")) }
        else {
          let wanneer = (n.vertrekVerwacht ?? n.aankomstVerwacht).map { L(", nu \(uur($0))", ", now \(uur($0))", ", jetzt \(uur($0))") } ?? ""
          delen.append(L("\(naam) heeft \(v) min vertraging\(wanneer).", "\(naam) is \(v) min late\(wanneer).", "\(naam) hat \(v) Min. Verspätung\(wanneer)."))
        }
      }
      // Gate: de eerste keer dat hij bekend is, en elke wissel.
      if let g = n.gate, g != oud.gate || !gemeld.contains("gate:\(g)") {
        let wissel = oud.gate != nil && oud.gate != g && gemeld.contains("gate:\(oud.gate!)")
        een("gate:\(g)", wissel ? L("Gatewissel: \(naam) vertrekt nu van gate \(g), niet \(oud.gate!).", "Gate change: \(naam) now leaves from gate \(g), not \(oud.gate!).", "Gatewechsel: \(naam) fliegt jetzt von Gate \(g), nicht \(oud.gate!).")
                                : L("\(naam) vertrekt van gate \(g).", "\(naam) leaves from gate \(g).", "\(naam) fliegt von Gate \(g)."))
      }
      if n.fase == .boarding { een("boarding", L("Boarding voor \(naam) is begonnen.", "Boarding for \(naam) has started.", "Das Boarding für \(naam) hat begonnen.")) }
      if n.fase == .gateDicht { een("gatedicht", L("De gate van \(naam) gaat dicht.", "The gate for \(naam) is closing.", "Das Gate für \(naam) schließt.")) }
    }
    let nieuwW = VluchtWacht(stand: n, gemeld: gemeld, sinds: w.sinds)
    let zin = delen.isEmpty ? nil : delen.joined(separator: " ")
    if n.klaar { return (nil, zin) }
    if let eind, nu > eind.addingTimeInterval(6 * 3600) { return (nil, zin) }
    return (nieuwW, zin)
  }

  /// Wanneer iOS de app weer mag wekken: rond 3 uur, 90, 45, 20 en 5 minuten voor vertrek, rond de landing, en anders
  /// elk kwartier zolang hij vliegt. Nil: niets te volgen.
  static func volgende(_ w: VluchtWacht, nu: Date) -> Date? {
    let s = w.stand
    var momenten: [Date] = []
    if let v = s.vertrekVerwacht ?? s.vertrekGepland { momenten += [180, 90, 45, 20, 5].map { v.addingTimeInterval(-Double($0) * 60) } }
    if let a = s.aankomstVerwacht ?? s.aankomstGepland { momenten += [a.addingTimeInterval(-15 * 60), a.addingTimeInterval(10 * 60)] }
    if let m = momenten.sorted().first(where: { $0 > nu.addingTimeInterval(60) }) { return m }
    return nu.addingTimeInterval(15 * 60)
  }

  static func uur(_ d: Date) -> String {
    let c = Calendar.current.dateComponents([.hour, .minute], from: d)
    return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
  }

  /// "Gepland", "Boarding", …: de stand op de kaart.
  static func naam(_ f: VluchtStand.Fase) -> String {
    switch f {
    case .gepland: L("Gepland", "Scheduled", "Geplant")
    case .vertraagd: L("Vertraagd", "Delayed", "Verspätet")
    case .boarding: "Boarding"
    case .gateDicht: L("Gate dicht", "Gate closed", "Gate geschlossen")
    case .vertrokken: L("Vertrokken", "Departed", "Abgeflogen")
    case .inDeLucht: L("In de lucht", "In the air", "In der Luft")
    case .geland: L("Geland", "Landed", "Gelandet")
    case .geannuleerd: L("Geannuleerd", "Cancelled", "Annulliert")
    case .omgeleid: L("Omgeleid", "Diverted", "Umgeleitet")
    case .onbekend: L("Stand onbekend", "Status unknown", "Status unbekannt")
    }
  }

  /// Een vlucht uit een agenda-afspraak: KLM en Transavia zetten "KL 1234 Amsterdam - Barcelona" in de titel of de notitie.
  static func uitAgenda(titel: String, notitie: String, plek: String, begin: Date, eind: Date) -> VluchtStand? {
    let alles = [titel, plek, notitie].joined(separator: " \n ")
    // In de agenda staat geen vraag; het woord "vlucht" of "flight" hoeft er niet in (Transavia: "HV 5131 AMS-AGP").
    guard let n = herken(alles + " vlucht") else { return nil }
    var s = VluchtStand(nummer: n, datum: datum(begin), opgehaald: begin)
    s.vertrekGepland = begin; s.aankomstGepland = eind > begin ? eind : nil
    let rx = try! NSRegularExpression(pattern: #"(?<![A-Za-z])([A-Z]{3})\s?(?:-|–|→|>)\s?([A-Z]{3})(?![A-Za-z])"#)
    if let m = rx.firstMatch(in: alles, range: NSRange(alles.startIndex..., in: alles)), let a = Range(m.range(at: 1), in: alles), let b = Range(m.range(at: 2), in: alles) {
      s.van = String(alles[a]); s.naar = String(alles[b])
    }
    s.bronnen = [.agenda]; s.fase = .gepland
    return s
  }
}
