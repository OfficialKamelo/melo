// Toets voor Patronen (18 nov 2026, Gedeeld/Patronen.swift): soorten herkennen, routines vinden met circulaire statistiek,
// het voorstel op het goede moment, en de regels voor wegklikken en de eerste week. Zonder toestel: sh toets-patronen.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") } }

@main struct ToetsPatronen {
  static func main() {
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    func d(_ dag: Int, _ u: Int, _ m: Int = 0) -> Date { k.date(from: DateComponents(year: 2026, month: 10, day: dag, hour: u, minute: m))! }

    // Soorten.
    let zinnen: [(String, PatroonSoort?)] = [
      ("Wat staat er vandaag in mijn agenda?", .agenda), ("hoe wordt het weer morgen", .weer), ("Regent het om vijf uur?", .weer),
      ("doe dat nog eens weer", nil), ("Welke rekeningen moet ik betalen", .rekeningen), ("waar is mijn pakketje van PostNL", .pakketten),
      ("What's on my calendar", .agenda), ("Wie wird das Wetter", .weer), ("Hoe laat gaat de trein naar Utrecht", .reizen),
      ("schrijf een gedicht over de zee", nil), ("zet mijn playlist op", .muziek), ("hoe sliep ik", .gezondheid),
    ]
    for (z, s) in zinnen { check(PatroonSoort.van(z) == s, "soort: \(z)", "\(String(describing: PatroonSoort.van(z)))") }

    // Klok: 23:50 en 0:10 liggen naast elkaar.
    let nacht = PatroonRegels.klok([23 * 60 + 50, 10])
    check((nacht.minuut == 0 || nacht.minuut == 1439) && nacht.vastheid > 0.99, "circulair gemiddelde rond middernacht", "\(nacht)")
    check(PatroonRegels.klok([8 * 60, 20 * 60]).vastheid < 0.1, "8:00 en 20:00 is geen vast tijdstip")

    // Vier weken, elke werkdag rond 8:00 agenda (oktober 2026: de 5e is maandag).
    var g: [PatroonGebeurtenis] = []
    for w in 0..<4 { for dag in 0..<5 { g.append(.init(soort: .agenda, wanneer: d(5 + w * 7 + dag, 8, (dag * 7) % 20), bron: .vraag)) } }
    // Weer: willekeurige tijden, geen routine.
    for (i, u) in [7, 13, 19, 22, 10, 16].enumerated() { g.append(.init(soort: .weer, wanneer: d(5 + i * 4, u), bron: .vraag)) }
    let nu = d(30, 7, 55)   // vrijdag 30 okt, 7:55
    let r = PatroonRegels.routines(g, nu: nu, kalender: k)
    check(r.count == 1 && r.first?.soort == .agenda && r.first?.werkdag == true, "één routine: agenda op werkdagen", "\(r)")
    check((r.first?.minuut ?? 0) >= 8 * 60 && (r.first?.minuut ?? 0) <= 8 * 60 + 15 && (r.first?.weken ?? 0) == 4, "rond 8:00, 4 weken", "\(String(describing: r.first))")

    // Voorstel op het goede moment.
    check(PatroonRegels.voorstel(g, nu: nu, kalender: k)?.routine.soort == .agenda, "voorstel om 7:55")
    check(PatroonRegels.voorstel(g, nu: d(30, 6, 30), kalender: k) == nil, "geen voorstel om 6:30")
    check(PatroonRegels.voorstel(g, nu: d(30, 9, 30), kalender: k) == nil, "geen voorstel om 9:30")
    check(PatroonRegels.voorstel(g, nu: d(31, 8, 0), kalender: k) == nil, "geen voorstel op zaterdag")
    let uitleg = PatroonRegels.voorstel(g, nu: nu, kalender: k)?.uitleg ?? ""
    check(uitleg.contains("8:") && uitleg.contains("agenda") && uitleg.contains("4 weken"), "uitleg uit de tellingen", uitleg)

    // Vandaag al gedaan: geen voorstel.
    check(PatroonRegels.voorstel(g + [.init(soort: .agenda, wanneer: d(30, 7, 40), bron: .vraag)], nu: nu, kalender: k) == nil, "vandaag al gevraagd")
    // Vandaag weggeklikt: niet nog eens.
    check(PatroonRegels.voorstel(g + [.init(soort: .agenda, wanneer: d(30, 7, 50), bron: .weggeklikt)], nu: nu, kalender: k) == nil, "vandaag weggeklikt")
    // Twee van de laatste drie weggeklikt: 14 dagen stil.
    let tweeWeg = g + [.init(soort: .agenda, wanneer: d(27, 8), bron: .weggeklikt), .init(soort: .agenda, wanneer: d(28, 8), bron: .weggeklikt)]
    check(PatroonRegels.voorstel(tweeWeg, nu: nu, kalender: k) == nil, "twee keer weggeklikt: stil")
    let eenWeg = g + [.init(soort: .agenda, wanneer: d(27, 8), bron: .weggeklikt), .init(soort: .agenda, wanneer: d(28, 8), bron: .aangenomen)]
    check(PatroonRegels.voorstel(eenWeg, nu: nu, kalender: k) != nil, "één keer weggeklikt: nog wel")

    // Eerste week: alleen kijken.
    let kort = g.filter { $0.wanneer >= d(26, 0) }
    check(PatroonRegels.voorstel(kort, nu: nu, kalender: k) == nil, "eerste week geen voorstel")
    // Te weinig weken: geen routine.
    check(PatroonRegels.routines(g.filter { $0.wanneer >= d(19, 0) }, nu: nu, kalender: k).isEmpty, "twee weken is nog geen routine")

    // Opruimen.
    let oud = [PatroonGebeurtenis(soort: .mail, wanneer: d(1, 8).addingTimeInterval(-100 * 86_400), bron: .vraag)]
    check(PatroonRegels.bijgewerkt(oud + g, nu: nu).count == g.count, "ouder dan 90 dagen eruit")
    print("toets-patronen: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
