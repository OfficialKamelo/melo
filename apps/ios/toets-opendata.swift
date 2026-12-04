// Toets voor de gratis open data (17 nov 2026): RDW, Luchtmeetnet, Open Food Facts en TMDB. Herkennen, lezen en de zin.
// Zonder netwerk: Luchtmeetnet en Open Food Facts met een echt antwoord (17 nov), RDW en TMDB met een voorbeeld volgens hun
// documentatie. Draaien: sh toets-opendata.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") } }
func bestand(_ n: String) -> Data { try! Data(contentsOf: URL(fileURLWithPath: "Toets/" + n)) }

@main struct ToetsOpenData {
  static func main() {
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    let nu = k.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 20))!

    // RDW
    check(RDW.verzoek("Wanneer moet mijn auto met kenteken AB-123-C door de APK?") == "AB123C", "kenteken met streepjes")
    check(RDW.verzoek("apk van 12abc3") == "12ABC3", "kenteken zonder streepjes")
    check(RDW.verzoek("Wat kost een APK?") == nil, "geen kenteken: nil")
    check(RDW.verzoek("Mijn kenteken is 123456") == nil, "alleen cijfers is geen kenteken")
    check(RDW.verzoek("Bel me om 12-30-45") == nil, "zonder kenteken-woord: nil")
    let reg = Data(#"[{"kenteken":"AB123C","merk":"VOLKSWAGEN","handelsbenaming":"GOLF","vervaldatum_apk":"20270315","openstaande_terugroepactie_indicator":"Nee","wam_verzekerd":"Ja"}]"#.utf8)
    let keur = Data(#"[{"kenteken":"AB123C","vervaldatum_keuring":"20230301"},{"kenteken":"AB123C","vervaldatum_keuring":"20270301"}]"#.utf8)
    let a = RDW.lees(kenteken: "AB123C", register: reg, keuring: keur)
    check(a?.merk == "VOLKSWAGEN" && a?.verschil == true && a?.apk == RDW.datum("20270301"), "twee datums: de vroegste", "\(String(describing: a))")
    let z = a.map { RDW.zin($0, nu: nu) } ?? ""
    check(z.contains("Volkswagen Golf") && z.contains("1 maart 2027") && z.contains("vroegste"), "zin RDW", z)
    check(RDW.lees(kenteken: "XX999X", register: Data("[]".utf8), keuring: nil) == nil, "niet in het register: nil")
    let oud = RDW.lees(kenteken: "AB123C", register: Data(#"[{"vervaldatum_apk":"20250101","openstaande_terugroepactie_indicator":"Ja"}]"#.utf8), keuring: nil)!
    let zo = RDW.zin(oud, nu: nu)
    check(zo.contains("verlopen") && zo.contains("terugroepactie"), "verlopen en terugroepactie", zo)

    // Luchtmeetnet (echt antwoord, Amsterdam, 17 nov)
    check(Luchtkwaliteit.verzoek("Hoe is de luchtkwaliteit?") && Luchtkwaliteit.verzoek("Kan ik vanavond hardlopen, hoe is de lucht?") && !Luchtkwaliteit.verzoek("Ik ga hardlopen"), "herkennen lucht")
    let m = Luchtkwaliteit.lees(bestand("luchtmeetnet-amsterdam.json"))
    check(m.count > 10, "metingen gelezen", "\(m.count)")
    let lz = Luchtkwaliteit.zin(m, vraag: "luchtkwaliteit", nu: m.first!.op.addingTimeInterval(60), plek: "Amsterdam") ?? ""
    check(lz.contains("index") && lz.contains("RIVM") && lz.contains("Amsterdam"), "zin lucht nu", lz)
    check(Luchtkwaliteit.oordeel(2) == "goed" && Luchtkwaliteit.oordeel(5) == "matig" && Luchtkwaliteit.oordeel(8) == "onvoldoende" && Luchtkwaliteit.oordeel(11) == "zeer slecht", "RIVM-indeling")
    let avond = [Luchtkwaliteit.Meting(op: k.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 19))!, lki: 8)]
    check(Luchtkwaliteit.zin(avond, vraag: "kan ik vanavond buiten sporten, hoe is de lucht", nu: nu, plek: nil)?.contains("ander moment") == true, "vanavond slecht: advies")
    check(Luchtkwaliteit.lees(Data("{}".utf8)).isEmpty, "leeg antwoord")

    // Open Food Facts (echt antwoord, Nutella)
    check(Voedingsfeiten.verzoek("Mag ik dit eten? 3017620422003") == "3017620422003", "barcode herkennen")
    check(Voedingsfeiten.verzoek("Bel 0612345678") == nil, "telefoonnummer is geen barcode-vraag")
    let p = Voedingsfeiten.lees(bestand("off-nutella.json"))
    check(p?.naam == "Nutella" && p?.allergenen.contains("melk") == true && p?.allergenen.contains("noten") == true, "Nutella: melk en noten", "\(String(describing: p))")
    let pz = p.map { Voedingsfeiten.zin($0, vermijd: ["noten"]) } ?? ""
    check(pz.contains("bevat noten") && pz.contains("Controleer"), "allergie noten: niet voor jou", pz)
    check(p.map { Voedingsfeiten.zin($0, vermijd: ["vis"]) }?.contains("geen vis") == true, "allergie vis: niet gevonden, met controle")
    check(Voedingsfeiten.lees(Data(#"{"code":"00000000","status":0}"#.utf8)) == nil, "niet gevonden: nil")
    let leeg = Voedingsfeiten.Product(code: "1", naam: "X", merk: nil, allergenen: [], sporen: [], ingredienten: nil)
    check(Voedingsfeiten.zin(leeg, vermijd: ["melk"]).contains("weet het dus niet"), "geen ingrediënten: eerlijk")
    let spoor = Voedingsfeiten.Product(code: "1", naam: "Koek", merk: nil, allergenen: ["gluten"], sporen: ["noten"], ingredienten: "tarwebloem, suiker")
    check(Voedingsfeiten.zin(spoor, vermijd: ["noten"]).contains("sporen"), "sporen genoemd")

    // TMDB
    check(Kijken.verzoek("Waar kan ik Dune kijken?") == "Dune", "titel uit de vraag", "\(String(describing: Kijken.verzoek("Waar kan ik Dune kijken?")))")
    check(Kijken.verzoek("Waar kan ik de serie The Bear kijken") == "The Bear", "serie")
    check(Kijken.verzoek("Waar staat mijn auto?") == nil, "geen film")
    let zoek = Data(#"{"results":[{"media_type":"person","id":1,"name":"X"},{"media_type":"movie","id":438631,"title":"Dune","release_date":"2021-09-15"}]}"#.utf8)
    let t = Kijken.eerste(zoek)
    check(t == Kijken.Treffer(id: 438631, soort: "movie", titel: "Dune", jaar: "2021"), "eerste film")
    let aanbod = Kijken.lees(Data(#"{"id":438631,"results":{"NL":{"link":"https://www.themoviedb.org/movie/438631/watch?locale=NL","flatrate":[{"provider_name":"HBO Max"}],"rent":[{"provider_name":"Apple TV"}],"buy":[{"provider_name":"Apple TV"}]},"BE":{}}}"#.utf8))
    let kz = t.map { Kijken.zin($0, aanbod) } ?? ""
    check(kz.contains("HBO Max") && kz.contains("Apple TV") && kz.contains("JustWatch"), "zin met bron", kz)
    check(t.map { Kijken.zin($0, nil) }?.contains("nergens") == true, "geen aanbod in NL")
    check(Kijken.verzoek("search/multi", [], sleutel: "kort")?.url?.absoluteString.contains("api_key=kort") == true, "v3-sleutel in de link")
    check(Kijken.verzoek("search/multi", [], sleutel: String(repeating: "x", count: 60))?.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Bearer ") == true, "v4-token in de kop")

    print("toets-opendata: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
