// Toets: Je ochtend op de Mac (18 nov 2026, Ochtend.swift en wat JeOchtend.swift ermee doet). Zonder netwerk, zonder agenda,
// zonder sleutelhanger. Echte UserDefaults worden niet aangeraakt (eigen suite, daarna weg).
//   sh toets-ochtend.sh
import Foundation

@main struct ToetsOchtend {
  static var goed = 0, fout = 0
  static func ok(_ b: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if b { goed += 1; print("ok    \(naam)") } else { fout += 1; print("FOUT  \(naam)  \(uitleg())") }
  }

  static func main() {
    let nu = Date(timeIntervalSince1970: 1_800_000_000)
    func d(_ uur: Double) -> Date { nu.addingTimeInterval(-uur * 3600) }

    // Mail: 7 dagen, nieuwste eerst; niet uit de toekomst.
    let m = [Ochtend.Mail(van: "Eva", onderwerp: "Vrijdag?", datum: d(20)),
             Ochtend.Mail(van: "Belastingdienst", onderwerp: "Aanslag", datum: d(1)),
             Ochtend.Mail(van: "Oud", onderwerp: "Vorige maand", datum: d(24 * 10)),
             Ochtend.Mail(van: "Later", onderwerp: "Klok", datum: nu.addingTimeInterval(3600))]
    let k = Ochtend.kiesMail(m, nu: nu)
    ok(k.map(\.van) == ["Belastingdienst", "Eva"], "mail: 7 dagen, nieuwste eerst, niets uit de toekomst", "\(k.map(\.van))")
    ok(Ochtend.kiesMail([], nu: nu).isEmpty, "geen mail: groep weg")

    // Delen: dezelfde sleutels als de iPhone, standaard aan.
    let suite = "toets-ochtend-mac-\(UUID().uuidString)"
    let w = UserDefaults(suiteName: suite)!
    ok(Ochtend.Deel.allCases.allSatisfy { Ochtend.aan($0, in: w) }, "alle delen standaard aan")
    w.set(false, forKey: Ochtend.Deel.mail.sleutel)
    ok(!Ochtend.aan(.mail, in: w) && Ochtend.aan(.weer, in: w), "mail uit, weer aan")
    ok(Ochtend.Deel.agenda.sleutel == "ochtend.deel.agenda", "sleutel gelijk aan de iPhone")
    UserDefaults.standard.removePersistentDomain(forName: suite)

    // Korte plek in de agendagroep.
    ok(Ochtend.kort("Stationsplein 1, Amsterdam, Nederland en nog veel meer tekst.", 20).count == 20, "kort knipt op 20")
    ok(!Ochtend.kort("Kantoor.", 40).hasSuffix("."), "kort zonder punt")

    print("\n\(goed) goed, \(fout) fout")
    if fout > 0 { exit(1) }
  }
}
