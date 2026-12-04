// Toets: Over jou ophalen (Ophalen.swift, 14 nov): stammen, BM25, RRF, niets bij geen duidelijke treffer, kortlevend verval.
//   sh toets-ophalen.sh
import Foundation

@main struct ToetsOphalen {
  static func main() {
    var goed = 0, fout = 0
    func kijk(_ ok: Bool, _ naam: String) { if ok { goed += 1; print("✓", naam) } else { fout += 1; print("✗", naam) } }
    kijk(Ophalen.stam("nachtdiensten") == "nachtdienst" && Ophalen.stam("kinderen") == "kind" && Ophalen.stam("noor") == "noor", "stammen")
    kijk(Ophalen.lijkt("dienst", "nachtdienst") && !Ophalen.lijkt("kat", "kater"), "lijkt: lang woord in lang woord")
    let f = ["Mijn dochter heet Noor.", "Ik werk in nachtdiensten.", "Ik heb een hond, Bram.", "Ik woon in Utrecht."]
    let b = Ophalen.bm25("Hoe combineer ik diensten met mijn dochter?", f)
    kijk(b[0] > 0 && b[1] > 0 && b[2] == 0 && b[3] == 0, "BM25: gedeelde stammen tellen, andere niet")
    kijk(Ophalen.bm25("Wat is de hoofdstad van Australië?", f).allSatisfy { $0 == 0 }, "BM25: geen treffer bij een algemene vraag")
    let r = Ophalen.rrf([[2, 0], [0, 1]])
    kijk((r[0] ?? 0) > (r[2] ?? 0) && (r[2] ?? 0) > (r[1] ?? 0), "RRF: in twee lijsten wint")
    kijk(Ophalen.kies("Wat is de hoofdstad van Australië?", f).isEmpty, "kies: niets als niets duidelijk scoort")
    kijk(Ophalen.kies("Wat is de hoofdstad van Australië?", f, cos: [0.60, 0.58, 0.61, 0.59]).isEmpty, "kies: vectoren rond de basislijn tellen niet")
    kijk(Ophalen.kies("Hoe vaak moet ik uitlaten?", f, cos: [0.55, 0.56, 0.82, 0.57]) == [2], "kies: een vector die duidelijk uitsteekt telt")
    kijk(Ophalen.kies("Hoe vaak moet ik mijn hond uitlaten?", f).first == 2, "kies: woord telt zonder vector")
    Ophalen.maxFeiten = 1
    kijk(Ophalen.kies("Noor en de nachtdiensten", f).count == 1, "kies: hooguit maxFeiten")
    Ophalen.maxFeiten = 6
    kijk(Ophalen.kortlevend("Ik ben zwanger.") && Ophalen.kortlevend("Ik werk voorlopig thuis.") && !Ophalen.kortlevend("Ik woon in Utrecht."), "kortlevend herkennen")
    let nu = Date(), dag: Double = 86_400
    kijk(Vervangen.rang(datum: nu - 130 * dag, bron: "gesprek", soort: nil, kort: true, nu: nu) < Vervangen.vervaagd, "kortlevend uit een gesprek vervaagt na ruim 4 maanden")
    kijk(Vervangen.rang(datum: nu - 130 * dag, bron: "gesprek", soort: nil, nu: nu) > Vervangen.vervaagd, "gewoon feit dan nog niet")
    kijk(Vervangen.rang(datum: nu - 500 * dag, bron: "zelf", soort: nil, nu: nu) == 1.0, "zelf gezegd en blijvend vervaagt nooit")
    // Vectoren vooraf: zonder ingebed bericht geen cosinus (dan alleen woorden), daarna wel.
    let vf = ["Ik heb een hond, Bram.", "Ik woon in Utrecht."]
    kijk(Ophalen.cosinus("Hoe vaak uitlaten?", vf) == nil && Ophalen.zonderVector("Hoe vaak uitlaten?", vf).count == 3, "vectoren: eerst niets klaar")
    Ophalen.bewaar(Ophalen.zonderVector("Hoe vaak uitlaten?", vf), [[1, 0], [0.9, 0.1], [0, 1]])
    let c = Ophalen.cosinus("Hoe vaak uitlaten?", vf) ?? []
    kijk(c.count == 2 && c[0] > 0.9 && c[1] < 0.1 && Ophalen.zonderVector("Hoe vaak uitlaten?", vf).isEmpty, "vectoren: na bewaren cosinus per feit")
    kijk(Ophalen.cosinus("Hoe vaak uitlaten?", vf + ["Nieuw feit."]) == nil, "vectoren: nieuw feit zonder vector = alleen woorden")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
