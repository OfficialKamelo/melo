// Toets voor PlaatjeVraag.swift: welke zinnen een plaatje worden, met welke stijl en welk onderwerp (sh toets-plaatjes.sh).
import Foundation

@main struct ToetsPlaatjes {
  static func main() {
    typealias S = PlaatjeVraag.Stijl
    let ja: [(String, String, S)] = [
      ("Maak een plaatje van een kameleon op een fiets", "een kameleon op een fiets", .animatie),
      ("maak een grappig plaatje van een kat die pizza eet", "een kat die pizza eet", .animatie),
      ("Kun je een plaatje maken van een kat?", "een kat", .animatie),
      ("kun je voor mij een tekening maken van een huis aan zee", "een huis aan zee", .animatie),
      ("Maak een schets van de Dom van Utrecht", "de Dom van Utrecht", .schets),
      ("maak een afbeelding van een vuurtoren in schetsstijl", "een vuurtoren", .schets),
      ("Maak een illustratie van een bos in de herfst", "een bos in de herfst", .illustratie),
      ("Teken een draak", "een draak", .animatie),
      ("teken voor me een olifant met een hoed!", "een olifant met een hoed", .animatie),
      ("Kun je een hond tekenen?", "een hond", .animatie),
      ("genereer een plaatje van een raket", "een raket", .animatie),
      ("maak een tekening van een verjaardagstaart als illustratie", "een verjaardagstaart", .illustratie),
      ("Make an image of a cat wearing sunglasses", "a cat wearing sunglasses", .animatie),
      ("can you draw me a picture of a dog?", "a dog", .animatie),
      ("Draw a dragon", "a dragon", .animatie),
      ("create a sketch of a mountain lake", "a mountain lake", .schets),
      ("please make an illustration of a rainy city", "a rainy city", .illustratie),
      ("Erstelle ein Bild von einem Hund", "einem Hund", .animatie),
      ("Zeichne mir einen Drachen", "einen Drachen", .animatie),
      ("Kannst du mir ein Bild von einer Katze machen?", "einer Katze", .animatie),
      ("maak een foto-echt plaatje van een vuurtoren bij storm", "een vuurtoren bij storm", .foto),
      ("Maak een realistische afbeelding van een rode auto", "een rode auto", .foto),
      ("make a photorealistic image of a mountain lake", "a mountain lake", .foto),
    ]
    let nee = [
      "Teken het contract", "teken een huurovereenkomst", "Teken een machtiging voor mijn moeder",
      "draw up a lease", "Maak een foto van de rekening", "Hoe maak ik een plaatje van mijn scherm?",
      "maak een pdf van dit plaatje", "Wat staat er op dit plaatje?", "Maak een presentatie over katten",
      "teken hier", "Maak een lijst met boodschappen", "Ik heb een tekening van mijn zoon gekregen",
      "draw a line between them", "Unterschreibe den Vertrag", "Beschrijf deze afbeelding",
    ]
    var fout = 0
    for (zin, onderwerp, stijl) in ja {
      let v = PlaatjeVraag.herken(zin)
      if v?.onderwerp != onderwerp || v?.stijl != stijl {
        fout += 1; print("FOUT ja  : \(zin) → \(v.map { "\($0.onderwerp) [\($0.stijl)]" } ?? "nil")")
      }
    }
    for zin in nee where PlaatjeVraag.herken(zin) != nil {
      fout += 1; print("FOUT nee : \(zin) → \(PlaatjeVraag.herken(zin)!.onderwerp)")
    }
    let vorige = PlaatjeVraag(onderwerp: "een kat", stijl: .animatie)
    let vervolg: [(String, PlaatjeVraag?)] = [
      ("nog een", vorige), ("Maak er nog een", vorige), ("another one", vorige),
      ("maak het als schets", PlaatjeVraag(onderwerp: "een kat", stijl: .schets)),
      ("nu als illustratie", PlaatjeVraag(onderwerp: "een kat", stijl: .illustratie)),
      ("make it a sketch", PlaatjeVraag(onderwerp: "een kat", stijl: .schets)),
      ("maak het als foto", PlaatjeVraag(onderwerp: "een kat", stijl: .foto)),
      ("nog een vraag: hoe laat is het?", nil), ("dank je", nil),
    ]
    for (zin, verwacht) in vervolg where PlaatjeVraag.vervolg(zin, op: vorige) != verwacht {
      fout += 1; print("FOUT vervolg: \(zin) → \(String(describing: PlaatjeVraag.vervolg(zin, op: vorige)))")
    }
    // De stijl die iemand zelf noemt (tool maakPlaatje) en vragen naar hoe iets eruitziet.
    let stijlen: [(String, S?)] = [
      ("ontwerp een logo voor bakkerij De Korrel", nil), ("hoe ziet een okapi eruit?", nil),
      ("maak een foto-echt plaatje van een vuurtoren", .foto), ("teken het als schets", .schets),
      ("a cartoon of a cat", .animatie), ("Maak een illustratie van een bos", .illustratie),
    ]
    for (zin, verwacht) in stijlen where PlaatjeVraag.genoemdeStijl(zin) != verwacht {
      fout += 1; print("FOUT stijl: \(zin) → \(String(describing: PlaatjeVraag.genoemdeStijl(zin)))")
    }
    let uiterlijk: [(String, Bool)] = [
      ("hoe ziet een okapi eruit?", true), ("Hoe ziet een tapir er eigenlijk uit", true), ("what does a tapir look like?", true),
      ("Wie sieht ein Okapi aus?", true), ("ontwerp een logo voor bakkerij De Korrel", false), ("hoe laat is het?", false),
    ]
    for (zin, verwacht) in uiterlijk where PlaatjeVraag.vraagtUiterlijk(zin) != verwacht {
      fout += 1; print("FOUT uiterlijk: \(zin)")
    }
    let van: [(String, String?)] = [
      ("hoe ziet een okapi eruit?", "een okapi"), ("Hoe ziet een tapir er eigenlijk uit?", "een tapir"),
      ("What does a pangolin look like?", "a pangolin"), ("Wie sieht ein Okapi aus?", "ein Okapi"),
      ("hoe zie ik eruit?", nil), ("hoe ziet mijn dag eruit?", nil), ("hoe ziet het weer eruit morgen?", nil),
      ("hoe ziet morgen eruit?", nil), ("what does my schedule look like?", nil), ("hoe laat is het?", nil),
    ]
    for (zin, verwacht) in van where PlaatjeVraag.uiterlijkVan(zin) != verwacht {
      fout += 1; print("FOUT uiterlijkVan: \(zin) → \(String(describing: PlaatjeVraag.uiterlijkVan(zin)))")
    }
    let tekst: [(String, String?)] = [
      ("ontwerp een logo voor bakkerij De Korrel", "Bakkerij De Korrel"), ("Make a logo for Blue Harbor Coffee", "Blue Harbor Coffee"),
      ("maak een poster met de tekst \"Zomerfeest\"", "Zomerfeest"), ("ontwerp een logo voor mijn bedrijf", nil),
      ("maak een plaatje van een kat", nil),
    ]
    for (zin, verwacht) in tekst where PlaatjeVraag.tekstInBeeld(zin) != verwacht {
      fout += 1; print("FOUT tekstInBeeld: \(zin) → \(String(describing: PlaatjeVraag.tekstInBeeld(zin)))")
    }
    let totaal = ja.count + nee.count + vervolg.count + stijlen.count + uiterlijk.count + van.count + tekst.count
    print("plaatjes: \(totaal - fout)/\(totaal) goed")
    exit(fout == 0 ? 0 : 1)
  }
}
