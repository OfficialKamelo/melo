// Toets voor Doelen (Doelen.swift, Muse-functies stap 5). Zonder meldingen of model. sh toets-doelen.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }
func L(_ nl: String, _ en: String) -> String { nl }

@main struct ToetsDoelen {
  @MainActor static func main() {
    // Herkennen
    let a = DoelHerkenning.verzoek("Nieuw doel: elke week hardlopen")
    check(a?.titel == "Elke week hardlopen" && a?.categorie == .gezondheid, "nieuw doel: hardlopen = Gezondheid", "\(a?.titel ?? "nil") \(a?.categorie.rawValue ?? "")")
    check(DoelHerkenning.verzoek("mijn doel is 2000 euro sparen voor de zomer.")?.categorie == .geld, "sparen = Geld")
    check(DoelHerkenning.verzoek("Ik heb een nieuw doel: vaker mijn oma bellen")?.categorie == .relaties, "oma bellen = Relaties")
    check(DoelHerkenning.verzoek("doel: Spaans leren")?.categorie == .hobby, "Spaans = Hobby")
    check(DoelHerkenning.verzoek("nieuw doel: promotie halen op mijn werk")?.categorie == .werk, "promotie = Werk")
    check(DoelHerkenning.verzoek("nieuw doel: elke dag mijn inbox leeg")?.categorie == .productiviteit, "inbox = Productiviteit")
    check(DoelHerkenning.verzoek("Wat is een goed doel voor een goed doel?") == nil, "een vraag over doelen is geen nieuw doel")
    check(DoelHerkenning.verzoek("nieuw doel: ok") == nil, "te kort: niets")
    check(DoelHerkenning.verzoek("Hoe laat is het?") == nil, "gewone vraag: niets")

    // Gelijk doel
    let lijst = DoelenLijst(plek: .geheugen())
    let v1 = DoelHerkenning.voorstel("Elke week hardlopen", .gezondheid, bestaande: lijst.doelen)
    check(v1.gelijk == nil && v1.plan.count == 3, "eerste doel: plan van drie, geen vraag")
    check(DoelHerkenning.vraag(v1).hasPrefix("Elke week hardlopen (Gezondheid). Zo pak ik het aan:"), "zin bij een nieuw doel")
    let d1 = lijst.maak(v1)
    check(lijst.doel(d1.id)?.subdoelen.count == 3, "doel staat erin met drie stappen")
    let v2 = DoelHerkenning.voorstel("Vaker hardlopen in het park", .gezondheid, bestaande: lijst.doelen)
    check(v2.gelijk == d1.id, "lijkt op hardlopen")
    check(DoelHerkenning.vraag(v2) == "Je hebt al Elke week hardlopen. Nieuw doel of erbij?", "de vraag eerst", DoelHerkenning.vraag(v2))
    check(DoelHerkenning.voorstel("2000 euro sparen", .geld, bestaande: lijst.doelen).gelijk == nil, "sparen lijkt niet op hardlopen")
    lijst.voegBij(v2, aan: d1.id)
    check(lijst.doelen.count == 1 && lijst.doel(d1.id)?.subdoelen.last?.titel == "Vaker hardlopen in het park", "erbij: als stap")

    // Stappen, check-in, reeks
    let stap = lijst.doel(d1.id)!.subdoelen[0].id
    lijst.vink(d1.id, stap: stap)
    check(abs(lijst.doel(d1.id)!.voortgang - 0.25) < 0.001, "voortgang 1 van 4")
    check(lijst.doel(d1.id)!.volgendeStap?.titel == "Doe de eerste keer kort: twintig minuten", "volgende stap")
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    let vandaag = k.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 20, minute: 30))!
    for i in [2, 1, 0] { lijst.checkIn(d1.id, gedaan: true, nu: vandaag.addingTimeInterval(Double(-i) * 86400), kalender: k) }
    check(lijst.doel(d1.id)!.reeks(nu: vandaag, kalender: k) == 3, "reeks van drie dagen")
    lijst.checkIn(d1.id, gedaan: false, nu: vandaag, kalender: k)
    check(lijst.doel(d1.id)!.checkIns.count == 3 && lijst.doel(d1.id)!.reeks(nu: vandaag, kalender: k) == 2, "tweede check-in op dezelfde dag vervangt de eerste")
    let melding = DoelHerkenning.checkIn(lijst.doel(d1.id)!)
    check(melding.titel == "Elke week hardlopen" && melding.tekst == "Heb je er vandaag aan gewerkt? Volgende stap: Doe de eerste keer kort: twintig minuten.", "check-in met de volgende stap", melding.tekst)

    // Klaar-zin
    let middag = k.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 14))!
    check(DoelHerkenning.klaarZin(bestaat: true, uur: 20, minuut: 0, nu: middag, kalender: k) == "Klaar. Je eerste check-in komt vanavond om 20:00.", "vanavond om 20:00")
    check(DoelHerkenning.klaarZin(bestaat: true, uur: 20, minuut: 0, nu: vandaag, kalender: k) == "Klaar. Je eerste check-in komt morgen om 20:00.", "na 20:00: morgen")
    check(DoelHerkenning.klaarZin(bestaat: false, uur: 20, minuut: 0, nu: middag, kalender: k) == nil, "geen Klaar zonder doel")

    // Bewaren en op slot
    let plek = Bewaarplek<Doel>.geheugen()
    let x = DoelenLijst(plek: plek); x.maak(v1)
    check(DoelenLijst(plek: plek).doelen.first?.titel == "Elke week hardlopen", "bewaard na herstart")
    var gemeld = 0
    x.naWijziging = { _ in gemeld += 1 }
    x.stop(x.doelen[0].id)
    check(gemeld == 1 && x.doelen[0].actief == false, "stoppen: melding opnieuw gepland")
    check(DoelHerkenning.gelijkend("hardlopen", in: x.doelen) == nil, "een gestopt doel telt niet als gelijk")
    let slot = DoelenLijst(plek: .opSlot()); slot.maak(v1)
    check(slot.lijst.opSlot, "op slot: niets overschreven")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
