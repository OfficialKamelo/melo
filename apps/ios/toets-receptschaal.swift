// Toets voor App/ReceptSchaal.swift (testerfeedback 17 nov: een recept voor 4 bij "voor 2 personen"). sh toets-receptschaal.sh
import Foundation

@main struct ToetsReceptSchaal {
  static func main() {
    var goed = 0, fout = 0
    func zie(_ regel: String, _ f: Double, _ verwacht: String) {
      let u = ReceptSchaal.schaal(regel, f)
      if u == verwacht { goed += 1 } else { fout += 1; print("FOUT: \(regel) × \(f) → \(u), verwacht \(verwacht)") }
    }
    // Het recept uit de screenshot van de tester (Pasta pesto met kip, voor 4), naar 2 personen.
    zie("300 gr pasta", 0.5, "150 gr pasta")
    zie("4 eetlepels pesto", 0.5, "2 eetlepels pesto")
    zie("400 gr kipfilet (in stukjes)", 0.5, "200 gr kipfilet (in stukjes)")
    zie("1 ui", 0.5, "½ ui")
    zie("250 ml kookroom", 0.5, "125 ml kookroom")
    zie("250 gr cherry tomaatjes", 0.5, "125 gr cherry tomaatjes")
    zie("1 snuf peper en zout", 0.5, "1 snuf peper en zout")
    zie("1 scheutje olijfolie", 0.5, "1 scheutje olijfolie")
    zie("60 gr pijnboompitten (geroosterd)", 0.5, "30 gr pijnboompitten (geroosterd)")
    zie("1 Handje rucola", 0.5, "1 Handje rucola")
    // Breuken, bereiken, komma's.
    zie("2-3 teentjes knoflook", 0.5, "1-1½ teentjes knoflook")
    zie("1/2 tl zout", 0.5, "¼ tl zout")
    zie("1½ kg aardappels", 0.5, "¾ kg aardappels")
    zie("1 1/2 cups flour", 2, "3 cups flour")
    zie("1,5 dl melk", 2, "3 dl melk")
    zie("2 eggs", 2, "4 eggs")
    zie("200 g rice", 1.5, "300 g rice")
    zie("1 egg", 0.25, "¼ egg")
    zie("3 eieren", 1.0 / 3, "1 eieren")
    // Het getal niet vooraan.
    zie("Kipfilet, 400 g", 0.5, "Kipfilet, 200 g")
    zie("Bloem (250 gram)", 2, "Bloem (500 gram)")
    // Niet omrekenen.
    zie("zout naar smaak", 0.5, "zout naar smaak")
    zie("a pinch of salt", 2, "a pinch of salt")
    zie("1 pinch of salt", 2, "1 pinch of salt")
    zie("olijfolie", 0.5, "olijfolie")
    zie("300 gr pasta", 1, "300 gr pasta")
    print("receptschaal: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
