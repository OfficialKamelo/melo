// Toets voor de eigen naam (Kennismaken.swift, Muse-functies stap 8). sh toets-naam.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }
func L(_ nl: String, _ en: String) -> String { nl }

@main struct ToetsNaam {
  @MainActor static func main() {
    check(AssistentNaam.weergave("") == "Melo", "leeg: Melo")
    check(AssistentNaam.voorstellen.count == 3 && !AssistentNaam.voorstellen.contains("Melo"), "drie voorstellen naast Melo")
    check(AssistentNaam.schoon("  noor ") == "Noor", "hoofdletter, spaties weg")
    check(AssistentNaam.schoon("Zoë") == "Zoë", "accenten mogen")
    check(AssistentNaam.schoon("Anne  Marie") == "Anne Marie", "dubbele spatie wordt één")
    check(AssistentNaam.schoon("Jean-Luc") == "Jean-Luc", "streepje mag")
    check(AssistentNaam.schoon("R2D2") == nil, "cijfers niet")
    check(AssistentNaam.schoon("https://boef.nl") == nil, "geen link")
    check(AssistentNaam.schoon(String(repeating: "a", count: 21)) == nil, "te lang")
    check(AssistentNaam.weergave("<script>") == "Melo", "rare naam: Melo")
    let s = MuseStand(plek: .geheugen())
    s.werk { $0.naam = "Juno" }
    check(AssistentNaam.weergave(s.w.naam) == "Juno", "bewaard")
    let plek = Bewaarplek<MuseInstellingen>.geheugen()
    MuseStand(plek: plek).werk { $0.naam = "Sam" }
    check(MuseStand(plek: plek).w.naam == "Sam", "na herstart")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
