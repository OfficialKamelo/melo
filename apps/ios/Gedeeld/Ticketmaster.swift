// Kaartjes via Ticketmaster (17 nov 2026: "doe deze erbij"). De Discovery API van Ticketmaster (gratis sleutel na
// aanmelding op developer.ticketmaster.com) zoekt concerten, theater en sport, ook in Nederland. Melo vindt het evenement,
// de datum, de zaal en de prijs; jij koopt bij Ticketmaster. Melo koopt of betaalt nooit (Poort: betalen = nee).
//   - Ticketmaster.zoekURL: de vraag (zoekwoord, land, periode). Alleen de zoekterm en de periode gaan naar Ticketmaster.
//   - Ticketmaster.lees: de evenementen uit het antwoord, met de status zoals Ticketmaster hem geeft (te koop, uitverkocht,
//     afgelast, verplaatst). Melo zegt "te koop" alleen als Ticketmaster dat zegt.
// De sleutel staat in de bouw (Info.plist MeloTicketmasterKey, build setting MELO_TICKETMASTER_KEY, uit kamelo.env). Leeg: de
// kaart toont geen evenementen en alles werkt zoals eerst.
// Alleen Foundation. Hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-ticketmaster.sh.
import Foundation

enum Ticketmaster {
  struct Evenement: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var naam: String
    /// "2026-12-05" en "20:30" in de tijd van de zaal, zoals Ticketmaster ze geeft.
    var datum: String
    var tijd: String?
    var zaal: String?
    var stad: String?
    var url: URL?
    var beeld: URL?
    var prijsVan: Double?
    var prijsTot: Double?
    var munt: String?
    /// "onsale", "offsale", "cancelled", "postponed", "rescheduled" (Ticketmaster: dates.status.code).
    var status: String
  }

  /// De sleutel uit de bouw. Leeg: niet ingesteld.
  static var sleutel: String { (Bundle.main.object(forInfoDictionaryKey: "MeloTicketmasterKey") as? String ?? "").trimmingCharacters(in: .whitespaces) }
  static var klaar: Bool { !sleutel.isEmpty && !sleutel.hasPrefix("$(") }

  /// De zoekvraag. `van`/`tot` als "2026-12-05T00:00:00Z" (UTC, zoals Ticketmaster wil).
  static func zoekURL(zoek: String, land: String = "NL", van: Date? = nil, tot: Date? = nil, aantal: Int = 5, sleutel: String = Ticketmaster.sleutel) -> URL? {
    var c = URLComponents(string: "https://app.ticketmaster.com/discovery/v2/events.json")
    let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]
    c?.queryItems = [.init(name: "apikey", value: sleutel), .init(name: "keyword", value: zoek), .init(name: "countryCode", value: land),
                     .init(name: "size", value: String(aantal)), .init(name: "sort", value: "date,asc"), .init(name: "locale", value: "*")]
      + (van.map { [.init(name: "startDateTime", value: f.string(from: $0))] } ?? [])
      + (tot.map { [.init(name: "endDateTime", value: f.string(from: $0))] } ?? [])
    return c?.url
  }

  /// De evenementen uit het antwoord van de Discovery API. Een fout of geen treffers: leeg.
  static func lees(_ d: Data) -> [Evenement] {
    guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
          let lijst = (j["_embedded"] as? [String: Any])?["events"] as? [[String: Any]] else { return [] }
    return lijst.compactMap { e in
      guard let id = e["id"] as? String, let naam = e["name"] as? String,
            let dates = e["dates"] as? [String: Any], let start = dates["start"] as? [String: Any], let datum = start["localDate"] as? String else { return nil }
      let zaal = ((e["_embedded"] as? [String: Any])?["venues"] as? [[String: Any]])?.first
      let prijs = (e["priceRanges"] as? [[String: Any]])?.first
      // Het breedste beeld in 16:9, anders het eerste.
      let beelden = (e["images"] as? [[String: Any]]) ?? []
      let beeld = (beelden.filter { ($0["ratio"] as? String) == "16_9" }.max { ($0["width"] as? Int ?? 0) < ($1["width"] as? Int ?? 0) } ?? beelden.first)?["url"] as? String
      return Evenement(id: id, naam: naam, datum: datum, tijd: (start["localTime"] as? String).map { String($0.prefix(5)) },
                       zaal: zaal?["name"] as? String, stad: (zaal?["city"] as? [String: Any])?["name"] as? String,
                       url: (e["url"] as? String).flatMap(URL.init(string:)), beeld: beeld.flatMap(URL.init(string:)),
                       prijsVan: (prijs?["min"] as? NSNumber)?.doubleValue, prijsTot: (prijs?["max"] as? NSNumber)?.doubleValue,
                       munt: prijs?["currency"] as? String,
                       status: ((dates["status"] as? [String: Any])?["code"] as? String) ?? "onbekend")
    }
  }

  /// De status in woorden (code, geen model).
  static func stand(_ e: Evenement) -> String {
    switch e.status {
    case "onsale": L("Te koop", "On sale", "Im Verkauf")
    case "offsale": L("Niet te koop", "Not on sale", "Nicht im Verkauf")
    case "cancelled", "canceled": L("Afgelast", "Cancelled", "Abgesagt")
    case "postponed": L("Uitgesteld", "Postponed", "Verschoben")
    case "rescheduled": L("Verplaatst", "Rescheduled", "Verlegt")
    default: L("Status onbekend", "Status unknown", "Status unbekannt")
    }
  }

  /// "€ 45–89" of nil (geen prijs bekend: dan noemt Melo geen prijs).
  static func prijs(_ e: Evenement) -> String? {
    guard let v = e.prijsVan else { return nil }
    let teken = (e.munt ?? "EUR") == "EUR" ? "€" : (e.munt ?? "")
    func f(_ x: Double) -> String { x == x.rounded() ? String(Int(x)) : String(format: "%.2f", x).replacingOccurrences(of: ".", with: ",") }
    if let t = e.prijsTot, t > v { return "\(teken) \(f(v))–\(f(t))" }
    return "\(teken) \(f(v))"
  }
}
