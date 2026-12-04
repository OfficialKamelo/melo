// Het ophalen bij de open data van Gedeeld/OpenData.swift (17 nov 2026): RDW, Luchtmeetnet, Open Food Facts en TMDB.
// Alleen lezen. Wat er van je toestel af gaat: het kenteken (RDW), je plek afgerond op ongeveer 10 meter (Luchtmeetnet), de
// barcode (Open Food Facts) of de titel (TMDB). Nooit je naam, je allergieën of iets uit Over jou.
// Aangeroepen vanuit Koppelingen.actie: de app antwoordt zelf, zonder model.
import Foundation
import CoreLocation
import MapKit

enum OpenDataHaal {
  /// Je allergieën uit Over jou (de app zet dit, App/Chat.swift). Blijven op het toestel: alleen voor de zin.
  nonisolated(unsafe) static var allergieen: @Sendable () async -> [String] = { [] }

  private static func haal(_ r: URLRequest) async -> Data? {
    Koppelingen.opInternet?()
    var r = r; r.timeoutInterval = 8
    r.setValue("Melo/1.2 (kamelo.eu)", forHTTPHeaderField: "User-Agent")
    guard let (d, a) = try? await URLSession.shared.data(for: r), (a as? HTTPURLResponse)?.statusCode == 200 else { return nil }
    return d
  }
  private static func haal(_ u: URL?) async -> Data? { guard let u else { return nil }; return await haal(URLRequest(url: u)) }

  static var nietBereikbaar: String { L("Ik kon de gegevens nu niet ophalen. Probeer het zo nog eens.", "I couldn't fetch the data right now. Try again in a moment.", "Ich konnte die Daten gerade nicht abrufen. Versuch es gleich noch einmal.") }

  // MARK: RDW

  static func rdw(_ k: String, nu: Date) async -> KoppelActie {
    guard let reg = await haal(RDW.registerURL(k)) else { return KoppelActie(tekst: nietBereikbaar) }
    let keur = await haal(RDW.keuringURL(k))
    guard let a = RDW.lees(kenteken: k, register: reg, keuring: keur) else {
      return KoppelActie(tekst: L("Kenteken \(k) staat niet in het register van de RDW. Klopt het kenteken?", "Plate \(k) isn't in the RDW register. Is it correct?", "Das Kennzeichen \(k) steht nicht im RDW-Register."))
    }
    var z = RDW.zin(a, nu: nu)
    if a.apk != nil { z += L(" Zeg \"herinner me een maand voor de APK\" als je een herinnering wilt.", " Say \"remind me a month before the MOT\" for a reminder.", " Sag \"erinnere mich einen Monat vor der HU\" für eine Erinnerung.") }
    return KoppelActie(tekst: z)
  }

  // MARK: Luchtmeetnet

  /// De plek uit "in Utrecht", "in Den Haag".
  static func plek(in vraag: String) -> String? {
    guard let r = try? NSRegularExpression(pattern: #"(?<!\p{L})(?:in|bij|rond|near|around)\s+([A-Z\p{Lu}][\p{L}' -]{1,40}?)(?:\s+(?:vanavond|vandaag|morgen|nu|tonight|today)|[?.!,]|$)"#),
          let m = r.firstMatch(in: vraag, range: NSRange(vraag.startIndex..., in: vraag)), let x = Range(m.range(at: 1), in: vraag) else { return nil }
    return String(vraag[x]).trimmingCharacters(in: .whitespaces)
  }

  static func lucht(_ vraag: String, nu: Date) async -> KoppelActie {
    var loc: CLLocation?, naam: String?
    if let p = plek(in: vraag) {
      Koppelingen.opInternet?()
      if let g = try? await MKGeocodingRequest(addressString: p + ", Nederland")?.mapItems.first { loc = g.location; naam = g.name ?? p }
    } else {
      loc = await Koppelingen.hier()
    }
    guard let loc else {
      return KoppelActie(tekst: L("Ik weet niet waar je bent: noem de plaats, of zet locatie aan.", "I don't know where you are: name the place, or turn on location.", "Ich weiß nicht, wo du bist: Nenne den Ort oder schalte die Ortung ein."))
    }
    guard let d = await haal(Luchtkwaliteit.url(breedte: loc.coordinate.latitude, lengte: loc.coordinate.longitude)),
          let z = Luchtkwaliteit.zin(Luchtkwaliteit.lees(d), vraag: vraag, nu: nu, plek: naam) else { return KoppelActie(tekst: nietBereikbaar) }
    return KoppelActie(tekst: z)
  }

  // MARK: Open Food Facts

  static func product(_ code: String) async -> KoppelActie {
    guard let d = await haal(Voedingsfeiten.url(code)) else { return KoppelActie(tekst: nietBereikbaar) }
    guard let p = Voedingsfeiten.lees(d) else { return KoppelActie(tekst: Voedingsfeiten.nietGevonden) }
    return KoppelActie(tekst: Voedingsfeiten.zin(p, vermijd: await allergieen()))
  }

  // MARK: TMDB

  static func kijken(_ titel: String) async -> KoppelActie? {
    guard Kijken.klaar, let zr = Kijken.zoek(titel), let zd = await haal(zr) else { return nil }
    guard let t = Kijken.eerste(zd) else {
      return KoppelActie(tekst: L("Ik vind „\(titel)” niet als film of serie.", "I can't find “\(titel)” as a movie or show.", "Ich finde „\(titel)“ nicht als Film oder Serie."))
    }
    var a: Kijken.Aanbod? = nil
    if let r = Kijken.aanbieders(soort: t.soort, id: t.id), let d = await haal(r) { a = Kijken.lees(d) }
    return KoppelActie(tekst: Kijken.zin(t, a))
  }
}
