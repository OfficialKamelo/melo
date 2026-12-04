// Toets voor ModelBudget.swift (15 nov 2026): nooit meer taalmodellen tegelijk dan het budget. Zonder MLX.
import Foundation

func L(_ nl: String, _ en: String) -> String { nl }

@main struct ToetsModelBudget {
  static func main() {
    var goed = 0, fout = 0
    func check(_ ok: Bool, _ t: String, _ u: String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(t)  \(u)") } }
    let gemma: (String, UInt64) = ("gemma", 5_000_000_000), phi: (String, UInt64) = ("phi", 2_900_000_000)
    let gb: UInt64 = 1 << 30
    check(ModelBudget.budget(fysiek: 16 * gb) == 8 * gb, "budget is de helft")
    // 16 GB (budget 8 GB): Gemma + Phi = 7,9 GB past nét.
    check(ModelBudget.besluit(nieuw: phi, geladen: [gemma], fysiek: 16 * gb) == .laad, "16 GB: Phi naast Gemma past")
    // 8 GB (budget 4 GB): Gemma alleen past niet; Phi wel, maar niet naast iets anders.
    check(ModelBudget.besluit(nieuw: gemma, geladen: [], fysiek: 8 * gb) == .nietLaden, "8 GB: Gemma past ook alleen niet")
    check(ModelBudget.besluit(nieuw: phi, geladen: [], fysiek: 8 * gb) == .laad, "8 GB: Phi alleen past")
    // 12 GB (budget 6 GB): Phi bij Gemma: eerst Gemma los. Gemma bij Phi: eerst Phi los.
    check(ModelBudget.besluit(nieuw: phi, geladen: [gemma], fysiek: 12 * gb) == .eerstLos(["gemma"]), "12 GB: voor Phi eerst Gemma los")
    check(ModelBudget.besluit(nieuw: gemma, geladen: [phi], fysiek: 12 * gb) == .eerstLos(["phi"]), "12 GB: voor Gemma eerst Phi los")
    // 24 GB: alles past.
    check(ModelBudget.besluit(nieuw: gemma, geladen: [phi], fysiek: 24 * gb) == .laad, "24 GB: samen")
    // Volgorde groot → klein → groot op 12 GB: nooit boven het budget.
    var geladen: [(String, UInt64)] = [], max: UInt64 = 0
    func vraag(_ m: (String, UInt64), _ f: UInt64) {
      switch ModelBudget.besluit(nieuw: m, geladen: geladen, fysiek: f) {
      case .laad: geladen.append(m)
      case .eerstLos(let l): geladen.removeAll { l.contains($0.0) }; geladen.append(m)
      case .nietLaden: break
      }
      max = Swift.max(max, geladen.reduce(0) { $0 + $1.1 })
    }
    for m in [gemma, phi, gemma, phi, gemma] { vraag(m, 12 * gb) }
    check(max <= ModelBudget.budget(fysiek: 12 * gb), "12 GB: Gemma, Phi, Gemma, …: nooit boven het budget", "\(max)")
    // De app: Phi laadt niet bij het opstarten, laden gaat door het budget, Phi gaat na een som los als ze niet samen passen.
    let g = (try? String(contentsOfFile: "Gemma.swift", encoding: .utf8)) ?? ""
    let s = (try? String(contentsOfFile: "Specialisten.swift", encoding: .utf8)) ?? ""
    check(g.contains("ModelBudget.besluit("), "Gemma.laad vraagt het budget")
    check(g.contains("if self === Gemma.wiskunde { return }"), "Phi laadt niet bij het opstarten")
    check(g.contains("func losLaten()"), "Gemma kan loslaten")
    check(s.contains("Gemma.wiskunde.losLaten()"), "Phi na een som los als het niet samen past")
    print("toets-modelbudget: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
