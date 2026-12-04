// Agenda van begin tot eind (17 nov 2026: "laat de agent eerst aantonen dat hij offline de juiste afspraak kan vinden,
// maken en verplaatsen"). De drie zinnen door de echte takenmotor (Taakmotor.swift) in een nep-agenda die onthoudt wat hij
// schrijft. Het model is los: dezelfde toets met twee nagebootste modellen (zoals Gemma met afgedwongen JSON en zoals Apple met
// @Generable), en de Swift-controle beslist. Raakt je echte agenda nooit. Draaien: sh toets-agenda-eind.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") } }

/// Een agenda in het geheugen: wat de motor schrijft, staat er daarna echt in (zoals EventKit na save).
final class NepAgenda: Wereld, @unchecked Sendable {
  let nu: Date
  var agenda: [WereldAfspraak] = []
  var schrijf: [String] = []
  var toegang = true
  var kaartJa = true
  init(nu: Date) { self.nu = nu }
  func afspraken(van: Date, tot: Date) async -> [WereldAfspraak] { toegang ? agenda.filter { $0.begin < tot && $0.eind > van } : [] }
  func herinneringen() async -> [WereldHerinnering] { [] }
  func contacten() async -> [WereldContact] { [] }
  func opdrachten() async -> [String] { [] }
  func meeBezig() async -> [BezigTaak] { [] }
  func zoekWeb(_ zoek: String) async -> [WereldBron] { [] }
  func zoekBestanden(_ zoek: String) async -> [WereldBron] { [] }
  struct GeenToegang: LocalizedError { var errorDescription: String? { "Ik mag niet in je agenda. Er is niets veranderd." } }
  func zetAfspraak(titel: String, begin: Date, minuten: Int, plek: String) async throws {
    guard toegang else { throw GeenToegang() }
    agenda.append(WereldAfspraak(id: "e\(agenda.count + 1)", titel: titel, begin: begin, eind: begin.addingTimeInterval(Double(minuten) * 60), plek: plek, agenda: "werk", agendaNaam: "Werk"))
    schrijf.append("nieuw \(titel) \(begin)")
  }
  func verzetAfspraak(_ a: WereldAfspraak, naar begin: Date) async throws -> Bool {
    guard kaartJa else { return false }
    guard let i = agenda.firstIndex(where: { $0.id == a.id && $0.begin == a.begin }) else { throw GeenToegang() }
    let duur = agenda[i].eind.timeIntervalSince(agenda[i].begin)
    agenda[i].begin = begin; agenda[i].eind = begin.addingTimeInterval(duur)
    schrijf.append("verzet \(a.id) \(begin)")
    return true
  }
  func zetHerinnering(titel: String, dag: TaakDag?, tijd: (Int, Int)?) async throws { schrijf.append("herinnering \(titel)") }
  func mailConcept(aan: String, onderwerp: String, tekst: String) async throws { schrijf.append("mail") }
  func berichtConcept(aan: String, tekst: String) async throws { schrijf.append("bericht") }
  func notitie(titel: String, tekst: String, bron: String?) async throws { schrijf.append("notitie") }
  func bewaar(_ t: BezigTaak) async throws { schrijf.append("meebezig") }
  func startOpdracht(_ naam: String) async throws { schrijf.append("opdracht") }
}

/// Wat een model voor deze zinnen voorstelt: als JSON volgens het schema. "gemma" en "apple" geven dezelfde getypte actie
/// (zo hoort het); "slordig" geeft eerst kapotte JSON en een verzonnen tijd, om de controle te toetsen.
func nepModel(_ soort: String) -> TaakModel {
  { _, bericht in
    let v = bericht.lowercased()
    if v.contains("verplaats die afspraak") { return #"{"taken":[{"taak":"afspraak_verzet","welke":"die afspraak","twijfel":false}]}"# }
    if v.contains("tandarts") {
      if soort == "slordig" { return #"{"taken":[{"taak":"afspraak_nieuw","titel":"Tandarts","tijd":"10:00""# }
      return #"{"taken":[{"taak":"afspraak_nieuw","titel":"Tandarts","anker":"weekdag:morgen","tijd":"09:00","twijfel":false}]}"#
    }
    return #"{"taken":[]}"#
  }
}

@main struct ToetsAgendaEind {
  static func main() async {
    var k = Calendar.current; k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    let nu = k.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 20))!
    let morgen9 = k.date(from: DateComponents(year: 2026, month: 11, day: 18, hour: 9))!
    let morgen10 = morgen9.addingTimeInterval(3600)

    // Het schema van de afgedwongen JSON is geldige JSON en kent alleen de toegestane taken.
    let schema = Taakmotor.schema([.afspraak_nieuw, .afspraak_verzet])
    let so = (try? JSONSerialization.jsonObject(with: Data(schema.utf8))) as? [String: Any]
    check(so != nil && schema.contains("\"afspraak_verzet\"") && !schema.contains("\"mail_concept\""), "schema: geldig en alleen toegestane taken")
    check(Taakmotor.maxTaken <= 5, "hooguit 5 taken per beurt naar het model")

    for model in ["gemma", "apple"] {
      AgendaGeheugen.wis()
      let w = NepAgenda(nu: nu)
      w.agenda = [WereldAfspraak(id: "x1", titel: "Overleg", begin: morgen9.addingTimeInterval(4 * 3600), eind: morgen9.addingTimeInterval(5 * 3600), plek: "", agenda: "werk", agendaNaam: "Werk")]
      let m = Taakmotor(wereld: w, model: nepModel(model))

      // 1. Lezen: geen actie, geen schrijven (de app leest de dag zelf, Koppelingen.leesDag, zonder model).
      let lees = await m.doe("Wat staat er morgen in mijn agenda?")
      check(Koppelingen.leesDag("Wat staat er morgen in mijn agenda?") && lees.gedaan.isEmpty && w.schrijf.isEmpty, "\(model): lezen schrijft niets en gaat naar de dagroute", "\(lees)")

      // 2. Maken: morgen 09:00, daarna staat hij echt in de agenda.
      let maak = await m.doe("Zet morgen om 9 uur tandarts in mijn agenda")
      check(w.agenda.contains { $0.titel.lowercased() == "tandarts" && $0.begin == morgen9 } && w.schrijf.count == 1, "\(model): tandarts morgen 09:00 in de agenda", "\(maak) \(w.schrijf)")
      check(maak.gedaan.first?.contains("09:00") == true, "\(model): zin noemt de tijd", "\(maak.gedaan)")

      // Opnieuw proberen: geen tweede afspraak.
      let nog = await m.doe("Zet morgen om 9 uur tandarts in mijn agenda")
      check(w.agenda.filter { $0.titel.lowercased() == "tandarts" }.count == 1 && nog.gedaan.first?.contains("staat al") == true, "\(model): opnieuw = geen dubbele afspraak", "\(nog)")

      // 3. "Verplaats die afspraak een uur": de tandarts (niet het overleg), naar 10:00.
      let verzet = await m.doe("Verplaats die afspraak een uur")
      let tand = w.agenda.first { $0.titel.lowercased() == "tandarts" }
      check(tand?.begin == morgen10 && w.agenda.first { $0.id == "x1" }?.begin == morgen9.addingTimeInterval(4 * 3600), "\(model): die afspraak een uur later (10:00), overleg blijft", "\(verzet) \(w.schrijf)")
      check(verzet.gedaan.first?.contains("10:00") == true, "\(model): zin noemt de nieuwe tijd", "\(verzet.gedaan)")
    }

    // Twee kandidaten zonder "die": een vraag, geen gok.
    AgendaGeheugen.wis()
    let w2 = NepAgenda(nu: nu)
    w2.agenda = [WereldAfspraak(id: "a", titel: "Tandarts", begin: morgen9, eind: morgen10, plek: ""),
                 WereldAfspraak(id: "b", titel: "Tandarts controle", begin: morgen9.addingTimeInterval(86400 * 2), eind: morgen10.addingTimeInterval(86400 * 2), plek: "")]
    let m2 = Taakmotor(wereld: w2, model: { _, _ in #"{"taken":[{"taak":"afspraak_verzet","welke":"tandarts","verschuif":"+60 min","twijfel":false}]}"# })
    let twee = await m2.doe("Verplaats de tandarts een uur later")
    check(w2.schrijf.isEmpty && (twee.vraagTerug ?? "").contains("Welke"), "twee tandartsen: Melo vraagt welke", "\(twee)")

    // Annuleer op de kaart: niets verzet.
    AgendaGeheugen.wis()
    let w3 = NepAgenda(nu: nu); w3.kaartJa = false
    w3.agenda = [WereldAfspraak(id: "a", titel: "Tandarts", begin: morgen9, eind: morgen10, plek: "")]
    let m3 = Taakmotor(wereld: w3, model: { _, _ in #"{"taken":[{"taak":"afspraak_verzet","welke":"tandarts","verschuif":"+60 min","twijfel":false}]}"# })
    let nee = await m3.doe("Verplaats de tandarts een uur later")
    check(w3.schrijf.isEmpty && w3.agenda[0].begin == morgen9 && (nee.antwoord ?? "").contains("laten staan"), "annuleer: niets verzet", "\(nee)")

    // Geen toegang: een nette zin, niets "gedaan".
    AgendaGeheugen.wis()
    let w4 = NepAgenda(nu: nu); w4.toegang = false
    let m4 = Taakmotor(wereld: w4, model: nepModel("gemma"))
    let geen = await m4.doe("Zet morgen om 9 uur tandarts in mijn agenda")
    check(geen.gedaan.isEmpty && (geen.antwoord ?? "").contains("niet in je agenda"), "geen toegang: nette zin, niets gedaan", "\(geen)")

    // Slordig model (kapotte JSON): geen verzonnen afspraak; de motor vraagt of valt terug.
    AgendaGeheugen.wis()
    let w5 = NepAgenda(nu: nu)
    let m5 = Taakmotor(wereld: w5, model: nepModel("slordig"))
    let s = await m5.doe("Zet morgen om 9 uur tandarts in mijn agenda")
    check(!w5.agenda.contains { $0.begin == morgen9.addingTimeInterval(3600) }, "kapotte JSON met 10:00: nooit 10:00 in de agenda", "\(s) \(w5.schrijf)")

    // Tijd uit de zin wint van het model: Swift rekent datum en tijd.
    check(TaakRegels.nieuweTijd("Verplaats die afspraak een uur", oud: morgen9, nu: nu) == morgen10, "een uur zonder richting = later")
    check(TaakRegels.nieuweTijd("Verplaats die afspraak naar 9 uur", oud: morgen10, nu: nu) != morgen10.addingTimeInterval(9 * 3600), "naar 9 uur is geen +9 uur")
    check(TaakRegels.verwijstNaarVorige("Verplaats die afspraak een uur") && !TaakRegels.verwijstNaarVorige("Verplaats de tandarts"), "die afspraak herkend")

    print("toets-agenda-eind: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
