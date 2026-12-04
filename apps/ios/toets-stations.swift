// Toets: thuis- en werkstation (keuze 5 van Robin, 8 nov). Zonder netwerk.
//   sh toets-stations.sh
import Foundation
import SwiftUI

// Zoals toets-connectors.swift: Connectors.swift gebruikt Color(hex:) uit de app.
extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

@main struct ToetsStations {
  static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1; print("ok    \(naam)") } else { fout += 1; print("FOUT  \(naam)  \(uitleg())") }
  }
  static let k = Calendar.current
  static func d(_ dag: Int, _ u: Int, _ m: Int = 0) -> Date { k.date(from: DateComponents(year: 2026, month: 11, day: dag, hour: u, minute: m))! }
  static func rit(_ van: Date, _ aan: Date, vervalt: Bool = false, spoor: String = "5") -> TreinRit {
    TreinRit(van: van, aan: aan, minuten: Int(aan.timeIntervalSince(van) / 60), overstappen: 0, treinen: "IC", spoor: spoor, vertraging: 0, vervalt: vervalt, vanStation: "Utrecht Centraal", naarStation: "Amsterdam Centraal")
  }

  static func main() {
    // 1. Herkennen. Thuis = Utrecht Centraal (UT), werk = Amsterdam Zuid (ASDZ).
    let nu = d(9, 17)   // maandag 9 november, 17:00
    func hw(_ t: String, thuis: String? = "UT", werk: String? = "ASDZ") -> NS.HuisWerk? { NS.huisWerk(t, thuis: thuis, werk: werk, nu: nu) }
    func reis(_ t: String) -> (String, String, Int?, Int?, Bool)? {
      if case .reis(.reis(let a, let b, let u, let m, let morgen, _))? = hw(t) { return (a, b, u, m, morgen) }
      return nil
    }
    for t in ["Hoe laat gaat mijn trein naar huis?", "trein naar huis", "Wanneer gaat de trein van werk naar huis", "train home", "Wann fährt mein Zug nach Hause?", "volgende trein richting huis"] {
      let r = reis(t)
      kijk(r?.0 == "ASDZ" && r?.1 == "UT", "\(t): van werk naar huis", "\(String(describing: r))")
    }
    for t in ["trein naar mijn werk", "Hoe laat gaat de trein naar het werk morgen?", "train to work", "Zug zur Arbeit", "trein van huis naar kantoor"] {
      let r = reis(t)
      kijk(r?.0 == "UT" && r?.1 == "ASDZ", "\(t): van huis naar werk", "\(String(describing: r))")
    }
    let m = reis("Hoe laat gaat de trein naar het werk morgen om 8:15?")
    kijk(m?.2 == 8 && m?.3 == 15 && m?.4 == true, "tijd en morgen gaan mee", "\(String(describing: m))")
    kijk(hw("trein naar huis", thuis: nil) == .mist("thuis"), "zonder thuisstation: zeg dat het mist")
    kijk(hw("trein naar huis", werk: nil) == .mist("werk"), "trein naar huis zonder werkstation: zeg dat het werkstation mist")
    kijk(hw("trein naar mijn werk", werk: nil) == .mist("werk"), "zonder werkstation: zeg dat het mist")
    for t in ["Ik ga naar huis", "Wat eten we thuis?", "Hoe laat gaat de trein van Utrecht naar Amsterdam?", "Ik werk thuis vandaag", "home office tips", "Plan mijn werk"] {
      kijk(hw(t) == nil, "geen huis-werkvraag: \(t)")
    }
    kijk(NS.mistZin("thuis").contains("Instellingen › Meldingen › Thuisstation"), "de zin zegt waar je het zet")

    // 2. Zoeken in de stationslijst.
    let lijst = NS.stations(uit: (try? JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: "toets-ns/ns-stations.json")))) ?? [:])
    kijk(lijst.count == 9, "9 stations uit de vaste lijst")
    kijk(NS.zoekLijst("utrecht c", in: lijst).first?.naam == "Utrecht Centraal", "\"utrecht c\" → Utrecht Centraal bovenaan")
    kijk(NS.zoekLijst("Utrecht", in: lijst).map(\.naam) == ["Utrecht Centraal", "Utrecht Terwijde"], "\"Utrecht\": Centraal eerst, dan Terwijde", "\(NS.zoekLijst("Utrecht", in: lijst).map(\.naam))")
    // Schiphol heet bij NS ook "Amsterdam Airport": die hoort erbij.
    kijk(NS.zoekLijst("amster", in: lijst).count == 4 && NS.zoekLijst("amster", in: lijst).first?.naam == "Amsterdam Centraal", "\"amster\": Amsterdam Centraal bovenaan, vier stations", "\(NS.zoekLijst("amster", in: lijst).map(\.naam))")
    kijk(NS.zoekLijst("zuid", in: lijst).first?.naam == "Amsterdam Zuid", "\"zuid\" vindt Amsterdam Zuid (midden in de naam)")
    kijk(NS.zoekLijst("", in: lijst).isEmpty && NS.zoekLijst("xyz", in: lijst).isEmpty, "leeg of onbekend: niets")

    // 3. Welke trein de dagstart noemt. Maandag 9 november.
    let ma = d(9, 0)
    let overleg = Dagstart.Afspraak(titel: "Overleg", begin: d(9, 9), eind: d(9, 10))
    let p1 = Dagstart.treinPlan(dag: ma, afspraken: [overleg], gewoonUur: 8, gewoonMinuut: 0)
    kijk(p1?.aankomstVoor == d(9, 8, 50) && p1?.vanaf == d(9, 7, 30) && p1?.afspraak == "09:00 Overleg", "afspraak om 9: aankomen voor 8:50, NS vanaf 7:30", "\(String(describing: p1))")
    let teams = Dagstart.Afspraak(titel: "Stand-up", begin: d(9, 8, 30), eind: d(9, 9), plek: "Microsoft Teams")
    let p2 = Dagstart.treinPlan(dag: ma, afspraken: [teams], gewoonUur: 8, gewoonMinuut: 15)
    kijk(p2?.vertrekNa == d(9, 8, 15) && p2?.aankomstVoor == nil, "alleen een Teams-afspraak: je gewone vertrektijd")
    let middag = Dagstart.Afspraak(titel: "Lunch", begin: d(9, 13), eind: d(9, 14))
    kijk(Dagstart.treinPlan(dag: ma, afspraken: [middag], gewoonUur: 8, gewoonMinuut: 0)?.vertrekNa == d(9, 8), "afspraak na 12:00: je gewone vertrektijd")
    let heel = Dagstart.Afspraak(titel: "Verjaardag", begin: d(9, 0), eind: d(10, 0), heleDag: true)
    kijk(Dagstart.treinPlan(dag: ma, afspraken: [heel], gewoonUur: 8, gewoonMinuut: 0)?.vertrekNa == d(9, 8), "hele dag telt niet")
    kijk(Dagstart.treinPlan(dag: d(14, 0), afspraken: [], gewoonUur: 8, gewoonMinuut: 0) == nil, "zaterdag: geen trein")
    kijk(Dagstart.treinPlan(dag: d(15, 0), afspraken: [], gewoonUur: 8, gewoonMinuut: 0) == nil, "zondag: geen trein")
    for dag in 9...13 { kijk(Dagstart.treinPlan(dag: d(dag, 0), afspraken: [], gewoonUur: 8, gewoonMinuut: 0) != nil, "werkdag \(dag) november: wel") }

    let ritten = [rit(d(9, 7, 34), d(9, 8, 4)), rit(d(9, 7, 49), d(9, 8, 19), vervalt: true), rit(d(9, 8, 4), d(9, 8, 34)), rit(d(9, 8, 19), d(9, 8, 49), spoor: "7"), rit(d(9, 8, 34), d(9, 9, 4))]
    if let p1 { kijk(Dagstart.kiesRit(ritten, p1)?.van == d(9, 8, 19), "voor 8:50 aankomen: de trein van 8:19 (aan 8:49)") }
    if let p2 { kijk(Dagstart.kiesRit(ritten, p2)?.van == d(9, 8, 19), "vanaf 8:15: de trein van 8:19") }
    let p3 = Dagstart.treinPlan(dag: ma, afspraken: [], gewoonUur: 7, gewoonMinuut: 45)!
    kijk(Dagstart.kiesRit(ritten, p3)?.van == d(9, 8, 4), "vanaf 7:45: de 7:49 rijdt niet, dus 8:04")
    kijk(Dagstart.kiesRit(ritten, p3, na: d(9, 8, 10))?.van == d(9, 8, 19), "melding om 8:10: een trein die al weg is telt niet")
    let vroeg = Dagstart.treinPlan(dag: ma, afspraken: [Dagstart.Afspraak(titel: "Ontbijt", begin: d(9, 7), eind: d(9, 8))], gewoonUur: 8, gewoonMinuut: 0)!
    kijk(Dagstart.kiesRit(ritten, vroeg) == nil, "geen trein die op tijd aankomt: geen regel")

    // 4. De regel in de melding.
    let t = Dagstart.Trein(vertrek: d(9, 8, 19), naar: "Amsterdam Zuid", spoor: "7", vertraging: 0, van: "Utrecht Centraal", aan: d(9, 8, 49), voor: "09:00 Overleg")
    let i = Dagstart.inhoud(om: d(9, 7, 30), afspraken: [overleg], herinneringen: [], weer: nil, trein: t, vluchten: [])
    kijk(i?.tekst.contains("Trein naar je werk: 08:19 van Utrecht Centraal, spoor 7, aan 08:49 (voor 09:00 Overleg).") == true, "regel in de melding", i?.tekst ?? "nil")
    let leeg = Dagstart.inhoud(om: d(9, 7, 30), afspraken: [], herinneringen: [], weer: nil, trein: t, vluchten: [])
    kijk(leeg != nil, "alleen een trein is genoeg voor een melding")
    let oud = Dagstart.Trein(vertrek: d(9, 8, 19), naar: "Amsterdam Centraal", spoor: "5", vertraging: 2)
    kijk(Dagstart.inhoud(om: d(9, 7, 30), afspraken: [], herinneringen: [], weer: nil, trein: oud, vluchten: [])?.tekst.contains("Trein 08:19 (+2) naar Amsterdam Centraal, spoor 5.") == true, "de gevolgde trein blijft zoals hij was")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
