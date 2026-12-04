// Toetst "meteen" (11 nov 2026, Meteen in Plannen.swift): buiten de app zet Melo het meteen erin, in de app blijft de kaart;
// met een brief, foto of tekst uit een andere app erbij ook buiten de app de kaart; hele dagen en lange blokken botsen niet;
// "terug" in WhatsApp; het antwoord van Remote control. Zonder model en zonder je agenda te veranderen. Draai: sh toets-meteen.sh
import Foundation
import EventKit

var goed = 0, fout = 0
func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") } }

@main struct Toets {
  @MainActor static func main() async {
    let morgen22 = Calendar.current.date(bySettingHour: 22, minute: 0, second: 0, of: Date().addingTimeInterval(86400))!
    let punt = PlanPunt(herinnering: false, titel: "Naar mijn vriendin", begin: morgen22, minuten: 60, plek: "")

    // Buiten de app, je eigen woorden: geen kaart, meteen goedgekeurd.
    let buiten = Planner(); buiten.meteen = true
    buiten.nieuweVraag("morgen om 22:00 naar mijn vriendin")
    let r = await buiten.vraag([punt])
    zie("buiten de app: meteen, zonder kaart", r == [punt] && buiten.voorstel == nil, "\(String(describing: r))")
    zie("buiten de app: telt als kaart (geen tweede bij dezelfde vraag)", buiten.alKaart)
    zie("buiten de app: 'nee, om half elf' gaat uit van dit punt", buiten.vorigeKaart == punt)

    // Buiten de app, maar met een brief of tekst uit een andere app: de datum komt niet van jou, dus de kaart.
    let brief = Planner(); brief.meteen = true
    brief.nieuweVraag("zet dit in mijn agenda", bron: "Uw afspraak bij de tandarts is op 12 november om 14:30.")
    zie("met een brief: geen meteen", !brief.doetMeteen)
    let t1 = Task { await brief.vraag([punt]) }
    for _ in 0..<50 where brief.voorstel == nil { try? await Task.sleep(for: .milliseconds(20)) }
    zie("met een brief: de kaart met Zet erin", brief.voorstel == [punt])
    brief.antwoord(nil)
    zie("met een brief: Niet doen zet niets", await t1.value == nil)

    // In de app: altijd de kaart.
    let app = Planner()
    app.nieuweVraag("morgen om 22:00 naar mijn vriendin")
    zie("in de app: niet meteen", !app.doetMeteen)
    let t2 = Task { await app.vraag([punt]) }
    for _ in 0..<50 where app.voorstel == nil { try? await Task.sleep(for: .milliseconds(20)) }
    zie("in de app: de kaart met Zet erin", app.voorstel == [punt])
    app.antwoord([punt])
    zie("in de app: Zet erin geeft het punt", await t2.value == [punt])

    // Hele dagen en lange blokken botsen niet (11 nov: vakantie van een week, en dan een deadline erin).
    let w = EKEventStore()
    func afspraak(_ uren: Double, heleDag: Bool = false) -> EKEvent {
      let e = EKEvent(eventStore: w)
      e.startDate = morgen22.addingTimeInterval(-3600); e.endDate = e.startDate.addingTimeInterval(uren * 3600)
      e.isAllDay = heleDag
      return e
    }
    zie("botsing: een uur telt", Meteen.telt(afspraak(1)))
    zie("botsing: 7,5 uur telt nog", Meteen.telt(afspraak(7.5)))
    zie("botsing: een dag op kantoor (8 uur) telt niet", !Meteen.telt(afspraak(8)))
    zie("botsing: een week vakantie met tijden telt niet", !Meteen.telt(afspraak(24 * 7)))
    zie("botsing: de hele dag telt niet", !Meteen.telt(afspraak(24, heleDag: true)))
    // "Vrij" (availability .free) telt ook niet, maar een afspraak zonder agenda onthoudt dat niet: niet te toetsen zonder agenda.

    // "terug" in WhatsApp: alleen het hele bericht.
    zie("terug", Meteen.wilTerug("terug") && Meteen.wilTerug("Terug!") && Meteen.wilTerug("terugdraaien") && Meteen.wilTerug("undo") && Meteen.wilTerug("Rückgängig"))
    zie("geen terug", !Meteen.wilTerug("ik kom terug") && !Meteen.wilTerug("terug naar huis om 17:00") && !Meteen.wilTerug("ja"))

    // Bewaren om terug te draaien: alleen als er iets in kwam, en "terug" pakt het laatste.
    Meteen.vergeet()
    zie("niets erin: niets om terug te draaien", Meteen.bewaar(Meteen.Terug()) == nil && Meteen.laatste() == nil)
    let id = Meteen.bewaar(Meteen.Terug(afspraken: ["proef-id"]))
    zie("iets erin: terug te draaien", id != nil && Meteen.kan(id!) && Meteen.laatste() == id)
    let oud = Meteen.bewaar(Meteen.Terug(afspraken: ["oud"], op: Date().addingTimeInterval(-7 * 3600)))
    zie("terug in WhatsApp: niet ouder dan 6 uur", oud != nil && Meteen.laatste() == nil)
    Meteen.vergeet()

    // Remote control: geen "Antwoord ja of nee" meer, maar gedaan, met wat er dan al staat.
    let b = BezetBlok(titel: "Padel", begin: morgen22, eind: morgen22.addingTimeInterval(3600))
    let g = RemoteRegels.gedaan("Staat in Agenda: Tandarts, dinsdag om 10:00.", botsing: b, terug: true)
    zie("Remote control: gedaan", g.hasPrefix("✅ Staat in Agenda: Tandarts"), g)
    zie("Remote control: zegt wat er al staat", g.contains("⚠️ Je hebt dan al Padel"), g)
    zie("Remote control: zegt hoe het terug kan", g.hasSuffix("Typ terug om het terug te draaien."), g)
    zie("Remote control: geen ja of nee", !g.contains("Antwoord ja of nee"), g)

    // Plannen gaat naar de AI van Apple, ook bij Moeilijk redeneren (proef 11 nov: Gemma schreef de plan-velden als tekst).
    for t in ["Ik moet morgen om 22:00 naar mijn vriendin.", "zet vrijdag om 10:00 de tandarts in mijn agenda", "herinner me morgen aan de gymtas",
              "Wat staat er morgen in mijn agenda?"] { zie("voor Apple: «\(t)»", Plannen.voorApple(t)) }
    for t in ["Leg uit hoe een hypotheek werkt", "Mag mijn werkgever dit inhouden op mijn loon?"] { zie("niet per se Apple: «\(t)»", !Plannen.voorApple(t)) }

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
