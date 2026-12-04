// toets-zelfcorrectie.swift — zelfverbetering in een gesproken of getypt bericht, en "agenda" wint van "presentatie"
// (23 nov: "ik zei in de voice message wat verkeerd dus ik zei nee pas aan en dan zet ie het niet goed").
// Nieuwe zinnen, niet uit een bestaande toets. sh toets-zelfcorrectie.sh
import Foundation

@main struct ToetsZelfcorrectie {
  static func main() {
    var goed = 0, fout = 0
    func check(_ ok: Bool, _ naam: String, _ extra: String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(extra)") } }

    // 1. Het deel na de verbetering.
    let gevallen: [(String, String)] = [
      ("morgen een presentatie oh nee zet in mijn agenda dat ik volgende week dinsdag om 10:00 een presentatie moet geven",
       "Zet in mijn agenda dat ik volgende week dinsdag om 10:00 een presentatie moet geven"),
      ("herinner me vrijdag om acht uur, nee wacht, om negen uur aan de vuilnis", "Om negen uur aan de vuilnis"),
      ("plan donderdag de tandarts ik bedoel woensdag de tandarts om 14:00", "Woensdag de tandarts om 14:00"),
      ("remind me to call mom on monday, no wait, on tuesday at 6", "On tuesday at 6"),
      ("schedule lunch with Priya friday I mean Thursday at noon", "Thursday at noon"),
      ("erinnere mich morgen an den Müll, nein warte, übermorgen an den Müll", "Übermorgen an den Müll"),
    ]
    for (in_, uit) in gevallen { let r = Zelfcorrectie.laatste(in_); check(r == uit, "verbetering: \(in_.prefix(40))…", "→ \(r)") }
    // 2. Geen verbetering, of te weinig erna: de zin blijft zoals hij was.
    for t in ["zet morgen om 10:00 de tandarts in mijn agenda", "wat bedoel je met een eigen risico?", "oh nee, ik ben mijn sleutels kwijt", "ik bedoel ja"] {
      check(Zelfcorrectie.laatste(t) == t, "blijft: \(t)", "→ \(Zelfcorrectie.laatste(t))")
    }
    // 3. Agenda wint van "presentatie": geen bestand.
    for t in ["Zet in mijn agenda dat ik volgende week dinsdag om 10:00 een presentatie moet geven",
              "herinner me morgen aan de presentatie voor school",
              "put my presentation at 3pm in my calendar", "Trag die Präsentation am Montag in meinen Kalender ein"] {
      check(Bestanden.vraag(t) == nil, "agenda, geen bestand: \(t)", "\(String(describing: Bestanden.vraag(t)))")
    }
    // 4. Een echte presentatie blijft een presentatie.
    for t in ["maak een presentatie over de Franse revolutie", "make a presentation about my holiday in Lisbon"] {
      check(Bestanden.vraag(t)?.soort == .presentatie, "presentatie blijft: \(t)", "\(String(describing: Bestanden.vraag(t)))")
    }
    print("toets-zelfcorrectie: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
