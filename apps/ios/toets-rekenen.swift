// Toets voor Gedeeld/Rekenen.swift: sh toets-rekenen.sh. Elke regel: de som en een stuk dat in de uitkomst moet staan.
import Foundation

@main struct Toets {
  static func main() {
    let gevallen: [(String, String)] = [
      ("3x + 7 = 22", "x = 5"), ("2 + 3 * 4", "= 14"), ("(3 + 4)^2", "= 49"), ("15% * 80", "= 12"), ("15% van 80", "= 12"),
      ("x^2 - 5x + 6 = 0", "x = 2 of x = 3"), ("x² − 5x + 6 = 0", "x = 2 of x = 3"), ("sqrt(16)", "= 4"), ("√x = 4", "x = 16"),
      ("sin(30°)", "= 0,5"), ("1/3", "1/3 ≈ 0,3333333333"), ("2,5 * 4", "= 10"), ("12 : 4", "= 3"), ("5!", "= 120"),
      ("2x = x + 3", "x = 3"), ("1/x = 2", "x = 1/2 = 0,5"), ("x^2 = -1", "geen reële"), ("x^3 = 8", "x = 2"), ("2^10", "= 1024"),
      ("-2^2", "= −4"), ("2(x + 1) = 10", "x = 4"), ("x + y = 3", "meer dan één"), ("3x + 2", "geen ="), ("1/0", "bestaat niet"),
      ("\\frac{1}{2} + \\frac{1}{4}", "3/4 = 0,75"), ("4x - 3 = 2x + 9", "x = 6"), ("x/4 = 2,5", "x = 10"), ("1.000.000 / 4", "250.000"),
      ("0,1 + 0,2", "0,2 = 0,3"), ("3x = 1", "x = 1/3 ≈ 0,3333333333"), ("x^2 + 2x + 1 = 0", "x = −1"), ("12 * 7", "= 84"), ("cos 60°", "= 0,5"), ("2^3^2", "= 512"), ("abs(-7) + 3!", "= 13"), ("17 x 23", "= 391"), ("69 min 67", "= 2"), ("hoevel is 86 x 33", "= 2838"), ("3 x 4 x 2", "= 24"), ("2pi", "6,283185307"), ("x(x - 4) = 0", "x = 0 of x = 4"), ("2⁴", "= 16"), ("10⁻¹", "= 0,1"), ("a²+b² =c²", "meer dan één"), ("2x³-4=50", "x = 3"), ("x²-5x +6=0", "x = 2 of x = 3"), ("3 × 4 ÷ 2", "= 6"), ("x = x", "elke x"), ("x = x + 1", "geen oplossing"), ("2^0.5", "1,414213562"),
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
    // Wat de app zelf antwoordt, zonder model (Rekenen.zelf, review 30 okt): Apple deed dit 0 van 3 keer goed.
    let zelf: [(String, String?, String)] = [("Verdeel € 84,60 over 6 personen", nil, "14,10"), ("Wie viel sind 15 % Trinkgeld auf 64,20 €?", "de", "von 64,20 = **€ 9,63**"),
                                             ("15% fooi op 84,60", "nl", "12,69"), ("What's 15% of 240?", "en", "of 240 = **36**"),
                                             // Grote toets 5 nov: duizendtallen, "Verdeeel", het bedrag eerst, "euros", "procent".
                                             ("Verdeeel € 2.775,00 over 4 personen", nil, "€ 693,75"), ("Hoeveel betaalt ieder als we € 177,37 verdelen over 6 personen?", nil, "1 × € 29,57 en 5 × € 29,56"),
                                             ("How much is €494.26 split between 2 people?", nil, "247,13"), ("split 32.13 euros between 3", nil, "10,71"),
                                             ("Verdeel € 1.500 over 4 personen", nil, "€ 375,00"), ("12 procent fooi op € 116,93", "nl", "**€ 14,03**"),
                                             // iPhone 5 nov: duizendtal met punt, Engelse fooi met lidwoord en $.
                                             ("Hoeveel is 17% van 2.340 euro?", "nl", "397,80"), ("What’s 15% tip on a 64 dollar bill?", "en", "of 64 = **9")]
    let geenZelf = ["Ik heb 8.000 euro schuld en los 150 euro per maand af. Hoe lang duurt dat?", "nee, maak er 15:00 van", "Hoeveel is 15% van mijn salaris?"]
    var zelfGoed = 0
    for (v, taal, moet) in zelf { let a = Rekenen.zelf(v, taal: taal) ?? "-"; let ok = a.contains(moet); if ok { zelfGoed += 1 }; print(ok ? "✓" : "✗", "zelf:", v, "→", a) }
    for v in geenZelf { let a = Rekenen.zelf(v); let ok = a == nil; if ok { zelfGoed += 1 }; print(ok ? "✓" : "✗", "niet zelf:", v, "→", a ?? "-") }
    // Wiskundig (10 nov): stelsel, afgeleide, integraal, vereenvoudigen. Uitkomst moet erin staan; gewone vragen geven nil.
    let wisk: [(String, String)] = [("Los het stelsel op: x + y = 10 en x − y = 4", "x = 7 en y = 3"), ("2x + 3y = 12 en x - y = 1", "x = 3 en y = 2"),
      ("Wat is de afgeleide van f(x) = 3x² − 4x + 1?", "f'(x) = 6x − 4"), ("afgeleide van x^3", "f'(x) = 3x²"),
      ("Wat is de integraal van x² van 0 tot 2?", "8/3 ≈ 2,67"), ("integraal van 2x + 1 van 1 tot 3", "dx = 10"),
      ("Vereenvoudig (6x)/(3x)", "= 2"), ("Vereenvoudig (x^2 - 1)/(x - 1)", "= x + 1")]
    let geenWisk = ["Hoeveel is 15% van 80 euro?", "Los op: 3x + 7 = 22", "Ik voel me somber, wat kan ik doen?", "Wat is de valversnelling op aarde?"]
    var wiskGoed = 0
    for (v, moet) in wisk { let a = Wiskundig.uitkomst(v) ?? "-"; let ok = a.contains(moet) && Rekenen.aanwijzing(v)?.contains(moet) != false; if ok { wiskGoed += 1 }; print(ok ? "✓" : "✗", "wiskunde:", v, "→", a) }
    for v in geenWisk { let a = Wiskundig.uitkomst(v); let ok = a == nil; if ok { wiskGoed += 1 }; print(ok ? "✓" : "✗", "geen wiskunde:", v, "→", a ?? "-") }
    // Afgeleide zonder model (11 nov, iPhone: "Gestopt." op deze vraag en op "Dus wat is X dan?").
    let q = "Differentiate 3x^2 + 4x - 1 with respect to x. Give only the derivative."
    let afg: [(String, String)] = [
      (Wiskundig.uitkomst(q) ?? "-", "f'(x) = 6x + 4"),
      (Wiskundig.zelf(q, taal: "en") ?? "-", "**f'(x) = 6x + 4**"),
      (Wiskundig.uitkomst("Find the derivative of x^3 - 2x wrt x.") ?? "-", "f'(x) = 3x² − 2"),
      (Wiskundig.uitkomst("Wat is de afgeleide van 5x^2 naar x? Laat de stappen zien.") ?? "-", "f'(x) = 10x"),
      (Wiskundig.zelf("Doe de differentiatie", taal: "nl", eerder: [q]) ?? "-", "**f'(x) = 6x + 4**"),
      (Wiskundig.zelf("Dus wat is X dan?", taal: "nl", eerder: ["Doe de differentiatie", q]) ?? "-", "x = −2/3"),
      (Wiskundig.zelf("what is x?", taal: "en", eerder: ["derivative of 4x + 1"]) ?? "-", "doesn't depend on x"),
    ]
    let geenAfg: [String?] = [Wiskundig.zelf("Dus wat is X dan?", taal: "nl"), Wiskundig.zelf("Wat is de hoofdstad van Frankrijk?", taal: "nl", eerder: [q]),
                              Wiskundig.zelf("Hoeveel is 15% van 80 euro?"), Wiskundig.zelf("Los op: 3x + 7 = 22", eerder: [q])]
    for (a, moet) in afg { let ok = a.contains(moet); if ok { wiskGoed += 1 }; print(ok ? "✓" : "✗", "afgeleide:", moet, "→", a) }
    for a in geenAfg { let ok = a == nil; if ok { wiskGoed += 1 }; print(ok ? "✓" : "✗", "geen afgeleide →", a ?? "-") }
    let wiskAlle = wisk.count + geenWisk.count + afg.count + geenAfg.count
    print("\(wiskGoed)/\(wiskAlle) wiskunde")
    guard wiskGoed == wiskAlle else { exit(1) }
    print("\(goed)/\(gevallen.count) sommen goed, \(vraagGoed)/\(rekenen.count + nietRekenen.count) vragen goed, \(zelfGoed)/\(zelf.count + geenZelf.count) zelf")
    exit(goed == gevallen.count && vraagGoed == rekenen.count + nietRekenen.count && zelfGoed == zelf.count + geenZelf.count ? 0 : 1)
  }
}
