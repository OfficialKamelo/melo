// Toets spreiding (30 nov 2026): Taken.spreiding(op:zaad:) en Taken.volgende(_:na:) met de verschoven beurt.
// Geschreven door een aparte agent (docs/testen/TOETS-EERST.md). Echte Taken.swift, met wat die nodig heeft om te bouwen
// (Talen.swift voor L/MeloTaal); Chat, Profiel, Plannen, AgendaKiezer en twee decodeerhulpjes uit Geheugen.swift staan
// hieronder als stub (niet onder toets).
// Taken rekent met Calendar.current: het script zet TZ=Europe/Amsterdam en een nl_NL-locale (Gregoriaans), en de toets
// controleert dat eerst. Het toestelzaad komt uit de argumentdomein (-melo.spreiding), dus er wordt niets bewaard.
import Foundation
import FoundationModels
import EventKit

// Stubs voor wat Taken.swift gebruikt maar hier niet getoetst wordt. Geheugen.swift, Melo.swift en Plannen.swift trekken samen de halve
// app mee (Bron, Vervangen, Sleutelkast, Gesprekken, …), dus die bouwen we niet mee:
//  - Profiel en Chat: alleen in de vaste vraag (antwoordVraag). Wordt Chat ooit aangeroepen, dan faalt de toets hard.
//  - KeyedDecodingContainer.of / losseLijst: alleen in init(from:) van Taak/Moment/Logregel; letterlijk overgenomen uit
//    Geheugen.swift (regel ~697), want decoderen toetsen we hier niet.
//  - Plannen en AgendaKiezer: alleen bij "Zet erin" (afspraken in Agenda schrijven). Ook die falen hard als ze draaien.
struct Profiel {}
enum Plannen {
  enum Fout: Error { case geenToegang, nietGevonden }
  static func agenda(_ winkel: EKEventStore) -> EKCalendar? { fatalError("Plannen-stub aangeroepen") }
}
enum AgendaKiezer {
  struct Keuze { let id: String }
  static func voor(titel: String, winkel: EKEventStore, anders: EKCalendar?) -> Keuze? { fatalError("AgendaKiezer-stub aangeroepen") }
  static func kalender(_ id: String?, in w: EKEventStore, anders: EKCalendar?) -> EKCalendar? { fatalError("AgendaKiezer-stub aangeroepen") }
}
struct Los<T: Decodable>: Decodable { let waarde: T?; init(from d: Decoder) throws { waarde = try? T(from: d) } }
extension KeyedDecodingContainer {
  func losseLijst<T: Decodable>(_ t: T.Type, _ k: Key) -> [T]? { (try? decodeIfPresent([Los<T>].self, forKey: k)).map { $0.compactMap(\.waarde) } }
  func of<T: Decodable>(_ k: Key, _ standaard: T) -> T { (try? decodeIfPresent(T.self, forKey: k)) ?? standaard }
}
// Chat (Melo.swift): Taken.swift gebruikt die alleen in de vaste vraag (antwoordVraag), die we hier niet toetsen.
// Melo.swift zelf trekt de halve app mee. Wordt Chat ooit aangeroepen, dan faalt de toets hard.
enum Chat {
  static let care = "", privacy = ""
  static let opties = GenerationOptions()
  static func needsCare(_ t: String) -> Bool { fatalError("Chat-stub aangeroepen") }
  static func isPrivacy(_ t: String) -> Bool { fatalError("Chat-stub aangeroepen") }
  static func instructies(met p: Profiel) -> String { fatalError("Chat-stub aangeroepen") }
  static func prompt(_ t: String, _ p: Profiel) -> String { fatalError("Chat-stub aangeroepen") }
  static func naCheck(_ a: String) -> String { fatalError("Chat-stub aangeroepen") }
}

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }

struct Zaadreeks { var s: UInt64
  mutating func volgende() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
}

@main struct ToetsSpreiding {
  static func main() {
    let k = Calendar.current
    check(k.identifier == .gregorian, "Calendar.current is Gregoriaans")
    check(k.timeZone.identifier == "Europe/Amsterdam", "Calendar.current staat op Europe/Amsterdam (\(k.timeZone.identifier))")
    guard fout == 0 else { print("✗ spreiding 0/\(fout): verkeerde kalender, start via toets-spreiding.sh"); exit(1) }
    // Zonder argument zou toestelZaad een willekeurig zaad in de voorkeuren van dit programma schrijven: dan stoppen we eerst.
    guard ProcessInfo.processInfo.arguments.contains("-melo.spreiding") else { print("✗ spreiding 0/1: start via toets-spreiding.sh (-melo.spreiding ontbreekt)"); exit(1) }
    check(Taken.toestelZaad == 4242424242, "toestelZaad komt uit -melo.spreiding")
    func d(_ j: Int, _ m: Int, _ dg: Int, _ u: Int = 7, _ mi: Int = 0, _ s: Int = 0) -> Date { k.date(from: DateComponents(year: j, month: m, day: dg, hour: u, minute: mi, second: s))! }

    var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
    // 1. Altijd 0..<600, vast per zaad en dag, verschilt per dag.
    var r = Zaadreeks(s: 7)
    let begin = d(2026, 1, 1, 0)
    var binnen = true, vast = true, hele = true
    for _ in 0..<2000 {
      let zaad = r.volgende(), dag = begin.addingTimeInterval(TimeInterval(r.volgende() % (3 * 365 * 86400)))
      let s = Taken.spreiding(op: dag, zaad: zaad)
      if !(s >= 0 && s < 600) { binnen = false }
      if s != s.rounded() { hele = false }
      // Zelfde dag, ander uur: zelfde spreiding.
      // Gemeten (30 nov): Calendar.ordinality(of: .day, in: .era) telt in UTC-dagen, niet in lokale dagen; "dezelfde dag"
      // is voor spreiding dus dezelfde UTC-dag (in Amsterdam wisselt hij om 01:00 of 02:00 's nachts). Zie ook hieronder.
      let iv = utc.dateInterval(of: .day, for: dag)!
      let zelfdeDag = iv.start.addingTimeInterval(TimeInterval(r.volgende() % UInt64(iv.duration)))
      if Taken.spreiding(op: zelfdeDag, zaad: zaad) != s || Taken.spreiding(op: dag, zaad: zaad) != s { vast = false; print("  anders: \(dag) vs \(zelfdeDag)") }
    }
    check(binnen, "spreiding altijd in 0..<600 s (2000 willekeurige zaden en dagen)")
    check(hele, "spreiding in hele seconden")
    check(vast, "spreiding gelijk voor hetzelfde zaad op dezelfde (UTC-)dag, ook ander uur")
    // Vastgelegd gedrag: 00:30 Amsterdam (= 23:30 UTC de dag ervoor) krijgt de spreiding van de vorige lokale dag, 12:00 een andere.
    let z0 = UInt64(4242424242)
    check(Taken.spreiding(op: d(2026, 11, 30, 0, 30), zaad: z0) == Taken.spreiding(op: d(2026, 11, 29, 12), zaad: z0), "00:30 lokaal telt als de UTC-dag ervoor (gemeten gedrag)")
    check(Taken.spreiding(op: d(2026, 11, 30, 1, 30), zaad: z0) == Taken.spreiding(op: d(2026, 11, 30, 12), zaad: z0), "01:30 en 12:00 lokaal: zelfde dag (winter, UTC+1)")
    check(Taken.spreiding(op: d(2026, 7, 1, 2, 30), zaad: z0) == Taken.spreiding(op: d(2026, 7, 1, 23), zaad: z0), "02:30 en 23:00 lokaal: zelfde dag (zomer, UTC+2)")
    // Over 60 dagen met één zaad: meestal anders.
    for zaad: UInt64 in [1, 2, 4242424242, .max] {
      let reeks = (0..<60).map { Taken.spreiding(op: d(2026, 1, 1).addingTimeInterval(TimeInterval($0 * 86400)), zaad: zaad) }
      check(Set(reeks).count >= 50, "zaad \(zaad): over 60 dagen ≥ 50 verschillende spreidingen (\(Set(reeks).count))")
      let opeen = zip(reeks, reeks.dropFirst()).filter { $0 == $1 }.count
      check(opeen <= 3, "zaad \(zaad): hooguit 3 keer twee dagen achter elkaar gelijk (\(opeen))")
    }
    // Andere toestellen, zelfde dag: meestal anders (daar is het voor).
    let opDag = (1...200).map { Taken.spreiding(op: d(2026, 11, 30), zaad: UInt64($0) &* 0x1234567) }
    check(Set(opDag).count >= 150, "200 toestellen op één dag: ≥ 150 verschillende (\(Set(opDag).count))")

    // 2. volgende() met een dagelijkse taak om 07:00 en het toestelzaad uit het argument.
    let taak = Taak(doel: "Elke dag om 7 uur", titel: "Dagoverzicht", soort: .overzicht, herhaling: .dagelijks, uur: 7, minuut: 0, weekdag: 1)
    var dagGroot: Date?, dagKlein: Date?
    for i in 0..<120 {
      let z = d(2026, 1, 1).addingTimeInterval(TimeInterval(i * 86400))
      let zeven = k.date(bySettingHour: 7, minute: 0, second: 0, of: z)!
      let s = Taken.spreiding(op: zeven)
      if dagGroot == nil, s >= 300 { dagGroot = zeven }
      if dagKlein == nil, s < 120 { dagKlein = zeven }
    }
    if let zeven = dagGroot {
      let s = Taken.spreiding(op: zeven), m = zeven.addingTimeInterval(s)
      let morgen = k.date(byAdding: .day, value: 1, to: zeven)!, mMorgen = morgen.addingTimeInterval(Taken.spreiding(op: morgen))
      print("  dag \(zeven): spreiding \(Int(s)) s")
      check(Taken.volgende(taak, na: zeven.addingTimeInterval(180)) == m, "07:03, beurt om 07:00+\(Int(s))s: dezelfde dag, niet morgen")
      check(Taken.volgende(taak, na: zeven.addingTimeInterval(-60)) == m, "06:59: dezelfde dag 07:00+spreiding")
      check(Taken.volgende(taak, na: zeven) == m, "precies 07:00: dezelfde dag 07:00+spreiding")
      check(Taken.volgende(taak, na: m.addingTimeInterval(-1)) == m, "één seconde vóór de verschoven beurt: die beurt")
      check(Taken.volgende(taak, na: m) == mMorgen, "precies op de verschoven beurt: morgen (strikt later)")
      check(Taken.volgende(taak, na: m.addingTimeInterval(1)) == mMorgen, "na de verschoven beurt: morgen 07:00+spreiding van morgen")
      check(Taken.volgende(taak, na: zeven.addingTimeInterval(3 * 3600)) == mMorgen, "10:00: morgen")
    } else { check(false, "een dag met spreiding ≥ 300 s gevonden in 120 dagen") }
    if let zeven = dagKlein {
      let morgen = k.date(byAdding: .day, value: 1, to: zeven)!, mMorgen = morgen.addingTimeInterval(Taken.spreiding(op: morgen))
      check(Taken.volgende(taak, na: zeven.addingTimeInterval(180)) == mMorgen, "07:03 bij spreiding < 2 min: beurt is al voorbij, dus morgen")
    } else { check(false, "een dag met spreiding < 120 s gevonden in 120 dagen") }

    // Eigenschap: over 300 willekeurige momenten ligt de uitkomst altijd na `nu`, binnen 24 u + 10 min, om 07:00–07:09:59.
    var w = Zaadreeks(s: 99)
    var ok = true
    for _ in 0..<300 {
      let nu = d(2026, 1, 1, 0).addingTimeInterval(TimeInterval(w.volgende() % (365 * 86400)))
      guard let v = Taken.volgende(taak, na: nu) else { ok = false; print("  nil na \(nu)"); continue }
      let c = k.dateComponents([.hour, .minute], from: v)
      let zevenV = k.date(bySettingHour: 7, minute: 0, second: 0, of: v)!
      if !(v > nu && v.timeIntervalSince(nu) <= 86400 + 3600 + 600 && c.hour == 7 && (c.minute ?? 99) < 10 && v == zevenV.addingTimeInterval(Taken.spreiding(op: zevenV))) { ok = false; print("  fout: na \(nu) → \(v)") }
      // Er ligt geen eerdere beurt tussen nu en v.
      let gisteren = k.date(byAdding: .day, value: -1, to: zevenV)!
      if gisteren.addingTimeInterval(Taken.spreiding(op: gisteren)) > nu { ok = false; print("  sloeg een beurt over: na \(nu) → \(v)") }
    }
    check(ok, "300 willekeurige momenten: volgende is de eerste verschoven beurt na nu")

    // Eenmalig: nil. Wekelijks (zondag = 1) om 07:00: de verschoven beurt van die zondag zelf, ook om 07:03.
    var een = taak; een.herhaling = .eenmalig
    check(Taken.volgende(een, na: d(2026, 6, 1)) == nil, "eenmalig: nil")
    var week = taak; week.herhaling = .wekelijks; week.weekdag = 1
    var zondag = d(2026, 1, 4) // zondag
    check(k.component(.weekday, from: zondag) == 1, "4 jan 2026 is zondag")
    for _ in 0..<52 where Taken.spreiding(op: zondag) < 300 { zondag = k.date(byAdding: .day, value: 7, to: zondag)! }
    let sz = Taken.spreiding(op: zondag)
    if sz >= 300 {
      check(Taken.volgende(week, na: zondag.addingTimeInterval(180)) == zondag.addingTimeInterval(sz), "wekelijks 07:03 op de dag zelf: die zondag")
      let volgendeZondag = k.date(byAdding: .day, value: 7, to: zondag)!
      check(Taken.volgende(week, na: zondag.addingTimeInterval(sz + 1)) == volgendeZondag.addingTimeInterval(Taken.spreiding(op: volgendeZondag)), "wekelijks na de beurt: volgende zondag")
    } else { check(false, "een zondag met spreiding ≥ 300 s gevonden") }

    // Zomertijd: 29 maart 2026 (02:00 → 03:00) en 25 oktober 2026: de beurt blijft om 07:0x lokale tijd.
    for z in [d(2026, 3, 29, 0, 30), d(2026, 10, 25, 0, 30)] {
      if let v = Taken.volgende(taak, na: z) { check(k.component(.hour, from: v) == 7 && k.isDate(v, inSameDayAs: z), "zomertijdnacht \(z): beurt om 07:0x dezelfde dag") }
      else { check(false, "zomertijdnacht: niet nil") }
    }

    print(fout == 0 ? "✓ spreiding \(goed)/0" : "✗ spreiding \(goed)/\(fout)")
    exit(fout == 0 ? 0 : 1)
  }
}
