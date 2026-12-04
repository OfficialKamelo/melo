// Toets voor DoeHetWereld (15 nov 2026): op de Mac vraagt de takenmotor bij elke schrijfactie eerst "Doe het", zoals op de
// iPhone. Per soort (afspraak, herinnering, lijstpunt, notitie, Mee bezig, Opdracht, mailconcept, bericht): bij nee gebeurt
// er niets en komt er een fout, bij ja precies één keer. Verzetten (17 nov): ook één kaart, met afspraak, oude tijd, nieuwe tijd en agenda.
// Alles in het geheugen: een nep-wereld die alleen opschrijft en een nep-kaart. Raakt Agenda, Herinneringen, Notities,
// Contacten, Mail en Opdrachten nooit aan. Draaien: sh toets-doehet.sh.
import Foundation

final class SchrijfNep: Wereld, @unchecked Sendable {
  private let slot = NSLock()
  private var _log: [String] = []
  var log: [String] { slot.lock(); defer { slot.unlock() }; return _log }
  private func leg(_ s: String) { slot.lock(); _log.append(s); slot.unlock() }
  var nu: Date { Date(timeIntervalSince1970: 1_794_745_200) }
  func afspraken(van: Date, tot: Date) async -> [WereldAfspraak] { [WereldAfspraak(id: "a1", titel: "Tandarts", begin: nu, eind: nu.addingTimeInterval(1800), plek: "")] }
  func herinneringen() async -> [WereldHerinnering] { [] }
  func contacten() async -> [WereldContact] { [WereldContact(id: "c1", naam: "Sanne", mail: "sanne@voorbeeld.nl", tel: "0612345678")] }
  func opdrachten() async -> [String] { ["Thuis"] }
  func meeBezig() async -> [BezigTaak] { [] }
  func zoekWeb(_ zoek: String) async -> [WereldBron] { [] }
  func zoekBestanden(_ zoek: String) async -> [WereldBron] { [] }
  func zetAfspraak(titel: String, begin: Date, minuten: Int, plek: String) async throws { leg("afspraak \(titel)") }
  func verzetAfspraak(_ a: WereldAfspraak, naar begin: Date) async throws -> Bool { leg("verzet \(a.id)"); return true }
  func zetHerinnering(titel: String, dag: TaakDag?, tijd: (Int, Int)?) async throws { leg("herinnering \(titel)") }
  func mailConcept(aan: String, onderwerp: String, tekst: String) async throws { leg("mail \(aan)") }
  func berichtConcept(aan: String, tekst: String) async throws { leg("bericht \(aan)") }
  func notitie(titel: String, tekst: String, bron: String?) async throws { leg("notitie \(titel)") }
  func bewaar(_ t: BezigTaak) async throws { leg("meebezig \(t.titel)") }
  func startOpdracht(_ naam: String) async throws { leg("opdracht \(naam)") }
}

final class Kaart: @unchecked Sendable {
  private let slot = NSLock()
  var antwoord: Bool
  private var _gevraagd: [String] = []
  var gevraagd: [String] { slot.lock(); defer { slot.unlock() }; return _gevraagd }
  init(_ a: Bool) { antwoord = a }
  func vraag(_ s: TaakGoedkeuring, _ waar: String, _ wat: String) -> Bool { slot.lock(); _gevraagd.append("\(waar): \(wat)"); slot.unlock(); return antwoord }
}

@main struct ToetsDoeHet {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }

  static func main() async {
    // De poort (Poort.swift, DoeHetWereld): geen proef in deze toets (de nep-wereld schrijft alleen in het geheugen),
    // eigen lege regels.
    Poort.inProef = false
    let toetsRegels = JouwRegels(bestand: nil)
    Poort.regels = { toetsRegels }
    let morgen = TaakDag(jaar: 2026, maand: 11, dag: 16)
    let acties: [(String, (DoeHetWereld) async throws -> Void)] = [
      ("afspraak", { try await $0.zetAfspraak(titel: "Tandarts", begin: Date(), minuten: 30, plek: "") }),
      ("herinnering", { try await $0.zetHerinnering(titel: "Tandarts bellen", dag: morgen, tijd: (9, 0)) }),
      ("lijstpunt", { try await $0.zetHerinnering(titel: "Melk", dag: nil, tijd: nil) }),
      ("notitie", { try await $0.notitie(titel: "Boodschappen", tekst: "melk, brood", bron: nil) }),
      ("meebezig", { try await $0.bewaar(BezigTaak(soort: .betaal, titel: "Belastingbrief betalen", termijn: morgen)) }),
      ("opdracht", { try await $0.startOpdracht("Thuis") }),
      ("mail", { try await $0.mailConcept(aan: "sanne@voorbeeld.nl", onderwerp: "Etentje", tekst: "Zaterdag?") }),
      ("bericht", { try await $0.berichtConcept(aan: "Sanne", tekst: "Ik ben er om 8") }),
    ]
    for (naam, doe) in acties {
      // Nee: niets geschreven, een fout, precies één vraag.
      let nep = SchrijfNep(), nee = Kaart(false)
      let w = DoeHetWereld(nep) { s, waar, wat in nee.vraag(s, waar, wat) }
      var gooide = false
      do { try await doe(w) } catch is DoeHetWereld.Nee { gooide = true } catch { }
      check(nep.log.isEmpty, "\(naam): bij nee niets geschreven", "\(nep.log)")
      check(gooide, "\(naam): bij nee een fout (motor zegt dan niet 'Staat erin')")
      check(nee.gevraagd.count == 1, "\(naam): één vraag", "\(nee.gevraagd)")
      check(nee.gevraagd.first.map { !$0.hasSuffix(": ") } ?? false, "\(naam): de kaart zegt wat er gebeurt", "\(nee.gevraagd)")
      // Ja: precies één keer geschreven.
      let nep2 = SchrijfNep(), ja = Kaart(true)
      let w2 = DoeHetWereld(nep2) { s, waar, wat in ja.vraag(s, waar, wat) }
      do { try await doe(w2) } catch { check(false, "\(naam): bij ja geen fout", "\(error)") }
      check(nep2.log.count == 1, "\(naam): bij ja één keer geschreven", "\(nep2.log)")
      check(ja.gevraagd.count == 1, "\(naam): bij ja één vraag", "\(ja.gevraagd)")
    }
    // Verzetten (17 nov): één kaart met de afspraak, de oude tijd, de nieuwe tijd en de agenda; ja = één keer uitgevoerd.
    let tand = WereldAfspraak(id: "a1", titel: "Tandarts", begin: Date(timeIntervalSince1970: 1_794_745_200), eind: Date(timeIntervalSince1970: 1_794_747_000), plek: "", agenda: "agenda-werk", agendaNaam: "Werk")
    let morgen10 = Date(timeIntervalSince1970: 1_794_745_200 + 86_400)
    let nep = SchrijfNep(), k = Kaart(true)
    let w = DoeHetWereld(nep) { s, waar, wat in k.vraag(s, waar, wat) }
    let ja = (try? await w.verzetAfspraak(tand, naar: morgen10)) ?? false
    check(ja && k.gevraagd.count == 1, "verzet: één kaart", "\(k.gevraagd)")
    let kaart = k.gevraagd.first ?? ""
    check(kaart.contains("Werk") && kaart.contains("Tandarts") && kaart.contains(Taakmotor.uurTekst(tand.begin)) && kaart.contains(Taakmotor.uurTekst(morgen10)) && kaart.contains(Taakmotor.kort(morgen10)),
          "verzet: kaart noemt afspraak, agenda, oude en nieuwe tijd", kaart)
    check(nep.log == ["verzet a1"], "verzet: uitgevoerd na ja", "\(nep.log)")
    let nepN = SchrijfNep(), kN = Kaart(false)
    let wN = DoeHetWereld(nepN) { s, waar, wat in kN.vraag(s, waar, wat) }
    let jaN = (try? await wN.verzetAfspraak(tand, naar: morgen10)) ?? true
    check(!jaN && nepN.log.isEmpty, "verzet: Annuleer = niets", "\(nepN.log)")
    // De afdruk van verzetten: een andere nieuwe tijd, agenda of titel is een andere handeling (een tik geldt daar niet voor).
    let h1 = DoeHetWereld.verzetHandeling(tand, naar: morgen10)
    var anders = tand; anders.agenda = "agenda-thuis"
    check(h1 != DoeHetWereld.verzetHandeling(anders, naar: morgen10) && h1 != DoeHetWereld.verzetHandeling(tand, naar: morgen10.addingTimeInterval(1800)),
          "verzet: andere agenda of tijd = andere afdruk", "")
    let tikV = Poort.toetsTik(h1)
    check(Poort.mag(DoeHetWereld.verzetHandeling(tand, naar: morgen10.addingTimeInterval(3600)), tikV).isNee, "verzet: tik voor 10:00 geldt niet voor 11:00", "")
    // De poort: een regel gaat voor de kaart (geen vraag, niets geschreven, de zin van de poort), en in een proef niets.
    toetsRegels.voegToe(.nooitNaar("Sanne"), zin: "Mail nooit naar Sanne")
    let nepR = SchrijfNep(), kR = Kaart(true)
    let wR = DoeHetWereld(nepR) { s, waar, wat in kR.vraag(s, waar, wat) }
    var zinR = ""
    do { try await wR.mailConcept(aan: "sanne@voorbeeld.nl", onderwerp: "x", tekst: "y") } catch let g as DoeHetWereld.Geweigerd { zinR = g.zin } catch {}
    check(nepR.log.isEmpty && kR.gevraagd.isEmpty && zinR.contains("Nooit mailen naar Sanne"), "poort: regel gaat voor de kaart", "\(nepR.log) \(kR.gevraagd) \(zinR)")
    toetsRegels.voegToe(.nietNa(22 * 60), zin: "Plan niets na 22:00")
    let laat = Calendar.current.date(bySettingHour: 22, minute: 30, second: 0, of: Date())!
    do { try await wR.zetAfspraak(titel: "Laat", begin: laat, minuten: 30, plek: "") } catch {}
    check(nepR.log.isEmpty && kR.gevraagd.isEmpty, "poort: afspraak na 22:00 niet, geen kaart", "\(nepR.log)")
    do { _ = try await wR.verzetAfspraak(tand, naar: laat) } catch {}
    check(nepR.log.isEmpty, "poort: verzetten na 22:00 niet, ook na ja", "\(nepR.log)")
    for r in toetsRegels.actief { toetsRegels.trekIn(r.id, zin: "x") }
    Poort.inProef = true
    let nepP = SchrijfNep(), kP = Kaart(true)
    let wP = DoeHetWereld(nepP) { s, waar, wat in kP.vraag(s, waar, wat) }
    do { try await wP.zetHerinnering(titel: "Melk", dag: nil, tijd: nil) } catch {}
    check(nepP.log.isEmpty && kP.gevraagd.count == 1, "poort: proef vraagt wel, schrijft niets", "\(nepP.log)")
    Poort.inProef = false
    // Lezen gaat gewoon door, zonder vraag.
    let k2 = Kaart(false)
    let w3 = DoeHetWereld(SchrijfNep()) { s, waar, wat in k2.vraag(s, waar, wat) }
    let a = await w3.afspraken(van: .distantPast, tot: .distantFuture), c = await w3.contacten()
    check(a.count == 1 && c.count == 1 && k2.gevraagd.isEmpty, "lezen zonder kaart")
    // Het gesprek gebruikt de laag echt (Melo.swift), niet de kale wereld.
    let bron = (try? String(contentsOfFile: "Melo.swift", encoding: .utf8)) ?? ""
    check(bron.contains("wereld: echt.metDoeHet()"), "Melo.swift: de takenmotor krijgt de wereld met Doe het")
    check(!bron.contains("Taakmotor(wereld: TaakWereld()"), "Melo.swift: nergens de kale TaakWereld voor de motor")
    // Notitietitel zonder de opdracht (Gemma-run basis-toets 15 nov)
    for (m, w) in [("Maak een notitie: boodschappen melk en brood", "Boodschappen melk en brood"), ("Notitie: fiets ophalen", "Fiets ophalen"),
                   ("Boodschappen", "Boodschappen"), ("Make a note: call the bank", "Call the bank"), ("Notitie over de huur", "Notitie over de huur")] {
      check(TaakRegels.titel(m, vraag: m) == w, "titel: \(m)", TaakRegels.titel(m, vraag: m))
    }
    check(TaakRegels.titel(nil, vraag: "Maak een notitie: melk") == "Melk", "titel zonder model", TaakRegels.titel(nil, vraag: "Maak een notitie: melk"))
    // Toetsen tonen nooit een venster (ZonderVenster in Goedkeuring.swift): zonder kaart in beeld geeft Doe het Annuleer,
    // zonder NSAlert op het scherm.
    check(ZonderVenster.aan, "zonder venster: aan in een los toetsprogramma")
    let antwoord = await Goedkeuring.gedeeld.vraag(.init(soort: .wijzig, waar: "Toets", wat: "niets"))
    check(!antwoord, "zonder venster: Doe het zonder kaart = Annuleer, geen melding")
    print("toets-doehet: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
