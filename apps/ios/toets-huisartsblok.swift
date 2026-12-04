// Toets voor Schrijfstijl.zonderHuisartsblok (10 nov): geen blok "Wanneer naar de huisarts" onder een reken- of wiskundevraag,
// wel bij gezondheid. sh toets-huisartsblok.sh
import Foundation

@main struct Toets {
  static func main() {
    var goed = 0, fout = 0
    func check(_ ok: Bool, _ naam: String, _ uit: String = "") { if ok { goed += 1; print("✓", naam) } else { fout += 1; print("✗", naam, uit) } }
    let gemma = "De vereenvoudiging is 2.\n\n1. Annuleer $x$ en deel door 3: $2$\n\n**Wanneer naar de huisarts**\nDit is een wiskundige vraag, dus dit blok is niet van toepassing."
    let a = Schrijfstijl.zonderHuisartsblok(gemma, vraag: "Vereenvoudig (6x)/(3x)")
    check(!a.contains("huisarts") && a.hasSuffix("$2$"), "wiskunde: blok weg", a)
    let b = Schrijfstijl.zonderHuisartsblok("**Stap 1**\n$x = 7$\n\n## Wanneer naar de huisarts\n- nooit\n\n**Klaar**\nDus $x = 7$.", vraag: "Los het stelsel op: x + y = 10 en x − y = 4")
    check(!b.contains("huisarts") && b.contains("**Klaar**") && b.contains("Dus $x = 7$."), "blok tussen twee kopjes: alleen het blok weg", b)
    let c = Schrijfstijl.zonderHuisartsblok("x = 5\n\n**When to see your doctor**\nNot relevant.", vraag: "Solve 3x + 7 = 22")
    check(c == "x = 5", "Engels: blok weg", c)
    let d = Schrijfstijl.zonderHuisartsblok("x = 5\n\n**Wann zum Hausarzt**\nNicht nötig.", vraag: "Löse 3x + 7 = 22")
    check(d == "x = 5", "Duits: blok weg", d)
    let gezond = "**Rust**\n- Slaap 8 uur\n\n**Wanneer naar de huisarts**\n- Als het langer dan 3 dagen duurt"
    check(Schrijfstijl.zonderHuisartsblok(gezond, vraag: "Ik heb al een week hoofdpijn, wat kan ik doen?") == gezond, "gezondheid: blok blijft")
    check(Schrijfstijl.zonderHuisartsblok("Gewoon een antwoord.", vraag: "Hoeveel is 15% van 80?") == "Gewoon een antwoord.", "zonder blok: niets veranderd")
    check(Schrijfstijl.zonderHuisartsblok("Bel je huisarts als het erger wordt.", vraag: "Wat is 2 + 2?") == "Bel je huisarts als het erger wordt.", "huisarts in een zin (geen kopje): blijft")
    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
