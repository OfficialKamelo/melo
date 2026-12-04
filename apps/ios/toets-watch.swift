// Toetst Melo op de Watch zonder Watch: de berichten heen en terug (Gedeeld/WatchBericht.swift) en of een gedicteerde zin
// meteen iets in Agenda of Herinneringen wordt (Vorm.swift, zoals WatchBrug.herken; Meteen sinds 11 nov). Draai in de eigen
// simulator: SIM=<udid> sh toets-watch.sh (TAAL=en/de).
import Foundation

@main struct ToetsWatch {
  static func main() {
    var goed = 0, fout = 0
    func zie(_ n: String, _ ok: Bool, _ x: @autoclosure () -> String = "") { if ok { goed += 1; print("✓ \(n)") } else { fout += 1; print("✗ \(n) \(x())") } }
    // Stand van de iPhone naar de Watch.
    let st = WatchStand(pro: true, kaarten: [WatchKaart(id: "a", titel: "Etentje met Priya", regel: "vrijdag 20:00 · Agenda", icoon: "calendar")],
                        vertrekTitel: "Tandarts", vertrek: Date(timeIntervalSince1970: 1_800_000_000))
    zie("stand heen en terug", WatchStand(st.woordenboek()) == st)
    zie("lege context is geen stand", WatchStand([:]) == nil)
    zie("zonder Pro blijft zonder Pro", WatchStand(WatchStand(pro: false, kaarten: []).woordenboek())?.pro == false)
    // Vragen van de Watch naar de iPhone.
    for v: WatchVraag in [.ja("a"), .nee("taak:1234"), .zin("tandarts morgen om 10"), .terug("3F2A"), .pro] { zie("vraag \(v)", WatchVraag(v.woordenboek()) == v) }
    zie("terug zonder id weigeren", WatchVraag(["soort": "terug", "id": ""]) == nil)
    zie("lege zin weigeren", WatchVraag(["soort": "zin", "tekst": "  "]) == nil)
    zie("onbekende soort weigeren", WatchVraag(["soort": "wis alles"]) == nil)
    zie("ja zonder id weigeren", WatchVraag(["soort": "ja"]) == nil)
    let a = WatchAntwoord(tekst: "", kaart: st.kaarten[0])
    zie("antwoord heen en terug", WatchAntwoord(a.woordenboek()) == a)
    let g = WatchAntwoord(tekst: "Staat in Agenda: Tandarts, morgen om 10:00.", terug: "3F2A")
    zie("meteen: antwoord met terug heen en terug", WatchAntwoord(g.woordenboek())?.terug == "3F2A")
    zie("antwoord zonder terug blijft zonder", WatchAntwoord(WatchAntwoord(tekst: "x").woordenboek())?.terug == nil)
    // Gedicteerd op de pols → kaart.
    // Herinneringen op een plek ("als ik bij de AH ben") kwamen uit secretaris en staan niet op deze lijn.
    // Afzeggen, versturen en betalen worden nooit iets wat meteen gebeurt.
    let zinnen: [(String, VormSoort?)] = [
      (L("tandarts morgen om 10", "dentist tomorrow at 10", "Zahnarzt morgen um 10"), .afspraak),
      (L("herinner me vanavond om 8 de vuilnis buiten te zetten", "remind me tonight at 8 to put the bins out", "erinnere mich heute um 20 Uhr an den Müll"), .herinnering),
      (L("wat is de hoofdstad van Peru?", "what is the capital of Peru?", "was ist die Hauptstadt von Peru?"), nil),
      (L("zeg de tandarts van morgen af", "cancel the dentist tomorrow", "sag den Zahnarzt morgen ab"), nil),
      (L("stuur Sanne een appje dat ik later ben", "text Sanne that I'm running late", "schreib Sanne, dass ich später komme"), nil),
      (L("betaal de rekening van Eneco", "pay the Eneco bill", "bezahl die Rechnung von Eneco"), nil),
      ("12 * 4", nil),
    ]
    for (z, soort) in zinnen {
      let v = Vormen.herken(z)
      let kaart = v.map { $0.zeker && $0.soort != .som } ?? false
      zie("pols: \(z)", soort == nil ? !kaart : (kaart && v?.soort == soort), "→ \(String(describing: v?.soort)) zeker=\(String(describing: v?.zeker))")
    }
    print("\n\(goed) goed, \(fout) fout"); exit(fout == 0 ? 0 : 1)
  }
}
