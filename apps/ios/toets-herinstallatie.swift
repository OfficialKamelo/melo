// Toets voor Gedeeld/Herinstallatie.swift (15 nov 2026, review): nooit je koppelingen wissen omdat Melo vóór de eerste
// ontgrendeling start en een bestaande installatie voor nieuw aanziet. sh toets-herinstallatie.sh
import Foundation
import Security

@main struct ToetsHerinstallatie {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String) { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)") } }

  static func main() {
    typealias B = Herinstallatie.Besluit
    let op = errSecInteractionNotAllowed
    check(Herinstallatie.besluit(nagekeken: false, sleutels: op, sporen: nil) == B(wis: false, onthoud: false), "vóór de eerste ontgrendeling (Sleutelhanger op slot, map dicht): niets wissen, niets onthouden")
    check(Herinstallatie.besluit(nagekeken: false, sleutels: op, sporen: false) == B(wis: false, onthoud: false), "Sleutelhanger op slot, ook al lijkt de map leeg: niets wissen")
    check(Herinstallatie.besluit(nagekeken: false, sleutels: errSecSuccess, sporen: nil) == B(wis: false, onthoud: false), "map niet te lezen: weet niet, niets wissen")
    check(Herinstallatie.besluit(nagekeken: false, sleutels: errSecSuccess, sporen: false) == B(wis: true, onthoud: true), "nieuwe installatie met oude sleutels: wissen")
    check(Herinstallatie.besluit(nagekeken: false, sleutels: errSecSuccess, sporen: true) == B(wis: false, onthoud: true), "update (er staat al iets van Melo): niets wissen")
    check(Herinstallatie.besluit(nagekeken: false, sleutels: errSecItemNotFound, sporen: false) == B(wis: false, onthoud: true), "geen sleutels: niets te wissen, klaar")
    check(Herinstallatie.besluit(nagekeken: true, sleutels: errSecSuccess, sporen: false) == B(wis: false, onthoud: false), "al nagekeken: nooit meer")
    check(Herinstallatie.besluit(nagekeken: false, sleutels: errSecParam, sporen: false) == B(wis: false, onthoud: false), "andere fout van de Sleutelhanger: niets wissen")

    check(Herinstallatie.sleutelStand(diensten: ["a", "b"]) { $0 == "a" ? errSecItemNotFound : errSecSuccess } == errSecSuccess, "één dienst gelezen: gelukt")
    check(Herinstallatie.sleutelStand(diensten: ["a", "b"]) { $0 == "a" ? errSecItemNotFound : op } == op, "niet gevonden + op slot: op slot (weet niet)")
    check(Herinstallatie.sleutelStand(diensten: ["a", "b"]) { _ in errSecItemNotFound } == errSecItemNotFound, "alles niet gevonden: niet gevonden")

    let tmp = FileManager.default.temporaryDirectory.appending(path: "herinst-\(UUID().uuidString)")
    check(Herinstallatie.inhoud(van: tmp.path) == [], "map die er niet is: leeg (nieuw)")
    try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    try? Data("x".utf8).write(to: tmp.appending(path: "over-jou.txt"))
    check(Herinstallatie.inhoud(van: tmp.path) == ["over-jou.txt"], "map met een bestand: dat bestand")
    try? FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: tmp.path)
    check(Herinstallatie.inhoud(van: tmp.path) == nil, "map die niet te lezen is: nil (weet niet)")
    try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tmp.path)
    try? FileManager.default.removeItem(at: tmp)

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
