// De tafelroute in de app (17 nov 2026, stap 1): chat en Opdrachten (Vraag Melo) gebruiken allebei TafelTaak.plan, dus
// dezelfde zin geeft hetzelfde voorstel. Alleen met een gekoppelde aanbieder; tot stap 3 is dat de testdienst achter
// -tafelTest (TafelProef, alleen Debug). Zonder aanbieder blijft alles zoals het was: de reiskaart met Open in Kaarten.
// De kaart is de bestaande Doe het-kaart (Goedkeuring), gebouwd uit de velden van het voorstel. Na jouw tik: de poort
// (Poort.mag op de afdruk), dan een ondertekend akkoord, dan de uitvoerder (TafelUitvoerder) met het journaal.
// De zinnen hieronder volgen de toestand van het journaal, nooit een model: "gereserveerd" alleen met een referentie.
import Foundation

@MainActor enum TafelRoute {
  /// De tik en de uitvoering gebeuren in dezelfde app; een Mac als uitvoerder krijgt later een Secure Enclave-sleutel.
  static let sleutel = GeheugenSleutel()
  static let journaal: Taakjournaal? = try? Taakjournaal()

  /// De vorige tafelvraag en de opties die Melo noemde, voor een kort antwoord daarna ("19:00", "Troef, Zuid", "vrijdag").
  private static var vorige: (tekst: String, opties: [String], op: Date)?

  /// De hele vraag voor de planner: een nieuwe tafelvraag, of het vervolg op de vorige (binnen 10 minuten). Nil: niet voor
  /// deze route. Alleen met een aanbieder.
  static func vraag(voor t: String) -> String? {
    guard TafelProef.dienst != nil else { return nil }
    if Reizen.herken(t)?.soort == .tafel { return t }
    guard let v = vorige, Date().timeIntervalSince(v.op) < 600 else { return nil }
    return TafelTaak.vervolg(v.tekst, opties: v.opties, antwoord: t)
  }

  /// Plannen zonder kaart (Opdrachten op de achtergrond): de vraag terug, of het voorstel in woorden. Het voorstel blijft in
  /// het journaal staan tot je het in Melo bevestigt.
  static func plan(_ vraag: String) async -> (tekst: String, voorstel: Actievoorstel?)? {
    guard let d = TafelProef.dienst, let j = journaal else { return nil }
    let id = UUID().uuidString
    guard let p = await TafelTaak.plan(vraag, taakID: id, nu: Date(), dienst: d) else { return nil }
    switch p {
    case .geenDienst: return nil
    case .vraag(let z, let o):
      try? j.vraag(id, soort: Actievoorstel.Soort.tafel.rawValue, tekst: z)
      vorige = (vraag, o, Date())
      return (TafelTaak.vraagTekst(z, opties: o), nil)
    case .voorstel(let v):
      try? j.zet(v)
      vorige = nil
      return (L("Klaar om te bevestigen:", "Ready to confirm:", "Bereit zum Bestätigen:") + "\n" + TafelTaak.kaartRegels(v).joined(separator: "\n"), v)
    }
  }

  /// In de chat: plannen, de kaart, en na jouw tik uitvoeren.
  static func antwoord(_ vraag: String) async -> String? {
    guard let (tekst, v) = await plan(vraag) else { return nil }
    guard let v, let d = TafelProef.dienst, let j = journaal else { return tekst }
    let h = v.handeling(dienst: d.naam, aan: [v.velden["restaurant"] ?? ""])
    let u = TafelUitvoerder(dienst: d, journaal: j, publiek: sleutel.publiek)
    guard let t = await Goedkeuring.gedeeld.vraagMetTik(.init(soort: .verstuur, waar: d.naam, wat: TafelTaak.kaartRegels(v).joined(separator: "\n"), titel: GoedkeuringRegels.alsVraag(v.knop), handeling: h, jaTekst: L("Ja, reserveer", "Yes, book it", "Ja, reservieren"))) else {
      u.annuleer(v.taakID)
      return L("Goed, ik heb niets gereserveerd.", "OK, I booked nothing.", "Gut, ich habe nichts reserviert.")
    }
    if case .nee(let z) = Poort.mag(h, t) { u.annuleer(v.taakID); return z }
    guard let a = try? sleutel.akkoord(op: v) else { return L("Dat lukte niet: ik kon je akkoord niet vastleggen.", "That didn't work: I couldn't record your approval.", "Das hat nicht geklappt.") }
    return zin(await u.voerUit(v, a), v)
  }

  /// De statuszin, alleen uit de uitkomst en de velden (prompt 2 uit het ontwerp, maar in code).
  static func zin(_ u: TafelUitvoerder.Uitkomst, _ v: Actievoorstel) -> String {
    let f = v.velden
    switch u {
    case .bevestigd(let r):
      return L("Gereserveerd bij \(f["restaurant"] ?? "") op \(f["datum_tekst"] ?? f["datum"] ?? "") om \(f["tijd"] ?? ""), \(f["personen"] ?? "") personen. Referentie: \(r).",
               "Booked at \(f["restaurant"] ?? "") on \(f["datum_tekst"] ?? f["datum"] ?? "") at \(f["tijd"] ?? ""), \(f["personen"] ?? "") people. Reference: \(r).",
               "Reserviert bei \(f["restaurant"] ?? "") am \(f["datum_tekst"] ?? f["datum"] ?? "") um \(f["tijd"] ?? ""), \(f["personen"] ?? "") Personen. Referenz: \(r).")
    case .uitkomstOnbekend:
      return L("\(f["restaurant"] ?? "") gaf nog geen uitsluitsel. Ik controleer de status voordat er een nieuwe poging kan.",
               "\(f["restaurant"] ?? "") hasn't confirmed yet. I'll check the status before any new attempt.",
               "\(f["restaurant"] ?? "") hat noch nicht bestätigt. Ich prüfe den Status vor einem neuen Versuch.")
    case .nieuweKaart(let z): return z
    case .alBezig: return L("Deze reservering is al verstuurd. Ik doe hem niet nog een keer.", "This booking was already sent. I won't send it again.", "Diese Reservierung wurde schon gesendet.")
    case .geweigerd(let z): return L("Niet gereserveerd: \(z).", "Not booked: \(z).", "Nicht reserviert: \(z).")
    }
  }
}
