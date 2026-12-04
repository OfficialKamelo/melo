// Toets 2 dec: "hoe wil ik dingen? kijk uit je geheugen" krijgt je geheugen mee; "Zo wil je het" gaat altijd mee; zuinig budget.
import Foundation
var goed = 0, fout = 0
func check(_ ok: Bool, _ n: String) { if ok { goed += 1 } else { fout += 1; print("  ✗ \(n)") } }
@main struct T { static func main() {
  let feiten = ["Ik wil korte antwoorden zonder opsommingen", "Ik werk als ontwikkelaar bij Kamelo", "Mijn broer heet Tim", "Ik hou van wielrennen"]
  let p = Profiel(naam: "Robin", overJou: "", feiten: feiten.map { Feit(tekst: $0) })
  Geheugen.isVoorkeur = { $0.hasPrefix("Ik wil") }
  for v in ["hoe wil ik dingen? kijk uit je geheugen", "wat weet je over mij", "Wat staat er in je geheugen?", "what do I prefer?"] {
    let a = Geheugen.achtergrond(voor: v, p) ?? ""
    check(feiten.allSatisfy { a.contains($0) }, "alles mee bij: \(v)")
  }
  let a = Geheugen.achtergrond(voor: "Wat is de hoofdstad van Frankrijk?", p) ?? ""
  check(a.contains("korte antwoorden"), "voorkeur altijd mee")
  check(!a.contains("broer"), "gewone vraag: geen ongerelateerde feiten (zuinig)")
  let veel = Profiel(naam: "", overJou: "", feiten: (0..<200).map { Feit(tekst: "Feit nummer \($0) over iets wat ik ooit vertelde aan Melo") })
  check((Geheugen.achtergrond(voor: "wat weet je over mij", veel) ?? "").count <= Geheugen.budgetAlles + 80, "hele geheugen binnen 8000 tekens")
  print("\(goed) goed, \(fout) fout"); exit(fout == 0 ? 0 : 1)
} }
