// Toets Kluis apart (2 dec 2026): een lijst die met een oude, verloren sleutel bewaard is, gaat apart (.onleesbaar-…) en
// Melo gaat verder met een lege lijst die weer bewaard wordt. Robin zag bij elke start "Melo kon niet alles openen":
// gesprekken van 17 nov en taken van 22 nov gingen met geen enkele sleutel meer open, andere bestanden wel.
// Gaat er niets open met de sleutel van nu (dan is de sleutel misschien fout, niet het bestand): op slot, zoals eerst.
import Foundation
import CryptoKit

@main @MainActor struct ToetsKluisApart {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }
  static func versleutel(_ s: String, _ k: SymmetricKey) -> Data { try! AES.GCM.seal(Data(s.utf8), using: k).combined! }

  static func main() {
    let nu = SymmetricKey(size: .bits256), oud = SymmetricKey(size: .bits256)
    defer { UserDefaults.standard.removeObject(forKey: Kluis.apartNaam) }
    for ronde in 0..<2 {
      let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("toets-kluisapart-\(UUID().uuidString)")
      try! FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
      defer { try? FileManager.default.removeItem(at: tmp) }
      Kluis.map = tmp; Kluis.sleutel = { nu }; Kluis.vergeetSleutel = {}; Kluis.opSlot = [:]
      UserDefaults.standard.removeObject(forKey: Kluis.apartNaam)
      let anderOpen = ronde == 0
      // Een ander bestand dat wel opengaat met de sleutel van nu (ronde 0), of ook met de oude sleutel (ronde 1).
      try! versleutel("[\"a\"]", anderOpen ? nu : oud).write(to: tmp.appendingPathComponent("geschiedenis.kamelo"))
      try! versleutel("[\"x\",\"y\"]", oud).write(to: tmp.appendingPathComponent("gesprekken.kamelo"))
      var l = KluisLijst<String>(naam: "gesprekken.kamelo")
      let r = l.lees()
      let namen = (try? FileManager.default.contentsOfDirectory(atPath: tmp.path)) ?? []
      if anderOpen {
        check(r == nil && !l.opSlot && Kluis.opSlot["gesprekken.kamelo"] == nil, "oude sleutel: niet op slot")
        check(!namen.contains("gesprekken.kamelo") && namen.contains { $0.hasPrefix("gesprekken.kamelo.onleesbaar-") }, "oude sleutel: apart gezet als .onleesbaar")
        check(!namen.contains { $0.hasSuffix(".kapot") }, "oude sleutel: geen .kapot-kopie")
        check((Kluis.melding ?? "").contains("onleesbaar"), "melding noemt 'onleesbaar'")
        check(l.schrijf(["nieuw"]), "daarna weer bewaren")
        var l2 = KluisLijst<String>(naam: "gesprekken.kamelo")
        check(l2.lees() == ["nieuw"], "en teruglezen met de sleutel van nu")
        let apart = namen.first { $0.hasPrefix("gesprekken.kamelo.onleesbaar-") }.map { tmp.appendingPathComponent($0) }
        let doos = apart.flatMap { try? Data(contentsOf: $0) }.flatMap { try? AES.GCM.SealedBox(combined: $0) }
        check(doos.flatMap { try? AES.GCM.open($0, using: oud) } != nil, "het aparte bestand is ongewijzigd (opent met de oude sleutel)")
      } else {
        check(r == nil && l.opSlot && Kluis.opSlot["gesprekken.kamelo"] == .kapot, "niets opent met de sleutel van nu: op slot (kapot)")
        check(namen.contains("gesprekken.kamelo") && namen.contains("gesprekken.kamelo.kapot"), "origineel blijft staan, kopie .kapot")
        check(!l.schrijf(["nieuw"]), "op slot: niet bewaren")
      }
    }
    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
