// Winkel-screenshots van 1.2 (13 nov 2026): verzonnen gegevens voor het startscherm, alleen in een
// Debug-bouw in de simulator (-schermafdruk). Geen echte agenda, gezondheid of plek. Release: leeg.
import Foundation

#if DEBUG
enum StartSchermafdruk {
  static func gegevens(nu: Date) -> StartGegevens {
    let k = Calendar.current, dag = k.startOfDay(for: nu)
    func om(_ u: Int, _ m: Int = 0) -> Date { k.date(bySettingHour: u, minute: m, second: 0, of: dag)! }
    // 09:41, zoals de klok in de statusbalk: "Goedemorgen" en de tandarts straks, niet "nu bezig".
    var g = StartGegevens(nu: om(9, 41), avond: false)
    g.agendaMag = true
    g.afspraken = [
      StartAfspraak(titel: L("Tandarts", "Dentist", "Zahnarzt"), begin: om(10), eind: om(10, 30), heleDag: false, kleur: 0x1A8CFF),
      StartAfspraak(titel: L("Lunch met Sam", "Lunch with Sam", "Mittagessen mit Sam"), begin: om(12, 30), eind: om(13, 30), heleDag: false, kleur: 0x34C759),
    ]
    g.weer = StartWeer(plaats: "Amsterdam", temp: 11, hoog: 13, laag: 7, symbool: "cloud.sun.fill",
                       regel: L("Droog tot 16:00", "Dry until 16:00", "Trocken bis 16:00"), advies: nil,
                       soort: L("Half bewolkt", "Partly cloudy", "Teilweise bewölkt"), nacht: false)
    g.gezondheid = StartGezondheid(slaapMinuten: 7 * 60 + 32, stappenVandaag: 6840)
    return g
  }
}
#endif
