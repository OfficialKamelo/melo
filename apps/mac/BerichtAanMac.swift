// Wat de app opzoekt voor een bericht aan iemand (BerichtAan.swift): Contacten, Agenda en de reistijd uit Kaarten. Alleen
// wat Melo al mag lezen; om Agenda vraagt Melo hier niet. Locatie: één keer, bij gebruik (Koppelingen.hier).
import Foundation
import EventKit
import MapKit
import AppKit

extension BerichtAan {
#if TOETS
  /// toets-bericht.sh: vaste feiten in plaats van Agenda, Contacten en Kaarten van deze Mac.
  nonisolated(unsafe) static var vast: Voorbereid?
#endif
  static func voorbereid(_ t: String, nu: Date = Date()) async -> Voorbereid? {
    if Proef.zonderKoppelingen { return nil }
    guard let vraag = herken(t) else { return nil }
#if TOETS
    if var v = vast { v.vraag = vraag; return v }
#endif
    var ontvanger = Ontvanger(naam: vraag.naam)
    if let mensen = await Koppelingen.leesContacten(), let p = Koppelingen.wie(vraag.naam, in: mensen).first {
      ontvanger = Ontvanger(naam: p.naam, telefoon: p.telefoon.first, mail: p.mail.first)
    }
    var b = Voorbereid(vraag: vraag, ontvanger: ontvanger)
    guard vraag.soort != .anders, EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return b }
    // De afspraak: vandaag, nog niet afgelopen, met die persoon in de titel of als genodigde; bij "later" anders de eerstvolgende.
    let w = EKEventStore(), k = Calendar.current
    let eind = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: nu))!
    let events = w.events(matching: w.predicateForEvents(withStart: nu.addingTimeInterval(-3600), end: eind, calendars: nil))
      .filter { !$0.isAllDay && $0.status != .canceled && ($0.endDate ?? nu) > nu }
      .sorted { ($0.startDate ?? nu) < ($1.startDate ?? nu) }
    let v = voornaam(vraag.naam).lowercased()
    let metPersoon = events.first { e in
      !v.isEmpty && ((e.title ?? "").lowercased().contains(v) || (e.attendees ?? []).contains { ($0.name ?? "").lowercased().contains(v) })
    }
    guard let e = metPersoon ?? (vraag.soort == .later ? events.first { ($0.startDate ?? nu) > nu && ($0.startDate ?? nu) < nu.addingTimeInterval(3 * 3600) } : nil),
          let begin = e.startDate else { return b }
    b.afspraak = e.title; b.begin = begin
    guard vraag.soort == .later, let plek = e.location, !plek.trimmingCharacters(in: .whitespaces).isEmpty,
          let reistijd = await reistijd(naar: plek, begin: begin) else { return b }
    let aankomst = opVijf(nu.addingTimeInterval(reistijd))
    if aankomst > begin { b.aankomst = aankomst }
    return b
  }

  @MainActor static func reistijd(naar plek: String, begin: Date) async -> TimeInterval? {
    guard let van = await Koppelingen.hier() else { return nil }
    let zoek = MKLocalSearch.Request(); zoek.naturalLanguageQuery = plek
    zoek.region = MKCoordinateRegion(center: van.coordinate, latitudinalMeters: 300_000, longitudinalMeters: 300_000)
    let gevonden = try? await MKLocalSearch(request: zoek).start().mapItems.first
    let adres = gevonden == nil ? try? await MKGeocodingRequest(addressString: plek)?.mapItems.first : nil
    guard let naar = gevonden ?? adres else { return nil }
    let r = MKDirections.Request()
    r.source = MKMapItem(location: van, address: nil); r.destination = naar
    r.transportType = .automobile; r.departureDate = Date()
    return try? await MKDirections(request: r).calculateETA().expectedTravelTime
  }

  // MARK: versturen (jij drukt op verstuur in de app zelf)

  /// "06 12 34 56 78" → "31612345678" (WhatsApp wil het landnummer, zonder +).
  static func cijfers(_ nummer: String) -> String {
    var d = nummer.filter(\.isNumber)
    if nummer.trimmingCharacters(in: .whitespaces).hasPrefix("00") { d = String(d.dropFirst(2)) }
    else if d.hasPrefix("0") { d = "31" + d.dropFirst() }   // Nederland eerst (memory melo-eerst-nederland)
    return d
  }

  /// Voor de poort (Poort.swift): een bericht aan iemand is versturen, met naam en nummer of adres als ontvanger, zodat
  /// "Nooit mailen naar Sanne" ook hier geldt. Jij verstuurt het daarna zelf in WhatsApp, Berichten of Mail.
  static func handeling(_ dienst: String, naam: String, naar: String) -> Handeling {
    Handeling(soort: .versturen, dienst: dienst, aan: [naam, naar].filter { !$0.isEmpty })
  }
  /// De poort, vlak voor het openen: true = openen, false = een proef of tegen een regel (dan niets, en de zin in het logboek).
  private static func poort(_ h: Handeling, _ t: Toestemming?, tekst: String) -> Bool {
    // De uitgang (28 nov): geen geheim, geen hele mail, geen ontvanger die alleen uit tekst van buiten kwam.
    if case .nee(let z) = Uitgang.mag(Uitgang.Verzoek(kanaal: h.dienst == "mail" ? .mail : .bericht, aan: h.aan, tekst: tekst, dienst: h.dienst)) {
      print("[Uitgang] bericht niet: \(z)"); return false
    }
    switch Poort.mag(h, t) {
    case .ja: return true
    case .nep: print("[Poort] bericht niet geopend, proef"); return false
    case .nee(let z): print("[Poort] bericht niet: \(z)"); return false
    }
  }

  /// `toestemming`: jouw klik op Stuur via WhatsApp (StuurKnoppen) of de Doe het-kaart van de takenmotor.
  @discardableResult static func whatsapp(_ tekst: String, naar nummer: String, naam: String = "", toestemming: Toestemming?) -> Bool {
    guard poort(handeling("whatsapp", naam: naam, naar: nummer), toestemming, tekst: tekst) else { return false }
    var c = URLComponents(); c.scheme = "whatsapp"; c.host = "send"
    c.queryItems = [.init(name: "phone", value: cijfers(nummer)), .init(name: "text", value: tekst)]
    if let u = c.url, NSWorkspace.shared.urlForApplication(toOpen: u) != nil { NSWorkspace.shared.open(u); return true }
    var web = URLComponents(string: "https://wa.me/" + cijfers(nummer))!
    web.queryItems = [.init(name: "text", value: tekst)]
    if let u = web.url { NSWorkspace.shared.open(u) }
    return true
  }

  /// Berichten opent het gesprek met de tekst erin (sms:-adres met body). Ook op het klembord, voor de zekerheid.
  @discardableResult static func berichten(_ tekst: String, naar nummer: String, naam: String = "", toestemming: Toestemming?) -> Bool {
    guard poort(handeling("berichten", naam: naam, naar: nummer), toestemming, tekst: tekst) else { return false }
    NSPasteboard.general.clearContents(); NSPasteboard.general.setString(tekst, forType: .string)
    let body = tekst.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
    if let u = URL(string: "sms:+\(cijfers(nummer))&body=\(body)") { NSWorkspace.shared.open(u) }
    return true
  }

  @discardableResult static func mail(_ tekst: String, naar adres: String, naam: String = "", toestemming: Toestemming?) -> Bool {
    guard poort(handeling("mail", naam: naam, naar: adres), toestemming, tekst: tekst) else { return false }
    var c = URLComponents(); c.scheme = "mailto"; c.path = adres
    c.queryItems = [.init(name: "body", value: tekst)]
    if let u = c.url { NSWorkspace.shared.open(u) }
    return true
  }
}

