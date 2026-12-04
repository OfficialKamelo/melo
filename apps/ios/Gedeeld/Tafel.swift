// Een tafel reserveren van begin tot eind (17 nov 2026, stap 1 van het ontwerp van de maker). Eén route voor chat en
// Opdrachten (Vraag Melo): dezelfde zin geeft hetzelfde voorstel.
//   1. Herkennen: Reizen.herken (restaurant, plaats, dag, tijd, personen). Geen model nodig; Gemma mag later velden
//      voorstellen, maar de code beslist.
//   2. Wat ontbreekt: precies één gerichte vraag (dag, plaats of restaurant, aantal personen, welk restaurant bij twee).
//   3. Beschikbaarheid komt alleen van de dienst (ReserveringsDienst). Geen tijd genoemd: Melo noemt de echte tijdsloten.
//      Tijd niet vrij: de dichtstbijzijnde echte tijdsloten, nooit een verzonnen tijd.
//   4. Tijden in de tijdzone van het restaurant (Calendar met die tijdzone): 19:00 in Lissabon blijft 19:00 daar, ook rond
//      de overgang naar zomer- of wintertijd.
//   5. Voorstel: één Actievoorstel (Taakvoorstel.swift) met restaurant, vestiging, datum, lokale tijd, personen, aanbetaling en
//      annuleringsvoorwaarden. De kaart wordt uit die velden gebouwd.
//   6. Uitvoeren (TafelUitvoerder): akkoord controleren, beschikbaarheid opnieuw controleren (veranderd = nieuwe kaart),
//      journaal naar bezig met een idempotentiesleutel, dan pas de dienst. Bevestigd = referentie. Verbinding weg = status
//      opvragen, anders "uitkomst onbekend"; nooit een tweede automatische poging.
// TestRestaurants is de enige dienst tot er een echte aanbieder gekoppeld is (stap 3). Alleen Foundation, met Reizen.swift
// en Talen.swift. Hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-tafel.sh.
import Foundation

struct Restaurant: Codable, Equatable, Sendable {
  var id: String
  var naam: String
  var vestiging: String
  var plaats: String
  /// IANA, bijvoorbeeld "Europe/Amsterdam".
  var tijdzone: String
}

struct Tijdslot: Codable, Equatable, Sendable {
  var id: String
  var begin: Date
  var personen: Int
  var aanbetaling: Int = 0          // centen
  var annulering: String = ""
}

struct Boeking: Codable, Equatable, Sendable {
  var referentie: String
  var slotID: String
  var sleutel: String
}

enum DienstFout: Error, Equatable {
  /// Verbinding weg ná het versturen: de dienst kan het wel of niet gekregen hebben.
  case verbindingWeg
  /// De dienst weigerde (slot weg, te veel personen).
  case geweigerd(String)
}

/// Een gekoppelde aanbieder: beschikbaarheid, reserveren met een idempotentiesleutel, en de status opvragen.
protocol ReserveringsDienst: AnyObject, Sendable {
  var naam: String { get }
  func zoek(naam: String?, plaats: String?) async throws -> [Restaurant]
  /// Tijdsloten op een dag (jaar, maand, dag in de tijdzone van het restaurant).
  func tijdsloten(_ r: Restaurant, dag: DateComponents, personen: Int) async throws -> [Tijdslot]
  func reserveer(_ r: Restaurant, slot: Tijdslot, personen: Int, sleutel: String) async throws -> Boeking
  /// De boeking bij deze sleutel, of nil als de dienst hem niet kent.
  func status(sleutel: String) async throws -> Boeking?
}

enum TafelTaak {
  enum Plan: Equatable, Sendable {
    /// Eén gerichte vraag; `opties` zijn echte tijdsloten of restaurants als die er zijn.
    case vraag(String, opties: [String])
    case voorstel(Actievoorstel)
    /// Geen gekoppelde aanbieder: de oude route (Open in Kaarten, een reserveringstekst).
    case geenDienst
  }

  /// Wat Melo van jou weet en mag gebruiken (Over jou): een plaats als je die niet noemt. Meer niet.
  struct Voorkeur: Sendable, Equatable { var plaats: String? = nil }

  /// De hele planning. `taakID` en `nu` komen van buiten, zodat chat en Opdrachten alleen daarin verschillen.
  static func plan(_ vraag: String, taakID: String, nu: Date, dienst: ReserveringsDienst?, voorkeur: Voorkeur = .init(),
                   uitvoerder: String = "iphone", versie: Int = 1, kalender: Calendar = .current) async -> Plan? {
    guard let v = Reizen.herken(vraag, nu: nu), v.soort == .tafel else { return nil }
    guard let dienst else { return .geenDienst }
    // Dag: een dubbelzinnige of ontbrekende dag is een vraag, nooit een gok.
    guard let heen = v.heen else { return .vraag(L("Voor welke dag wil je de tafel?", "Which day do you want the table for?", "Für welchen Tag möchtest du den Tisch?"), opties: []) }
    let plaats = v.naar?.naam ?? voorkeur.plaats
    guard v.restaurant != nil || plaats != nil else {
      return .vraag(L("In welke plaats, of bij welk restaurant?", "In which town, or at which restaurant?", "In welchem Ort oder bei welchem Restaurant?"), opties: [])
    }
    guard let personen = v.personen, personen > 0 else {
      return .vraag(L("Voor hoeveel personen?", "For how many people?", "Für wie viele Personen?"), opties: [])
    }
    let gevonden = (try? await dienst.zoek(naam: v.restaurant, plaats: plaats)) ?? []
    guard !gevonden.isEmpty else {
      return .vraag(L("Ik vind dat restaurant niet bij \(dienst.naam). Welk restaurant bedoel je?", "I can't find that restaurant at \(dienst.naam). Which one do you mean?", "Ich finde das Restaurant nicht bei \(dienst.naam). Welches meinst du?"), opties: [])
    }
    guard gevonden.count == 1, let r = gevonden.first else {
      let opties = gevonden.prefix(6).map { "\($0.naam) (\($0.vestiging))" }
      if Set(gevonden.map(\.naam)).count == 1, let n = gevonden.first?.naam {
        return .vraag(L("Welke vestiging van \(n)?", "Which \(n) location?", "Welche Filiale von \(n)?"), opties: opties)
      }
      return .vraag(L("Welk restaurant bedoel je?", "Which restaurant do you mean?", "Welches Restaurant meinst du?"), opties: opties)
    }
    // De dag zoals jij hem bedoelt (jouw kalender), als jaar-maand-dag in de tijdzone van het restaurant.
    var dag = kalender.dateComponents([.year, .month, .day], from: heen)
    let tz = TimeZone(identifier: r.tijdzone) ?? kalender.timeZone
    dag.timeZone = tz
    let sloten = ((try? await dienst.tijdsloten(r, dag: dag, personen: personen)) ?? []).filter { $0.personen >= personen }.sorted { $0.begin < $1.begin }
    var rk = Calendar(identifier: .gregorian); rk.timeZone = tz
    let tijd = { (d: Date) in String(format: "%02d:%02d", rk.component(.hour, from: d), rk.component(.minute, from: d)) }
    guard !sloten.isEmpty else {
      return .vraag(L("\(r.naam) heeft op die dag geen tafel voor \(personen). Wil je een andere dag?", "\(r.naam) has no table for \(personen) that day. Another day?", "\(r.naam) hat an dem Tag keinen Tisch für \(personen). Ein anderer Tag?"), opties: [])
    }
    guard let uur = v.uur else {
      return .vraag(L("Hoe laat? Vrij bij \(r.naam):", "What time? Free at \(r.naam):", "Um wie viel Uhr? Frei bei \(r.naam):"), opties: sloten.prefix(4).map { tijd($0.begin) })
    }
    // De gevraagde tijd als lokale tijd van het restaurant op die dag.
    var g = dag; g.hour = uur; g.minute = v.minuut
    guard let gevraagd = rk.date(from: g), let slot = sloten.first(where: { abs($0.begin.timeIntervalSince(gevraagd)) < 60 }) else {
      let dichtbij = sloten.sorted { abs($0.begin.timeIntervalSince(rk.date(from: g) ?? $0.begin)) < abs($1.begin.timeIntervalSince(rk.date(from: g) ?? $1.begin)) }
      return .vraag(L("Om \(String(format: "%02d:%02d", uur, v.minuut)) is er geen tafel. Wel om:", "No table at \(String(format: "%02d:%02d", uur, v.minuut)). Free at:", "Um \(String(format: "%02d:%02d", uur, v.minuut)) gibt es keinen Tisch. Frei um:"),
                    opties: dichtbij.prefix(3).sorted { $0.begin < $1.begin }.map { tijd($0.begin) })
    }
    return .voorstel(voorstel(r, slot: slot, personen: personen, dienst: dienst.naam, taakID: taakID, nu: nu, uitvoerder: uitvoerder, versie: versie))
  }

  static func voorstel(_ r: Restaurant, slot: Tijdslot, personen: Int, dienst: String, taakID: String, nu: Date, uitvoerder: String, versie: Int) -> Actievoorstel {
    var rk = Calendar(identifier: .gregorian); rk.timeZone = TimeZone(identifier: r.tijdzone) ?? .current
    let c = rk.dateComponents([.year, .month, .day, .hour, .minute], from: slot.begin)
    let velden = [
      "dienst": dienst, "restaurant_id": r.id, "restaurant": r.naam, "vestiging": r.vestiging, "plaats": r.plaats,
      "tijdzone": r.tijdzone, "slot_id": slot.id, "begin_utc": String(Int(slot.begin.timeIntervalSince1970)),
      "datum": String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!), "datum_tekst": datumTekst(slot.begin, tijdzone: rk.timeZone),
      "tijd": String(format: "%02d:%02d", c.hour!, c.minute!),
      "personen": String(personen), "aanbetaling": Centen.tekst(slot.aanbetaling), "annulering": slot.annulering,
    ]
    let knop = personen == 1 ? L("Reserveer voor 1 persoon", "Book for 1 person", "Für 1 Person reservieren")
                             : L("Reserveer voor \(personen) personen", "Book for \(personen) people", "Für \(personen) Personen reservieren")
    return Actievoorstel(taakID: taakID, soort: .tafel, versie: versie, uitvoerder: uitvoerder, velden: velden, knop: knop, gemaakt: nu)
  }

  /// "vrijdag 20 november" (17 nov, de maker zag 2026-11-20 op de kaart): in de taal van de app en de tijdzone van het restaurant.
  static func datumTekst(_ d: Date, tijdzone: TimeZone) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: L("nl_NL", "en_GB", "de_DE")); f.timeZone = tijdzone; f.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
    return f.string(from: d)
  }

  /// Een vraag met opties: elke optie op een eigen regel (17 nov: niet alles op één regel).
  static func vraagTekst(_ z: String, opties: [String]) -> String {
    opties.isEmpty ? z : z + "\n" + opties.map { "• " + $0 }.joined(separator: "\n")
  }

  /// Een kort antwoord op Melo's vraag ("19:00", "Troef", "Zuid", "vrijdag") wordt samen met de vorige vraag één nieuwe vraag.
  /// Past het antwoord op meer dan één optie ("Troef" bij Centrum en Zuid), dan kiest Melo niet: de planner vraagt opnieuw.
  static func vervolg(_ vorige: String, opties: [String], antwoord t: String) -> String? {
    let kaal = t.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    guard !kaal.isEmpty, kaal.count <= 60 else { return nil }
    let k = kaal.lowercased()
    func zonderTijd(_ t: String) -> String {
      t.replacingOccurrences(of: #"\s+om\s+\d{1,2}([:.]\d{2})?(\s*uur)?"#, with: "", options: [.regularExpression, .caseInsensitive])
    }
    if kaal.range(of: #"^(om\s+)?\d{1,2}([:.]\d{2})?(\s*uur)?$"#, options: [.regularExpression, .caseInsensitive]) != nil {
      return zonderTijd(vorige) + " om " + kaal.replacingOccurrences(of: "om ", with: "")
    }
    // Restaurantopties "Troef (Zuid)": precies, of het enige dat het antwoord bevat.
    let schoon = { (o: String) in o.replacingOccurrences(of: " (", with: " ").replacingOccurrences(of: ")", with: "") }
    let exact = opties.filter { $0.lowercased() == k || schoon($0).lowercased() == k }
    let bevat = opties.filter { schoon($0).lowercased().contains(k) }
    if let o = exact.count == 1 ? exact.first : (bevat.count == 1 ? bevat.first : nil) {
      if o.range(of: #"^\d{2}:\d{2}$"#, options: .regularExpression) != nil { return zonderTijd(vorige) + " om " + o }
      return vorige.replacingOccurrences(of: #"\s+bij\s+.*?(?=\s+(om|op|voor|in|morgen|vrijdag)\b|$)"#, with: "", options: .regularExpression) + " bij " + schoon(o)
    }
    // Meer dan één optie past: niet kiezen; de planner vraagt het opnieuw met alleen die opties.
    if bevat.count > 1, !vorige.lowercased().contains(" bij ") { return vorige + " bij " + kaal }
    if bevat.count > 1 { return vorige }
    return vorige + " " + kaal
  }

  /// De regels op de kaart, alleen uit de velden van het voorstel.
  static func kaartRegels(_ v: Actievoorstel) -> [String] {
    let f = v.velden
    return ["\(f["restaurant"] ?? ""), \(f["vestiging"] ?? "")", "\(f["datum_tekst"] ?? f["datum"] ?? "") om \(f["tijd"] ?? "")",
            "\(f["personen"] ?? "") personen", "Aanbetaling: \(f["aanbetaling"] ?? "")", f["annulering"] ?? ""].filter { !$0.isEmpty }
  }
}

/// De uitvoerder: alleen hij kan reserveren, alleen met een geldig akkoord op precies dit voorstel.
final class TafelUitvoerder: @unchecked Sendable {
  enum Uitkomst: Equatable, Sendable {
    case bevestigd(referentie: String)
    case uitkomstOnbekend
    /// Het aanbod veranderde: nieuwe kaart nodig, niets gereserveerd.
    case nieuweKaart(String)
    /// Al bezig of klaar (dubbeltik), niets nieuws gedaan.
    case alBezig
    case geweigerd(String)
  }
  let dienst: ReserveringsDienst
  let journaal: Taakjournaal
  let publiek: Data
  let ik: String
  private let slot = NSLock()
  private var gebruikt: Set<String> = []

  init(dienst: ReserveringsDienst, journaal: Taakjournaal, publiek: Data, ik: String = "iphone") {
    self.dienst = dienst; self.journaal = journaal; self.publiek = publiek; self.ik = ik
  }

  func voerUit(_ v: Actievoorstel, _ a: Akkoord, nu: Date = Date()) async -> Uitkomst {
    // 1. Het akkoord: precies dit voorstel, deze uitvoerder, niet verlopen, niet eerder gebruikt, handtekening klopt.
    let g = slot.withLock { gebruikt }
    switch a.controleer(v, publiek: publiek, uitvoerder: ik, nu: nu, gebruikt: g) {
    case .goed: break
    case .alGebruikt: return .alBezig
    case let o: return .geweigerd("akkoord: \(o)")
    }
    // 2. Het journaal kent dit voorstel, met dezelfde afdruk, en wacht op akkoord.
    guard let j = try? journaal.lees(v.taakID), j.afdruk == v.afdruk else { return .geweigerd("onbekend voorstel") }
    guard j.toestand == .wacht_op_akkoord else { return j.toestand == .bevestigd ? .bevestigd(referentie: j.extern ?? "") : .alBezig }
    // 3. Beschikbaarheid van nu: hetzelfde slot, dezelfde tijd, dezelfde aanbetaling. Anders een nieuwe kaart.
    let f = v.velden
    guard let rid = f["restaurant_id"], let sid = f["slot_id"], let tz = f["tijdzone"], let p = Int(f["personen"] ?? ""),
          let beginS = f["begin_utc"].flatMap(Double.init) else { return .geweigerd("voorstel onvolledig") }
    let r = Restaurant(id: rid, naam: f["restaurant"] ?? "", vestiging: f["vestiging"] ?? "", plaats: f["plaats"] ?? "", tijdzone: tz)
    var rk = Calendar(identifier: .gregorian); rk.timeZone = TimeZone(identifier: tz) ?? .current
    var dag = rk.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: beginS)); dag.timeZone = rk.timeZone
    let nuSloten = (try? await dienst.tijdsloten(r, dag: dag, personen: p)) ?? []
    guard let s = nuSloten.first(where: { $0.id == sid }), Int(s.begin.timeIntervalSince1970) == Int(beginS),
          Centen.tekst(s.aanbetaling) == f["aanbetaling"], s.annulering == (f["annulering"] ?? ""), s.personen >= p else {
      _ = try? journaal.naar(v.taakID, .verouderd, reden: "aanbod veranderd", nu: nu)
      return .nieuweKaart(L("Het aanbod is veranderd. Ik heb niets gereserveerd; je krijgt een nieuwe kaart.", "The offer changed. Nothing was booked; you'll get a new card.", "Das Angebot hat sich geändert. Nichts reserviert; du bekommst eine neue Karte."))
    }
    // 4. Eén keer: de sleutel staat in het journaal vóór het verzoek. Lukt dit niet, dan was een andere tik eerder.
    let sleutel = "melo-\(v.taakID)-v\(v.versie)"
    guard (try? journaal.begin(v.taakID, afdruk: v.afdruk, sleutel: sleutel, nu: nu)) == true else { return .alBezig }
    slot.withLock { _ = gebruikt.insert(a.nonce) }
    // 5. De dienst. Bevestigd alleen met een referentie van de dienst.
    do {
      let b = try await dienst.reserveer(r, slot: s, personen: p, sleutel: sleutel)
      _ = try? journaal.naar(v.taakID, .bevestigd, extern: b.referentie, nu: nu)
      return .bevestigd(referentie: b.referentie)
    } catch DienstFout.verbindingWeg {
      return await naVerbindingWeg(v.taakID, sleutel: sleutel, nu: nu)
    } catch DienstFout.geweigerd(let z) {
      _ = try? journaal.naar(v.taakID, .mislukt, reden: z, nu: nu)
      return .geweigerd(z)
    } catch {
      return await naVerbindingWeg(v.taakID, sleutel: sleutel, nu: nu)
    }
  }

  /// Na een verbroken verbinding: eerst de status. Geen uitsluitsel = uitkomst onbekend; nooit opnieuw reserveren.
  func naVerbindingWeg(_ id: String, sleutel: String, nu: Date) async -> Uitkomst {
    if let b = try? await dienst.status(sleutel: sleutel) {
      _ = try? journaal.naar(id, .bevestigd, extern: b.referentie, reden: "bevestigd na statusvraag", nu: nu)
      return .bevestigd(referentie: b.referentie)
    }
    _ = try? journaal.naar(id, .uitkomst_onbekend, reden: "geen uitsluitsel", nu: nu)
    return .uitkomstOnbekend
  }

  /// Na een herstart: elke taak met uitkomst onbekend krijgt één statusvraag. Nooit een nieuw verzoek.
  func hervat(nu: Date = Date()) async -> [String: Uitkomst] {
    var uit: [String: Uitkomst] = [:]
    for t in (try? journaal.open()) ?? [] where t.soort == Actievoorstel.Soort.tafel.rawValue {
      if t.toestand == .uitkomst_onbekend || t.toestand == .bezig, let s = t.sleutel {
        if t.toestand == .bezig { _ = try? journaal.naar(t.id, .uitkomst_onbekend, reden: "herstart tijdens versturen", nu: nu) }
        uit[t.id] = await naVerbindingWeg(t.id, sleutel: s, nu: nu)
      }
    }
    return uit
  }

  /// Annuleer op de kaart: niets naar de dienst.
  func annuleer(_ id: String, nu: Date = Date()) { _ = try? journaal.naar(id, .geannuleerd, nu: nu) }
}

// MARK: - De testdienst (tot er een echte aanbieder is)

/// Restaurants en tijdsloten uit testgegevens. Alleen in toetsen en proefbouwen (TafelProef.aan); nooit in een release.
final class TestRestaurants: ReserveringsDienst, @unchecked Sendable {
  let naam = "Testrestaurants"
  private let lk = NSLock()
  var restaurants: [Restaurant] = [
    Restaurant(id: "kas", naam: "De Kas", vestiging: "Kamerlingh Onneslaan 3", plaats: "Amsterdam", tijdzone: "Europe/Amsterdam"),
    Restaurant(id: "rijks", naam: "Rijks", vestiging: "Museumstraat 2", plaats: "Amsterdam", tijdzone: "Europe/Amsterdam"),
    Restaurant(id: "troef-a", naam: "Troef", vestiging: "Centrum", plaats: "Amsterdam", tijdzone: "Europe/Amsterdam"),
    Restaurant(id: "troef-b", naam: "Troef", vestiging: "Zuid", plaats: "Amsterdam", tijdzone: "Europe/Amsterdam"),
    Restaurant(id: "taberna", naam: "Taberna", vestiging: "Bairro Alto", plaats: "Lissabon", tijdzone: "Europe/Lisbon"),
  ]
  /// Tijden per restaurant (lokale tijd); per dag hetzelfde.
  var tijden: [String: [(Int, Int)]] = ["kas": [(18, 0), (19, 0), (20, 30)], "rijks": [(18, 30), (21, 0)], "troef-a": [(19, 0)], "troef-b": [(19, 0)], "taberna": [(19, 0), (20, 0)]]
  var aanbetaling: [String: Int] = ["kas": 1000]
  /// Voor toetsen: de volgende reservering verliest de verbinding ná het versturen (wel geboekt of niet).
  var verbindingWegNaVersturen: (geboekt: Bool, aan: Bool) = (false, false)
  private(set) var boekingen: [String: Boeking] = [:]
  private(set) var reserveerAanroepen = 0
  var aantalBoekingen: Int { lk.withLock { boekingen.count } }

  func zoek(naam: String?, plaats: String?) async throws -> [Restaurant] {
    let n = naam?.lowercased().trimmingCharacters(in: .whitespaces), p = plaats?.lowercased()
    return restaurants.filter { r in
      (n == nil || r.naam.lowercased() == n || "\(r.naam) \(r.vestiging)".lowercased() == n || r.naam.lowercased().hasPrefix(n! + " ") && "\(r.naam) \(r.vestiging)".lowercased().hasPrefix(n!))
        && (p == nil || r.plaats.lowercased() == p || n != nil)
    }.filter { r in n != nil || p != nil }
  }
  func tijdsloten(_ r: Restaurant, dag: DateComponents, personen: Int) async throws -> [Tijdslot] {
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: r.tijdzone)!
    return (tijden[r.id] ?? []).compactMap { u in
      var c = DateComponents(); c.year = dag.year; c.month = dag.month; c.day = dag.day; c.hour = u.0; c.minute = u.1
      guard let d = k.date(from: c) else { return nil }
      let id = "\(r.id)-\(dag.year!)\(String(format: "%02d%02d", dag.month!, dag.day!))-\(String(format: "%02d%02d", u.0, u.1))"
      let bezet = lk.withLock { boekingen.values.contains { $0.slotID == id } }
      return bezet ? nil : Tijdslot(id: id, begin: d, personen: 6, aanbetaling: aanbetaling[r.id] ?? 0, annulering: "Gratis annuleren tot 24 uur vooraf")
    }
  }
  func reserveer(_ r: Restaurant, slot: Tijdslot, personen: Int, sleutel: String) async throws -> Boeking {
    try lk.withLock {
      reserveerAanroepen += 1
      // Idempotent: dezelfde sleutel geeft dezelfde boeking, nooit een tweede.
      if let b = boekingen[sleutel] { return b }
      guard !boekingen.values.contains(where: { $0.slotID == slot.id }) else { throw DienstFout.geweigerd("tijdslot bezet") }
      let w = verbindingWegNaVersturen
      verbindingWegNaVersturen = (false, false)
      if w.aan && !w.geboekt { throw DienstFout.verbindingWeg }
      let b = Boeking(referentie: "TR-\(boekingen.count + 1001)", slotID: slot.id, sleutel: sleutel)
      boekingen[sleutel] = b
      if w.aan { throw DienstFout.verbindingWeg }
      return b
    }
  }
  func status(sleutel: String) async throws -> Boeking? { lk.withLock { boekingen[sleutel] } }
  /// Voor toetsen: het slot verandert (andere aanbetaling).
  func verander(_ id: String, aanbetaling c: Int) { lk.withLock { aanbetaling[id] = c } }
}

/// Alleen in Debug en toetsen (App Store 2.5.19: geen testvlaggen in release).
enum TafelProef {
  static var aan: Bool {
#if MELO_TAFELTEST
    // Alleen de proefbouw voor Robin's iPhone (TAFEL=1 ./iphone.sh), nooit TestFlight of de App Store.
    true
#elseif DEBUG || TOETS
    ProcessInfo.processInfo.arguments.contains("-tafelTest") || ProcessInfo.processInfo.environment["MELO_TAFEL_TEST"] != nil
#else
    false
#endif
  }
  nonisolated(unsafe) static let dienst: ReserveringsDienst? = aan ? TestRestaurants() : nil
}
