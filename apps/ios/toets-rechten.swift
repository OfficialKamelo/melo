// Toets voor de rechten per koppeling (Poort.swift, Rechten; Muse-functies stap 10): de poort dwingt ze af, ook met een tik.
// De voorkeuren in het geheugen. sh toets-rechten.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }

@main struct ToetsRechten {
  static func main() {
    nonisolated(unsafe) var opslag: [String: Bool] = [:]
    Koppelrechten.lees = { opslag[$0] }
    Koppelrechten.schrijf = { opslag[$0] = $1 }
    Poort.inProef = false
    let mail = Handeling(soort: .versturen, dienst: "outlook", aan: ["Sanne <s@x.nl>"], actie: "createReply")
    let plan = Handeling(soort: .plannen, dienst: "agenda", wanneer: [DateInterval(start: Date().addingTimeInterval(86400), duration: 3600)])
    check(Koppelrechten.mag(.maken, "agenda") && Koppelrechten.mag(.veranderen, "outlook"), "standaard alles aan")
    check(Poort.vooraf(mail) == .ja && Poort.vooraf(plan) == .ja, "standaard: de poort laat het door (versturen nog steeds na tik)")
    check(Poort.mag(mail, nil).isNee, "versturen zonder tik: nog altijd nee")

    Koppelrechten.zet(.veranderen, "outlook", false)
    check(Poort.vooraf(mail).isNee, "versturen uit voor Outlook: vooraf nee")
    let t = Poort.naTik(mail)
    check(Poort.mag(mail, t).isNee, "ook mét tik: nee")
    if case .nee(let z) = Poort.vooraf(mail) { check(z.contains("versturen of wijzigen staat uit"), "zin zegt waarom", z) } else { check(false, "zin") }
    check(Poort.vooraf(Handeling(soort: .verwijderen, dienst: "outlook")).isNee && Poort.vooraf(Handeling(soort: .verplaatsen, dienst: "outlook")).isNee, "ook verwijderen en verplaatsen")
    check(Poort.vooraf(Handeling(soort: .versturen, dienst: "gmail")) == .ja, "andere koppeling: niet geraakt")

    Koppelrechten.zet(.maken, "agenda", false)
    check(Poort.vooraf(plan).isNee && Poort.mag(plan, nil).isNee, "maken uit voor Agenda: plannen nee")
    check(Poort.vooraf(Handeling(soort: .jezelf, dienst: "agenda")) == .ja, "een bericht aan jezelf vraagt geen recht")
    check(Poort.vooraf(Handeling(soort: .betalen, dienst: "agenda")).isNee, "betalen blijft nooit")

    Koppelrechten.zet(.veranderen, "mail", false)
    check(Poort.vooraf(Handeling(soort: .versturen, dienst: "mailApp")).isNee && Poort.vooraf(Handeling(soort: .versturen, dienst: "icloud")).isNee, "Mail, iCloud en Gmail via Mail delen één recht")
    Koppelrechten.zet(.veranderen, "outlook", true)
    let t2 = Poort.naTik(mail)
    check(Poort.mag(mail, t2) == .ja, "weer aan: met tik mag het weer")
    check(Koppelrechten.sleutel(.maken, "Outlook") == "recht.outlook.maken", "sleutel per koppeling")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
