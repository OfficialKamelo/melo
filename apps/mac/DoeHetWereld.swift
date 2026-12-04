// Elke actie van de takenmotor eerst op de Doe het-kaart, ook op de Mac (15 nov 2026). Tot nu toe vroeg de Mac alleen bij
// verzetten om ja; een afspraak, herinnering, notitie, Mee bezig, een concept of een Opdracht gebeurde meteen. Op de iPhone
// vraagt elke schrijfactie het eerst (App/TaakWereld.swift, 12 nov: "elke actie eerst op de kaart"). Deze laag zit om
// elke wereld heen: lezen gaat gewoon door, schrijven pas na ja. Bij nee gebeurt er niets en krijgt de motor een fout
// (Nee), zodat hij "Niet gedaan" zegt in plaats van "Staat erin".
// Verzetten (17 nov): ook hier één kaart, met de afspraak, de oude tijd, de nieuwe tijd en de agenda. Vroeger vroeg de motor
// eerst een algemene ja (vraagJa) en maakte deze laag daarna een toestemming voor een andere, preciezere handeling.
// De poort (15 nov, Poort.swift): elke schrijfactie hier eerst tegen jouw regels (dan geen kaart, maar de zin van de poort),
// dan de kaart, en na jouw ja de harde controle Poort.mag vlak vóór de echte wereld. In een proef (.nep) gebeurt er niets
// in de echte wereld. Deze laag maakt de toestemming op jouw ja (Poort.naTik, toegestaan in toets-poort-plekken.sh); de echte
// wereld (TaakWereld) kijkt daarna zelf nog eens naar je regels en de proef.
// Toets: toets-doehet.sh (nep-wereld en nep-kaart in het geheugen, raakt Agenda, Herinneringen en Notities nooit aan).
import Foundation

/// De vraag aan jou: soort, waar ("Agenda", "Herinneringen", …) en wat er precies gebeurt. Ja = doen.
typealias DoeHetVraag = @Sendable (TaakGoedkeuring, String, String) async -> Bool

final class DoeHetWereld: Wereld, @unchecked Sendable {
  let binnen: any Wereld
  let vraag: DoeHetVraag
  init(_ binnen: any Wereld, vraag: @escaping DoeHetVraag) { self.binnen = binnen; self.vraag = vraag }

  struct Nee: LocalizedError, GeenOpnieuw { var errorDescription: String? { L("Niet gedaan: je zei nee.", "Not done: you said no.", "Nicht gemacht: Du hast Nein gesagt.") } }
  /// De poort zei nee (een regel, of geen tik): de zin van de poort, uit de code.
  struct Geweigerd: LocalizedError, GeenOpnieuw { let zin: String; var errorDescription: String? { zin } }

  /// Regels, de kaart, jouw ja en de poort. True = de echte wereld mag; false = een proef (doen alsof).
  private func mag(_ soort: TaakGoedkeuring, _ waar: String, _ wat: String, _ h: Handeling, uit: Uitgang.Verzoek? = nil) async throws -> Bool {
    if case .nee(let z) = Poort.vooraf(h) { throw Geweigerd(zin: z) }
    // De uitgang (28 nov): wat weggaat, vóór de kaart en nog eens vlak voor het doen.
    if let uit, case .nee(let z) = Uitgang.mag(uit) { throw Geweigerd(zin: z) }
    guard await vraag(soort, waar, wat) else { throw Nee() }
    switch Poort.mag(h, Poort.naTik(h)) {
    case .nee(let z): throw Geweigerd(zin: z)
    case .nep: slot.withLock { _proef = true }; return false
    case .ja: return true
    }
  }
  /// De afspraak staat niet meer zoals op de kaart: niets doen.
  struct Veranderd: LocalizedError { var errorDescription: String? { L("De afspraak is veranderd sinds de kaart. Ik heb niets verzet. Vraag het opnieuw, dan krijg je een nieuwe kaart.", "The event changed after the card. I moved nothing. Ask again for a new card.", "Der Termin hat sich seit der Karte geändert. Ich habe nichts verschoben.") } }

  /// De vingerafdruk van verzetten: deze afspraak, deze oude tijd, deze nieuwe tijd, deze agenda en deze titel.
  static func verzetHandeling(_ a: WereldAfspraak, naar begin: Date) -> Handeling {
    Handeling(soort: .wijzigen, dienst: "agenda", doelen: [a.id + "@\(Int(a.begin.timeIntervalSince1970))"],
              wanneer: [DateInterval(start: begin, duration: max(0, a.eind.timeIntervalSince(a.begin)))], actie: "verzet",
              account: a.agenda, inhoud: Poort.afdruk(a.titel))
  }
  /// De tekst op de kaart: alles wat de afdruk vastlegt, in woorden.
  static func verzetZin(_ a: WereldAfspraak, naar begin: Date) -> String {
    "\(a.titel): van \(Taakmotor.kort(a.begin)) om \(Taakmotor.uurTekst(a.begin)) naar \(Taakmotor.kort(begin)) om \(Taakmotor.uurTekst(begin))"
  }
  /// E1: de laatste schrijfactie was een proef (niets echt geschreven); teruglezen zou dan altijd "niet gelukt" zeggen.
  private var _proef = false
  func klopt(_ n: Nagaan) async -> Bool {
    if slot.withLock({ () -> Bool in defer { _proef = false }; return _proef }) { return true }
    return await binnen.klopt(n)
  }
  private let slot = NSLock()

  var nu: Date { binnen.nu }
  func afspraken(van: Date, tot: Date) async -> [WereldAfspraak] { await binnen.afspraken(van: van, tot: tot) }
  func herinneringen() async -> [WereldHerinnering] { await binnen.herinneringen() }
  func contacten() async -> [WereldContact] { await binnen.contacten() }
  func opdrachten() async -> [String] { await binnen.opdrachten() }
  func meeBezig() async -> [BezigTaak] { await binnen.meeBezig() }
  func zoekWeb(_ zoek: String) async -> [WereldBron] { await binnen.zoekWeb(zoek) }
  func zoekBestanden(_ zoek: String) async -> [WereldBron] { await binnen.zoekBestanden(zoek) }
  func lijsten() async -> EigenNamen { await binnen.lijsten() }
  func agendas() async -> EigenNamen { await binnen.agendas() }
  func mappen() async -> EigenNamen { await binnen.mappen() }

  func zetAfspraak(titel: String, begin: Date, minuten: Int, plek: String) async throws {
    try await zetAfspraak(titel: titel, begin: begin, minuten: minuten, plek: plek, agenda: nil)
  }
  func zetAfspraak(titel: String, begin: Date, minuten: Int, plek: String, agenda: String?) async throws {
    let h = Handeling(soort: .plannen, dienst: "agenda", wanneer: [DateInterval(start: begin, duration: Double(max(5, minuten)) * 60)])
    guard try await mag(.wijzig, "Agenda", "\(titel) in je agenda\(agenda.map { " \($0)" } ?? ""): \(Taakmotor.kort(begin)) om \(Taakmotor.uurTekst(begin))", h) else { return }
    try await binnen.zetAfspraak(titel: titel, begin: begin, minuten: minuten, plek: plek, agenda: agenda)
  }
  /// Eén kaart voor precies deze afspraak; nee = false (de motor zegt dan "laten staan").
  func verzetAfspraak(_ a: WereldAfspraak, naar begin: Date) async throws -> Bool {
    let waar = a.agendaNaam.isEmpty ? "Agenda" : "Agenda · \(a.agendaNaam)"
    do { guard try await mag(.wijzig, waar, Self.verzetZin(a, naar: begin), Self.verzetHandeling(a, naar: begin)) else { return true } }
    catch is Nee { return false }
    return try await binnen.verzetAfspraak(a, naar: begin)
  }
  func zetHerinnering(titel: String, dag: TaakDag?, tijd: (Int, Int)?) async throws {
    try await zetHerinnering(titel: titel, dag: dag, tijd: tijd, lijst: nil)
  }
  func zetHerinnering(titel: String, dag: TaakDag?, tijd: (Int, Int)?, lijst: String?) async throws {
    let wanneer = (dag.map { " op \(Taakmotor.kort($0.datum()))" } ?? "") + (tijd.map { String(format: " om %02d:%02d", $0.0, $0.1) } ?? "")
    guard try await mag(.wijzig, lijst ?? "Herinneringen", "Herinnering \(titel)\(wanneer)", Handeling(soort: .plannen, dienst: "herinneringen")) else { return }
    try await binnen.zetHerinnering(titel: titel, dag: dag, tijd: tijd, lijst: lijst)
  }
  func mailConcept(aan: String, onderwerp: String, tekst: String) async throws {
    guard try await mag(.verstuur, "Mail", "Concept aan \(aan): \(tekst.prefix(120))", Handeling(soort: .versturen, dienst: "mail", aan: [aan]),
                         uit: Uitgang.Verzoek(kanaal: .mail, aan: [aan], tekst: onderwerp + "\n" + tekst, dienst: "mail")) else { return }
    try await binnen.mailConcept(aan: aan, onderwerp: onderwerp, tekst: tekst)
  }
  func berichtConcept(aan: String, tekst: String) async throws {
    guard try await mag(.verstuur, "Bericht", "Bericht aan \(aan): \(tekst.prefix(120))", Handeling(soort: .versturen, dienst: "whatsapp", aan: [aan]),
                         uit: Uitgang.Verzoek(kanaal: .bericht, aan: [aan], tekst: tekst, dienst: "whatsapp")) else { return }
    try await binnen.berichtConcept(aan: aan, tekst: tekst)
  }
  func notitie(titel: String, tekst: String, bron: String?) async throws { try await notitie(titel: titel, tekst: tekst, bron: bron, map: nil) }
  func notitie(titel: String, tekst: String, bron: String?, map: String?) async throws {
    guard try await mag(.wijzig, map.map { "Je Melo-map › \($0)" } ?? "Je Melo-map", "Notitie \(titel)", Handeling(soort: .wijzigen, dienst: "melomap")) else { return }
    try await binnen.notitie(titel: titel, tekst: tekst, bron: bron, map: map)
  }
  func bewaar(_ t: BezigTaak) async throws {
    guard await vraag(.wijzig, "Mee bezig", "\(t.titel)\(t.termijn.map { ", uiterlijk \(Taakmotor.kort($0.datum()))" } ?? "")\(t.bedrag.map { ", \($0)" } ?? "")") else { throw Nee() }
    try await binnen.bewaar(t)
  }
  func startOpdracht(_ naam: String) async throws {
    guard try await mag(.wijzig, "Opdrachten", "Opdracht \(naam) starten", Handeling(soort: .wijzigen, dienst: "opdrachten", doelen: [naam])) else { return }
    try await binnen.startOpdracht(naam)
  }
}
