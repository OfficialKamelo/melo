// Beweging (Gedeeld/Beweging.swift, 23 nov 2026): drie soorten, en met Minder beweging alleen zacht faden.
import SwiftUI

@main struct ToetsBeweging {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String) { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam) } }
  @MainActor static func main() {
    check(Beweging.snel(false) == .snappy(duration: 0.2), "snel: snappy 0,2 s")
    check(Beweging.groei(false) == .spring(duration: 0.35, bounce: 0.15), "groei: veer 0,35 s, bounce 0,15")
    check(Beweging.ademTijd == 3, "rust: 3 s ademen")
    check(Beweging.faden == .easeInOut(duration: 0.2), "faden: 0,2 s")
    check(Beweging.snel(true) == Beweging.faden && Beweging.groei(true) == Beweging.faden, "Minder beweging: snel en groei zijn faden")
    check(Beweging.snel == Beweging.snel(Beweging.rustig) && Beweging.groei == Beweging.groei(Beweging.rustig), "de soort kijkt zelf naar Minder beweging")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
