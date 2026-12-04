// Toets voor het overnemen van ChatGPT, Claude of Gemini (sh toets-overnemen.sh): App/Overnemen.swift met antwoorden zoals
// die AI's ze echt geven (netjes, met opmaak, met datums, als lopende tekst).
import Foundation

@main struct ToetsOvernemen {
  static var fout = 0, goed = 0
  static func check(_ ok: Bool, _ naam: String) { if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam)") } }
  static func gelijk<T: Equatable>(_ a: T, _ b: T, _ naam: String) { check(a == b, "\(naam): \(a)" + (a == b ? "" : " (verwacht \(b))")) }

  static func main() {
    // 1. Precies zoals gevraagd
    var r = Overnemen.lees("""
      NAAM: Sam
      - Ik werk als verpleegkundige in Utrecht.
      - Ik wil korte antwoorden zonder opsommingen.
      - Mijn dochter heet Noor.
      """)
    gelijk(r.naam, "Sam", "naam uit NAAM:")
    gelijk(r.feiten, ["Ik werk als verpleegkundige in Utrecht.", "Ik wil korte antwoorden zonder opsommingen.", "Mijn dochter heet Noor."], "drie feiten")
    // 2. Zoals ChatGPT het vaak doet: inleiding, kopjes, vet, nummers, afsluiting
    r = Overnemen.lees("""
      Sure! Here's everything I remember about you:

      ## Work
      1. **I work** as a product designer at a startup.
      2. I'm learning Spanish.

      ### Preferences
      * I prefer answers in British English.
      - Interests:

      Let me know if you'd like me to add anything else!
      """)
    gelijk(r.naam, nil, "geen naam")
    gelijk(r.feiten, ["I work as a product designer at a startup.", "I'm learning Spanish.", "I prefer answers in British English."], "opmaak eruit, inleiding en afsluiting niet")
    // 3. Met datums vooraan (zoals een geheugenexport)
    r = Overnemen.lees("[2025-03-02] - Ich wohne in Köln.\n2024-11-20: Ich spiele Gitarre.\nNAME: -")
    gelijk(r.feiten, ["Ich wohne in Köln.", "Ich spiele Gitarre."], "datums eruit")
    gelijk(r.naam, nil, "NAME: - is geen naam")
    // 4. Lopende tekst zonder opsomming
    r = Overnemen.lees("Je woont in Gent en werkt als leraar. Je hebt een hond, Bo! Je houdt van fietsen.")
    gelijk(r.feiten.count, 3, "lopende tekst in zinnen")
    // 5. De vraag zelf geplakt
    check(Overnemen.isVraag(Overnemen.vraag(taal: "nl")) && Overnemen.isVraag(Overnemen.vraag(taal: "en")) && Overnemen.isVraag(Overnemen.vraag(taal: "de")), "de vraag zelf wordt herkend (nl, en, de)")
    check(!Overnemen.isVraag("NAAM: Sam\n- Ik woon in Delft."), "een antwoord is geen vraag")
    // 6. Te lang feit: in stukken, elk hooguit 120 tekens
    let lang = "- Ik werk sinds 2019 als projectleider bij een bouwbedrijf in Rotterdam; ik ben verantwoordelijk voor grote renovaties van scholen en ziekenhuizen in de regio."
    r = Overnemen.lees(lang)
    check(r.feiten.count == 2 && r.feiten.allSatisfy { $0.count <= 120 }, "lang feit in twee stukken van hooguit 120: \(r.feiten)")
    let zonderPunt = "- " + String(repeating: "heel lang woord ", count: 20)
    check(Overnemen.lees(zonderPunt).feiten.first.map { $0.count <= 120 && $0.hasSuffix("…") } == true, "zonder punt: afgekapt op een woord met …")
    // 7. Dubbel en naam in een opsomming
    r = Overnemen.lees("- Naam: Robin\n- Ik studeer bedrijfskunde.\n- ik studeer bedrijfskunde.\n- Werk:")
    gelijk(r.naam, "Robin", "naam uit een opsommingsregel")
    gelijk(r.feiten, ["Ik studeer bedrijfskunde."], "dubbel en losse kopjes eruit")
    // 8. Hooguit 100 feiten, leeg antwoord
    gelijk(Overnemen.lees((1...150).map { "- Feit nummer \($0)" }.joined(separator: "\n")).feiten.count, 100, "hooguit 100 feiten")
    gelijk(Overnemen.lees("   \n\n").feiten.count, 0, "leeg antwoord")
    // 9. Codeblok eromheen
    r = Overnemen.lees("```\nNAAM: Eva\n- Ik ben vegetariër.\n```")
    gelijk(r.naam, "Eva", "codeblok: naam")
    gelijk(r.feiten, ["Ik ben vegetariër."], "codeblok: feit")
    // 10. Geen naam opgegeven (22 okt): geen "niet opgegeven" als naam
    for leeg in ["NAAM: niet opgegeven", "Name: (Not specified)", "NAME: [unknown]", "Name: none"] {
      gelijk(Overnemen.lees(leeg + "\n- Ik woon in Delft.").naam, nil, "geen naam: \(leeg)")
    }
    print("\n\(goed) geslaagd, \(fout) mislukt")
    exit(fout == 0 ? 0 : 1)
  }
}
