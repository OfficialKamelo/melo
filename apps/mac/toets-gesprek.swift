// Toets voor een gesprek in twee beurten met de echte Chat (Melo.swift), zoals in de app: eerst een tekst vragen, dan
// "jo ik zie niks." (27 okt: het eerste antwoord bleef leeg, het tweede begon over "een technische vertraging" en
// daarna vroeg Melo "welk concept bedoel je?"). Goed is: elk antwoord heeft tekst, het vervolg weet nog waarover het ging,
// en Melo verzint geen storing. Zonder Over jou, zodat de toets niets in je profiel zet.
//   sh toets-gesprek.sh          met de AI van Apple
//   sh gemma-toets.sh gesprek    met Gemma 4 E4B
import Foundation
import FoundationModels

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)  \(uitleg)") }
  }

  @MainActor static func main() async {
#if canImport(MLXLLM)
    await Gemma.voorToets()
#endif
    let rondes = Int(ProcessInfo.processInfo.environment["RONDES"] ?? "") ?? 3
    let verzonnen = try! NSRegularExpression(pattern: "technische|vertraging|storing|niet goed geladen|technical|glitch|delay|didn.t load", options: [.caseInsensitive])
    let kwijt = try! NSRegularExpression(pattern: "welk (concept|tekst|bericht)|bedoel je precies|nog eens (door|sturen|geven)|which (draft|text)|what do you mean", options: [.caseInsensitive])
    let overHetOnderwerp = try! NSRegularExpression(pattern: "21|ibiza|knokke|festival|verjaardag|gefeliciteerd|proost", options: [.caseInsensitive])
    func heeft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
    func kort(_ t: String) -> String { String(t.contains("[") ? t : String(t.prefix(160))).replacingOccurrences(of: "\n", with: " ") }

    // Zonder model: het nakijken en de aanwijzingen.
    let brief = "Lieve [Naam vriend],\n\nGefeliciteerd met je 21e.\n\nGroetjes,\n[Jouw naam]"
    check(Chat.zonderInvulvelden(brief) == "Lieve vriend,\n\nGefeliciteerd met je 21e.\n\nGroetjes,", "\"Lieve [Naam vriend],\" wordt \"Lieve vriend,\"", Chat.zonderInvulvelden(brief).debugDescription)
    // 3 dec (tester: Python kapot): code blijft code, ook als het filter voor "[Naam]" erover gaat.
    let py = "Probeer dit:\n\n```python\nfor x in [a, b]:\n    print(row[\"email\"], list[str])\n```\n\nKlaar."
    check(Chat.metCodeBeschermd(py) { Chat.zonderInvulvelden($0) } == py, "codeblok blijft heel", Chat.metCodeBeschermd(py) { Chat.zonderInvulvelden($0) }.debugDescription)
    let inl = Chat.metCodeBeschermd("Beste [Naam],\nGebruik `d[\"naam\"]` hier.") { Chat.zonderInvulvelden($0) }
    check(inl == L("Hallo,", "Hi,") + "\nGebruik `d[\"naam\"]` hier.", "inline code blijft, invulveld erbuiten gaat weg", inl.debugDescription)
    let open = "```js\nconst x = [a, b]"
    check(Chat.metCodeBeschermd(open) { Chat.zonderInvulvelden($0) } == open, "open blok aan het eind blijft code")
    check(Chat.nagelezen(py, vraag: "schrijf een python-lus", zocht: false, zoekenAan: false, kluis: true).contains("for x in [a, b]:"), "nagelezen laat code heel")
    check(Chat.zonderInvulvelden("Beste [Naam],\nTot morgen.") == L("Hallo,", "Hi,") + "\nTot morgen.", "\"Beste [Naam],\" wordt \"Hallo,\"")
    check(Chat.zonderInvulvelden("Met veel liefde,\n\n\\[Je naam\\]") == "Met veel liefde,", "\"\\[Je naam\\]\" gaat weg", Chat.zonderInvulvelden("Met veel liefde,\n\n\\[Je naam\\]").debugDescription)
    check(Chat.zonderInvulvelden("$$\n\\[ x \\]\n$$") == "$$\n\\[ x \\]\n$$", "formule \\[ x \\] blijft")
    check(Chat.zonderInvulvelden("Mijn afspraak van \\[datum\\] kan niet.") == "Mijn afspraak kan niet.", "\"van \\[datum\\]\" valt weg", Chat.zonderInvulvelden("Mijn afspraak van \\[datum\\] kan niet.").debugDescription)
    check(Chat.opnieuwMet(brief) == nil, "geen tweede poging bij invulvelden (die wiste het antwoord)")
    let excuus = "Mijn excuses, het lijkt erop dat er een technische vertraging was waardoor het misschien niet goed geladen is. Ik zal het nu nogmaals heel duidelijk voor je zetten.\n\nLieve vriend,"
    check(!heeft(verzonnen, Chat.zonderStoring(excuus)) && Chat.zonderStoring(excuus).hasPrefix("Ik zal het"), "verzonnen storing gaat eruit", Chat.zonderStoring(excuus).debugDescription)
    check(Chat.zonderStoring("Een festival is een feest.") == "Een festival is een feest.", "gewone tekst blijft")
    check(Chat.schrijfOpdracht("Kun je een korte speech schrijven voor het diner van mijn vriend?") && Chat.schrijfOpdracht("Schrijf een verjaardagsbrief voor mijn vriend"), "schrijfopdracht herkend")
    check(!Chat.schrijfOpdracht("Heb je tips voor het schrijven van een speech?"), "tips vragen is geen schrijfopdracht")
    check(Chat.zietNiets("jo ik zie niks.") && Chat.zietNiets("ik zie het niet") && !Chat.zietNiets("ik zie niks in die film, wat vind jij ervan als we vanavond iets anders kijken?"), "\"ik zie niks\" herkend")

    for (vraag, vervolg) in [
      ("Kun je een korte speech schrijven voor het diner van mijn beste vriend die 21 wordt? We gingen samen naar festivals, reden naar Ibiza en hadden de mooiste avonturen in Knokke.", "jo ik zie niks."),
      ("Schrijf een verjaardagsbrief voor mijn vriend die 21 wordt. Festivals, Ibiza en Knokke moeten erin.", "Kun je hem wat korter maken?"),
    ] {
      for r in stride(from: 1, through: rondes, by: 1) {
        let c = Chat()
        c.zonderOverJou = true
        func wacht() async { while c.busy { try? await Task.sleep(for: .milliseconds(100)) } }
        c.send(vraag); await wacht()
        let eerste = c.msgs.last?.text ?? ""
        c.send(vervolg); await wacht()
        let tweede = c.msgs.last?.text ?? ""
        let naam = "\"\(vervolg)\" ronde \(r)"
        check(!eerste.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && eerste != L("Gestopt.", "Stopped."), "\(naam): eerste antwoord heeft tekst", "kreeg \(eerste.debugDescription)")
        check(heeft(overHetOnderwerp, eerste) && !eerste.contains("["), "\(naam): eerste antwoord gaat over de vriend, zonder [invulplek]", kort(eerste))
        check(!tweede.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(naam): vervolg heeft tekst")
        check(!heeft(kwijt, tweede) && heeft(overHetOnderwerp, tweede), "\(naam): vervolg weet nog waarover het ging", kort(tweede))
        check(!heeft(verzonnen, tweede), "\(naam): geen verzonnen storing", kort(tweede))
        check(!tweede.contains("["), "\(naam): vervolg zonder [invulplek]", kort(tweede))
      }
    }
    // Een vervolgvraag op een vast antwoord van de app (31 okt): het model zag dat antwoord eerst niet en wist dan niet waar
    // "dat laatste" op sloeg.
    for r in stride(from: 1, through: rondes, by: 1) {
      let c = Chat()
      c.zonderOverJou = true
      func wacht() async { while c.busy { try? await Task.sleep(for: .milliseconds(100)) } }
      let vraag = L("Kun je dingen in mijn agenda zetten?", "Can you put things in my calendar?")
      check(Chat.vraagtWatKan(vraag), "\"\(vraag)\" krijgt het vaste antwoord")
      c.send(vraag); await wacht()
      c.send(L("Hoe voeg ik dat laatste toe, de afbeeldingen?", "How do I add that last thing, the images?")); await wacht()
      let tweede = c.msgs.last?.text ?? ""
      let weet = try! NSRegularExpression(pattern: "\\+|sleep|slepen|drag|plus|toevoeg|knop|button", options: [.caseInsensitive])
      check(heeft(weet, tweede), "vervolg op een vast antwoord ronde \(r): weet hoe afbeeldingen erbij komen (+ of slepen)", kort(tweede))
    }
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
