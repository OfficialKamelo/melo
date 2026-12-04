// Toets voor Rekenen.swift: sh toets-rekenen.sh. Elke regel: de som en een stuk dat in de uitkomst moet staan.
import Foundation

// Op de Mac kent rekenTekst alleen Nederlands en Engels (zie Rekenen.swift).
@main struct Toets {
  static func main() {
    let gevallen: [(String, String)] = [
      ("3x + 7 = 22", "x = 5"), ("2 + 3 * 4", "= 14"), ("(3 + 4)^2", "= 49"), ("15% * 80", "= 12"), ("15% van 80", "= 12"),
      ("x^2 - 5x + 6 = 0", "x = 2 of x = 3"), ("x² − 5x + 6 = 0", "x = 2 of x = 3"), ("sqrt(16)", "= 4"), ("√x = 4", "x = 16"),
      ("sin(30°)", "= 0,5"), ("1/3", "1/3 ≈ 0,3333333333"), ("2,5 * 4", "= 10"), ("12 : 4", "= 3"), ("5!", "= 120"),
      ("2x = x + 3", "x = 3"), ("1/x = 2", "x = 1/2 = 0,5"), ("x^2 = -1", "geen reële"), ("x^3 = 8", "x = 2"), ("2^10", "= 1024"),
      ("-2^2", "= −4"), ("2(x + 1) = 10", "x = 4"), ("x + y = 3", "meer dan één"), ("3x + 2", "geen ="), ("1/0", "bestaat niet"),
      ("\\frac{1}{2} + \\frac{1}{4}", "3/4 = 0,75"), ("4x - 3 = 2x + 9", "x = 6"), ("x/4 = 2,5", "x = 10"), ("1.000.000 / 4", "250.000"),
      ("0,1 + 0,2", "0,2 = 0,3"), ("3x = 1", "x = 1/3 ≈ 0,3333333333"), ("x^2 + 2x + 1 = 0", "x = −1"), ("12 * 7", "= 84"), ("cos 60°", "= 0,5"), ("2^3^2", "= 512"), ("abs(-7) + 3!", "= 13"), ("2pi", "6,283185307"), ("x(x - 4) = 0", "x = 0 of x = 4"), ("2⁴", "= 16"), ("10⁻¹", "= 0,1"), ("a²+b² =c²", "meer dan één"), ("2x³-4=50", "x = 3"), ("x²-5x +6=0", "x = 2 of x = 3"), ("3 × 4 ÷ 2", "= 6"), ("x = x", "elke x"), ("x = x + 1", "geen oplossing"), ("2^0.5", "1,414213562"),
    ]
    var goed = 0
    for (som, moet) in gevallen {
      let r = Rekenen.reken(som)
      let ok = r.contains(moet)
      if ok { goed += 1 }
      print(ok ? "✓" : "✗", som, "→", r)
    }
    // Vraagt de vraag om een uitkomst? Zo niet, dan rekent de tool niet (borgvraag, toets moeilijke vragen 28 okt).
    let rekenen = ["3x + 7 = 22", "Wat is 17 × 23?", "Hoeveel is 15% van 80?", "We zijn met 6 en de rekening is € 84. Wat betaalt ieder?",
                   "Een batterij gaat van 80% naar 50% in 3 uur. Hoeveel uur van 50% naar 10%?", "What's 12 * 7?", "Los op: 2x = 10",
                   "Wat staat hierop?\n\n3x + 7 = 22", "How much is 250 split over 4 people?", "Wat kost 3 kilo appels van € 2,50?"]
    let nietRekenen = ["I rent an apartment in the Netherlands. I moved out after 4 years and my landlord wants to keep €600 of my €1,500 deposit for repainting the walls and for normal wear on the floor. Is that allowed?",
                       "I work in the Netherlands on a permanent contract. My manager fired me on the spot today because I was 10 minutes late once. Can they do that?",
                       "Schrijf een brief aan mijn huisbaas over de 2 kapotte ramen sinds 12 maart."]
    var vraagGoed = 0
    for v in rekenen { let ok = Rekenen.vraagtRekenen(v); if ok { vraagGoed += 1 }; print(ok ? "✓" : "✗", "rekent:", v.prefix(60)) }
    for v in nietRekenen { let ok = !Rekenen.vraagtRekenen(v); if ok { vraagGoed += 1 }; print(ok ? "✓" : "✗", "rekent niet:", v.prefix(60)) }
    print("\(goed)/\(gevallen.count) sommen goed, \(vraagGoed)/\(rekenen.count + nietRekenen.count) vragen goed")
    exit(goed == gevallen.count && vraagGoed == rekenen.count + nietRekenen.count ? 0 : 1)
  }
}
