// Gebruik deze maand (2 dec: "gwn usage en dat ie maandelijks wordt gereset"): hoeveel procent van het tegoed van Melo
// Cloud op is en op welke dag het opnieuw begint. Haalt GET /kluis/gebruik op de relay (zoek-relay/kluis.js, kluisGebruik) met
// het Pro-bewijs. De relay telt per kalendermaand (UTC), dus het tegoed begint op de 1e opnieuw; de TestFlight-proef niet.
// Zonder bewijs of zonder antwoord: nil, dan toont Je plan geen getal en ook geen lege balk alsof er niets gebruikt is.
import Foundation

enum KluisGebruik {
  struct Stand: Equatable, Sendable {
    var procent: Int
    /// De dag waarop het tegoed opnieuw begint; nil bij de TestFlight-proef (die begint niet opnieuw).
    var opnieuw: Date?
  }

  static let adres = URL(string: "https://zoek.kamelo.eu/kluis/gebruik")!

  private static var utc: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    return c
  }

  /// Het antwoord van de relay: {"procent": 0…100, "opnieuw": "2027-01-01" | null}.
  static func lees(_ data: Data) -> Stand? {
    guard let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let p = (j["procent"] as? NSNumber)?.intValue else { return nil }
    var opnieuw: Date?
    if let s = j["opnieuw"] as? String {
      let d = s.split(separator: "-").compactMap { Int($0) }
      guard d.count == 3 else { return nil }
      opnieuw = utc.date(from: DateComponents(year: d[0], month: d[1], day: d[2]))
    }
    return Stand(procent: max(0, min(100, p)), opnieuw: opnieuw)
  }

  static func haal() async -> Stand? {
    if Droog.aan { return nil }
    guard let bewijs = Zoekbewijs.waarde else { return nil }
    var v = URLRequest(url: adres, timeoutInterval: 10)
    v.setValue("Bearer \(bewijs)", forHTTPHeaderField: "Authorization")
    guard let (data, a) = try? await URLSession.shared.data(for: v), (a as? HTTPURLResponse)?.statusCode == 200 else { return nil }
    return lees(data)
  }

  /// "Begint op 1 januari opnieuw". Zonder stand: wat altijd klopt (de relay telt per kalendermaand).
  static func opnieuwZin(_ s: Stand?) -> String {
    guard let s else { return L("Begint elke maand op de 1e opnieuw", "Resets on the 1st of every month", "Beginnt jeden Monat am 1. neu") }
    guard let d = s.opnieuw else { return L("Proeftegoed: begint niet opnieuw", "Trial credit: does not reset", "Testguthaben: beginnt nicht neu") }
    let f = DateFormatter()
    f.timeZone = utc.timeZone
    f.setLocalizedDateFormatFromTemplate("dMMMM")
    let dag = f.string(from: d)
    return L("Begint op \(dag) opnieuw", "Resets on \(dag)", "Beginnt am \(dag) neu")
  }
}
