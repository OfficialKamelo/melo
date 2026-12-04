// Toets: geen belofte die Melo niet nakomt (MeloRegels.zonderBelofte, G01 15 nov 2026).
import Foundation
@main struct ToetsBelofte {
  static func main() {
    var goed = 0, fout = 0
    func check(_ ok: Bool, _ t: String, _ u: String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(t)  \(u)") } }
    let g01 = "Het spijt me dat je je trein gemist hebt. Ik zal de treininformatie opzoeken en je de volgende stappen laten zien. Kijk in de NS-app of op ns.nl wanneer de volgende trein gaat; je kaartje blijft meestal geldig."
    let z = MeloRegels.zonderBelofte(g01)
    check(!z.contains("Ik zal"), "G01: belofte eruit", z)
    check(z.contains("NS-app") && z.contains("spijt me"), "G01: de rest blijft", z)
    check(!MeloRegels.zonderBelofte("Let me check that for you. The next train leaves at 14:05.").contains("Let me"), "Engels: let me check eruit")
    check(!MeloRegels.zonderBelofte("Sorry to hear that. I'll look up the train times for you. Usually your ticket stays valid.").contains("I'll look up"), "Engels: I'll look up eruit")
    // Alleen een belofte: dan het origineel (niet leeg).
    let alleen = "Ik zal het even voor je opzoeken."
    check(MeloRegels.zonderBelofte(alleen) == alleen, "alleen een belofte: origineel blijft")
    // Geen belofte: ongewijzigd, ook niet bij "zoeken" in een gewone zin.
    for t in ["Je kunt de volgende trein zoeken in de NS-app. Je kaartje blijft geldig.", "Ik zal je niet lastigvallen met details: de trein gaat om 14:05.", "Bekijk de vertrektijden op ns.nl. Daar zie je ook storingen."] {
      check(MeloRegels.zonderBelofte(t) == t, "ongewijzigd: \(t.prefix(40))")
    }
    let g = (try? String(contentsOfFile: "Gedeeld/MeloGesprek.swift", encoding: .utf8)) ?? ""
    check(g.contains("MeloRegels.zonderBelofte(tekst)"), "het gesprek gebruikt het")
    print("toets-belofte: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
