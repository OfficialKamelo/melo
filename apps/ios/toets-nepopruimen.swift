// Toets voor NepOpruimen (Gedeeld/Connectors.swift, 15 nov 2026). De toets van 1000 (-connectorNep) schreef nep-sleutels in
// de echte Sleutelhanger van Robin's iPhone; NepOpruimen haalt die één keer weg en laat echte sleutels staan.
// Draaien: sh toets-nepopruimen.sh. Sleutels alleen in het geheugen (Sleutelhanger.geheugen); instellingen in een eigen
// UserDefaults-suite van deze toets.
import Foundation
import SwiftUI

extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static var suites: [String] = []
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  /// Precies wat NepDiensten.start schreef (App/NepDiensten.swift, tot 15 nov).
  static func nepSleutels() -> [Sleutelhanger.Plek: Sleutels] {
    let ver = Date().addingTimeInterval(365 * 86400)
    return [.microsoft: Sleutels(toegang: "nep", vernieuw: "nep", tot: ver, account: "robin@outlook.com"),
            .dropbox: Sleutels(toegang: "nep", vernieuw: "nep", tot: ver, account: "robin@kamelo.eu"),
            .github: Sleutels(toegang: "nep", vernieuw: "", tot: ver, account: "robinvdb"),
            .google: Sleutels(toegang: "nep", vernieuw: "nep", tot: ver, account: "robin.vdb@gmail.com"),
            .icloud: Sleutels(toegang: NepIMAP.wachtwoord, vernieuw: "robin", tot: .distantFuture, account: "robin@icloud.com")]
  }
  /// Een nieuwe, lege suite alleen voor deze toets.
  @MainActor static func suite() -> UserDefaults {
    let naam = "toets.nepopruimen." + UUID().uuidString
    suites.append(naam)
    return UserDefaults(suiteName: naam)!
  }

  @MainActor static func main() {
    check(NepOpruimen.nepIMAPWachtwoord == NepIMAP.wachtwoord, "wachtwoord van NepIMAP gelijk")

    // 1. Alles nep (zoals na de toets van 1000): alles weg, Microsoft-schakelaars uit.
    Sleutelhanger.geheugen = nepSleutels()
    var d = suite()
    for s in NepOpruimen.microsoftSchakelaars { d.set(true, forKey: "connector.\(s)"); d.set("login verlopen", forKey: "connector.fout.\(s)") }
    d.set(true, forKey: "connector.ns")
    var weg = NepOpruimen.ruimOp(d)
    check(Set(weg) == Set(Sleutelhanger.Plek.allCases), "alles nep: alle vijf weg", "\(weg)")
    check(Sleutelhanger.Plek.allCases.allSatisfy { Sleutelhanger.lees($0) == nil }, "alles nep: niets meer in de Sleutelhanger")
    check(NepOpruimen.microsoftSchakelaars.allSatisfy { !d.bool(forKey: "connector.\($0)") }, "alles nep: Microsoft-schakelaars uit")
    check(NepOpruimen.microsoftSchakelaars.allSatisfy { d.string(forKey: "connector.fout.\($0)") == nil }, "alles nep: foutregels weg")
    check(d.bool(forKey: "connector.ns"), "NS blijft aan (geen login, niet van de proef)")
    check(!ConnectorDienst.gmail.aan && !ConnectorDienst.icloud.aan && !ConnectorDienst.outlook.aan, "alles nep: daarna niets verbonden")

    // 2. Echte Outlook-login na de proef (Ander account), een echt iCloud-wachtwoord, de rest nog nep.
    var mix = nepSleutels()
    mix[.microsoft] = Sleutels(toegang: "eyJ0eXAiOiJKV1QiLCJh.echt", vernieuw: "M.C5_BAY.echt", tot: Date().addingTimeInterval(3600), account: "robin@hotmail.com")
    mix[.icloud] = Sleutels(toegang: "abcd-efgh-ijkl-mnop", vernieuw: "robin", tot: .distantFuture, account: "robin@icloud.com")
    Sleutelhanger.geheugen = mix
    d = suite()
    for s in NepOpruimen.microsoftSchakelaars { d.set(true, forKey: "connector.\(s)") }
    d.set(true, forKey: "icloud.mailAntwoord")
    weg = NepOpruimen.ruimOp(d)
    check(Set(weg) == [.dropbox, .github, .google], "mix: alleen de nep-sleutels weg", "\(weg)")
    check(Sleutelhanger.lees(.microsoft)?.account == "robin@hotmail.com", "mix: echte Microsoft-login blijft")
    check(Sleutelhanger.lees(.icloud)?.toegang == "abcd-efgh-ijkl-mnop", "mix: echt app-wachtwoord van iCloud blijft")
    check(NepOpruimen.microsoftSchakelaars.allSatisfy { d.bool(forKey: "connector.\($0)") }, "mix: schakelaars blijven bij een echte Microsoft-login")
    check(d.bool(forKey: "icloud.mailAntwoord"), "mix: antwoordvoorstellen van een echte iCloud blijven")
    check(Sleutelhanger.echtIngelogd(.microsoft), "mix: echte Microsoft-login telt als ingelogd")

    // 3. Een nep-sleutel telt bij Verbind als niet ingelogd.
    Sleutelhanger.geheugen = nepSleutels()
    check(!Sleutelhanger.echtIngelogd(.microsoft), "nep-Microsoft telt niet als ingelogd")
    Sleutelhanger.geheugen = [:]
    check(!Sleutelhanger.echtIngelogd(.microsoft), "geen sleutel: niet ingelogd")

    // 4. Gmail zonder client-ID (deze bouw): nooit verbonden, ook met een sleutel; en geen "verbind opnieuw".
    Sleutelhanger.geheugen = nepSleutels()
    check(!Gmail.klaar, "toets kent geen Google client-ID")
    check(!ConnectorDienst.gmail.aan, "Gmail zonder client-ID telt niet als verbonden")
    check(!MailBron.voor("wat staat er in mijn gmail?").contains(.gmail), "Gmail niet als mailbox gelezen")
    let zin = Connectors.fout(.gmail, ConnectorFout.status(401))
    check(!zin.localizedCaseInsensitiveContains("opnieuw"), "Gmail-fout zonder client-ID vraagt niet om opnieuw verbinden", zin)

    // 5. bijStart: niets bij een proefstart, en niets zolang de proef het geheugen gebruikt. (Zonder geheugen zou bijStart de
    // echte Sleutelhanger van de Mac lezen: die stand toetst deze toets niet.)
    Sleutelhanger.geheugen = nepSleutels()
    d = suite()
    check(NepOpruimen.bijStart(["Melo", "-connectorNep"], d).isEmpty, "proefstart: niet opruimen")
    check(NepOpruimen.bijStart(["Melo"], d).isEmpty && Sleutelhanger.lees(.google) != nil, "geheugen aan (proef bezig): niet opruimen")

    // 6. Twee keer achter elkaar (elke start): de tweede keer is er niets meer, echte sleutels blijven.
    Sleutelhanger.geheugen = mix
    d = suite()
    check(Set(NepOpruimen.ruimOp(d)) == [.dropbox, .github, .google], "eerste start: nep weg")
    check(NepOpruimen.ruimOp(d).isEmpty && Sleutelhanger.lees(.microsoft) != nil && Sleutelhanger.lees(.icloud) != nil, "tweede start: niets meer weg, echte blijven")

    for n in suites { UserDefaults.standard.removePersistentDomain(forName: n) }
    print("toets-nepopruimen: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
