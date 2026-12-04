// Toetst Interactief.swift (oefentoets en flitskaarten, 5 nov) op de Mac, zonder simulator. sh toets-interactief.sh
import Foundation

@main struct Toets {
  static var fout = 0
  static func ja(_ b: Bool, _ wat: String) { print((b ? "✓ " : "✗ ") + wat); if !b { fout += 1 } }

  static func main() throws {
    // Herkennen
    let goed: [(String, Interactief.Soort, Int, Bool)] = [
      ("Maak een oefentoets over de Franse Revolutie", .toets, 8, false),
      ("maak een toets van 10 vragen over fotosynthese", .toets, 10, false),
      ("Overhoor me hierover", .toets, 8, true),
      ("maak er een toets van", .toets, 8, true),
      ("Quiz me on the solar system", .toets, 8, false),
      ("Make flashcards about French verbs", .kaarten, 12, false),
      ("maak flitskaarten met 20 woorden Spaans over eten", .kaarten, 20, false),
      ("Mach mir Karteikarten dazu", .kaarten, 12, true),
    ]
    for (t, s, n, v) in goed {
      let x = Interactief.vraag(t)
      ja(x?.soort == s && x?.aantal == n && x?.vanVorige == v, "herkent \"\(t)\" → \(x.map { "\($0.soort) \($0.aantal) vorige=\($0.vanVorige)" } ?? "niets")")
    }
    for t in ["Hoe maak ik een goede toets?", "Wat is een quiz?", "Ik heb morgen een toets, ik ben zenuwachtig", "Plan mijn week", "maak een pdf van dit"] {
      // "Ik heb morgen een toets": dat herkent hij wel als toets; zie de opmerking hieronder.
      let x = Interactief.vraag(t)
      if t.hasPrefix("Ik heb") { ja(x == nil, "geen toets: \"\(t)\" (\(x.map { "\($0.soort)" } ?? "niets"))"); continue }
      ja(x == nil, "geen toets: \"\(t)\"")
    }

    // Lezen: zoals Apple het schrijft, met rommel eromheen
    let model = """
    Sure! Here is your test.
    **TITLE: De Franse Revolutie**

    **Q1:** In welk jaar werd de Bastille bestormd?
    A) 1689
    B) 1789
    C) 1815
    D) 1848
    ANSWER: B
    WHY: Op 14 juli 1789.

    Q: Wie was koning van Frankrijk tijdens de revolutie?
    A) Lodewijk XIV
    B) Napoleon
    C) Lodewijk XVI ✓
    D) Karel de Grote
    WHY: Lodewijk XVI werd in 1793 onthecht.

    Q: Wat betekent "liberté"?
    A) Gelijkheid
    B) Vrijheid
    C) Broederschap
    D) Vrede
    ANSWER: B

    Q: Kapotte vraag zonder antwoord
    A) x
    B) x
    ANSWER: Z

    Q: Wat was <script>alert(1)</script> de Terreur?
    A) Een periode van geweld
    B) Een feest
    C) Een kerk
    D) Een munt
    ANSWER: A
    """
    let d = Interactief.lees(model, soort: .toets, standaardTitel: "x")
    ja(d?.titel == "De Franse Revolutie", "titel: \(d?.titel ?? "-")")
    ja(d?.vragen.count == 4, "4 bruikbare vragen (kapotte eruit): \(d?.vragen.count ?? 0)")
    ja(d?.vragen.first?.goed == 1 && d?.vragen.first?.uitleg == "Op 14 juli 1789.", "vraag 1: B + uitleg")
    ja(d?.vragen[1].goed == 2 && d?.vragen[1].opties[2] == "Lodewijk XVI", "vraag 2: ✓ als antwoord, merkje weg")

    // Schudden houdt het goede antwoord
    let s = Interactief.geschud(d!)
    ja(zip(d!.vragen, s.vragen).allSatisfy { $0.opties[$0.goed] == $1.opties[$1.goed] }, "schudden: goed antwoord blijft goed")
    ja(Interactief.geschud(d!) == s, "schudden is vast")
    let plekken = Set(s.vragen.map(\.goed))
    ja(plekken.count > 1, "goed antwoord niet steeds op dezelfde plek: \(s.vragen.map(\.goed))")

    // Bewaren en terugvinden
    let tekst = Interactief.alsTekst(s)
    ja(Interactief.uitBericht(tekst) == s, "terug uit het gesprek: zelfde toets")
    ja(Interactief.uitBericht(model) == nil, "gewoon antwoord zonder merkteken is geen toets")

    // Nederlandse kopjes met vet, zoals Apple ze soms schrijft
    let nlTekst = "**Titel: Cellen**\n\n**Vraag 1:** Wat maken ribosomen?\n    A) Eiwitten\n    B) Suiker\n    C) Vet\n    D) Water\n**Antwoord:** A\n**Uitleg:** Ribosomen maken eiwitten.\n\n**Vraag 2:** Waar zit het DNA?\nA) In de celkern\nB) In het membraan\nC) In de ribosomen\nD) Buiten de cel\nAntwoord: A\nUitleg: Het DNA zit in de celkern.\n\nVraag 3: Wat maakt ATP?\nA) Ribosomen\nB) Mitochondriën\nC) Celkern\nD) Membraan\n**Juiste antwoord: B**\nUitleg: Mitochondriën maken ATP.\n"
    let nl = Interactief.lees(nlTekst, soort: .toets, standaardTitel: "x")
    ja(nl?.vragen.count == 3 && nl?.titel == "Cellen", "Nederlandse kopjes met vet: \(nl?.vragen.count ?? 0) vragen")

    // De uitleg moet het goede antwoord steunen
    let slecht = Interactief.Vraag(vraag: "Wat is de functie van het DNA?", opties: ["Het DNA zorgt ervoor dat de cel in en uit kan gaan.", "Het DNA zorgt ervoor dat de cel energie maakt.", "Het DNA zorgt ervoor dat de cel kan ademen.", "Het DNA zorgt ervoor dat de cel kan groeien."], goed: 0, uitleg: "De celkern bevat het DNA.")
    ja(!Interactief.gesteund(slecht), "uitleg steunt het antwoord niet → eruit")
    let goedV = Interactief.Vraag(vraag: "Wat doen ribosomen?", opties: ["Ze maken eiwitten.", "Ze maken glucose.", "Ze maken ATP.", "Ze maken DNA."], goed: 0, uitleg: "Ribosomen maken eiwitten.")
    ja(Interactief.gesteund(goedV), "uitleg steunt het antwoord → blijft")
    let jaar = Interactief.Vraag(vraag: "Wanneer?", opties: ["1789", "1795", "1790", "1785"], goed: 0, uitleg: "De Franse Revolutie begon in 1789.")
    ja(Interactief.gesteund(jaar), "jaartal in de uitleg → blijft")

    // Woordjes of feiten
    ja(Interactief.woordjes("maak flitskaarten met 12 woorden Spaans over eten") == "es", "woordjes Spaans herkend")
    ja(Interactief.woordjes("Make flashcards about the planets of the solar system") == nil, "planeten zijn geen woordjes")
    ja(Interactief.instructies(.kaarten, aantal: 12, taal: "nl", vraag: "maak flitskaarten met woorden Frans").contains("la pomme"), "voorbeeld Frans bij woordjes Frans")
    ja(!Interactief.instructies(.kaarten, aantal: 12, taal: "en", vraag: "Make flashcards about the planets").contains("manzana"), "geen vertaalvoorbeeld bij feiten")

    // Slechte hints en stellingen eruit
    let tekstHint = Interactief.Ding(soort: .toets, titel: "t", vragen: [
      .init(vraag: "Waar vindt fotosynthese plaats?", opties: ["In de celkern", "In de chloroplasten", "In de wortel", "In de stam"], goed: 1, uitleg: "Fotosynthese vindt plaats in de chloroplasten.", hint: "Lees de derde zin in de tekst."),
      .init(vraag: "Was Lodewijk XVI een absolute monarch?", opties: ["Ja", "Nee", "Onbekend", "Onduidelijk"], goed: 0, uitleg: "Ja, hij was een absolute monarch.", hint: ""),
      .init(vraag: "De formule is 6CO2 + 6H2O → C6H12O6 + 6O2.", opties: ["Juist", "Onjuist"], goed: 1, uitleg: "De formule is 6CO2 + 6H2O → C6H12O6 + 6O2.", hint: ""),
      .init(vraag: "Ribosomen maken eiwitten.", opties: ["Juist", "Onjuist"], goed: 0, uitleg: "Ribosomen maken eiwitten in de cel.", hint: "Ribosomen maken eiwitten."),
      .init(vraag: "De celkern bevat het DNA.", opties: ["Juist", "Onjuist"], goed: 0, uitleg: "Het DNA zit in de celkern.", hint: "Denk aan erfelijkheid."),
      .init(vraag: "Planten maken zuurstof.", opties: ["Juist", "Onjuist"], goed: 0, uitleg: "Bij fotosynthese komt zuurstof vrij.", hint: "")])
    let n2 = Interactief.netjes(tekstHint)
    ja(n2?.vragen.first?.hint == "", "hint die naar de tekst wijst → weg")
    ja(n2?.vragen.contains { $0.vraag.hasPrefix("Was Lodewijk") } == false, "ja/nee/onbekend → eruit")
    ja(n2?.vragen.contains { $0.vraag.hasPrefix("De formule") } == false, "Onjuist met dezelfde zin als uitleg → eruit")
    ja(n2?.vragen.first { $0.vraag.hasPrefix("Ribosomen") }?.hint == "", "hint die de stelling herhaalt → weg")
    ja(n2?.vragen.first { $0.vraag.hasPrefix("De celkern") }?.hint == "Denk aan erfelijkheid.", "goede hint blijft")

    // Opruimen wat Gemma schreef
    ja(Interactief.schoon("Koolstofdioxide ($\\text{CO}_2$)") == "Koolstofdioxide (CO₂)", "LaTeX → CO₂: \(Interactief.schoon("Koolstofdioxide ($\\text{CO}_2$)"))")
    let gem = Interactief.netjes(.init(soort: .kaarten, titel: "t", kaarten: [.init(voor: "Dutch word + Article (e.g., De appel)", achter: "Spanish word + Article (e.g., La manzana)"), .init(voor: "De appel", achter: "La manzana"), .init(voor: "Het brood", achter: "El pan"), .init(voor: "De kaas", achter: "El queso")]))
    ja(gem?.kaarten.count == 3, "voorbeeldregel als kaart → eruit")
    let jo = Interactief.netjes(.init(soort: .toets, titel: "t", vragen: [.init(vraag: "Juist of Onjuist: De celkern bevat het DNA.", opties: ["Juist", "Onjuist"], goed: 0, uitleg: "Het DNA zit in de celkern."), .init(vraag: "Wat maakt ATP?", opties: ["Ribosomen", "Mitochondriën", "Celkern", "Membraan"], goed: 1, uitleg: "Mitochondriën maken ATP."), .init(vraag: "Wat maakt eiwit?", opties: ["Ribosomen", "Mitochondriën", "Celkern", "Vacuole"], goed: 0, uitleg: "Ribosomen maken eiwit.")]))
    ja(jo?.vragen.first?.vraag == "De celkern bevat het DNA.", "\"Juist of Onjuist:\" weg voor een stelling")

    // Pagina: veilig
    let p = Interactief.pagina(s, taal: "nl")
    ja(!p.contains("<script>alert"), "geen <script> uit de inhoud in de pagina")
    ja(p.contains("\\u003cscript\\u003e"), "inhoud als JSON-tekst")
    ja(p.contains("default-src 'none'"), "CSP: niets laden")
    ja(!p.contains("http://") && !p.contains("https://"), "geen link naar buiten")
    ja(p.components(separatedBy: "</script>").count == 3, "precies twee scripts")
    let k = Interactief.lees("TITLE: Spaans eten\nFRONT: la manzana\nBACK: de appel\nFRONT: el pan\nBACK: het brood\nVoorkant: </script>\nAchterkant: x\n", soort: .kaarten, standaardTitel: "x")
    ja(k?.kaarten.count == 3, "kaarten lezen (ook Voorkant/Achterkant)")
    let pk = Interactief.pagina(k!, taal: "en")
    ja(pk.components(separatedBy: "</script>").count == 3, "</script> in een kaart breekt de pagina niet")

    let uit = FileManager.default.temporaryDirectory.appending(path: "toets-interactief")
    try? FileManager.default.createDirectory(at: uit, withIntermediateDirectories: true)
    try p.write(to: uit.appending(path: "toets.html"), atomically: true, encoding: .utf8)
    try pk.write(to: uit.appending(path: "kaarten.html"), atomically: true, encoding: .utf8)
    print("pagina's: \(uit.path)")
    print(fout == 0 ? "ALLES GOED" : "\(fout) FOUT"); exit(fout == 0 ? 0 : 1)
  }
}
