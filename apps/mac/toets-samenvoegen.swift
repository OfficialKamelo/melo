// Toets: Over jou samenvoegen (Samenvoegen.swift, 14 nov): welke feiten bij elkaar horen, en of een samengevoegde zin klopt.
//   sh toets-samenvoegen.sh
import Foundation

@main struct ToetsSamenvoegen {
  static func main() {
    var goed = 0, fout = 0
    func kijk(_ ok: Bool, _ naam: String) { if ok { goed += 1; print("✓", naam) } else { fout += 1; print("✗", naam) } }
    func st(_ t: String, mee: Bool = true, gevoelig: Bool = false) -> Samenvoegen.Stuk { .init(tekst: t, magMee: mee, gevoelig: gevoelig) }
    let f = [st("Mijn dochter heet Noor."), st("Noor is 6 jaar."), st("Mijn man heet Sam."), st("Sam werkt als timmerman."),
             st("Ik woon in Utrecht.", mee: false), st("Mijn zus Lot woont in Gent."), st("Ik heb een hond, Bram."),
             st("Mijn moeder woont in Zeeland."), st("Mijn moeder is jarig op 3 mei."), st("Ik leer Spaans.")]
    let g = Samenvoegen.groepen(f).map { Set($0) }
    kijk(g.contains([0, 1]), "groep: dochter + naam Noor")
    kijk(g.contains([2, 3]), "groep: man + naam Sam")
    kijk(g.contains([7, 8]), "groep: mijn moeder")
    kijk(!g.contains { $0.contains(4) || $0.contains(9) || $0.contains(6) }, "geen groep: woonplaats, taal, hond alleen")
    kijk(Samenvoegen.groepen([st("Ik woon in Utrecht."), st("Ik werk in Utrecht.")]).isEmpty, "geen groep: een plaats is geen mens")
    kijk(Samenvoegen.groepen([st("Mijn zus heet Lot."), st("Lot heeft een depressie.", gevoelig: true)]).isEmpty, "geen groep: gevoelig met niet-gevoelig")
    kijk(Samenvoegen.groepen([st("Mijn zus heet Lot.", mee: false), st("Lot woont in Gent.")]).isEmpty, "geen groep: zelf gezegd gaat niet mee")
    let vijf = (1...5).map { st("Mijn zoon \($0 == 1 ? "heet Daan" : "doet sport \($0)").") }
    kijk(Samenvoegen.groepen(vijf).first?.count == 4, "hooguit 4 per groep")
    let bron = ["Mijn dochter heet Noor.", "Noor is 6 jaar."]
    kijk(Samenvoegen.klopt("Mijn dochter Noor is 6 jaar.", bronnen: bron), "klopt: alles erin, niets erbij")
    kijk(Samenvoegen.klopt("Mijn dochter heet Noor en is 6 jaar oud.", bronnen: bron), "klopt: lijmwoorden mogen")
    kijk(!Samenvoegen.klopt("Mijn dochter Noor is 6.", bronnen: bron + ["Noor zit op ballet."]), "klopt niet: ballet ontbreekt")
    kijk(!Samenvoegen.klopt("Mijn lieve dochter Noor is 6 jaar.", bronnen: bron), "klopt niet: nieuw woord (lieve)")
    kijk(!Samenvoegen.klopt("Mijn dochter Noor is 7 jaar.", bronnen: bron), "klopt niet: ander getal")
    kijk(!Samenvoegen.klopt("Mijn zus Lot drinkt koffie.", bronnen: ["Mijn zus heet Lot.", "Lot drinkt geen koffie."]), "klopt niet: ontkenning weg")
    kijk(Samenvoegen.klopt("Mijn zus Lot drinkt geen koffie.", bronnen: ["Mijn zus heet Lot.", "Lot drinkt geen koffie."]), "klopt: ontkenning mee")
    kijk(!Samenvoegen.klopt("Mijn dochter Noor is 6 jaar.\nZe houdt van tekenen.", bronnen: bron), "klopt niet: twee regels")
    kijk(!Samenvoegen.klopt(String(repeating: "Noor ", count: 40), bronnen: bron), "klopt niet: te lang")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
