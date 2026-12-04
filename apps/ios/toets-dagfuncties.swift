// Toetst de dagfuncties (18 nov 2026): Boekingen.swift (boeking uit mail) en Prijswijziging.swift (wordt duurder), en hoe
// MailVondsten ze kiest naast rekeningen en abonnementen. Elke mail hier is nieuw geschreven voor deze toets. Ook wat NIET
// mag: reclame, annulering, datum voorbij, twee datums, geen tijd bij een vlucht, een verlaging. Op de Mac, zonder model.
// Draai: sh toets-dagfuncties.sh
import Foundation

@main struct ToetsDagfuncties {
  static var goed = 0, fout = 0
  static func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") }
  }
  static let k = Calendar.current
  static func dag(_ j: Int, _ m: Int, _ d: Int, _ u: Int = 0, _ mi: Int = 0) -> Date {
    k.date(from: DateComponents(year: j, month: m, day: d, hour: u, minute: mi))!
  }
  static let nu = dag(2026, 11, 18, 9)

  // MARK: Boekingen: wel
  static let vlucht = """
  Je boeking is bevestigd
  Boekingscode: K7PQ2X
  Vrijdag 5 december 2026, vlucht KL 1234 van Amsterdam naar Lissabon.
  Vertrek 07:15, aankomst 09:50.
  """
  static let tandarts = """
  Beste meneer De Vries,
  Hierbij bevestigen wij uw afspraak bij Tandartspraktijk Smit op donderdag 27 november om 14:00.
  Adres: Kerkstraat 4, Utrecht. Neem uw zorgpas mee.
  """
  static let restaurant = """
  Bedankt voor je reservering bij De Kas!
  Tafel voor 2 personen op zaterdag 29 november 2026 om 19:30.
  Reserveringsnummer: DK-88213
  """
  static let hotel = """
  Booking confirmation
  Confirmation number: 4471-2290
  Check-in: 5 December 2026 (from 15:00)
  Check-out: 8 December 2026
  Pestana Palace, Rua Jau 54, Lisbon
  """
  static let concert = """
  Je e-tickets voor Coldplay
  Ordernummer: TM48812
  Datum: 14 juni 2027, Johan Cruijff ArenA. Deuren open 18:00.
  """
  static let duits = """
  Ihre Buchung ist bestätigt
  Buchungsnummer: AB12CD
  Termin beim Friseur am 3. Dezember 2026 um 10:30 Uhr.
  """

  // MARK: Boekingen: niet
  static let reclame = """
  Boek nu je wintervakantie met 20% korting! Bevestig je plek vóór 1 december 2026.
  """
  static let geannuleerd = """
  Je reservering bij De Kas op 29 november 2026 om 19:30 is geannuleerd.
  Reserveringsnummer: DK-88213
  """
  static let voorbij = """
  Je boeking is bevestigd. Boekingscode: ZZ9911. Vlucht KL 1001 op 2 november 2026 om 10:00.
  """
  static let vluchtZonderTijd = """
  Je boeking is bevestigd. Boekingscode: QQ1234. Vlucht KL 1555 op 12 december 2026.
  """
  static let tweeDatums = """
  Bevestiging van je afspraak. Je kunt komen op 1 december 2026 om 10:00 of op 3 december 2026 om 11:00.
  """
  static let rekeningMail = """
  Je factuur van Vattenfall staat klaar. Bedrag: € 86,40. Betaal vóór 4 december 2026.
  """

  // MARK: Wordt duurder
  static let ziggo = """
  Beste klant,
  Per 1 januari 2027 wijzigt de prijs van je abonnement. Je betaalt nu € 57,50 per maand, vanaf 1 januari 2027 wordt dat € 61,50 per maand.
  Wil je opzeggen? Dat kan kosteloos tot de ingangsdatum.
  """
  static let sportschool = """
  Hoi! Vanaf 1 februari 2027 wordt je lidmaatschap € 2,00 duurder per maand.
  """
  static let alleenNieuw = """
  Tariefswijziging: met ingang van 1 januari 2027 bedraagt je premie € 132,40 per maand.
  """
  static let goedkoper = """
  Goed nieuws! Per 1 januari 2027 wordt je abonnement goedkoper: van € 20,00 naar € 18,00 per maand.
  """
  static let actie = """
  Black Friday: de prijs gaat omhoog vanaf 1 december 2026, dus profiteer nu van € 9,99 per maand!
  """
  static let geenDatum = """
  De prijs van je abonnement wordt binnenkort verhoogd naar € 14,99 per maand.
  """

  static func main() {
    // Boekingen: wel
    if let b = Boekingen.lees(vlucht, naam: "KLM", taal: "nl", nu: nu) {
      zie("vlucht: soort", b.soort == .vlucht, "\(b.soort)")
      zie("vlucht: titel", b.titel == "Vlucht KL1234", b.titel)
      zie("vlucht: begin 5 dec 07:15", b.begin == dag(2026, 12, 5, 7, 15), "\(b.begin)")
      zie("vlucht: code", b.code == "K7PQ2X", "\(String(describing: b.code))")
      zie("vlucht: duur 155 min", b.minuten == 155, "\(b.minuten)")
      zie("vlucht: melding 3 uur", b.vooraf == 3 * 3600)
    } else { zie("vlucht: gevonden", false) }

    if let b = Boekingen.lees(tandarts, naam: "Tandartspraktijk Smit", taal: "nl", nu: nu) {
      zie("tandarts: afspraak", b.soort == .afspraak, "\(b.soort)")
      zie("tandarts: 27 nov 14:00", b.begin == dag(2026, 11, 27, 14), "\(b.begin)")
      zie("tandarts: plek", b.plek == "Kerkstraat 4", b.plek)
      zie("tandarts: titel", b.titel == "Afspraak: Tandartspraktijk Smit", b.titel)
    } else { zie("tandarts: gevonden", false) }

    if let b = Boekingen.lees(restaurant, naam: "De Kas", taal: "nl", nu: nu) {
      zie("restaurant: soort", b.soort == .restaurant, "\(b.soort)")
      zie("restaurant: 29 nov 19:30", b.begin == dag(2026, 11, 29, 19, 30), "\(b.begin)")
      zie("restaurant: code", b.code == "DK-88213", "\(String(describing: b.code))")
    } else { zie("restaurant: gevonden", false) }

    if let b = Boekingen.lees(hotel, naam: "Pestana Palace", taal: "en", nu: nu) {
      zie("hotel: soort", b.soort == .hotel, "\(b.soort)")
      zie("hotel: van 5 tot 8 dec", b.begin == dag(2026, 12, 5) && b.tot == dag(2026, 12, 8), "\(b.begin) \(String(describing: b.tot))")
      zie("hotel: hele dagen", !b.metTijd)
    } else { zie("hotel: gevonden", false) }

    if let b = Boekingen.lees(concert, naam: "Ticketmaster", taal: "nl", nu: nu) {
      zie("concert: 14 juni 2027 18:00", b.begin == dag(2027, 6, 14, 18), "\(b.begin)")
    } else { zie("concert: gevonden", false) }

    if let b = Boekingen.lees(duits, naam: "Salon Haar", taal: "de", nu: nu) {
      zie("duits: 3 dec 10:30", b.begin == dag(2026, 12, 3, 10, 30), "\(b.begin)")
    } else { zie("duits: gevonden", false) }

    // Boekingen: niet
    zie("reclame: geen boeking", Boekingen.lees(reclame, naam: "Sunweb", nu: nu) == nil)
    zie("geannuleerd: geen boeking", Boekingen.lees(geannuleerd, naam: "De Kas", nu: nu) == nil)
    zie("voorbij: geen boeking", Boekingen.lees(voorbij, naam: "KLM", nu: nu) == nil)
    zie("vlucht zonder tijd: geen boeking", Boekingen.lees(vluchtZonderTijd, naam: "KLM", nu: nu) == nil)
    zie("twee datums: geen boeking", Boekingen.lees(tweeDatums, naam: "Kapper", nu: nu) == nil)
    zie("rekening: geen boeking", Boekingen.lees(rekeningMail, naam: "Vattenfall", nu: nu) == nil)

    // Wordt duurder: wel
    if let w = Prijswijzigingen.lees(ziggo, naam: "Ziggo", nu: nu) {
      zie("ziggo: per 1 jan 2027", w.per == dag(2027, 1, 1), "\(w.per)")
      zie("ziggo: oud en nieuw", w.oud == "€ 57,50" && w.nieuw == "€ 61,50", "\(String(describing: w.oud)) \(String(describing: w.nieuw))")
      zie("ziggo: € 4,00 meer", w.meer == "€ 4,00", "\(String(describing: w.meer))")
      zie("ziggo: per maand", w.termijn == "per maand", "\(String(describing: w.termijn))")
    } else { zie("ziggo: gevonden", false) }
    if let w = Prijswijzigingen.lees(sportschool, naam: "Basic-Fit", nu: nu) {
      zie("sportschool: € 2,00 meer", w.meer == "€ 2,00", "\(String(describing: w.meer))")
      zie("sportschool: per 1 feb", w.per == dag(2027, 2, 1), "\(w.per)")
    } else { zie("sportschool: gevonden", false) }
    if let w = Prijswijzigingen.lees(alleenNieuw, naam: "Centraal Beheer", nu: nu) {
      zie("alleen nieuw: nieuw bedrag, geen stijging", w.nieuw == "€ 132,40" && w.meer == nil, "\(w)")
    } else { zie("alleen nieuw: gevonden", false) }

    // Wordt duurder: niet
    zie("goedkoper: geen kaart", Prijswijzigingen.lees(goedkoper, naam: "X", nu: nu) == nil)
    zie("actie: geen kaart", Prijswijzigingen.lees(actie, naam: "X", nu: nu) == nil)
    zie("geen datum: geen kaart", Prijswijzigingen.lees(geenDatum, naam: "X", nu: nu) == nil)
    zie("rekening: geen prijswijziging", Prijswijzigingen.lees(rekeningMail, naam: "Vattenfall", nu: nu) == nil)
    zie("tandarts: geen prijswijziging", Prijswijzigingen.lees(tandarts, naam: "Smit", nu: nu) == nil)

    // MailVondsten kiest de juiste soort
    let mails = [
      MailInvoer(id: "1", vanNaam: "KLM", vanAdres: "noreply@klm.com", onderwerp: "Je boeking", tekst: vlucht),
      MailInvoer(id: "2", vanNaam: "Ziggo", vanAdres: "info@ziggo.nl", onderwerp: "Je nieuwe prijs", tekst: ziggo),
      MailInvoer(id: "3", vanNaam: "Vattenfall", vanAdres: "factuur@vattenfall.nl", onderwerp: "Je factuur", tekst: rekeningMail),
      MailInvoer(id: "4", vanNaam: "Sunweb", vanAdres: "nieuws@sunweb.nl", onderwerp: "Korting!", tekst: reclame),
      MailInvoer(id: "5", vanNaam: "KLM", vanAdres: "noreply@k1m.com", onderwerp: "Je boeking", tekst: vlucht, verdacht: true),
    ]
    let vs = MailVondsten.vondsten(in: mails, taal: "nl", nu: nu)
    zie("mail: drie vondsten", vs.count == 3, "\(vs.map(\.sleutel))")
    zie("mail: vlucht is boeking", vs.contains { if case .boeking(let m, _) = $0 { m == "1" } else { false } })
    zie("mail: ziggo is duurder", vs.contains { if case .duurder(let m, _) = $0 { m == "2" } else { false } })
    zie("mail: vattenfall is rekening", vs.contains { if case .rekening(let m, _) = $0 { m == "3" } else { false } })
    zie("mail: reclame en verdacht overgeslagen", !vs.contains { $0.mail == "4" || $0.mail == "5" })
    zie("mail: open op 18 nov", vs.allSatisfy { $0.openstaand(nu: nu) })
    zie("mail: boeking dicht na de vlucht", !vs.filter { $0.mail == "1" }.contains { $0.openstaand(nu: dag(2026, 12, 6)) })
    zie("kandidaat: boeking", MailVondsten.kandidaat(onderwerp: "Je boeking is bevestigd", stukje: ""))
    zie("kandidaat: prijs", MailVondsten.kandidaat(onderwerp: "Je nieuwe prijs", stukje: ""))

    // Bewaren: oude bestanden (zonder de nieuwe soorten) blijven leesbaar, nieuwe gaan heen en terug.
    let map = FileManager.default.temporaryDirectory.appendingPathComponent("toets-dagfuncties-\(UUID().uuidString).json")
    let bewaar = VondstenBewaar(bestand: map)
    bewaar.voegToe(vs, nu: nu)
    zie("bewaar: drie terug", bewaar.lees().count == 3, "\(bewaar.lees().count)")
    try? FileManager.default.removeItem(at: map)

    // MARK: Wordt duurder, bedragen andersom (18 nov, aanvulling): alleen met een woord voor omhoog
    let omgekeerdNL = Prijswijzigingen.lees("Prijsverhoging per 1 januari 2027: je abonnement wordt € 61,50 per maand, nu is dat € 57,50.", naam: "Ziggo", nu: nu)
    zie("andersom nl: oud 57,50 nieuw 61,50", omgekeerdNL?.oud == "€ 57,50" && omgekeerdNL?.nieuw == "€ 61,50" && omgekeerdNL?.meer == "€ 4,00", "\(String(describing: omgekeerdNL))")
    let omgekeerdEN = Prijswijzigingen.lees("Price increase: from 1 February 2027 your plan costs € 12,99 (was € 10,99).", naam: "Spotify", nu: nu)
    zie("andersom en: € 12,99 (was € 10,99)", omgekeerdEN?.oud == "€ 10,99" && omgekeerdEN?.nieuw == "€ 12,99" && omgekeerdEN?.meer == "€ 2,00", "\(String(describing: omgekeerdEN))")
    let omgekeerdDE = Prijswijzigingen.lees("Preiserhöhung ab dem 1. März 2027: neuer Beitrag 34,90 €, bisher 29,90 €.", naam: "FitX", nu: nu)
    zie("andersom de: neu 34,90 bisher 29,90", omgekeerdDE?.oud == "€ 29,90" && omgekeerdDE?.nieuw == "€ 34,90" && omgekeerdDE?.meer == "€ 5,00", "\(String(describing: omgekeerdDE))")
    zie("andersom zonder woord voor omhoog: geen kaart", Prijswijzigingen.lees("Je tarief wijzigt per 1 januari 2027: € 61,50 per maand, nu € 57,50.", naam: "Eneco", nu: nu) == nil)

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
