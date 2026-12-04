// Toets voor Je nieuws (29 nov 2026, Gedeeld/Ochtendnieuws.swift). Zonder toestel: sh toets-ochtendnieuws.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") } }

@main struct ToetsOchtendnieuws {
  static func main() {
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    func d(_ dag: Int, _ u: Int, _ m: Int = 0) -> Date { k.date(from: DateComponents(year: 2026, month: 11, day: dag, hour: u, minute: m))! }
    let nu = d(29, 7, 30)
    func kop(_ t: String, _ r: String, _ uur: Int, tekst: String = "", dag: Int = 29) -> OchtendKop {
      OchtendKop(titel: t, adres: "https://nos.nl/a/\(t.hashValue)", tekst: tekst, tijd: d(dag, uur), rubriek: r)
    }
    let koppen = [
      kop("Kabinet presenteert begroting", "algemeen", 7), kop("Storm op komst in het noorden", "algemeen", 6),
      kop("Treinen rijden weer", "binnenland", 5), kop("Ajax wint van PSV", "sport", 6),
      kop("Nieuwe chip van Apple", "tech", 4, tekst: "De AI-chip is sneller."), kop("Beurs stijgt", "economie", 6),
      kop("Verkiezingen in Duitsland", "buitenland", 3), kop("Oud nieuws over Ajax", "sport", 9, dag: 27),
      kop("Rente omlaag", "economie", 7),
    ]

    // 3 dec: eerst het belangrijkste van vandaag voor iedereen (algemeen nieuws), dan voor jou, dan per rubriek.
    let leeg = OchtendRegels.kies(koppen, onderwerpen: [], nu: nu)
    check(leeg.belangrijk?.count == 2 && leeg.belangrijk!.allSatisfy { $0.kop.rubriek == "algemeen" }, "het belangrijkste: algemeen nieuws", "\(leeg.belangrijk?.map(\.kop.titel) ?? [])")
    check(leeg.belangrijk?.first?.kop.titel == "Kabinet presenteert begroting", "nieuwste eerst")
    check(leeg.belangrijk?.first?.waarom == "Bovenaan bij de NOS", "waarom algemeen")
    check(leeg.voorJou.isEmpty && leeg.misschien.isEmpty, "zonder onderwerpen: geen voor-jou")
    let rubr = (leeg.perRubriek ?? []).map(\.rubriek)
    check(rubr == ["binnenland", "buitenland", "economie", "tech", "sport"], "per rubriek, in vaste volgorde, zonder lege", "\(rubr)")
    check((leeg.perRubriek ?? []).first { $0.rubriek == "economie" }?.items.map(\.kop.titel) == ["Rente omlaag", "Beurs stijgt"], "per rubriek nieuwste eerst")
    check(!leeg.alles.contains { $0.kop.titel == "Oud nieuws over Ajax" }, "ouder dan 24 uur valt overal weg")

    // Met onderwerpen.
    let p = OchtendRegels.kies(koppen, onderwerpen: ["ajax", "ai"], nu: nu)
    check(p.voorJou.first?.kop.titel == "Ajax wint van PSV", "Ajax in de kop telt dubbel", "\(p.voorJou.map(\.kop.titel))")
    check(p.voorJou.contains { $0.kop.titel == "Nieuwe chip van Apple" }, "AI in de uitleg telt ook")
    check(!p.voorJou.contains { $0.kop.titel == "Oud nieuws over Ajax" } && !p.misschien.contains { $0.kop.titel == "Oud nieuws over Ajax" }, "ouder dan 24 uur valt weg")
    check(p.voorJou.first?.waarom == "Over ajax", "waarom: over ajax", p.voorJou.first?.waarom ?? "")

    // Interesses: eerst kiezen, dan nieuws op die interesses.
    let i = OchtendRegels.kies(koppen, interesses: NieuwsInteresse.van(["geld", "voetbal"]), onderwerpen: [], nu: nu)
    check(i.voorJou.map(\.kop.titel).contains("Ajax wint van PSV"), "voetbal vindt Ajax via het woord", "\(i.voorJou.map(\.kop.titel))")
    check(i.voorJou.filter { $0.kop.rubriek == "economie" }.count == 2, "economie: twee uit de rubriek", "\(i.voorJou.map(\.kop.rubriek))")
    check(i.voorJou.first?.waarom == "Geld", "waarom: de naam van de interesse", i.voorJou.first?.waarom ?? "")
    check(!i.misschien.contains { $0.kop.rubriek == "economie" || $0.kop.rubriek == "sport" }, "misschien: niet uit je interesses")
    check(NieuwsInteresse.alle.count == 18 && Set(NieuwsInteresse.alle.map(\.id)).count == 18, "achttien interesses (canvas), elk uniek")
    let eigen = OchtendRegels.kies(koppen, interesses: NieuwsInteresse.van(["geld"]), onderwerpen: ["ajax"], nu: nu)
    check(eigen.voorJou.first?.kop.titel == "Ajax wint van PSV", "eigen onderwerp gaat voor een interesse")
    var mf = OchtendKop(titel: "x", adres: "https://nos.nl/x", tekst: "", tijd: nu, rubriek: "algemeen"); mf.foto = "https://cdn.nos.nl/x.jpg"
    check((try? JSONDecoder().decode(OchtendKop.self, from: JSONEncoder().encode(mf)))?.foto == mf.foto, "foto blijft bewaard")
    check(p.voorJou.count == 2 && p.voorJou.allSatisfy { $0.kop.rubriek != "algemeen" }, "voor jou: alleen wat erover gaat, niet het algemene dat al bovenaan staat", "\(p.voorJou.map(\.kop.titel))")
    let alle = p.alles
    check(Set(alle.map(\.kop.adres)).count == alle.count, "geen dubbele over de hele pagina")
    check(!(p.perRubriek ?? []).flatMap(\.items).contains { $0.kop.titel == "Ajax wint van PSV" }, "wat bij voor jou staat, niet nog eens bij sport")
    let oud = try? JSONDecoder().decode(OchtendPagina.self, from: Data(#"{"gemaakt":0,"voorJou":[],"misschien":[]}"#.utf8))
    check(oud != nil && oud?.belangrijk == nil, "een pagina van vóór 3 dec blijft leesbaar")
    // Heel woord: "ai" niet in "trein", wel woordbegin vanaf 5 letters.
    check(!OchtendRegels.treft("ai", in: "De trein rijdt"), "ai niet in trein")
    check(OchtendRegels.treft("verkiezing", in: "Verkiezingen in Duitsland"), "verkiezing in verkiezingen")
    check(!OchtendRegels.treft("ajax", in: "ajaxfan"), "kort woord alleen heel")

    // Onderwerpen.
    var o = NieuwsOnderwerpen(eigen: ["Ajax"], geleerd: ["formule": 1, "verkiezingen": 2, "ajax": 3])
    check(o.actief == ["ajax", "verkiezingen"], "actief: eigen + geleerd na 2 keer", "\(o.actief)")
    check(o.alleenGeleerd == ["verkiezingen"], "Melo leerde: zonder wat je zelf gaf", "\(o.alleenGeleerd)")
    o.geleerd["formule"] = 2
    check(o.actief.contains("formule"), "na de tweede keer telt formule")
    check(OchtendRegels.leerbaar("ajax") && !OchtendRegels.leerbaar("12") && !OchtendRegels.leerbaar("ai"), "leerbaar")

    // Ophaalmoment: in de 55 minuten vóór 7:30, elke dag een vast moment.
    var momenten = Set<Int>()
    for dag in 1...28 {
      let m = OchtendRegels.ophaalMoment(dag: d(dag, 12), minuut: 7 * 60 + 30, zaad: 42, kalender: k)
      let min = k.component(.hour, from: m) * 60 + k.component(.minute, from: m)
      check((6 * 60 + 35...7 * 60 + 30).contains(min), "moment dag \(dag) tussen 6:35 en 7:30", "\(min)")
      momenten.insert(min)
    }
    check(momenten.count > 10, "het moment verschilt per dag", "\(momenten.count)")
    check(OchtendRegels.ophaalMoment(dag: d(5, 1), minuut: 450, zaad: 42, kalender: k) == OchtendRegels.ophaalMoment(dag: d(5, 23), minuut: 450, zaad: 42, kalender: k), "zelfde dag, zelfde moment")
    check(OchtendRegels.ophaalMoment(dag: d(5, 1), minuut: 450, zaad: 42, kalender: k) != OchtendRegels.ophaalMoment(dag: d(5, 1), minuut: 450, zaad: 7, kalender: k), "ander toestel, ander moment")
    let moment = OchtendRegels.ophaalMoment(dag: nu, minuut: 450, zaad: 42, kalender: k)
    check(!OchtendRegels.nuMaken(aan: true, nu: moment.addingTimeInterval(-60), minuut: 450, zaad: 42, laatste: nil, kalender: k), "voor het moment: nog niet")
    check(OchtendRegels.nuMaken(aan: true, nu: moment.addingTimeInterval(60), minuut: 450, zaad: 42, laatste: d(28, 7), kalender: k), "na het moment: maken")
    check(!OchtendRegels.nuMaken(aan: true, nu: moment.addingTimeInterval(60), minuut: 450, zaad: 42, laatste: d(29, 6), kalender: k), "al gemaakt vandaag")
    check(!OchtendRegels.nuMaken(aan: false, nu: d(29, 9), minuut: 450, zaad: 42, laatste: nil, kalender: k), "uit: nooit")
    let v = OchtendRegels.volgende(aan: true, nu: d(29, 9), minuut: 450, zaad: 42, laatste: d(29, 7), kalender: k)
    check(v.map { k.isDate($0, inSameDayAs: d(30, 1)) } == true, "volgende: morgen", "\(String(describing: v))")
    check(OchtendRegels.volgende(aan: false, nu: d(29, 9), minuut: 450, zaad: 42, laatste: nil, kalender: k) == nil, "uit: geen volgende")

    // Opslag-vorm: de pagina is Codable en bevat geen onderwerpen.
    let data = (try? JSONEncoder().encode(p)) ?? Data()
    check(!data.isEmpty && (try? JSONDecoder().decode(OchtendPagina.self, from: data)) == p, "pagina heen en terug")
    print("toets-ochtendnieuws: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
