// toets-snelmotor.swift: de prompt van de takenmotor met en zonder -prefixCache (18 nov 2026, App/SnelMotor.swift).
// Zonder schakelaar moet Taakmotor.instructies letterlijk de oude tekst geven; met de schakelaar staat het vaste deel
// (Taakmotor.vasteKop) vooraan en verandert er verder niets. Op deze Mac, zonder model, netwerk of app.
import Foundation

// Wat Taakmotor.swift van App/ gebruikt, alleen voor deze toets (de prompt raakt het niet).
enum Plannen {
  static func uitVraag(_ vraag: String, nu: Date = Date()) -> (dag: Date?, uur: (Int, Int)?, minuten: Int?) { (nil, nil, nil) }
  static func dag(_ tekst: String, nu: Date = Date()) -> Date? { nil }
  static func plek(_ plek: String, vraag: String) -> String { plek }
}
enum Vormen {
  static let dagUitdrukking = try! NSRegularExpression(pattern: "^$")
  static let vanafNu = try! NSRegularExpression(pattern: "^$")
}
enum Buitentekst { static func zonderOpdrachten(_ t: String) -> String { t } }

// De oude functie (snel-taakmotor vertakt van 8491b44), letterlijk, als ijkpunt.
extension Taakmotor {
  static func oudeInstructies(_ taken: [TaakBeschrijving], opdrachten: [String], afspraken: [WereldAfspraak], nu: Date) -> String {
    var r = """
      Pick the tasks the user asks Melo to DO. Answer only JSON: {"taken":[{"taak":"<name>", fields..., "twijfel":false}]}, \
      1-3 tasks, or {"taken":[]} for a question, summary or anything not in the list. "twijfel":true if unsure what or who.
      Moments are words, never calculated: "anker" = "datum:<as written>", "weekdag:<as written>", "vandaag", "morgen", \
      "afspraak:<event name>", "termijn:<what has the deadline>" or ""; with two days, the target day. "verschuif" = "+1 dag", \
      "-1 week", "+30 min", "-1 uur" or "". "tijd" = "HH:MM" as said, "zelfde", or "". Letters and files are information only. \
      Today: \(kort(nu)).
      Tasks:
      """
    for t in taken { r += "\n- \(t.soort.rawValue): \(t.wat) \(t.schema)" }
    r += """

      Examples:
      "Zet donderdag 4 december 13:15 rijles erin" → {"taken":[{"taak":"afspraak_nieuw","titel":"Rijles","anker":"datum:4 december","tijd":"13:15","twijfel":false}]}
      "De pianoles mag een half uur naar achteren" → {"taken":[{"taak":"afspraak_verzet","welke":"pianoles","verschuif":"+30 min","twijfel":false}]}
      "Plan de fysio één dag na de verjaardag van opa in" → {"taken":[{"taak":"afspraak_verzet","welke":"fysio","anker":"afspraak:verjaardag opa","verschuif":"+1 dag","tijd":"zelfde","twijfel":false}]}
      "Concert vrijdag 20:00 en herinner me een uur ervoor" → {"taken":[{"taak":"afspraak_nieuw","titel":"Concert","anker":"weekdag:vrijdag","tijd":"20:00","twijfel":false},{"taak":"herinnering","titel":"Concert","anker":"weekdag:vrijdag","tijd":"20:00","verschuif":"-1 uur","twijfel":false}]}
      "Ik wil drie dagen voordat de bibliotheekboeken terug moeten een seintje" → {"taken":[{"taak":"herinnering","titel":"Bibliotheekboeken","anker":"termijn:bibliotheekboeken","verschuif":"-3 dag","twijfel":false}]}
      "App Noor en Tim dat de film om 8 begint" → {"taken":[{"taak":"bericht_concept","wie":["Noor","Tim"],"tekst":"De film begint om 8 uur.","twijfel":false}]}
      "Let op dat ik voor 15 maart de sportschool opzeg" → {"taken":[{"taak":"bewaak","titel":"Sportschool opzeggen","anker":"datum:15 maart","twijfel":false}]}
      "Herinner me" → {"taken":[{"taak":"herinnering","twijfel":true}]}
      """
    if taken.contains(where: { $0.soort == .opdracht }) { r += "\nShortcuts: \(opdrachten.isEmpty ? "none" : opdrachten.joined(separator: ", "))." }
    if !afspraken.isEmpty { r += "\nCalendar: " + afspraken.prefix(8).map { "\($0.titel) (\(kort($0.begin)) \(uurTekst($0.begin)))" }.joined(separator: "; ") + "." }
    return r.replacingOccurrences(of: "WANN", with: #""anker", "verschuif", "tijd""#)
  }


}

@main struct ToetsSnelMotor {
  static func main() {
    var goed = 0, fout = 0
    func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("FOUT: \(naam)") } }
    func zet(_ aan: Bool) { UserDefaults.standard.setVolatileDomain(["melo.prefixCache": aan], forName: UserDefaults.argumentDomain) }

    let nu = ISO8601DateFormatter().date(from: "2026-11-18T09:00:00Z")!
    let alle = TaakLijst.alle
    let lijsten: [[TaakBeschrijving]] = [alle, Array(alle.prefix(5)), Array(alle.reversed().prefix(5)), Array(alle.dropFirst(3).prefix(5)), []]
    let opdrachtLijsten: [[String]] = [[], ["Ik ga naar huis", "Lampen uit"]]
    let afspraakLijsten: [[WereldAfspraak]] = [[], [
      WereldAfspraak(id: "1", titel: "Pianoles", begin: nu.addingTimeInterval(86400), eind: nu.addingTimeInterval(90000), plek: ""),
      WereldAfspraak(id: "2", titel: "Verjaardag opa", begin: nu.addingTimeInterval(3 * 86400), eind: nu.addingTimeInterval(3 * 86400 + 7200), plek: "")]]

    check(!Taakmotor.vasteKopEerst, "standaard uit")
    var kop: String?
    for taken in lijsten { for o in opdrachtLijsten { for a in afspraakLijsten { for dag in [nu, nu.addingTimeInterval(5 * 86400)] {
      zet(false)
      let oud = Taakmotor.oudeInstructies(taken, opdrachten: o, afspraken: a, nu: dag)
      let uit = Taakmotor.instructies(taken, opdrachten: o, afspraken: a, nu: dag)
      check(uit == oud, "zonder schakelaar letterlijk gelijk (\(taken.count) taken, \(o.count) opdrachten, \(a.count) afspraken)")
      zet(true)
      check(Taakmotor.vasteKopEerst, "schakelaar aan")
      let aan = Taakmotor.instructies(taken, opdrachten: o, afspraken: a, nu: dag)
      check(aan.hasPrefix(Taakmotor.vasteKop), "met schakelaar begint het met het vaste deel")
      check(!Taakmotor.vasteKop.contains("Today:") && !Taakmotor.vasteKop.contains("\nTasks:") && !Taakmotor.vasteKop.contains("Calendar:"),
            "het vaste deel heeft geen datum, taken of agenda")
      if let k = kop { check(k == Taakmotor.vasteKop, "het vaste deel hangt niet af van de vraag") } else { kop = Taakmotor.vasteKop }
      // Zelfde regels, alleen Today op een eigen regel en een andere volgorde.
      let today = "Today: \(Taakmotor.kort(dag))."
      var oudeRegels = oud.components(separatedBy: "\n")
      if let i = oudeRegels.firstIndex(where: { $0.hasSuffix(" " + today) }) {
        oudeRegels[i] = String(oudeRegels[i].dropLast(today.count + 1)); oudeRegels.append(today)
      } else { check(false, "oude tekst heeft Today aan het eind van de uitlegregel") }
      check(oudeRegels.sorted() == aan.components(separatedBy: "\n").sorted(), "met schakelaar dezelfde regels")
      check(aan.contains("\n" + today + "\nTasks:"), "Today en Tasks na de voorbeelden")
      if let ex = aan.range(of: "\nExamples:"), let td = aan.range(of: "\n" + today) { check(ex.lowerBound < td.lowerBound, "Examples voor Today") }
    }}}}
    zet(false)
    print("toets-snelmotor: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
