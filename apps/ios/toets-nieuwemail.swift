// Toets: Nieuwe mail (18 nov 2026, App/NieuweMail.swift). Alleen MailSindsRegel: welk tijdvak, welke mail telt, wanneer de
// stempel schuift. Geen netwerk, geen mailbox, geen UserDefaults.
//   sh toets-nieuwemail.sh
import Foundation

@main struct ToetsNieuweMail {
  static var goed = 0, fout = 0
  static func ok(_ b: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if b { goed += 1; print("ok    \(naam)") } else { fout += 1; print("FOUT  \(naam)  \(uitleg())") }
  }

  static func main() {
    let nu = Date(timeIntervalSince1970: 1_800_000_000)
    let uur: TimeInterval = 3600

    // Tijdvak
    let eerste = MailSindsRegel.venster(tot: nil, nu: nu)
    ok(eerste.start == nu.addingTimeInterval(-24 * uur) && eerste.end == nu, "eerste keer: 24 uur terug")
    let tot = nu.addingTimeInterval(-2 * uur)
    ok(MailSindsRegel.venster(tot: tot, nu: nu).start == tot, "daarna: vanaf de stempel")
    let toekomst = MailSindsRegel.venster(tot: nu.addingTimeInterval(uur), nu: nu)
    ok(toekomst.start == nu && toekomst.duration == 0, "stempel in de toekomst telt als nu")

    // Welke mail telt
    let v = MailSindsRegel.venster(tot: tot, nu: nu)
    ok(!MailSindsRegel.telt(tot, in: v), "precies op de stempel: al gezien")
    ok(MailSindsRegel.telt(tot.addingTimeInterval(1), in: v), "net na de stempel: nieuw")
    ok(MailSindsRegel.telt(nu, in: v), "precies nu: nieuw")
    ok(!MailSindsRegel.telt(nu.addingTimeInterval(1), in: v), "na nu: de volgende keer")
    ok(!MailSindsRegel.telt(tot.addingTimeInterval(-60), in: v), "voor de stempel: oud")

    // Stempel
    ok(MailSindsRegel.stempel(oud: tot, nu: nu, gelukt: 1) == nu, "één mailbox lukte: stempel naar nu")
    ok(MailSindsRegel.stempel(oud: tot, nu: nu, gelukt: 0) == tot, "niets lukte: stempel blijft")
    ok(MailSindsRegel.stempel(oud: nil, nu: nu, gelukt: 0) == nil, "niets lukte, nog geen stempel: blijft leeg")

    // Elke mail één keer: twee rondes achter elkaar
    let mails = [nu.addingTimeInterval(-3 * uur), nu.addingTimeInterval(-1 * uur), nu.addingTimeInterval(-60)]
    var stempel: Date? = nil
    let ronde1 = nu.addingTimeInterval(-90 * 60)
    let v1 = MailSindsRegel.venster(tot: stempel, nu: ronde1)
    let r1 = mails.filter { $0 <= ronde1 && MailSindsRegel.telt($0, in: v1) }
    stempel = MailSindsRegel.stempel(oud: stempel, nu: ronde1, gelukt: 1)
    let v2 = MailSindsRegel.venster(tot: stempel, nu: nu)
    let r2 = mails.filter { MailSindsRegel.telt($0, in: v2) }
    ok(r1.count == 1 && r2.count == 2 && Set(r1).isDisjoint(with: r2), "twee rondes: elke mail één keer", "\(r1.count) + \(r2.count)")

    // Volgorde en grens
    let veel = (0..<55).map { nu.addingTimeInterval(-Double($0) * 60) }.shuffled()
    let o = MailSindsRegel.orden(veel) { $0 }
    ok(o.count == 40, "hooguit 40", "\(o.count)")
    // Audit 18 nov: pagina's, zodat oudere mail (met rekeningen) niet wegvalt.
    let vak = DateInterval(start: Date(timeIntervalSince1970: 0), end: Date(timeIntervalSince1970: 1000))
    let p2 = MailSindsRegel.volgende(vak, aantal: 40, oudste: Date(timeIntervalSince1970: 600))
    ok(p2 == DateInterval(start: vak.start, end: Date(timeIntervalSince1970: 600)), "volle pagina: volgende tot de oudste", "\(String(describing: p2))")
    ok(MailSindsRegel.volgende(vak, aantal: 39, oudste: Date(timeIntervalSince1970: 600)) == nil, "niet vol: geen volgende pagina")
    ok(MailSindsRegel.volgende(vak, aantal: 40, oudste: vak.start) == nil, "oudste op het begin: klaar")
    ok(MailSindsRegel.volgende(vak, aantal: 40, oudste: nil) == nil, "lege pagina: klaar")
    ok(MailSindsRegel.orden(veel, max: 200) { $0 }.count == min(veel.count, 200), "orden met eigen grens")
    ok(o.first == nu && zip(o, o.dropFirst()).allSatisfy { $0 > $1 }, "nieuwste eerst")

    print("\n\(goed) goed, \(fout) fout")
    if fout > 0 { exit(1) }
  }
}
