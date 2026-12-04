// Boekingen uit mail (18 nov 2026: "voeg dit toe", functie 1 van "Melo: 8 nieuwe dagelijkse functies"). Een
// bevestiging van een vlucht, hotel, restaurant, afspraak of kaartje wordt een kaart "Zet erin". Hier alleen de regels,
// zonder agenda of model: de code leest de datum, de tijd, de plek en de code. Een kaart alleen als alles zeker is:
//   - de mail bevestigt iets (bevestiging, reservering, boeking, ticket, afspraak), en is geen annulering of reclame;
//   - precies één dag in de toekomst (binnen 400 dagen), of bij een hotel een aankomst- en vertrekdag;
//   - de tijd staat letterlijk bij die dag (BronZin.tijdBij). Geen tijd: een kaart voor de hele dag, behalve bij een
//     vlucht of restaurant (die hebben altijd een tijd: zonder tijd is de mail te onduidelijk, dus geen kaart).
// Nooit een datum of tijd die niet in de mail staat. Alleen Foundation, gedeeld door iPhone en Mac. Toets: sh toets-dagfuncties.sh.
import Foundation

enum Boekingen {
  enum Soort: String, Codable, Sendable { case vlucht, hotel, restaurant, afspraak, kaartje }

  struct Boeking: Equatable, Codable, Sendable {
    var soort: Soort
    /// "Vlucht KL1234", "Hotel: Pestana Palace", "Restaurant: De Kas", "Afspraak: Tandarts Smit", "Coldplay".
    var titel: String
    /// Begin. Zonder tijd: het begin van de dag.
    var begin: Date
    var metTijd: Bool
    /// Duur in minuten. Hotel: van aankomst tot vertrek in hele dagen (zie `tot`).
    var minuten: Int
    /// Laatste dag bij een hotel. Anders nil.
    var tot: Date?
    /// Adres zoals in de mail, of "".
    var plek: String
    /// Boekingscode zoals in de mail.
    var code: String?
    /// Melding zoveel seconden vooraf.
    var vooraf: TimeInterval
    /// Voor de notitie: code en de zin uit de mail.
    var notitie: String
  }

  /// Hooguit zo ver vooruit: verder weg is meestal een datum in de kleine lettertjes.
  static let maxDagenVooruit = 400

  static let bevestigRx = try! NSRegularExpression(pattern:
    #"\b(bevestig\w*|reservering\w*|reservatie\w*|boeking\w*|geboekt|e-?ticket\w*|tickets?|toegangsbewijs\w*|afspraak is (gemaakt|ingepland|bevestigd)|je afspraak|uw afspraak|check-?in|confirm\w*|booking\w*|booked|reservation\w*|itinerary|appointment|best(ä|ae)tig\w*|buchung\w*|gebucht|reservierung\w*|termin)\b"#,
    options: [.caseInsensitive])
  static let annuleerRx = try! NSRegularExpression(pattern:
    #"\b(geannuleerd|annulering|afgezegd|vervalt|cancel+ed|cancellation|storniert|stornierung|abgesagt)\b"#, options: [.caseInsensitive])
  /// Reclame: een aanbieding zonder code is geen boeking.
  static let reclameRx = try! NSRegularExpression(pattern:
    #"\b(aanbieding\w*|korting|boek nu|reserveer nu|nieuwsbrief|uitschrijven|book now|newsletter|unsubscribe|angebot\w*|jetzt buchen)\b"#,
    options: [.caseInsensitive])
  static let codeRx = try! NSRegularExpression(pattern:
    #"(?:boekingscode|boekingsnummer|reserveringsnummer|reserveringscode|bevestigingsnummer|bevestigingscode|ordernummer|booking (?:reference|code|number)|confirmation (?:number|code)|reservation (?:number|code)|PNR|buchungsnummer|buchungscode|reservierungsnummer)\s*[:#]?\s*([A-Z0-9][A-Z0-9-]{3,13})\b"#,
    options: [.caseInsensitive])
  static let vluchtRx = try! NSRegularExpression(pattern: #"\b(KL|HV|TO|U2|FR|LH|BA|AF|SN|LX|OS|IB|VY|TP|SK|AY|EI|W6|EW|DL|UA|AA|EK|QR|TK)\s?(\d{2,4})\b"#)
  static let hotelRx = try! NSRegularExpression(pattern: #"\b(hotel|check-?in|aankomst|inchecken|overnachting\w*|kamer|arrival|hotel stay|anreise|übernachtung\w*)\b"#, options: [.caseInsensitive])
  static let vertrekRx = try! NSRegularExpression(pattern: #"\b(vertrek|check-?out|uitchecken|departure|abreise)\b"#, options: [.caseInsensitive])
  static let restaurantRx = try! NSRegularExpression(pattern: #"\b(tafel|restaurant|diner|lunch|personen|table for|guests|tisch)\b"#, options: [.caseInsensitive])
  static let afspraakRx = try! NSRegularExpression(pattern: #"\b(afspraak|appointment|termin|consult|behandeling)\b"#, options: [.caseInsensitive])
  static let adresRx = try! NSRegularExpression(pattern:
    #"\b[A-Z][\p{L}'.-]+(?:\s[A-Z][\p{L}'.-]+)?(?:straat|laan|weg|plein|gracht|kade|singel|dijk|markt|dreef|hof|steeg|pad|street|road|avenue|straße|strasse|gasse)\s+\d{1,4}[a-zA-Z]?\b"#)

  static let vertrekTijdRx = try! NSRegularExpression(pattern: #"\b(?:vertrek(?:tijd)?|vertrekt|departure|departs|abflug)\b\D{0,12}?(\d{1,2})[:.](\d{2})"#, options: [.caseInsensitive])
  static let aankomstTijdRx = try! NSRegularExpression(pattern: #"\b(?:aankomst(?:tijd)?|arrival|arrives|ankunft)\b\D{0,12}?(\d{1,2})[:.](\d{2})"#, options: [.caseInsensitive])
  /// De klokTijd direct na een woord als "vertrek". Nil: niet (of geen geldige tijd).
  static func klok(na rx: NSRegularExpression, in s: String) -> (uur: Int, minuut: Int)? {
    guard let m = rx.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
          let u = Range(m.range(at: 1), in: s).flatMap({ Int(s[$0]) }), let mi = Range(m.range(at: 2), in: s).flatMap({ Int(s[$0]) }),
          (0..<24).contains(u), (0..<60).contains(mi) else { return nil }
    return (u, mi)
  }

  static func heeft(_ rx: NSRegularExpression, _ s: String) -> Bool {
    rx.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
  }
  static func eerste(_ rx: NSRegularExpression, _ s: String, groep: Int = 0) -> String? {
    guard let m = rx.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let r = Range(m.range(at: groep), in: s) else { return nil }
    return String(s[r])
  }

  /// De boeking in een mail, of nil (dan geen kaart).
  static func lees(_ tekst: String, naam: String, taal: String = MeloTaal.nu.rawValue, nu: Date = Date(),
                   kalender k: Calendar = .current) -> Boeking? {
    guard !tekst.isEmpty, heeft(bevestigRx, tekst), !heeft(annuleerRx, tekst) else { return nil }
    let code = eerste(codeRx, tekst, groep: 1)
    // Reclame zonder code: geen boeking ("Boek nu je vakantie, bevestig je plek").
    if code == nil, heeft(reclameRx, tekst) { return nil }

    let vandaag = k.startOfDay(for: nu)
    let grens = k.date(byAdding: .day, value: maxDagenVooruit, to: vandaag)!
    let alle = BronZin.datums(in: tekst)
    // Unieke dagen in de toekomst, in volgorde van de tekst.
    var dagen: [(d: BronZin.Datum, dag: Date)] = []
    for d in alle {
      guard let dag = BronZin.alsDatum(d, nu: nu, k).map({ k.startOfDay(for: $0) }), dag >= vandaag, dag <= grens else { continue }
      if !dagen.contains(where: { $0.dag == dag }) { dagen.append((d, dag)) }
    }
    // Een datum in het verleden naast de boeking (de besteldatum) is gewoon; twee toekomstige dagen alleen bij een hotel.
    let vlucht = eerste(vluchtRx, tekst).map { $0.replacingOccurrences(of: " ", with: "").uppercased() }
    let soort: Soort =
      vlucht != nil ? .vlucht
      : heeft(hotelRx, tekst) && dagen.count == 2 ? .hotel
      : heeft(restaurantRx, tekst) ? .restaurant
      : heeft(afspraakRx, tekst) ? .afspraak
      : .kaartje
    if soort == .hotel {
      guard dagen.count == 2, dagen[0].dag < dagen[1].dag, heeft(vertrekRx, tekst) || heeft(hotelRx, tekst) else { return nil }
    } else {
      guard dagen.count == 1 else { return nil }
    }
    let (eersteDatum, dag) = dagen[0]
    var tijd = soort == .hotel ? nil : BronZin.tijdBij(eersteDatum, in: tekst, alle: alle).map { (uur: $0.uur, minuut: $0.minuut) }
    // Een vlucht noemt vaak vertrek en aankomst ("Vertrek 07:15, aankomst 09:50"): dan is het vertrek het begin.
    var aankomst: (uur: Int, minuut: Int)? = nil
    if soort == .vlucht {
      if let v = klok(na: vertrekTijdRx, in: tekst) { tijd = v }
      aankomst = klok(na: aankomstTijdRx, in: tekst)
    }
    if tijd == nil, soort == .vlucht || soort == .restaurant { return nil }
    let begin = tijd.flatMap { k.date(bySettingHour: $0.uur, minute: $0.minuut, second: 0, of: dag) } ?? dag
    if tijd != nil, begin < nu { return nil }

    let naamSchoon = naam.trimmingCharacters(in: .whitespacesAndNewlines)
    let titel: String
    switch soort {
    case .vlucht: titel = L("Vlucht", "Flight", "Flug") + " " + (vlucht ?? "")
    case .hotel: titel = L("Hotel", "Hotel", "Hotel") + (naamSchoon.isEmpty ? "" : ": " + naamSchoon)
    case .restaurant: titel = L("Restaurant", "Restaurant", "Restaurant") + (naamSchoon.isEmpty ? "" : ": " + naamSchoon)
    case .afspraak: titel = L("Afspraak", "Appointment", "Termin") + (naamSchoon.isEmpty ? "" : ": " + naamSchoon)
    case .kaartje: titel = naamSchoon.isEmpty ? L("Kaartje", "Ticket", "Ticket") : naamSchoon
    }
    let minuten: Int
    switch soort {
    case .hotel: minuten = 24 * 60
    case .vlucht:
      if let t = tijd, let a = aankomst, (a.uur * 60 + a.minuut) > (t.uur * 60 + t.minuut) {
        minuten = (a.uur * 60 + a.minuut) - (t.uur * 60 + t.minuut)
      } else { minuten = 120 }
    default: minuten = tijd.flatMap { BronZin.minuten(vanaf: $0.uur, $0.minuut, in: tekst) } ?? (tijd == nil ? 24 * 60 : 60)
    }
    let vooraf: TimeInterval = soort == .vlucht ? 3 * 3600 : soort == .hotel || tijd == nil ? 15 * 3600 : 3600
    let zin = BronZin.voorAfspraak(tekst, begin: begin, metTijd: tijd != nil, kalender: k).map { BronZin.opEenRegel($0.zin) }
    let notitie = [code.map { L("Code", "Code", "Code") + ": " + $0 }, zin.map { "“" + $0 + "”" }].compactMap { $0 }.joined(separator: "\n")
    return Boeking(soort: soort, titel: titel, begin: begin, metTijd: tijd != nil, minuten: minuten,
                   tot: soort == .hotel ? dagen[1].dag : nil, plek: eerste(adresRx, tekst) ?? "", code: code,
                   vooraf: vooraf, notitie: notitie)
  }
}
