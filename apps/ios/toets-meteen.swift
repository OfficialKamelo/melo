// Toetst "meteen" (11 nov 2026, Meteen in App/Plannen.swift): buiten de app geen kaart, in de app wel; met een brief of foto
// erbij ook buiten de app de kaart; een week vakantie of een hele dag botst niet; Terugdraaien en "terug". Zonder model,
// schrijft niets in een agenda. Draaien: sh toets-meteen.sh. Zoals toets-meteen in melo-mac.
import Foundation
import EventKit

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func zie(_ naam: String, _ ok: Bool, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  static let k = Calendar.current
  static func uur(_ dag: Int, _ u: Int, _ m: Int = 0) -> Date { k.date(from: DateComponents(year: 2026, month: 11, day: dag, hour: u, minute: m))! }
  static func punt(_ titel: String = "Tandarts", herinnering: Bool = false) -> PlanPunt {
    PlanPunt(herinnering: herinnering, titel: titel, begin: uur(12, 10), minuten: 60, plek: "")
  }

  @MainActor static func main() async {
    // 1. In de app: de kaart wacht op "Zet erin".
    let p = Planner()
    p.nieuweVraag("zet morgen om 10:00 tandarts in mijn agenda")
    var antwoord: [PlanPunt]?? = .none
    let t1 = Task { @MainActor in antwoord = .some(await p.vraag([punt()])) }
    try? await Task.sleep(for: .milliseconds(200))
    zie("in de app: kaart staat", p.voorstel?.count == 1)
    zie("in de app: wacht op jou", antwoord == nil)
    p.antwoord(nil); await t1.value
    zie("in de app: Niet doen geeft nil", antwoord == .some(nil))
    zie("in de app: telt als kaart", p.alKaart)

    // 2. Buiten de app: geen kaart, meteen goedgekeurd.
    let q = Planner(); q.meteen = true
    q.nieuweVraag("zet morgen om 10:00 tandarts in mijn agenda")
    zie("buiten de app: doet meteen", q.doetMeteen)
    let uit = await q.vraag([punt(), punt("Gymtas", herinnering: true)])
    zie("buiten de app: geeft alles meteen terug", uit?.map(\.titel) == ["Tandarts", "Gymtas"], String(describing: uit?.map(\.titel)))
    zie("buiten de app: geen kaart", q.voorstel == nil && !q.alKaart)
    zie("buiten de app: herinnering botst nooit", q.botsingen.isEmpty)

    // 3. Met een brief of foto erbij: ook buiten de app de kaart (die datum komt niet van jou).
    let r = Planner(); r.meteen = true
    r.nieuweVraag("zet dit in mijn agenda", bron: "Uw afspraak bij de tandarts is op 12 november om 10:00.")
    zie("brief: niet meteen", !r.doetMeteen)
    let t2 = Task { @MainActor in _ = await r.vraag([punt()]) }
    try? await Task.sleep(for: .milliseconds(200))
    zie("brief: kaart staat", r.voorstel?.count == 1)
    r.antwoord(nil); await t2.value
    // Afzeggen of verzetten van wat er al staat: ook buiten de app de kaart (verwijderen vraagt ja, 11 nov).
    let z = Planner(); z.meteen = true
    z.nieuweVraag("zeg de tandarts morgen af")
    var af = punt(); af.bestaand = .afzeggen(id: "x")
    let t3 = Task { @MainActor in _ = await z.vraag([af]) }
    try? await Task.sleep(for: .milliseconds(200))
    zie("afzeggen: kaart staat ook buiten de app", z.voorstel?.count == 1)
    z.antwoord(nil); await t3.value
    var verzet = punt(); verzet.bestaand = .verzet(id: "x", was: uur(12, 9))
    let t4 = Task { @MainActor in _ = await z.vraag([verzet]) }
    try? await Task.sleep(for: .milliseconds(200))
    zie("verzetten: kaart staat ook buiten de app", z.voorstel?.count == 1)
    z.antwoord(nil); await t4.value
    let o = Planner(); o.meteen = true
    o.nieuweVraag("zet dit erin", origineel: "Factuur, te betalen voor 20 november")
    zie("pdf of foto: niet meteen", !o.doetMeteen)

    // 4. Botsingen: hele dag, vrij en een blok van 6 uur of langer tellen niet (11 nov: vakantie van een week en dan
    //    nog een deadline erbij; iPhone sinds 5 nov: stage van een dag).
    let padel = BezetBlok(titel: "Padel", begin: uur(12, 9, 30), eind: uur(12, 10, 30))
    let vakantie = BezetBlok(titel: "Vakantie", begin: uur(9, 8), eind: uur(16, 20))
    let werkdag = BezetBlok(titel: "Stage", begin: uur(12, 9), eind: uur(12, 17))
    zie("botsing: padel botst", Vormen.botsing(uur(12, 10), minuten: 60, met: [padel]) == padel)
    zie("botsing: week vakantie botst niet", Vormen.botsing(uur(12, 10), minuten: 60, met: [vakantie]) == nil)
    zie("botsing: werkdag van 8 uur botst niet", Vormen.botsing(uur(12, 10), minuten: 60, met: [werkdag]) == nil)
    zie("botsing: vakantie + padel geeft padel", Vormen.botsing(uur(12, 10), minuten: 60, met: [vakantie, padel]) == padel)
    zie("botsing: aansluiten botst niet", Vormen.botsing(uur(12, 10, 30), minuten: 60, met: [padel]) == nil)
    let zin = Vormen.botsingTekst(padel)
    zie("botsing: de zin noemt wat er al staat", zin.contains("Padel") && zin.contains("09:30") && zin.contains("10:30"), zin)

    // 5. Opname: dubbel telt één keer, een opname binnen een opname komt ook buiten terecht.
    let (_, buiten) = await Meteen.neemOp {
      Meteen.opname?.afspraak("a1")
      Meteen.opname?.afspraak("a1")
      let (_, binnen) = await Meteen.neemOp { Meteen.opname?.afspraak("a2") }
      zie("opname: binnen ziet alleen binnen", binnen.afspraken == ["a2"], "\(binnen.afspraken)")
    }
    zie("opname: buiten ziet alles, zonder dubbel", buiten.afspraken == ["a1", "a2"], "\(buiten.afspraken)")
    var samen = Meteen.Terug(afspraken: ["a1"]); samen.voeg(Meteen.Terug(afspraken: ["a1", "a3"], herinneringen: ["h1"]))
    zie("terug: samenvoegen zonder dubbel", samen.afspraken == ["a1", "a3"] && samen.herinneringen == ["h1"])

    // 6. Bewaren en terugdraaien. In de toets mag Melo niet in je agenda: een afspraak kan dan niet terug (nietMogen) en
    //    blijft staan; een herinnering zonder toegang is weg uit de lijst.
    Meteen.vergeet()
    zie("bewaar: leeg geeft geen id", Meteen.bewaar(Meteen.Terug()) == nil)
    zie("laatste: niets", Meteen.laatste() == nil)
    let a = Meteen.bewaar(Meteen.Terug(afspraken: ["bestaat-niet"]))
    zie("bewaar: id", a != nil && Meteen.kan(a!))
    zie("laatste: net bewaard", Meteen.laatste() == a)
    zie("laatste: na 7 uur niet meer", Meteen.laatste(nu: Date().addingTimeInterval(7 * 3600)) == nil)
    if EKEventStore.authorizationStatus(for: .event) != .fullAccess, let a {
      let u = await Meteen.draaiTerug(a)
      zie("terug zonder leestoegang: zegt het eerlijk", u?.nietMogen == 1 && Meteen.teruggedraaid(u).contains(L("alleen aanvullen", "only add", "nur ergänzen")), String(describing: u))
      zie("terug zonder leestoegang: kan later nog", Meteen.kan(a))
    }
    let h = Meteen.bewaar(Meteen.Terug(herinneringen: ["bestaat-ook-niet"]))!
    let u2 = await Meteen.draaiTerug(h)
    zie("terug: niets gevonden", u2 == Meteen.Uitslag(weg: 0, nietMogen: 0), String(describing: u2))
    zie("terug: daarna niet nog eens", await Meteen.draaiTerug(h) == nil && !Meteen.kan(h))
    zie("terug: zin bij al gedaan", Meteen.teruggedraaid(nil).contains(L("niet meer terug", "can’t be undone", "nicht mehr")))
    zie("terug: zin bij gelukt", Meteen.teruggedraaid(.init(weg: 2)).hasPrefix(L("Teruggedraaid", "Undone", "Rückgängig")))
    var veel: [String] = []
    for i in 0..<35 { if let id = Meteen.bewaar(Meteen.Terug(afspraken: ["x\(i)"], op: Date().addingTimeInterval(Double(i)))) { veel.append(id) } }
    zie("bewaar: hooguit 30", veel.filter(Meteen.kan).count == 30 && !Meteen.kan(veel[0]) && Meteen.kan(veel[34]))
    _ = Meteen.bewaar(Meteen.Terug(afspraken: ["oud"], op: Date().addingTimeInterval(-8 * 24 * 3600)))
    zie("bewaar: ouder dan een week weg", veel.filter(Meteen.kan).count == 30)
    Meteen.vergeet()
    zie("vergeet: alles weg", !Meteen.kan(veel[34]) && Meteen.laatste() == nil)

    // 7. "terug" alleen als hele zin.
    for t in ["terug", "Terug.", "draai het terug", "  terugdraaien!", "undo", "Rückgängig", "maak het ongedaan"] { zie("terug: «\(t)»", Meteen.wilTerug(t)) }
    for t in ["ik kom terug", "terug naar huis om 18:00", "zet terug bellen morgen in mijn agenda", "bel mama terug"] { zie("geen terug: «\(t)»", !Meteen.wilTerug(t)) }

    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
