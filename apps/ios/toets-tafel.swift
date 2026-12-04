// Toets voor stap 1 en 2 van de takenmotor (17 nov 2026): tafel reserveren met de testdienst, het taakjournaal (SQLite),
// het ondertekende voorstel, geld in centen en tijd in de tijdzone van het restaurant. Zonder netwerk, zonder model, zonder
// app: alleen een tijdelijke database in de scratchmap. Draaien: sh toets-tafel.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
  if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") }
}

@main struct ToetsTafel {
  static func main() async {
    var ams = Calendar(identifier: .gregorian); ams.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    let nu = ams.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 20))!   // dinsdag
    let dienst = TestRestaurants()

    // MARK: stap 1, plannen
    let zin = "Boek vrijdag om 19:00 een tafel voor twee bij De Kas in Amsterdam"
    let chat = await TafelTaak.plan(zin, taakID: "chat-1", nu: nu, dienst: dienst, kalender: ams)
    let opdr = await TafelTaak.plan(zin, taakID: "opdracht-1", nu: nu.addingTimeInterval(3), dienst: dienst, kalender: ams)
    guard case .voorstel(let vc)? = chat, case .voorstel(let vo)? = opdr else { print("✗ geen voorstel: \(String(describing: chat))"); exit(1) }
    check(vc.inhoud == vo.inhoud, "chat en Opdrachten: hetzelfde voorstel", "\(vc.inhoud) vs \(vo.inhoud)")
    check(vc.velden["datum"] == "2026-11-20" && vc.velden["tijd"] == "19:00" && vc.velden["personen"] == "2" && vc.velden["restaurant"] == "De Kas",
          "voorstel: vrijdag 20 nov 19:00, 2 personen, De Kas", "\(vc.velden)")
    check(vc.velden["aanbetaling"] == "€ 10,00" && !(vc.velden["annulering"] ?? "").isEmpty, "voorstel: aanbetaling en annulering", "\(vc.velden)")
    check(vc.knop == "Reserveer voor 2 personen", "knop noemt de handeling", vc.knop)
    check(TafelTaak.kaartRegels(vc).contains { $0.contains("19:00") && $0.contains("20 november") }, "kaart uit de velden")

    func vraag(_ p: TafelTaak.Plan?) -> (String, [String])? { if case .vraag(let z, let o)? = p { return (z, o) }; return nil }
    let geenDag = await TafelTaak.plan("Boek een tafel voor twee bij De Kas", taakID: "x", nu: nu, dienst: dienst, kalender: ams)
    check(vraag(geenDag)?.0.contains("dag") == true, "geen dag: één vraag naar de dag", "\(String(describing: geenDag))")
    let geenPlek = await TafelTaak.plan("Boek vrijdag om 19:00 een tafel voor twee", taakID: "x", nu: nu, dienst: dienst, kalender: ams)
    check(vraag(geenPlek)?.0.contains("plaats") == true, "geen plaats: één vraag naar de plaats", "\(String(describing: geenPlek))")
    let metVoorkeur = await TafelTaak.plan("Boek vrijdag om 19:00 een tafel voor twee", taakID: "x", nu: nu, dienst: dienst, voorkeur: .init(plaats: "Amsterdam"), kalender: ams)
    check(vraag(metVoorkeur).map { $0.0.contains("Welk restaurant") && $0.1.count >= 2 } == true, "plaats uit Over jou: vraag welk restaurant", "\(String(describing: metVoorkeur))")
    let twee = await TafelTaak.plan("Boek vrijdag om 19:00 een tafel voor twee bij Troef", taakID: "x", nu: nu, dienst: dienst, kalender: ams)
    check(vraag(twee).map { $0.1.count == 2 && $0.1.allSatisfy { $0.hasPrefix("Troef") } } == true, "twee vestigingen: vraag welke", "\(String(describing: twee))")
    let zuid = await TafelTaak.plan("Boek vrijdag om 19:00 een tafel voor twee bij Troef Zuid", taakID: "x", nu: nu, dienst: dienst, kalender: ams)
    if case .voorstel(let vz)? = zuid { check(vz.velden["vestiging"] == "Zuid", "vervolg met vestiging: Troef Zuid") } else { check(false, "vervolg met vestiging: Troef Zuid", "\(String(describing: zuid))") }
    // 17 nov: "Troef" na de vraag koos Centrum. Nu: twee vestigingen = opnieuw vragen, met alleen Troef.
    let alle = ["De Kas (Kamerlingh Onneslaan 3)", "Rijks (Museumstraat 2)", "Troef (Centrum)", "Troef (Zuid)"]
    let basis = "Boek vrijdag om 19:00 een tafel voor twee in Amsterdam"
    let v1 = TafelTaak.vervolg(basis, opties: alle, antwoord: "Troef") ?? ""
    let p1 = await TafelTaak.plan(v1, taakID: "x", nu: nu, dienst: dienst, kalender: ams)
    check(vraag(p1).map { $0.0.contains("vestiging") && $0.1 == ["Troef (Centrum)", "Troef (Zuid)"] } == true, "\"Troef\": geen keuze, vraag welke vestiging", "\(v1) \(String(describing: p1))")
    let v2 = TafelTaak.vervolg(v1, opties: ["Troef (Centrum)", "Troef (Zuid)"], antwoord: "Zuid") ?? ""
    if case .voorstel(let vz2)? = await TafelTaak.plan(v2, taakID: "x", nu: nu, dienst: dienst, kalender: ams) { check(vz2.velden["vestiging"] == "Zuid", "daarna \"Zuid\": Troef Zuid") } else { check(false, "daarna \"Zuid\": Troef Zuid", v2) }
    let v3 = TafelTaak.vervolg(basis, opties: alle, antwoord: "De Kas") ?? ""
    if case .voorstel(let vk)? = await TafelTaak.plan(v3, taakID: "x", nu: nu, dienst: dienst, kalender: ams) { check(vk.velden["restaurant"] == "De Kas", "\"De Kas\": De Kas") } else { check(false, "\"De Kas\": De Kas", v3) }
    check(TafelTaak.vervolg("Boek vrijdag om 19:30 een tafel voor twee bij De Kas", opties: ["18:00", "19:00"], antwoord: "19:00") == "Boek vrijdag een tafel voor twee bij De Kas om 19:00", "tijd vervangt de oude tijd")
    check(TafelTaak.vraagTekst("Welke?", opties: ["A", "B"]) == "Welke?\n• A\n• B", "opties elk op een eigen regel")
    check(vc.velden["datum_tekst"] == "vrijdag 20 november" && TafelTaak.kaartRegels(vc).contains { $0.hasPrefix("vrijdag 20 november om 19:00") }, "datum als vrijdag 20 november", "\(String(describing: vc.velden["datum_tekst"]))")
    let nietVrij = await TafelTaak.plan("Boek vrijdag om 19:30 een tafel voor twee bij De Kas", taakID: "x", nu: nu, dienst: dienst, kalender: ams)
    check(vraag(nietVrij).map { !$0.1.contains("19:30") && $0.1.allSatisfy { ["18:00", "19:00", "20:30"].contains($0) } && !$0.1.isEmpty } == true,
          "tijd niet vrij: alleen echte tijdsloten, nooit 19:30", "\(String(describing: nietVrij))")
    let geenTijd = await TafelTaak.plan("Boek vrijdag een tafel voor twee bij De Kas", taakID: "x", nu: nu, dienst: dienst, kalender: ams)
    check(vraag(geenTijd)?.1 == ["18:00", "19:00", "20:30"], "geen tijd: de echte tijdsloten", "\(String(describing: geenTijd))")
    let zonder = await TafelTaak.plan(zin, taakID: "x", nu: nu, dienst: nil, kalender: ams)
    check(zonder == .geenDienst, "geen aanbieder: de oude route (Open in Kaarten)")
    let geenTafel = await TafelTaak.plan("Wat eet ik vanavond?", taakID: "x", nu: nu, dienst: dienst, kalender: ams)
    check(geenTafel == nil, "geen reservering: nil")

    // MARK: stap 2, tijd in de tijdzone van het restaurant (zomer- en wintertijd)
    let taberna = dienst.restaurants.first { $0.id == "taberna" }!
    for (j, m, d, utcUur) in [(2027, 3, 27, 19), (2027, 3, 28, 18), (2026, 10, 24, 18), (2026, 10, 25, 19)] {
      var dag = DateComponents(); dag.year = j; dag.month = m; dag.day = d
      let s = (try? await dienst.tijdsloten(taberna, dag: dag, personen: 2))?.first { $0.id.hasSuffix("-1900") }
      let v = s.map { TafelTaak.voorstel(taberna, slot: $0, personen: 2, dienst: "t", taakID: "tz", nu: nu, uitvoerder: "iphone", versie: 1) }
      var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
      check(v?.velden["tijd"] == "19:00" && s.map { utc.component(.hour, from: $0.begin) } == utcUur,
            "Lissabon \(d)-\(m): 19:00 lokaal = \(utcUur):00 UTC", "\(String(describing: v?.velden["tijd"])) \(String(describing: s?.begin))")
    }
    let kas = dienst.restaurants.first { $0.id == "kas" }!
    for (d, utcUur) in [(24, 17), (25, 18)] {
      var dag = DateComponents(); dag.year = 2026; dag.month = 10; dag.day = d
      let s = (try? await dienst.tijdsloten(kas, dag: dag, personen: 2))?.first { $0.id.hasSuffix("-1900") }
      var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
      check(s.map { utc.component(.hour, from: $0.begin) } == utcUur, "Amsterdam \(d) okt: 19:00 lokaal = \(utcUur):00 UTC")
    }

    // MARK: stap 2, geld in centen
    check(Centen.lees("€ 4,95") == 495 && Centen.lees("4.95") == 495 && Centen.lees("1.234,50") == 123450 && Centen.lees("1,234.50") == 123450
          && Centen.lees("€4") == 400 && Centen.lees("0,1") == 10 && Centen.lees("4,955") == nil && Centen.lees("1.234") == nil && Centen.lees("1.234.567") == 123456700 && Centen.lees("abc") == nil, "bedragen naar centen")
    check(Centen.tekst(4620) == "€ 46,20" && Centen.tekst(5) == "€ 0,05", "centen naar tekst")
    var m = Mandje(regels: [.init(naam: "boodschappen", stukprijs: 4700, aantal: 1)], bezorging: 400)
    check(m.totaal == 5100 && !m.binnen(5000), "€ 47 + € 4 bezorging gaat over € 50")
    m.regels = [.init(naam: "melk", stukprijs: 119, aantal: 3), .init(naam: "bier", stukprijs: 99, aantal: 6, statiegeld: 10)]
    m.toeslagen = ["service": 100]
    check(m.totaal == 357 + 594 + 60 + 400 + 100 && m.statiegeld == 60, "mandje: aantallen, statiegeld, bezorging, toeslag", "\(m.totaal)")
    // 0,1 + 0,2 in Double is 0,30000000000000004; in centen precies 30.
    check((Centen.lees("0,10") ?? 0) + (Centen.lees("0,20") ?? 0) == 30, "0,10 + 0,20 = 0,30 precies")

    // MARK: stap 1+2, uitvoeren met het journaal
    let map = FileManager.default.temporaryDirectory.appending(path: "toets-tafel-\(UUID().uuidString)")
    let db = map.appending(path: "taken.sqlite")
    defer { try? FileManager.default.removeItem(at: map) }
    var journaal = try! Taakjournaal(url: db)
    let sleutel = GeheugenSleutel()
    try! journaal.zet(vc, nu: nu)

    // Herstart: een nieuw journaal-object op hetzelfde bestand vindt dezelfde taak terug.
    journaal = try! Taakjournaal(url: db)
    let terug = try? journaal.open()
    check(terug?.map(\.id) == ["chat-1"] && terug?.first?.toestand == .wacht_op_akkoord, "herstart: dezelfde taak, wacht op akkoord", "\(String(describing: terug))")
    check((try? journaal.voorstel("chat-1")) == vc, "herstart: hetzelfde voorstel (zelfde afdruk)")

    let u = TafelUitvoerder(dienst: dienst, journaal: journaal, publiek: sleutel.publiek)
    // Een akkoord op een ander voorstel, een andere sleutel, of te laat: niets.
    var vals = vc.velden; vals["personen"] = "4"
    let ander = Actievoorstel(taakID: vc.taakID, soort: .tafel, versie: 1, uitvoerder: "iphone", velden: vals, knop: vc.knop, gemaakt: nu, nonce: vc.nonce)
    check(ander.afdruk != vc.afdruk, "ander aantal personen = andere afdruk")
    let a = try! sleutel.akkoord(op: vc)
    if case .geweigerd = await u.voerUit(ander, a, nu: nu) {} else { check(false, "akkoord op een ander voorstel geweigerd") }
    if case .geweigerd = await u.voerUit(vc, try! GeheugenSleutel().akkoord(op: vc), nu: nu) {} else { check(false, "akkoord met een andere sleutel geweigerd") }
    if case .geweigerd = await u.voerUit(vc, a, nu: vc.vervalt.addingTimeInterval(1)) {} else { check(false, "verlopen akkoord geweigerd") }
    check(dienst.aantalBoekingen == 0, "na drie valse akkoorden: 0 reserveringen")
    check(vc.handeling(dienst: "t") != ander.handeling(dienst: "t"), "poort: andere afdruk = andere handeling")

    // Dubbeltikken: twee keer tegelijk, hooguit één reservering.
    async let een = u.voerUit(vc, a, nu: nu)
    async let twee2 = u.voerUit(vc, a, nu: nu)
    let (r1, r2) = await (een, twee2)
    let bevestigd = [r1, r2].filter { if case .bevestigd = $0 { true } else { false } }.count
    check(bevestigd == 1 && dienst.aantalBoekingen == 1, "dubbeltik: precies één reservering", "\(r1) \(r2)")
    let j1 = try? journaal.lees("chat-1")
    check(j1?.toestand == .bevestigd && j1?.extern?.hasPrefix("TR-") == true, "journaal: bevestigd met referentie", "\(String(describing: j1))")
    check(await u.voerUit(vc, a, nu: nu) == .alBezig && dienst.aantalBoekingen == 1, "derde tik: niets nieuws")

    // Annuleren: nul reserveringen.
    let p2 = await TafelTaak.plan("Boek vrijdag om 18:30 een tafel voor twee bij Rijks", taakID: "annuleer", nu: nu, dienst: dienst, kalender: ams)
    guard case .voorstel(let va)? = p2 else { print("✗ geen voorstel Rijks \(String(describing: p2))"); exit(1) }
    try! journaal.zet(va, nu: nu)
    u.annuleer("annuleer", nu: nu)
    _ = await u.voerUit(va, try! sleutel.akkoord(op: va), nu: nu)
    check(dienst.aantalBoekingen == 1 && (try? journaal.lees("annuleer"))?.toestand == .geannuleerd, "annuleren: nul reserveringen")

    // Het aanbod verandert tussen kaart en tik: nieuwe kaart, niets gereserveerd.
    let p3 = await TafelTaak.plan("Boek vrijdag om 20:30 een tafel voor twee bij De Kas", taakID: "veranderd", nu: nu, dienst: dienst, kalender: ams)
    guard case .voorstel(let vv)? = p3 else { print("✗ geen voorstel 20:30"); exit(1) }
    try! journaal.zet(vv, nu: nu)
    dienst.verander("kas", aanbetaling: 2500)
    let rv = await u.voerUit(vv, try! sleutel.akkoord(op: vv), nu: nu)
    if case .nieuweKaart = rv {} else { check(false, "veranderd bedrag: nieuwe kaart", "\(rv)") }
    check(dienst.aantalBoekingen == 1 && (try? journaal.lees("veranderd"))?.toestand == .verouderd, "veranderd bedrag: niets gereserveerd, kaart verouderd")
    // Een nieuwe kaart (versie 2) met het nieuwe bedrag kan wel.
    let p3b = await TafelTaak.plan("Boek vrijdag om 20:30 een tafel voor twee bij De Kas", taakID: "veranderd", nu: nu, dienst: dienst, versie: 2, kalender: ams)
    if case .voorstel(let vv2)? = p3b {
      check(vv2.velden["aanbetaling"] == "€ 25,00" && vv2.afdruk != vv.afdruk, "nieuwe kaart toont het nieuwe bedrag")
      check((try? journaal.zet(vv2, nu: nu)) == true, "verouderde kaart krijgt versie 2") // verouderd → wacht_op_akkoord via zet
    } else { check(false, "nieuwe kaart na verandering") }

    // Verbinding weg ná versturen, wel geboekt: de status zegt bevestigd; geen tweede verzoek.
    dienst.verander("kas", aanbetaling: 1000)
    let p4 = await TafelTaak.plan("Boek vrijdag om 18:00 een tafel voor twee bij De Kas", taakID: "weg-geboekt", nu: nu, dienst: dienst, kalender: ams)
    guard case .voorstel(let vw)? = p4 else { print("✗ geen voorstel 18:00 \(String(describing: p4))"); exit(1) }
    try! journaal.zet(vw, nu: nu)
    dienst.verbindingWegNaVersturen = (true, true)
    let voor = dienst.reserveerAanroepen
    let rw = await u.voerUit(vw, try! sleutel.akkoord(op: vw), nu: nu)
    if case .bevestigd = rw {} else { check(false, "verbinding weg, wel geboekt: bevestigd via status", "\(rw)") }
    check(dienst.reserveerAanroepen == voor + 1 && dienst.aantalBoekingen == 2, "verbinding weg, wel geboekt: één verzoek, één boeking")

    // Verbinding weg, niet geboekt: uitkomst onbekend; geen automatische tweede poging, ook niet na een herstart.
    let p5 = await TafelTaak.plan("Boek vrijdag om 21:00 een tafel voor twee bij Rijks", taakID: "weg-onbekend", nu: nu, dienst: dienst, kalender: ams)
    guard case .voorstel(let vu)? = p5 else { print("✗ geen voorstel 21:00"); exit(1) }
    try! journaal.zet(vu, nu: nu)
    dienst.verbindingWegNaVersturen = (false, true)
    let voor2 = dienst.reserveerAanroepen
    check(await u.voerUit(vu, try! sleutel.akkoord(op: vu), nu: nu) == .uitkomstOnbekend, "verbinding weg, geen uitsluitsel: uitkomst onbekend")
    journaal = try! Taakjournaal(url: db)
    let u2 = TafelUitvoerder(dienst: dienst, journaal: journaal, publiek: sleutel.publiek)
    let h = await u2.hervat(nu: nu)
    check(h["weg-onbekend"] == .uitkomstOnbekend && dienst.reserveerAanroepen == voor2 + 1, "herstart: alleen een statusvraag, geen tweede reservering", "\(h)")
    check(await u2.voerUit(vu, try! sleutel.akkoord(op: vu), nu: nu) == .alBezig && dienst.reserveerAanroepen == voor2 + 1, "nieuwe tik bij uitkomst onbekend: niets")
    check(!Taakjournaal.mag(.uitkomst_onbekend, .bezig) && !Taakjournaal.mag(.bevestigd, .bezig), "journaal: nooit terug naar bezig")
    let log = (try? journaal.logboek("chat-1"))?.map(\.naar) ?? []
    check(log == ["wacht_op_akkoord", "bezig", "bevestigd"], "logboek van de taak", "\(log)")

    // Audit 18 nov: Gegevens wissen maakt het journaal leeg, ook met de database open.
    check((try? journaal.open())?.isEmpty == false || (try? journaal.lees("chat-1")) != nil, "voor het wissen: er staat iets in")
    check((try? journaal.wisAlles()) != nil, "wisAlles lukt")
    check((try? journaal.open())?.isEmpty == true && (try? journaal.lees("chat-1")) == nil && (try? journaal.logboek("chat-1"))?.isEmpty == true,
          "na wissen: geen taken en geen logboek")
    check((try? journaal.zet(vu, nu: nu)) == true, "na wissen: journaal werkt gewoon verder")
    print("toets-tafel: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
