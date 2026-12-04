// Stemt de drempel af waarboven EmbeddingGemma een feit als vervanging ziet (Vervangen.drempel, 14 nov). Paren die de regels
// niet beslissen: het onderwerp is gelijk, maar alleen de betekenis zegt of het nieuwe het oude vervangt. Drukt per drempel af
// hoeveel paren goed gaan, en hoeveel keer Melo iets ten onrechte zou vervangen (dat is erger dan iets laten staan).
//   sh gemma-toets.sh vervangen
import Foundation
import FoundationModels
import SwiftUI
import AppKit

@main struct ToetsVervangenVector {
  @MainActor static func main() async {
    Gemma.herkenner.start()
    while Gemma.herkenner.staat != .klaar {
      if case .fout(let f) = Gemma.herkenner.staat { print("EmbeddingGemma: \(f)"); exit(2) }
      try? await Task.sleep(for: .milliseconds(200))
    }
    // (nieuw, oud, vervangt?)
    let paren: [(String, String, Bool)] = [
      ("Ik drink liever thee.", "Ik drink liever koffie.", true),
      ("Ik drink geen alcohol.", "Ik drink graag wijn bij het eten.", true),
      ("Ik sport 's avonds.", "Ik sport 's ochtends.", true),
      ("Ik slaap tegenwoordig goed.", "Ik slaap slecht.", true),
      ("Ik rijd elektrisch.", "Ik rijd in een diesel.", true),
      ("Ik ga met de trein naar mijn werk.", "Ik ga met de auto naar mijn werk.", true),
      ("Ik ben vrijgezel.", "Ik ben getrouwd met Sam.", true),
      ("Ik heb een Android-telefoon.", "Ik heb een iPhone.", true),
      ("Ik studeer rechten.", "Ik studeer geneeskunde.", true),
      ("Mijn zoon zit in groep 5.", "Mijn zoon zit in groep 4.", true),
      ("Mijn moeder woont in een verpleeghuis.", "Mijn moeder woont nog thuis.", true),
      ("Ik krijg graag lange uitleg.", "Ik krijg graag korte antwoorden.", true),
      ("I prefer tea.", "I prefer coffee.", true),
      ("I drive an electric car.", "I drive a diesel.", true),
      ("I sleep well these days.", "I sleep badly.", true),
      ("Ich fahre mit dem Zug zur Arbeit.", "Ich fahre mit dem Auto zur Arbeit.", true),
      ("Ich trinke lieber Tee.", "Ich trinke lieber Kaffee.", true),

      ("Ik drink graag thee.", "Ik drink graag koffie.", false),
      ("Ik speel gitaar.", "Ik speel voetbal.", false),
      ("Ik heb een kat.", "Ik heb een hond.", false),
      ("Ik heb diabetes.", "Ik heb astma.", false),
      ("Mijn dochter heet Lot.", "Mijn dochter heet Noor.", false),
      ("Mijn zus woont in Gent.", "Mijn broer woont in Gent.", false),
      ("Ik krijg liever korte antwoorden.", "Ik krijg liever geen lijstjes.", false),
      ("Ik werk graag 's ochtends.", "Ik werk graag thuis.", false),
      ("Ik eet geen vis.", "Ik eet geen vlees.", false),
      ("Ik hou van wandelen.", "Ik hou van fietsen.", false),
      ("Ik ben allergisch voor noten.", "Ik ben allergisch voor pinda's.", false),
      ("Mijn man heet Sam.", "Mijn man werkt in de zorg.", false),
      ("Ik lees graag thrillers.", "Ik lees graag kookboeken.", false),
      ("I play guitar.", "I play football.", false),
      ("I have a cat.", "I have a dog.", false),
      ("I like hiking.", "I like cycling.", false),
      ("Ich spiele Gitarre.", "Ich spiele Fußball.", false),
      ("Ich habe eine Katze.", "Ich habe einen Hund.", false),
    ]
    var scores: [(Float, Bool, String)] = []
    for (n, o, moet) in paren {
      guard let g = await Geheugen.gelijkenisMetGemma(n, [o])?.first else { print("geen vector"); exit(2) }
      scores.append((g, moet, "\(o) → \(n)"))
      print(String(format: "%.3f", g), moet ? "VERVANGT" : "blijft  ", "\(o) → \(n)", Vervangen.twijfel(n, o) ? "" : "(geen twijfelgeval)")
    }
    print("\ndrempel  goed  ten-onrechte-vervangen  gemist")
    var beste: (Float, Int, Int) = (1, 0, 99)
    for d in stride(from: Float(0.60), through: 0.98, by: 0.01) {
      // Zoals Vervangen.vervangt: alleen twijfelgevallen tellen mee.
      let zou = paren.indices.map { scores[$0].0 >= d && Vervangen.twijfel(paren[$0].0, paren[$0].1) }
      let fout = paren.indices.filter { zou[$0] && !paren[$0].2 }.count
      let gemist = paren.indices.filter { !zou[$0] && paren[$0].2 }.count
      let goed = paren.count - fout - gemist
      print(String(format: "%.2f", d), String(format: "%5d", goed), String(format: "%10d", fout), String(format: "%14d", gemist))
      if fout == 0 && goed > beste.1 { beste = (d, goed, fout) }
    }
    print(String(format: "\nhoogste goed zonder ten onrechte vervangen: drempel %.2f, %d/%d goed", beste.0, beste.1, paren.count))
  }
}
