// Toets voor Formule.zit / Formule.plat (10 nov): gaat een antwoord door rich.js? Ook formules zonder $ van het model van
// Apple; gewone tekst niet. sh toets-formules.sh
import Foundation

@main struct Toets {
  static func main() {
    var goed = 0, fout = 0
    let wel = ["3x + 7 = 22", "Dus de oplossing is x = 5.", "x² − 5x + 6 = 0", "De afgeleide van f(x) = 3x² − 4x + 1 is f'(x) = 6x − 4.",
               "c = √25 = 5", "Dan geldt a^2+b^2=c^2.", "De antiderivaat van x² is (1/3)x³.", "Ik zie dat je wilt oplossen.\n\n3x = 15\n\nKlaar.",
               "$x = 3,5$", "\\frac{3}{4}"]
    let niet = ["Prijs = 12 euro", "Het kost € 12,50.", "Om 10:30 begint het.", "15% van 80 euro is 12 euro.", "1 = goed, 2 = slecht",
                "2 + 2 = 4", "Het is 20 m² groot.", "De oppervlakte is 38,48 cm².", "Gewoon een zin.", "Score: 7/10"]
    for t in wel { let ok = Formule.zit(in: t); if ok { goed += 1 } else { fout += 1 }; print(ok ? "✓" : "✗", "formule:", t.prefix(60)) }
    for t in niet { let ok = !Formule.zit(in: t); if ok { goed += 1 } else { fout += 1 }; print(ok ? "✓" : "✗", "tekst:", t.prefix(60)) }
    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
