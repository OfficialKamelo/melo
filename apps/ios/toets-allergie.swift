// Toets voor Gedeeld/Allergie.swift (klanttest 1 nov: Kip siam met cashewnoten bij "zonder noten"). sh toets-allergie.sh
import Foundation

@main struct ToetsAllergie {
  static func main() {
    var goed = 0, fout = 0
    func zie(_ ok: Bool, _ wat: String) { if ok { goed += 1 } else { fout += 1; print("FOUT: \(wat)") } }

    // Allergieën die bewaard worden.
    let allergie: [(String, [String])] = [
      ("Ik ben allergisch voor noten.", ["noten"]),
      ("ik ben allergies voor noten", ["noten"]),   // typfout (basis-toets 15 nov)
      ("Ik heb een notenallergie", ["noten"]),
      ("ik heb een allergie voor pinda's", ["pinda"]),
      ("Ik ben lactose-intolerant", ["melk"]),
      ("Ik heb coeliakie", ["gluten"]),
      ("ik kan niet tegen gluten", ["gluten"]),
      ("Mijn zoon en ik zijn allergisch voor ei en sesam", ["ei", "sesam"]),
      ("Ik ben allergisch voor noten. Geef een gezond avondeten met kip onder de 500 kcal", ["noten"]),
      ("I'm allergic to peanuts", ["pinda"]),
      ("I have a nut allergy", ["noten"]),
      ("Ich bin allergisch gegen Nüsse", ["noten"]),
      ("Ik heb een schaaldierenallergie", ["schaaldieren"]),
    ]
    for (t, k) in allergie { let h = Allergie.herken(t).allergie; zie(Set(h) == Set(k), "allergie \(t) → \(h), verwacht \(k)") }

    // Geen allergie (niets bewaren), wel of niet vermijden.
    let geen: [(String, [String])] = [
      ("Gezonde recepten met kip onder 500 kcal, zonder noten", ["noten"]),
      ("recept zonder gluten", ["gluten"]),
      ("glutenvrije pasta recepten", ["gluten"]),
      ("Ik wil nog noten erbij", []),
      ("Wat is een notenbar?", []),
      ("Ik heb geen idee wat ik moet eten", []),
      ("Hoeveel eiwit zit er in kwark?", []),
      ("Mijn moeder is allergisch voor katten", []),
    ]
    for (t, v) in geen {
      let h = Allergie.herken(t)
      zie(h.allergie.isEmpty, "geen allergie bij \(t), kreeg \(h.allergie)")
      zie(Set(h.vermijd) == Set(v), "vermijd bij \(t) → \(h.vermijd), verwacht \(v)")
    }

    // Ingrediënten nakijken.
    let kipSiam = ["400 g kipfilet", "1 rode paprika", "75 g cashewnoten", "2 el ketjap manis", "rijst"]
    zie(Allergie.bevat(kipSiam, ["noten"]) == ["noten"], "Kip siam bevat noten")
    zie(Allergie.bevat(kipSiam, ["soja"]) == ["soja"], "Kip siam bevat soja (ketjap)")
    zie(Allergie.bevat(["kip", "broccoli", "olijfolie", "nootmuskaat", "kokosnoot"], ["noten"]).isEmpty, "nootmuskaat en kokosnoot zijn geen noten")
    zie(Allergie.bevat(["bloemkool", "glutenvrije pasta"], ["gluten"]).isEmpty, "bloemkool en glutenvrije pasta zijn glutenvrij")
    zie(Allergie.bevat(["200 g spaghetti"], ["gluten"]) == ["gluten"], "spaghetti bevat gluten")
    zie(Allergie.bevat(["kokosmelk", "havermelk", "2 el pindakaas"], ["melk"]).isEmpty, "kokosmelk, havermelk en pindakaas zijn geen melk")
    zie(Allergie.bevat(["2 el pindakaas"], ["noten"]) == ["noten"], "pindakaas telt bij een notenallergie")
    zie(Allergie.bevat(["50 g geraspte kaas"], ["melk"]) == ["melk"], "kaas is melk")
    zie(Allergie.bevat(["verse pesto"], ["noten"]) == ["noten"], "pesto heeft (meestal) pijnboompitten")

    // Over eten?
    zie(Allergie.gaatOverEten("Geef een gezond avondeten met kip"), "avondeten gaat over eten")
    zie(!Allergie.gaatOverEten("Zet morgen de tandarts in mijn agenda"), "agenda gaat niet over eten")
    zie(Allergie.aanwijzing(["noten"])?.contains("noten") == true, "aanwijzing noemt noten")
    zie(Allergie.feit("noten") == "Ik ben allergisch voor noten.", "feit: \(Allergie.feit("noten"))")

    zie(Allergie.wie("Mijn zoon is allergisch voor noten") == "zoon", "wie: zoon")
    zie(Allergie.wie("Ik ben allergisch voor noten") == nil, "wie: ikzelf")
    zie(Allergie.feit("noten", wie: "zoon") == "Mijn zoon is allergisch voor noten.", "feit over zoon")
    zie(Allergie.bekend(in: ["Mijn zoon is allergisch voor noten."]) == ["noten"], "bewaard feit over zoon telt bij recepten")
    zie(Allergie.bekend(in: [Allergie.feit("melk"), Allergie.feit("gluten")]) == ["gluten", "melk"] || Allergie.bekend(in: [Allergie.feit("melk"), Allergie.feit("gluten")]) == ["melk", "gluten"], "bewaarde feiten worden teruggelezen")
    print("allergie: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
