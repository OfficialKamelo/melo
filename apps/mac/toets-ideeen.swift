// Toets voor Ideeën (Ideeen.swift, Muse-functies stap 3). Zonder Taken, agenda of model. sh toets-ideeen.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }
func L(_ nl: String, _ en: String) -> String { nl }

@main struct ToetsIdeeen {
  @MainActor static func main() {
    let alle = Ideeen.alle
    check(Set(alle.map(\.id)).count == alle.count, "elk idee een eigen id")
    for o in IdeeOnderwerp.allCases { check(alle.filter { $0.onderwerp == o }.count >= 3, "\(o.naam): minstens drie ideeën") }
    check(alle.allSatisfy { !$0.titel.isEmpty && !$0.regel.isEmpty && !$0.titel.hasSuffix(".") }, "titels zonder punt, met regel")
    check(alle.allSatisfy { $0.taak.soort != .vraag || !$0.taak.vraag.isEmpty }, "elke vaste vraag heeft een vraag")
    check(alle.allSatisfy { (0..<24).contains($0.taak.uur) && (1...7).contains($0.taak.weekdag) }, "tijden kloppen")
    check(alle.allSatisfy { $0.onderdelen.first?.titel == "Geplande taak" && $0.onderdelen.count == 3 }, "Wat zit erin: Geplande taak, wat, Melding")
    check(Ideeen.wanneer(alle[0].taak) == "Elke dag om 08:00", "wanneer dagelijks", Ideeen.wanneer(alle[0].taak))
    check(Ideeen.wanneer(alle[1].taak) == "Elke zondag om 19:00", "wanneer wekelijks", Ideeen.wanneer(alle[1].taak))

    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    let za = k.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 19, minute: 30))!   // zaterdag
    let dag8 = Ideeen.eerste(alle[0].taak, na: za, kalender: k)
    check(Ideeen.klaarZin(bestaat: true, eerste: dag8, nu: za, kalender: k) == "Klaar. De eerste komt morgen om 8:00.", "morgen om 8:00",
          Ideeen.klaarZin(bestaat: true, eerste: dag8, nu: za, kalender: k) ?? "nil")
    let ochtend = k.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 7))!
    let eten = alle.first { $0.id == "eten-1630" }!
    check(Ideeen.klaarZin(bestaat: true, eerste: Ideeen.eerste(eten.taak, na: ochtend, kalender: k), nu: ochtend, kalender: k) == "Klaar. De eerste komt vandaag om 16:30.", "vandaag om 16:30")
    let geld = alle.first { $0.id == "geld-vr" }!
    check(Ideeen.klaarZin(bestaat: true, eerste: Ideeen.eerste(geld.taak, na: za, kalender: k), nu: za, kalender: k) == "Klaar. De eerste komt op vrijdag om 17:00.", "op vrijdag om 17:00",
          Ideeen.klaarZin(bestaat: true, eerste: Ideeen.eerste(geld.taak, na: za, kalender: k), nu: za, kalender: k) ?? "nil")
    check(Ideeen.klaarZin(bestaat: false, eerste: dag8, nu: za, kalender: k) == nil, "geen Klaar zolang de taak niet bestaat")
    check(Ideeen.klaarZin(bestaat: true, eerste: nil, nu: za, kalender: k) == nil, "geen Klaar zonder moment")

    // Voorkeuren
    let plek = Bewaarplek<IdeeKeuze>.geheugen()
    let v = IdeeVoorkeuren(plek: plek)
    check(v.zichtbaar().map(\.0) == IdeeOnderwerp.allCases, "eerst de vaste volgorde")
    v.nietVoorMij("spaar-ma")
    check(!(v.zichtbaar().first { $0.0 == .geld }?.1.contains { $0.id == "spaar-ma" } ?? true), "Niet voor mij: weg")
    v.meer("klus-zo")
    check(v.zichtbaar().first?.0 == .thuis && v.zichtbaar().first?.1.first?.id == "klus-zo", "Meer zoals dit: onderwerp en idee eerst")
    v.meer("spaar-ma")
    check(v.zichtbaar().first { $0.0 == .geld }?.1.contains { $0.id == "spaar-ma" } == true, "Meer zoals dit haalt Niet voor mij weg")
    let t = UUID()
    check(!v.gedaan("dag-8", taak: t, bestaat: false) && v.taak("dag-8") == nil, "geen vinkje als de taak niet bestaat")
    check(v.gedaan("dag-8", taak: t, bestaat: true) && v.taak("dag-8") == t, "vinkje na een echte taak")
    let terug = IdeeVoorkeuren(plek: plek)
    check(terug.taak("dag-8") == t && terug.verborgen("spaar-ma") == false, "bewaard na herstart")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
