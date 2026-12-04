// Toetst VastOnderhoud.swift (18 nov 2026, dagfuncties stap 8): "CV-ketel elk jaar in oktober", "filter elke 6 maanden" en zo in
// NL, EN en DE, met de volgende datum. Ook wat NIET mag: geen herhaling, een maand die niet past, geen titel, elke week, om de
// 2 jaar in een maand zonder laatste keer. Op de Mac, zonder model.
// Draai: sh toets-vastonderhoud.sh
import Foundation

@main struct ToetsVastOnderhoud {
  static var goed = 0, fout = 0
  static func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") }
  }
  static let k = Calendar.current
  static func dag(_ j: Int, _ m: Int, _ d: Int, _ u: Int = 0) -> Date { k.date(from: DateComponents(year: j, month: m, day: d, hour: u))! }
  static let nu = dag(2026, 11, 18, 9)
  static func v(_ t: String, laatst: Date? = nil) -> Date? { VastOnderhoud.lees(t).flatMap { VastOnderhoud.volgende($0, nu: nu, laatst: laatst) } }

  static func main() {
    let a = VastOnderhoud.lees("CV-ketel elk jaar in oktober")
    zie("cv-ketel: titel, 12, oktober", a == .init(titel: "CV-ketel", elkeMaanden: 12, maand: 10), "\(String(describing: a))")
    zie("cv-ketel: volgende 1 okt 2027", v("CV-ketel elk jaar in oktober") == dag(2027, 10, 1))
    zie("apk: 1 maart 2027", v("APK elk jaar in maart") == dag(2027, 3, 1) && VastOnderhoud.lees("APK elk jaar in maart")?.titel == "APK")
    let f = VastOnderhoud.lees("filter elke 6 maanden")
    zie("filter: Filter, 6, geen maand", f == .init(titel: "Filter", elkeMaanden: 6, maand: nil), "\(String(describing: f))")
    zie("filter: 6 maanden vanaf nu", v("filter elke 6 maanden") == dag(2027, 5, 18))
    zie("filter: vanaf de laatste keer", v("filter elke 6 maanden", laatst: dag(2026, 9, 1)) == dag(2027, 3, 1))
    zie("filter: laatste keer lang geleden, doortellen", v("filter elke 6 maanden", laatst: dag(2025, 1, 1)) == dag(2027, 1, 1))
    let r = VastOnderhoud.lees("Elk half jaar in april de ramen laten wassen")
    zie("ramen: titel zonder lidwoord", r?.titel == "Ramen laten wassen" && r?.elkeMaanden == 6 && r?.maand == 4, "\(String(describing: r))")
    zie("ramen: april en oktober, dus april 2027", v("Elk half jaar in april de ramen laten wassen") == dag(2027, 4, 1))
    zie("rookmelders: elke maand", v("rookmelders testen elke maand") == dag(2026, 12, 18))
    zie("btw: elk kwartaal", v("BTW-aangifte elk kwartaal") == dag(2027, 2, 18))
    zie("deze maand: vandaag", v("Winterbanden elk jaar in november") == dag(2026, 11, 18))
    zie("om de 2 jaar zonder maand", v("Schilderwerk om de 2 jaar") == dag(2028, 11, 18))
    zie("om de 2 jaar in september met laatste keer", v("Schoorsteen vegen om de twee jaar in september", laatst: dag(2025, 9, 1)) == dag(2027, 9, 1))
    zie("en: boiler every year in October", VastOnderhoud.lees("Service the boiler every year in October") == .init(titel: "Service the boiler", elkeMaanden: 12, maand: 10))
    zie("en: every 3 months", v("Replace the water filter every 3 months") == dag(2027, 2, 18) && VastOnderhoud.lees("Replace the water filter every 3 months")?.titel == "Replace the water filter")
    zie("de: jedes Jahr im Oktober", VastOnderhoud.lees("Heizung warten jedes Jahr im Oktober") == .init(titel: "Heizung warten", elkeMaanden: 12, maand: 10))
    zie("de: alle 6 Monate", VastOnderhoud.lees("Filter wechseln alle 6 Monate")?.elkeMaanden == 6)
    zie("de: halbjährlich ist 6, nicht jährlich", VastOnderhoud.lees("Dachrinne halbjährlich reinigen")?.elkeMaanden == 6)

    // MARK: niet
    zie("niet: geen herhaling", VastOnderhoud.lees("CV-ketel in oktober") == nil)
    zie("niet: elke 5 maanden in maart past niet", VastOnderhoud.lees("Filter elke 5 maanden in maart") == nil)
    zie("niet: elke maand in maart", VastOnderhoud.lees("Filter elke maand in maart") == nil)
    zie("niet: geen titel", VastOnderhoud.lees("Elk jaar") == nil)
    zie("niet: elke week", VastOnderhoud.lees("Elke week de planten water geven") == nil)
    zie("niet: om de 2 jaar in september zonder laatste keer (welk jaar?)", v("Schoorsteen vegen om de twee jaar in september") == nil)
    zie("niet: 'may' zonder 'in' is geen maand", VastOnderhoud.lees("You may service it every year")?.maand == nil)

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
