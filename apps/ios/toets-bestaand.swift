// Toets voor een afspraak die al in je agenda staat (App/Bestaand.swift): de zin lezen, de goede afspraak kiezen en de nieuwe
// tijd uitrekenen. Zonder model en zonder agenda: een nep-agenda hieronder. "Nu" staat vast op woensdag 4 november 2026, 10:00.
// Draaien: sh toets-bestaand.sh.
import Foundation

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  static let k = Calendar.current
  static func d(_ dag: Int, _ maand: Int, _ u: Int, _ m: Int = 0) -> Date { k.date(from: DateComponents(year: 2026, month: maand, day: dag, hour: u, minute: m))! }
  static let nu = d(4, 11, 10)
  static func item(_ id: String, _ titel: String, _ begin: Date, _ min: Int = 60, plek: String = "") -> AgendaItem {
    AgendaItem(id: id, titel: titel, begin: begin, eind: begin.addingTimeInterval(TimeInterval(min * 60)), plek: plek, heleDag: false)
  }
  // De nep-agenda: wat er al staat.
  static let agenda = [
    item("tandarts", "Tandarts", d(6, 11, 10)),                         // vrijdag
    item("noor", "Vergadering met Noor", d(5, 11, 14), 90),            // donderdag
    item("noor2", "Lunch met Noor", d(12, 11, 12, 30)),                 // donderdag erna
    item("kapper", "Kapper", d(7, 11, 11), 45, plek: "Kapsalon Knip"),  // zaterdag
    item("oud", "Tandarts", d(3, 11, 9)),                               // gisteren: telt niet
  ]
  static func f(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "EEE d MMM HH:mm"; f.locale = Locale(identifier: "en_US"); return f.string(from: d) }

  /// De zin, welke afspraak het moet worden, en bij verzetten de nieuwe begintijd (nil: alleen afzeggen).
  @MainActor static func geval(_ zin: String, _ id: String, _ soort: Bestaand.Soort, naar: Date? = nil, in lijst: [AgendaItem] = agenda) {
    guard let v = Bestaand.lees(zin) else { check(false, zin, "niet gelezen"); return }
    let gekozen = Bestaand.kies(lijst, voor: v, nu: nu).first
    guard v.soort == soort, gekozen?.id == id, let gekozen else { check(false, zin, "\(v) → \(gekozen?.id ?? "niets")"); return }
    if let naar {
      let nieuw = Bestaand.nieuweTijd(Bestaand.punt(gekozen), v.naar, nu: nu)
      check(nieuw?.begin == naar && nieuw?.minuten == Bestaand.punt(gekozen).minuten, zin, "naar \(nieuw.map { f($0.begin) } ?? "nil"), verwacht \(f(naar))")
    } else { check(true, zin) }
  }
  @MainActor static func niet(_ zin: String) { check(Bestaand.lees(zin) == nil, "geen bestaande afspraak: \(zin)", "\(String(describing: Bestaand.lees(zin)))") }

  @MainActor static func main() {
    geval("verzet de tandarts naar vrijdag 15:00", "tandarts", .verzet, naar: d(6, 11, 15))
    geval("Verzet de tandarts naar 15:00", "tandarts", .verzet, naar: d(6, 11, 15))
    geval("kun je de tandarts verplaatsen naar maandag om 9 uur", "tandarts", .verzet, naar: d(9, 11, 9))
    geval("verplaats mijn afspraak met Noor naar 16:00", "noor", .verzet, naar: d(5, 11, 16))
    geval("verplaats de lunch met Noor naar 13:00", "noor2", .verzet, naar: d(12, 11, 13))
    geval("verplaats Noor van donderdag 12 november naar vrijdag 13 november 12:30", "noor2", .verzet, naar: d(13, 11, 12, 30))
    geval("schuif de kapper naar zondag", "kapper", .verzet, naar: d(8, 11, 11))
    geval("Move my dentist appointment to Friday 3pm", "tandarts", .verzet, naar: d(6, 11, 15))
    geval("zeg de kapper af", "kapper", .afzeggen)
    geval("Zeg mijn afspraak bij de kapper af", "kapper", .afzeggen)
    geval("zeg de vergadering met Noor af", "noor", .afzeggen)
    geval("annuleer de lunch met Noor", "noor2", .afzeggen)
    // "Haal … uit de agenda" (8 nov: ging naar het model).
    geval("Haal tandarts uit de agenda", "tandarts", .afzeggen)
    geval("Haal tandarts uit de agenda vrijdag", "tandarts", .afzeggen)
    geval("haal de kapper van zaterdag uit mijn agenda", "kapper", .afzeggen)
    geval("Kun je de lunch met Noor uit mijn agenda halen", "noor2", .afzeggen)
    geval("Remove the dentist from my calendar", "tandarts", .afzeggen)
    niet("haal de was uit de machine")
    geval("verwijder de tandarts uit mijn agenda", "tandarts", .afzeggen)
    geval("cancel the hairdresser appointment at Kapsalon Knip", "kapper", .afzeggen)
    geval("sag den Kapper ab", "kapper", .afzeggen)
    // 4 nov op zijn iPhone (tandarts morgen om 15:00), letterlijk, en wat mensen ook zo typen.
    let morgen = [item("tm", "Tandarts", d(5, 11, 15))]
    for (zin, naar) in [
      ("Verplaats tandarts morgen naar vrijdag 15:00", d(6, 11, 15)),
      ("Verplaats tandarts van morgen naar vrijdag om 15:00", d(6, 11, 15)),
      ("Verplaats morgen tandarts naar 17;00 op vrijdag", d(6, 11, 17)),
      ("verplaats de tandarts naar 17;00", d(5, 11, 17)),
      ("verplaats tandarts naar 15.30", d(5, 11, 15, 30)),
      ("Verzet tandarts naar vrijdag", d(6, 11, 15)),
      ("verzet tandarts naar overmorgen", d(6, 11, 15)),
      ("verzet de afspraak bij de tandarts van morgen naar zaterdag 10 uur", d(7, 11, 10)),
      ("kun je tandarts morgen verplaatsen naar vrijdag", d(6, 11, 15)),
      ("Tandarts verzetten naar vrijdag 9:00", d(6, 11, 9)),
      ("verplaats tandart naar vrijdag", d(6, 11, 15)),
      ("zet de tandarts een uur later", d(5, 11, 16)),
      ("maak de tandarts een half uur eerder", d(5, 11, 14, 30)),
      ("schuif tandarts morgen 2 uur later", d(5, 11, 17)),
      ("verzet de tandarts een dag later", d(6, 11, 15)),
      ("verplaats de tandarts naar een week later", d(12, 11, 15)),
      ("nee, verzet de tandarts naar 16:00", d(5, 11, 16)),
      ("reschedule the dentist to Friday at 5pm", d(6, 11, 17)),
      ("move the dentist an hour later", d(5, 11, 16)),
      ("verschieb den Zahnarzt auf Freitag 15 Uhr", d(6, 11, 15)),
    ] { geval(zin, "tm", .verzet, naar: naar, in: morgen) }
    for zin in ["zeg tandarts morgen af", "annuleer morgen de tandarts", "zeg de tandarts van morgen af", "cancel my dentist appointment tomorrow",
                "verwijder tandarts morgen", "Zeg morgen de tandarts af"] { geval(zin, "tm", .afzeggen, in: morgen) }
    // De typkaart: "17;00" is een tijd, en "in agenda" is geen plek.
    let k17 = Vormen.herken("Zet morgen tandarts 17;00 in agenda", nu: nu)
    check(k17?.titel == "Tandarts" && k17?.begin == d(5, 11, 17) && k17?.plek == "" && k17?.tijdGeraden == false, "typkaart: Zet morgen tandarts 17;00 in agenda", "\(String(describing: k17))")
    let k15 = Vormen.herken("Zet morgen tandarts 15:00 in mijn agenda", nu: nu)
    check(k15?.titel == "Tandarts" && k15?.begin == d(5, 11, 15) && k15?.plek == "", "typkaart: Zet morgen tandarts 15:00 in mijn agenda", "\(String(describing: k15))")
    // De afspraak die Melo net zette (geen agenda nodig): alleen wat na "naar" staat telt.
    let net = PlanPunt(herinnering: false, titel: "Tandarts", begin: d(5, 11, 15), minuten: 60, plek: "")
    for (zin, naar) in [("Verplaats tandarts morgen naar vrijdag 15:00", d(6, 11, 15)), ("Verplaats morgen tandarts naar 17;00 op vrijdag", d(6, 11, 17)),
                        ("nee, maak er 17:00 van", d(5, 11, 17)), ("nee maak er vrijdag van", d(6, 11, 15)), ("verzet naar 16:30", d(5, 11, 16, 30))] {
      let n = Bestaand.wijziging(net, zin: zin, nu: nu)
      check(n?.begin == naar, "net gezet: \(zin)", "kreeg \(n.map { f($0.begin) } ?? "nil"), verwacht \(f(naar))")
    }
    // Niets in de agenda met die naam: geen keuze (Melo zegt dan eerlijk dat het niets vindt).
    if let v = Bestaand.lees("verzet de fysio naar 15:00") { check(Bestaand.kies(agenda, voor: v, nu: nu).isEmpty, "fysio staat er niet", "") }
    // Gisteren telt niet: "verzet de tandarts" is die van vrijdag.
    check(Bestaand.kies(agenda, voor: Bestaand.lees("zeg de tandarts af")!, nu: nu).map(\.id) == ["tandarts"], "gisteren telt niet", "")
    // Geen zin over een bestaande afspraak.
    niet("Zet vrijdag om 15:00 tandarts in mijn agenda")
    niet("nee, maak er 15:00 van")
    niet("Wat is het verschil tussen huurtoeslag en zorgtoeslag?")
    niet("zeg het maar")
    niet("verzet het naar 15:00")
    // Een andere afspraak dan die net gezet is ("verzet de kapper" na de tandarts).
    check(Bestaand.past(Bestaand.lees("verzet de kapper naar 16:00")!, bij: "Tandarts") == false, "kapper past niet bij Tandarts", "")
    check(Bestaand.past(Bestaand.lees("verzet de tandarts naar 16:00")!, bij: "Tandarts"), "tandarts past bij Tandarts", "")
    // De typkaart maakt van "zeg de kapper van zaterdag af" geen nieuwe afspraak.
    check(Vormen.herken("zeg de kapper van zaterdag af", nu: nu) == nil, "typkaart: zeg de kapper van zaterdag af", "")
    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
