// Toets voor Wacht op jou, Geschiedenis en de statusregel (Muse-functies stap 1, 28 nov 2026). Zonder venster, zonder model,
// de lijst in het geheugen. sh toets-wachtopjou.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }

@main struct ToetsWachtOpJou {
  @MainActor static func main() async {
    let nu = Date()
    // Geschiedenis: nieuwste eerst, hooguit 500
    let log = GoedkeuringLog(plek: .geheugen())
    log.voeg(Beslissing(op: nu.addingTimeInterval(-60), kop: "Oud", uitkomst: .toegestaan))
    log.voeg(Beslissing(op: nu, kop: "Nieuw", uitkomst: .geweigerd))
    log.voeg(Beslissing(op: nu.addingTimeInterval(-30), kop: "Midden", uitkomst: .teruggezet))
    check(log.items.map(\.kop) == ["Nieuw", "Midden", "Oud"], "nieuwste eerst", log.items.map(\.kop).joined(separator: ","))
    for i in 0..<520 { log.voeg(Beslissing(op: nu.addingTimeInterval(Double(i)), kop: "x\(i)", uitkomst: .toegestaan)) }
    check(log.items.count == 500, "hooguit 500", "\(log.items.count)")
    check(log.items.first?.kop == "x519", "de nieuwste blijft", log.items.first?.kop ?? "")
    log.voeg(Beslissing(op: nu.addingTimeInterval(1000), kop: String(repeating: "k", count: 900), uitkomst: .toegestaan))
    check(log.items.contains { $0.kop.count == 200 }, "lange kop ingekort tot 200")
    log.wis()
    check(log.items.isEmpty, "wis maakt leeg")

    // Bewaren: wat er stond komt terug; een plek op slot wordt niet overschreven
    let plek = Bewaarplek<Beslissing>.geheugen()
    let a = GoedkeuringLog(plek: plek)
    a.voeg(Beslissing(op: nu, kop: "Bewaard", waar: "Outlook", wat: "3 mails naar Archief", uitkomst: .toegestaan))
    let b = GoedkeuringLog(plek: plek)
    check(b.items.first?.kop == "Bewaard" && b.items.first?.waar == "Outlook", "terug na herstart")
    let slot = GoedkeuringLog(plek: .opSlot())
    slot.voeg(Beslissing(op: nu, kop: "x", uitkomst: .toegestaan))
    check(!slot.lijst.plek.schrijf([]) && slot.lijst.opSlot, "op slot: niet geschreven")

    // Uitkomsten in het Nederlands
    check(Beslissing.Uitkomst.allCases.map { Beslissing(op: nu, kop: "", uitkomst: $0).uitkomstTekst } == ["Toegestaan", "Geweigerd", "Verlopen", "Teruggezet"], "uitkomsten nl")

    // De kaart zelf (App/Goedkeuring.swift) gebruikt UIKit; die toetst de Mac (toets-wachtopjou daar, 24/0).

    // Status
    check(MeloStatus.bepaal(wacht: false, bezig: true, verbonden: true).tekst == "Is bezig", "Is bezig")
    check(MeloStatus.bepaal(wacht: false, bezig: false, verbonden: true).tekst == "Verbonden", "Verbonden")
    check(MeloStatus.bepaal(wacht: false, bezig: false, verbonden: false).tekst == "Niet verbonden", "Niet verbonden")

    // Tijd en plat maken
    let k = Calendar.current
    let veertien = k.date(bySettingHour: 14, minute: 2, second: 0, of: nu)!
    check(MuseTijd.regel(veertien, nu: veertien) == "Vandaag 14:02", "Vandaag 14:02", MuseTijd.regel(veertien, nu: veertien))
    check(MuseTijd.regel(veertien, nu: veertien.addingTimeInterval(86400)) == "Gisteren 14:02", "Gisteren")
    let nov = k.date(from: DateComponents(year: 2026, month: 11, day: 3, hour: 9, minute: 5))!
    check(MuseTijd.regel(nov, nu: veertien).hasPrefix("3 nov"), "3 nov 09:05", MuseTijd.regel(nov, nu: veertien))
    check(Plat.tekst("Café Één") == "cafe een", "plat: accenten en hoofdletters", Plat.tekst("Café Één"))

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
