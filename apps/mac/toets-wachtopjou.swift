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

    // De echte kaart (Goedkeuring.swift): ja, nee en verlopen komen in de geschiedenis
    GoedkeuringLog.gedeeld.plek = .geheugen()
    let g = Goedkeuring.gedeeld
    g.kijkers = 1
    let v = Goedkeuring.Verzoek(soort: .verstuur, waar: "Notion", wat: "Pagina maken", detail: "{\"titel\":\"Boodschappen\"}")
    let t1 = Task { await g.vraag(v) }
    while g.verzoek == nil { await Task.yield() }
    check(g.verzoek != nil, "kaart wacht (Wacht op jou)")
    check(MeloStatus.bepaal(wacht: g.verzoek != nil, bezig: true, verbonden: true) == .wachtOpJou, "status: Wacht op jou gaat voor bezig")
    g.antwoord(true)
    let ja = await t1.value
    check(ja, "ja gegeven")
    check(GoedkeuringLog.gedeeld.items.first?.uitkomst == .toegestaan && GoedkeuringLog.gedeeld.items.first?.waar == "Notion", "ja staat als Toegestaan in de geschiedenis")
    check(g.verzoek == nil, "na ja: niets meer in Wacht op jou")

    let t2 = Task { await g.vraag(Goedkeuring.Verzoek(soort: .verwijder, waar: "Je Melo-map", wat: "rapport.pdf weggooien")) }
    while g.verzoek == nil { await Task.yield() }
    g.antwoord(false)
    _ = await t2.value
    check(GoedkeuringLog.gedeeld.items.first?.uitkomst == .geweigerd, "nee staat als Geweigerd")

    let t3 = Task { await g.vraag(Goedkeuring.Verzoek(soort: .verstuur, waar: "Slack", wat: "Bericht")) }
    while g.verzoek == nil { await Task.yield() }
    let id = g.verzoek!.id
    g.antwoord(false, voor: id, verlopen: true)
    _ = await t3.value
    check(GoedkeuringLog.gedeeld.items.first?.uitkomst == .verlopen, "twee minuten niemand: Verlopen")
    g.antwoord(true, voor: UUID())
    check(GoedkeuringLog.gedeeld.items.count == 3, "antwoord voor een andere kaart telt niet", "\(GoedkeuringLog.gedeeld.items.count)")

    // Lijstkaart: alleen de rijen die aan stonden
    var lv = Goedkeuring.Verzoek(soort: .wijzig, waar: "Outlook", wat: "")
    lv.items = [Goedkeuring.Item(id: "1", titel: "Bol.com", regel: ""), Goedkeuring.Item(id: "2", titel: "LinkedIn", regel: "", aan: false)]
    let bl = lv.beslissing(Beslissing.Uitkomst.toegestaan, aan: 1)
    check(bl.detail == "• Bol.com", "alleen aangevinkte rijen in de geschiedenis", bl.detail)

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
