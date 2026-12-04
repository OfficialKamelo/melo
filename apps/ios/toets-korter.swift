// Toets voor Gedeeld/Korter.swift (15 nov 2026): "Maak het korter" herschrijft het vorige antwoord echt korter.
import Foundation

@main struct ToetsKorter {
  static func main() {
    var goed = 0, fout = 0
    func check(_ ok: Bool, _ t: String, _ u: String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(t)  \(u)") } }
    for t in ["Maak het korter", "maak het wat korter", "Kun je het korter?", "kun je dat korter maken", "korter graag", "Make it shorter", "shorter please", "Mach es kürzer", "vat het samen", "tl;dr", "in het kort"] {
      check(Korter.vraag(t), "herkent: \(t)")
    }
    for t in ["Zet ze terug", "Is dat korter dan 5 km?", "Wat is de kortste route naar Utrecht?", "Schrijf mijn week", "Maak een korte notitie: melk", "korte vraag: hoe laat is het?"] {
      check(!Korter.vraag(t), "geen korter-vraag: \(t)")
    }
    let week = (try? String(contentsOfFile: "harnas/basis/w01-week.txt", encoding: .utf8)) ?? ""
    check(Korter.woorden(week) > 25, "W01-antwoord ingelezen", "\(Korter.woorden(week))")
    // Alleen bevestigen is geen kortere versie (de fout van 15 nov).
    check(!Korter.goed("Oké, ik zal het kort houden.", vorig: week), "bevestiging telt niet")
    check(!Korter.goed(week, vorig: week), "even lang telt niet")
    check(Korter.goed("Deze week heb je geen afspraken. Je bent elke dag vrij.", vorig: week), "echt korter telt")
    // De app kort zelf in: korter, en de dagen staan er nog in.
    let kort = Korter.inkorten(week)
    check(Korter.woorden(kort) <= Korter.woorden(week) / 2 + 12 && Korter.woorden(kort) < Korter.woorden(week), "inkorten: hooguit ongeveer de helft", "\(Korter.woorden(kort)) van \(Korter.woorden(week)): \(kort)")
    check(!kort.isEmpty && Korter.goed(kort, vorig: week), "inkorten: telt als echt korter", kort)
    check(kort.lowercased().contains("vrij") || kort.lowercased().contains("geen afspraken") || kort.lowercased().contains("november"), "inkorten: de inhoud blijft (vrije dagen)", kort)
    // Het gesprek gebruikt het.
    let g = (try? String(contentsOfFile: "Gedeeld/MeloGesprek.swift", encoding: .utf8)) ?? ""
    check(g.contains("Korter.vraag(t)") && g.contains("Korter.inkorten(v)"), "MeloGesprek: herschrijven en anders zelf inkorten")
    print("toets-korter: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
