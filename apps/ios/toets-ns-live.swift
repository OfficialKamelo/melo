// Toetst de NS-connector tegen de echte NS-reisinformatie (4 nov 2026: "test if it works perfectly even with
// irregularities"): alle bekende stationsnamen en bijnamen tegen de hele lijst, echte reizen (ook met vervangend vervoer),
// vertrektijden, storingen en foutgevallen. Draai: sh toets-ns-live.sh (leest de sleutel uit kamelo.env, toont hem niet).
import Foundation
import SwiftUI
extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") } }

@main struct Toets {
  static func main() async {
    guard NS.klaar else { print("Geen sleutel (MELO_NS_SLEUTEL)."); exit(1) }
    let lijst = NS.stations(uit: (try? await NS.haal("/v2/stations")) ?? [:])
    check(lijst.count > 700, "stations: hele lijst", "\(lijst.count)")
    let namen: [(String, String)] = [
      ("Amsterdam", "ASD"), ("Amsterdam CS", "ASD"), ("Amsterdam C.", "ASD"), ("amsterdam centraal", "ASD"), ("Amsterdam Zuid", "ASDZ"),
      ("Amsterdam Bijlmer", "ASB"), ("Utrecht", "UT"), ("Utrecht CS", "UT"), ("Rotterdam", "RTD"), ("Den Haag", "GVC"), ("Den Haag HS", "GV"),
      ("Den Bosch", "HT"), ("'s-Hertogenbosch", "HT"), ("Schiphol", "SHL"), ("Eindhoven", "EHV"), ("Groningen", "GN"), ("Maastricht", "MT"),
      ("Zwolle", "ZL"), ("Leiden", "LEDN"), ("Haarlem", "HLM"), ("Arnhem", "AH"), ("Nijmegen", "NM"), ("Amersfoort", "AMF"), ("Delft", "DT"),
      ("Breda", "BD"), ("Tilburg", "TB"), ("Almere", "ALM"), ("Lelystad", "LLS"), ("Enschede", "ES"), ("Alkmaar", "AMR"), ("Hoorn", "HN"),
      ("Zandvoort", "ZVT"), ("Dordrecht", "DDR"), ("Gouda", "GD"), ("Hilversum", "HVS"), ("Deventer", "DV"), ("Apeldoorn", "APD"),
      ("Utrecht Centraal", "UT"), ("Leeuwarden", "LW"), ("Venlo", "VL"), ("Roosendaal", "RSD"), ("Zaandam", "ZD"), ("Den Helder", "HDR"),
      ("Brussel", "BRUSC"), ("Antwerpen", "ATW"),
    ]
    for (naam, code) in namen {
      let s = NS.zoek(naam, in: lijst)
      check(s?.code == code, "station: \(naam) → \(code)", "kreeg \(s?.code ?? "-") \(s?.naam ?? "")")
    }
    check(NS.zoek("Concertgebouw", in: lijst) == nil, "station: Concertgebouw is geen station (dan Kaarten)")

    // Echte reizen nu en zaterdag (Rotterdam dicht)
    func rit(_ a: String, _ b: String, _ om: Date?) async -> Result<(ritten: [NS.Reis], noot: String), Error> {
      do { return .success(try await NS.ritten(van: a, naar: b, om: om, plek: { _ in nil })) } catch { return .failure(error) }
    }
    let k = Calendar.current
    let morgen8 = k.date(bySettingHour: 8, minute: 0, second: 0, of: k.date(byAdding: .day, value: 1, to: Date())!)!
    if case .success(let r) = await rit("Utrecht", "Amsterdam", morgen8) {
      check(!r.ritten.isEmpty && r.ritten.allSatisfy { $0.van >= morgen8.addingTimeInterval(-20 * 60) }, "reis: Utrecht → Amsterdam morgen 8:00, rond die tijd", r.ritten.map(NS.regel).joined(separator: " / "))
      check(r.ritten.allSatisfy { $0.vanCode == "UT" && $0.naarCode == "ASD" && !$0.spoor.isEmpty }, "reis: codes en spoor bewaard")
    } else { check(false, "reis: Utrecht → Amsterdam") }
    // Werkzaamheden bij Rotterdam op 7 nov 2026: alleen zolang die dag nog komt (10 nov: daarna faalde de toets elke dag).
    let za = k.date(from: DateComponents(year: 2026, month: 11, day: 7, hour: 12))!
    if za < Date() { print("   reis: zaterdag via Rotterdam overgeslagen (7 nov is voorbij)") }
    else if case .success(let r) = await rit("Den Haag", "Dordrecht", za) {
      check(r.ritten.contains { $0.afwijking != nil }, "reis: zaterdag via Rotterdam → afwijking getoond", r.ritten.map(NS.regel).joined(separator: " / "))
      print("   " + (r.ritten.first.map(NS.regel) ?? "-"))
    } else { check(false, "reis: Den Haag → Dordrecht zaterdag") }
    if case .success(let r) = await rit("Schiphol", "Amsterdam Zuid", morgen8) {
      check(!r.ritten.isEmpty, "reis: Schiphol → Amsterdam Zuid", r.ritten.first.map(NS.regel) ?? "-")
      print("   " + (r.ritten.first.map(NS.regel) ?? "-"))
    } else { check(false, "reis: Schiphol → Amsterdam Zuid") }
    if case .success(let r) = await rit("Groningen", "Maastricht", morgen8) {
      check(r.ritten.contains { $0.overstappen >= 1 }, "reis: lang met overstap", r.ritten.first.map(NS.regel) ?? "-")
    } else { check(false, "reis: Groningen → Maastricht") }
    if case .failure(let e) = await rit("Utrecht", "Utrecht CS", nil) {
      check(Connectors.foutZin(.ns, fout: e).contains("hetzelfde station"), "fout: Utrecht → Utrecht CS", Connectors.foutZin(.ns, fout: e))
    } else { check(false, "fout: zelfde station gaf geen fout") }
    if case .failure(let e) = await rit("Atlantis", "Utrecht", nil) {
      check(Connectors.foutZin(.ns, fout: e).contains("Atlantis"), "fout: onbekend station", Connectors.foutZin(.ns, fout: e))
    } else { check(false, "fout: Atlantis gaf geen fout") }
    let nacht = k.date(bySettingHour: 3, minute: 30, second: 0, of: morgen8)!
    if case .success(let r) = await rit("Utrecht", "Amsterdam", nacht) {
      check(true, "reis: midden in de nacht geeft geen fout (\(r.ritten.count) ritten, eerste \(r.ritten.first.map { NS.uur($0.van) } ?? "-"))")
    } else { check(false, "reis: nacht") }

    // De wachter op echte data: de rit van morgen 8:00 volgen, NS opnieuw vragen, niets veranderd → geen melding
    if case .success(let r) = await rit("Utrecht", "Amsterdam", morgen8), let eerste = r.ritten.first {
      let w = NS.Wacht(rit: eerste, laatst: eerste, gaan: eerste.van.addingTimeInterval(-20 * 60))
      let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]
      let pad = "/v3/trips?fromStation=UT&toStation=ASD&dateTime=" + (f.string(from: eerste.van.addingTimeInterval(-60)).addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")
      let opnieuw = NS.reizen(uit: (try? await NS.haal(pad)) ?? [:])
      let u = NS.wachtStap(w, ritten: opnieuw, nu: Date())
      check(u.melding == nil && u.wacht != nil, "wacht: echte rit van morgen opnieuw opgevraagd → zelfde trein gevonden, geen loos alarm", u.melding ?? "")
    }

    // Vertrektijden en storingen
    let v = NS.vertrekken(uit: (try? await NS.haal("/v2/departures?station=UT&maxJourneys=8")) ?? [:])
    check(!v.isEmpty || k.component(.hour, from: Date()) < 6, "vertrek: Utrecht (\(v.count))", v.first.map(NS.regel) ?? "")
    let st = (try? await NS.haal("/v3/disruptions?isActive=true")) ?? []
    check(!NS.storingen(uit: st, bij: nil).isEmpty, "storingen: actuele lijst", NS.storingen(uit: st, bij: nil).first ?? "")
    // Zoeken per station, los van de datum: het eerste woord van een actuele storing moet die storing terugvinden
    // (eerst vast "Rotterdam Centraal", werkzaamheden 7–8 nov; daarna rood). Geen storingen: niets te toetsen.
    let titels = ((st as? [[String: Any]]) ?? []).compactMap { $0["title"] as? String }
    if let titel = titels.first, let woord = titel.split(whereSeparator: { !$0.isLetter }).first(where: { $0.count >= 4 }).map(String.init) {
      check(NS.storingen(uit: st, bij: woord).contains { $0.hasPrefix(titel) }, "storingen: per station (\(woord))", NS.storingen(uit: st, bij: woord).first ?? "")
    } else { print("   storingen per station overgeslagen: geen actuele storing") }

    print("\nNS live: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
