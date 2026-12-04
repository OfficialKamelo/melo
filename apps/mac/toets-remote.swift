// Toetst de regels van Remote control (RemoteControl.swift): welke WhatsApp-berichten een opdracht worden, wat het voorstel
// zegt, en dat "ja" en "verslag" herkend worden. Zonder model en zonder agenda. Draai: sh toets-remote.sh
import Foundation

var goed = 0, fout = 0
func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") } }

@main struct Toets {
  @MainActor static func main() {
    // Vrijdag 30 oktober 2026, 12:00.
    let nu = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 30, hour: 12))!
    func opdracht(_ t: String) -> Vorm? { Vormen.herken(t, nu: nu).flatMap { $0.zeker && $0.soort != .som ? $0 : nil } }

    // Opdrachten die de Mac na jouw ja zelf doet.
    let tand = opdracht("Zet tandarts dinsdag om 10 uur in mijn agenda")
    zie("agenda: tandarts dinsdag 10:00 is een afspraak", tand?.soort == .afspraak && tand?.titel == "Tandarts", "\(String(describing: tand))")
    let c = tand?.begin.map { Calendar.current.dateComponents([.month, .day, .hour], from: $0) }
    zie("agenda: dinsdag 3 november om 10:00", c?.month == 11 && c?.day == 3 && c?.hour == 10, "\(String(describing: c))")
    let her = opdracht("herinner me morgen om 9 aan de vuilniszak")
    zie("herinnering: morgen 9:00", her?.soort == .herinnering && her?.begin.map { Calendar.current.component(.hour, from: $0) } == 9, "\(String(describing: her))")
    zie("Engels: dentist on Tuesday at 10", opdracht("Dentist on Tuesday at 10am")?.soort == .afspraak)

    // Geen opdracht: dan antwoordt Melo gewoon.
    zie("een vraag is geen opdracht", opdracht("Wanneer heb ik deze week tijd?") == nil)
    zie("een gewone vraag is geen opdracht", opdracht("Wat is de hoofdstad van Australië?") == nil)
    zie("een som is geen opdracht", opdracht("18% van 3450") == nil)
    zie("vaag (bel mama) is geen opdracht", opdracht("bel mama") == nil)
    zie("een mededeling is geen opdracht", opdracht("Noor is op 14 maart jarig") == nil)

    // Het voorstel in WhatsApp.
    if let tand {
      let v = RemoteRegels.voorstel(tand, botsing: nil)
      zie("voorstel: vraagt eerst", v.hasPrefix("📅 Zal ik dit in je agenda zetten?"), v)
      zie("voorstel: titel vet, dag en tijd", v.contains("*Tandarts*") && v.contains("dinsdag") && v.contains("10:00"), v)
      zie("voorstel: ja of nee", v.hasSuffix("Antwoord ja of nee."), v)
      let b = BezetBlok(titel: "Padel", begin: tand.begin!, eind: tand.begin!.addingTimeInterval(3600))
      zie("voorstel: zegt wat er al staat", RemoteRegels.voorstel(tand, botsing: b).contains("⚠️ Je hebt dan al Padel"))
    }
    if let her { zie("voorstel herinnering", RemoteRegels.voorstel(her, botsing: nil).hasPrefix("🔔 Zal ik dit in Herinneringen zetten?")) }

    // Ja, nee en verslag.
    zie("ja", VoorstelRegels.antwoord("ja") == .ja(nil) && VoorstelRegels.antwoord("Doe maar") == .ja(nil))
    zie("nee", VoorstelRegels.antwoord("nee") == .nee(nil))
    zie("verslag", RemoteRegels.wilVerslag("verslag") && RemoteRegels.wilVerslag("Wat heb je gedaan?") && RemoteRegels.wilVerslag("report"))
    zie("geen verslag", !RemoteRegels.wilVerslag("maak een verslag van de vergadering"))

    // De lader (deze Mac): een waarde, geen crash.
    _ = RemoteRegels.opDeLader(); _ = RemoteRegels.batterij()
    zie("lader en batterij te lezen", true)

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
