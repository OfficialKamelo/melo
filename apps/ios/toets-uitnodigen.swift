// Toets voor Uitnodigen en Code inwisselen (Uitnodigen.swift, Muse-functies stap 16). sh toets-uitnodigen.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }

@main struct ToetsUitnodigen {
  static func main() {
    let c = Uitnodigen.maak("ABCDEFG")
    check(Uitnodigen.controleer(c) == .vormGoed(c), "gemaakte code klopt", c)
    check(Uitnodigen.controleer(c.lowercased().replacingOccurrences(of: "-", with: " ")) == .vormGoed(c), "kleine letters en spaties maken niet uit")
    var fout1 = Array(c); fout1[fout1.count - 1] = fout1.last == "A" ? "B" : "A"
    if case .fout = Uitnodigen.controleer(String(fout1)) { check(true, "verkeerd controleteken: fout") } else { check(false, "verkeerd controleteken: fout") }
    if case .fout = Uitnodigen.controleer("KAM-ABCD-EF0H") { check(true, "0 kan niet") } else { check(false, "0 kan niet") }
    if case .fout = Uitnodigen.controleer("hallo") { check(true, "geen code") } else { check(false, "geen code") }
    check(Uitnodigen.bericht.contains("https://kamelo.eu") && Uitnodigen.link.scheme == "https", "uitnodiging met link naar kamelo.eu")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
