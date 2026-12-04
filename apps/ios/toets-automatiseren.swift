// Toets voor Automatiseren (29 nov 2026, Gedeeld/Automatiseren.swift). Zonder toestel: sh toets-automatiseren.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") } }

/// Een nep-uitvoerder: houdt bij wat aan staat, zonder iets echts te doen.
@MainActor final class NepUitvoerder: KlusUitvoerder {
  var kanMail = true
  var aan: [Klus: Int] = [:]
  var zetAanKeer = 0, terugKeer = 0
  func kan(_ k: Klus) -> Bool { k == .mailOpruimen ? kanMail : true }
  func staatAan(_ k: Klus) -> Bool { aan[k] != nil }
  func zetAan(_ k: Klus, minuut: Int) async -> KlusVoorheen {
    zetAanKeer += 1
    let oud = aan[k]; aan[k] = minuut
    return KlusVoorheen(klus: k, waarden: ["tijd": oud])
  }
  func zetTerug(_ v: KlusVoorheen) async {
    terugKeer += 1
    if let o = v.waarden["tijd"], let o { aan[v.klus] = o } else { aan[v.klus] = nil }
  }
}

@main struct ToetsAutomatiseren {
  @MainActor static func main() async {
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    func d(_ dag: Int, _ u: Int, _ m: Int = 0) -> Date { k.date(from: DateComponents(year: 2026, month: 11, day: dag, hour: u, minute: m))! }

    // Herkennen.
    let zinnen: [(String, Klus?)] = [
      ("Ruim mijn mail op", .mailOpruimen), ("ruim mijn inbox op aub", .mailOpruimen), ("Clean up my inbox", .mailOpruimen),
      ("Räum meine Mails auf", .mailOpruimen), ("Wat staat er vandaag in mijn agenda?", .jeDag), ("What's on my calendar today?", .jeDag),
      ("wat is het nieuws", .nieuws), ("Today’s news please", .nieuws),
      ("ruim mijn kamer op", nil), ("schrijf een mail aan Sanne", nil), ("hoe ruim ik mijn mail op in Outlook als ik op vakantie ben en niemand mijn berichten mag zien", nil),
      ("Ik heb goed nieuws", nil),
    ]
    for (z, verwacht) in zinnen { check(Klus.van(z) == verwacht, "klus: \(z)", "\(String(describing: Klus.van(z)))") }

    // Regels: 3 verschillende dagen in 7 dagen.
    func vraag(_ dag: Int, _ u: Int, _ m: Int = 0) -> KlusGebeurtenis { .init(klus: .mailOpruimen, wanneer: d(dag, u, m), bron: .vraag) }
    var g = [vraag(23, 8, 5), vraag(23, 9, 0)]   // twee keer op één dag telt één keer
    check(KlusRegels.voorstel(g, klus: .mailOpruimen, nu: d(23, 9, 1), kan: true, staatAan: false, kalender: k) == nil, "één dag: geen voorstel")
    g.append(vraag(25, 7, 55))
    check(KlusRegels.voorstel(g, klus: .mailOpruimen, nu: d(25, 7, 56), kan: true, staatAan: false, kalender: k) == nil, "twee dagen: geen voorstel")
    g.append(vraag(27, 8, 10))
    let v = KlusRegels.voorstel(g, klus: .mailOpruimen, nu: d(27, 8, 11), kan: true, staatAan: false, kalender: k)
    check(v != nil, "drie dagen: voorstel")
    check(v?.minuut == 8 * 60, "tijd op het kwartier: 8:00", "\(String(describing: v?.minuut))")
    check(v?.keer == 3, "drie keer", "\(String(describing: v?.keer))")
    check(v?.vraag == "Zal ik dit elke ochtend doen?", "vraag ochtend", v?.vraag ?? "")
    check(v?.jaKnop == "Ja, elke ochtend", "knop ochtend")
    check(v?.uitleg.hasPrefix("Je vroeg dit deze week al 3 keer. Om 8:00 ruim ik je mail op.") == true, "uitleg", v?.uitleg ?? "")
    check(KlusRegels.voorstel(g, klus: .mailOpruimen, nu: d(27, 8, 11), kan: false, staatAan: false, kalender: k) == nil, "kan niet (geen Outlook): geen voorstel")
    check(KlusRegels.voorstel(g, klus: .mailOpruimen, nu: d(27, 8, 11), kan: true, staatAan: true, kalender: k) == nil, "staat al aan: geen voorstel")
    // Buiten het venster van 7 dagen.
    check(KlusRegels.voorstel(g, klus: .mailOpruimen, nu: d(30, 20, 0), kan: true, staatAan: false, kalender: k) == nil, "na 7 dagen telt de eerste niet meer")
    // Avond.
    let avond = [21, 22, 23].map { KlusGebeurtenis(klus: .nieuws, wanneer: d($0, 20, 40), bron: .vraag) }
    let va = KlusRegels.voorstel(avond, klus: .nieuws, nu: d(23, 20, 41), kan: true, staatAan: false, kalender: k)
    check(va?.minuut == 20 * 60 + 45 && va?.vraag == "Zal ik dit elke avond doen?", "avond op het kwartier", "\(String(describing: va))")
    // Nee: 30 dagen stil.
    let metNee = g + [.init(klus: .mailOpruimen, wanneer: d(27, 8, 12), bron: .nee)]
    let laterNog = metNee + [vraag(28, 8), vraag(29, 8), vraag(30, 8)]
    check(KlusRegels.voorstel(laterNog, klus: .mailOpruimen, nu: d(30, 8, 1), kan: true, staatAan: false, kalender: k) == nil, "na Nee 30 dagen stil")
    let naMaand = laterNog + [vraag(28 + 30, 8), vraag(29 + 30, 8), vraag(30 + 30, 8)]
    check(KlusRegels.voorstel(naMaand, klus: .mailOpruimen, nu: d(30 + 30, 8, 1), kan: true, staatAan: false, kalender: k) != nil, "na 30 dagen weer een voorstel")

    // De opslag met een nep: Ja, Zet terug, Nee.
    let map = FileManager.default.temporaryDirectory.appending(path: "toets-automatiseren-\(UUID().uuidString)")
    let a = Automatiseren(bestand: map.appending(path: "klussen.json"))
    let nep = NepUitvoerder(); a.uitvoerder = nep
    a.zag("Ruim mijn mail op", nu: d(23, 8))
    a.zag("ruim mijn mail op", nu: d(24, 8, 15))
    check(a.stand == nil, "na twee dagen nog geen kaart")
    a.zag("Ruim mijn mail op", nu: d(25, 7, 45))
    guard case .voorstel(let vs)? = a.stand else { check(false, "na drie dagen de kaart"); return eind() }
    check(vs.minuut == 8 * 60, "kaart met 8:00", "\(vs.minuut)")
    await a.ja(nu: d(25, 7, 46))
    check(nep.aan[.mailOpruimen] == 8 * 60 && nep.zetAanKeer == 1, "Ja zet de automatisering aan om 8:00")
    if case .gepland? = a.stand { check(true, "") } else { check(false, "na Ja de regel Gepland") }
    a.zag("ruim mijn mail op", nu: d(26, 8))
    check(a.stand != nil && nep.zetAanKeer == 1, "staat aan: geen tweede voorstel, de regel blijft")
    await a.zetTerug(nu: d(26, 8, 1))
    check(nep.aan[.mailOpruimen] == nil && nep.terugKeer == 1 && a.stand == nil, "Zet terug: zoals het was")
    a.zag("ruim mijn mail op", nu: d(27, 8))
    check(a.stand == nil, "na Zet terug 30 dagen stil")
    // Nee op een andere klus.
    for dag in [23, 24, 25] { a.zag("wat is het nieuws", nu: d(dag, 7, 30)) }
    check({ if case .voorstel? = a.stand { return true }; return false }(), "nieuws: kaart")
    a.nee(nu: d(25, 7, 31))
    check(a.stand == .nee && nep.aan[.nieuws] == nil, "Nee: niets aan, de zin 'Ik vraag het niet meer'")
    a.zag("hoe laat is het", nu: d(25, 7, 40))
    check(a.stand == nil, "een nieuwe vraag haalt de zin weg")
    // Geplakte of lange tekst telt niet (de chat geeft alleen je eigen woorden; lang = nil).
    check(Klus.van(String(repeating: "ruim mijn mail op ", count: 6)) == nil, "lange tekst is geen klus")
    // Bewaard: een nieuwe opslag leest hetzelfde bestand.
    Automatiseren.wachtOpSchrijven()
    let b = Automatiseren(bestand: map.appending(path: "klussen.json"))
    check(b.gebeurtenissen.count == a.gebeurtenissen.count, "bewaard op schijf", "\(b.gebeurtenissen.count) / \(a.gebeurtenissen.count)")
    check(!((try? String(contentsOf: map.appending(path: "klussen.json"), encoding: .utf8)) ?? "").contains("mijn"), "de tekst van je vraag staat niet in het bestand")
    a.wis(); Automatiseren.wachtOpSchrijven()
    check(!FileManager.default.fileExists(atPath: map.appending(path: "klussen.json").path), "wis haalt het bestand weg")
    eind()
  }
  static func eind() {
    print("toets-automatiseren: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
