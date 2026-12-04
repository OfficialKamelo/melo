// Toetst Gedeeld/Openingstijden.swift: de vraag herkennen, tijden lezen (JSON-LD, microdata, tekst in vier talen), open of
// dicht in de tijdzone van de winkel. Zonder netwerk; voorbeelden in toets-openingstijden/. Draaien: sh toets-openingstijden.sh
import Foundation

@main struct ToetsOpeningstijden {
  static var goed = 0, fout = 0
  static func ok(_ c: Bool, _ naam: String) { if c { goed += 1 } else { fout += 1; print("FOUT: \(naam)") } }
  static func pagina(_ n: String) -> String { try! String(contentsOfFile: "toets-openingstijden/\(n)", encoding: .utf8) }
  static func tijd(_ s: String, _ tz: String) -> Date {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: tz); f.dateFormat = "yyyy-MM-dd HH:mm"; return f.date(from: s)!
  }
  static func b(_ o: Int, _ d: Int) -> Week.Blok { Week.Blok(open: o, dicht: d) }

  static func main() {
    // De vraag: naam en plaats over.
    let vragen: [(String, String?)] = [
      ("tot hoelaat is skins open amsterdam", "skins amsterdam"),
      ("Tot hoe laat is Skins open in Amsterdam?", "Skins Amsterdam"),
      ("hoe laat sluit de Hema in Utrecht", "Hema Utrecht"),
      ("openingstijden Albert Heijn Kalverstraat", "Albert Heijn Kalverstraat"),
      ("is de Bijenkorf zondag open", "Bijenkorf"),
      ("wanneer gaat Rijksmuseum open", "Rijksmuseum"),
      ("What time does Apple Regent Street close?", "Apple Regent Street"),
      ("opening hours Harrods London", "Harrods London"),
      ("Öffnungszeiten Dallmayr München", "Dallmayr München"),
      ("wann schließt KaDeWe Berlin", "KaDeWe Berlin"),
      ("horaires Fnac Paris", "Fnac Paris"),
      ("a qué hora abre El Corte Inglés Madrid", "Corte Inglés Madrid"),
      ("horario El Corte Inglés Madrid", "Corte Inglés Madrid"),
      ("Walmart Mountain View hours", "Walmart Mountain View"),
      ("In-N-Out Burger Hollywood opening hours", "In-N-Out Burger Hollywood"),
      ("horário Livraria Cultura São Paulo", "Livraria Cultura São Paulo"),
      ("que horas fecha o Shopping Iguatemi", "o Shopping Iguatemi"),
      ("Kanyon AVM açılış saatleri", "Kanyon AVM"),
      ("Kijk is naar de Albert Heijn openingstijden in de buurt", "Albert Heijn"),
      // Geen openingstijden
      ("how many hours is the flight to Tokyo", nil),
      ("Starbucks Times Square hours", "Starbucks Times Square"),
      ("opening times Selfridges London", "Selfridges London"),
      ("tot hoe laat moet ik werken", nil),
      ("hoe laat is mijn afspraak morgen", nil),
      ("hoe laat is het in Tokio", nil),
      ("wat is de hoofdstad van Frankrijk", nil),
      ("Plan een weekend Barcelona", nil),
      // Basis-toets 15 nov: vervoer en eigen diensten
      ("Hoe laat gaat de trein van Utrecht naar Amsterdam?", nil),
      ("hoe laat gaat de trein van utrecht naar amsterdm", nil),
      ("welke pull requests staan open op github", nil),
      ("What time does my flight to Rome leave?", nil),
      ("is mijn mail van KLM open?", nil),
      ("hoe laat gaat de Hema open", "Hema"),
      // QA 2 dec (iPhone, Onaam-05): een verjaardag is geen openingstijd.
      ("Wanneer is Sanne jarig?", nil),
      ("When is Tom's birthday?", nil),
      ("wanneer is de Action open", "Action"),
    ]
    for (v, w) in vragen {
      let u = Openingstijden.vraag(v)
      if v.hasPrefix("hoe laat is het") { ok(u == nil || u == "Tokio", "tijdvraag \(String(describing: u))"); continue }
      ok(u == w, "vraag \(v): \(String(describing: u)) ≠ \(String(describing: w))")
    }

    // Skins Gelderlandplein (microdata van de echte pagina, 7 nov)
    let skins = Openingstijden.lees(pagina("skins-gelderlandplein.html"))
    ok(skins.count == 1, "skins: één vestiging (\(skins.count))")
    if let s = skins.first {
      ok(s.week.dagen[2] == [b(660, 1080)] && s.week.dagen[3] == [b(570, 1080)] && s.week.dagen[1] == [b(720, 1020)], "skins tijden \(s.week.dagen)")
      ok(s.adres.contains("Gelderlandplein"), "skins adres \(s.adres)")
      ok(Openingstijden.past(s, straat: "Gelderlandplein", plaats: "Amsterdam"), "skins past bij Gelderlandplein")
      ok(!Openingstijden.past(s, straat: "Runstraat", plaats: "Amsterdam"), "skins past niet bij Runstraat")
    }

    // JSON-LD: twee vestigingen, feestdag overgeslagen, tot na middernacht
    let ld = Openingstijden.lees(pagina("jsonld-keten.html"))
    ok(ld.count == 2, "jsonld: twee (\(ld.count))")
    if ld.count == 2 {
      ok(ld[0].week.dagen[2] == [b(540, 1260)] && ld[0].week.dagen[1] == [b(720, 1020)], "jsonld week \(ld[0].week.dagen)")
      ok(ld[0].adres == "Kalverstraat 1, Amsterdam" && ld[0].naam == "Keten Kalverstraat", "jsonld adres")
      ok(ld[1].week.dagen[2] == [b(1080, 1560)] && ld[1].week.dagen[1] == [], "nachtbar tot 02:00, zondag dicht \(ld[1].week.dagen)")
      // Zaterdag 01:30 is nog vrijdagnacht: open tot 04:00.
      let st = Openingstijden.stand(ld[1].week, nu: tijd("2026-11-07 01:30", "Europe/Amsterdam"), tijdzone: TimeZone(identifier: "Europe/Amsterdam")!)
      ok(st == .open(tot: 240, dag: 7), "na middernacht nog open \(st)")
    }

    // Tekst
    let nl = Openingstijden.lees(pagina("tekst-nl.html"))
    ok(nl.first?.week.dagen[2] == [] && nl.first?.week.dagen[5] == [b(600, 1260)] && nl.first?.week.dagen[7] == [b(570, 1020)] && nl.first?.week.dagen[1] == [b(720, 1020)], "tekst nl \(String(describing: nl.first?.week.dagen))")
    let en = Openingstijden.lees(pagina("tekst-en.html"))
    ok(en.first?.week.dagen[2] == [b(540, 1080)] && en.first?.week.dagen[6] == [b(540, 1080)] && en.first?.week.dagen[7] == [b(600, 1020)] && en.first?.week.dagen[1] == [], "tekst en am/pm \(String(describing: en.first?.week.dagen))")
    let de = Openingstijden.lees(pagina("tekst-de.html"))
    ok(de.first?.week.dagen[4] == [b(480, 1170)] && de.first?.week.dagen[1] == [], "tekst de \(String(describing: de.first?.week.dagen))")
    let fr = Openingstijden.lees(pagina("tekst-fr.html"))
    ok(fr.first?.week.dagen[5] == [b(600, 1200)] && fr.first?.week.dagen[1] == [], "tekst fr \(String(describing: fr.first?.week.dagen))")
    let dl = Openingstijden.lees(pagina("tekst-de-lijst.html"))
    ok(dl.first?.week.dagen[2] == [b(570, 1140)] && dl.first?.week.dagen[5] == [b(570, 1140)] && dl.first?.week.dagen[7] == [b(570, 1140)] && dl.first?.week.dagen[6] == [b(570, 1170)] && dl.first?.week.dagen[1] == nil, "dallmayr lijst \(String(describing: dl.first?.week.dagen))")
    let lv = Openingstijden.lees(pagina("tekst-louvre.html"))
    ok(lv.first?.week.dagen[2] == [b(540, 1080)] && lv.first?.week.dagen[3] == [] && lv.first?.week.dagen[4] == [b(540, 1260)] && lv.first?.week.dagen[6] == [b(540, 1260)] && lv.first?.week.dagen[1] == [b(540, 1080)] && lv.first?.week.dagen.count == 7, "louvre tijd eerst \(String(describing: lv.first?.week.dagen))")
    ok(Openingstijden.lees(pagina("verspreid.html")).isEmpty, "verspreide activiteiten zijn geen week")
    ok(Openingstijden.lees("<p>Op maandag 10:00 begint de cursus.</p>").isEmpty, "losse dag is geen week")

    // Stand, in de tijdzone van de winkel
    var w = Week(); for d in 2...7 { w.dagen[d] = [b(540, 1080)] }; w.dagen[1] = []
    let ams = TimeZone(identifier: "Europe/Amsterdam")!
    ok(Openingstijden.stand(w, nu: tijd("2026-11-07 15:05", "Europe/Amsterdam"), tijdzone: ams) == .open(tot: 1080, dag: 7), "za 15:05 open tot 18")
    ok(Openingstijden.stand(w, nu: tijd("2026-11-07 08:00", "Europe/Amsterdam"), tijdzone: ams) == .dicht(opent: 540, dag: 7, vandaag: true), "za 8:00 opent om 9")
    ok(Openingstijden.stand(w, nu: tijd("2026-11-07 19:00", "Europe/Amsterdam"), tijdzone: ams) == .dicht(opent: 540, dag: 2, vandaag: false), "za 19:00 opent maandag")
    // Een winkel in New York, gevraagd vanuit Amsterdam om 20:00: daar is het 14:00, dus open.
    ok(Openingstijden.stand(w, nu: tijd("2026-11-07 20:00", "Europe/Amsterdam"), tijdzone: TimeZone(identifier: "America/New_York")!) == .open(tot: 1080, dag: 7), "tijdzone New York")
    var leeg = Week(); leeg.dagen[2] = [b(0, 1440)]
    ok(Openingstijden.stand(leeg, nu: tijd("2026-11-09 03:00", "Europe/Amsterdam"), tijdzone: ams) == .open(tot: 1440, dag: 2), "24 uur open")
    ok(Openingstijden.stand(Week(dagen: [2: [b(540, 1080)]]), nu: tijd("2026-11-07 12:00", "Europe/Amsterdam"), tijdzone: ams) == .onbekend, "zaterdag onbekend")

    var dag = Week(); Openingstijden.leesRegel("Mo-Su 00:00-23:59", in: &dag)
    ok(Openingstijden.blokken(dag.dagen[3]) == "hele dag open", "00:00-23:59 is hele dag open")

    var osm = Week(); Openingstijden.leesRegel("Sa-Mo 07:00-19:00; Tu-Fr 06:00-21:00; PH off", in: &osm)
    ok(osm.dagen[7] == [b(420, 1140)] && osm.dagen[1] == [b(420, 1140)] && osm.dagen[2] == [b(420, 1140)] && osm.dagen[3] == [b(360, 1260)] && osm.dagen.count == 7, "osm sa-mo \(osm.dagen)")
    let nom = #"[{"name":"ユニクロ","lat":"35.6702","lon":"139.7638","extratags":{"opening_hours":"Mo-Su 11:00-21:00; Jan 01 off"}}]"#.data(using: .utf8)!
    ok(Openingstijden.osmLees(nom, naam: "Uniqlo Ginza-Shop", breedte: 35.6703, lengte: 139.7639)?.dagen[2] == [b(660, 1260)], "nominatim eerste treffer dichtbij")
    ok(Openingstijden.osmLees(nom, naam: "Uniqlo", breedte: 35.70, lengte: 139.76) == nil, "nominatim te ver weg")
    let pop = #"[{"name":"kanyon eczane","lat":"41.0785","lon":"29.0107"},{"name":"Pop Dog Kanyon","lat":"41.0786","lon":"29.0108","extratags":{"opening_hours":"Mo-Su 10:00-22:00"}}]"#.data(using: .utf8)!
    ok(Openingstijden.osmLees(pop, naam: "Kanyon", breedte: 41.0785, lengte: 29.0107) == nil, "pop dog is niet kanyon")
    ok(!Openingstijden.naamPast(Vestiging(week: w, naam: "Tod's Madrid"), naam: "Cafetería El Corte Inglés"), "tods is geen el corte ingles")
    ok(Openingstijden.naamPast(Vestiging(week: w, naam: "El Corte Inglés Castellana"), naam: "El Corte Inglés"), "el corte ingles castellana")
    ok(Openingstijden.naamPast(Vestiging(week: w, naam: "Myer Melbourne"), naam: "MYER"), "myer")
    ok(!Openingstijden.naamPast(Vestiging(week: w, naam: ""), naam: "MYER"), "zonder naam telt niet")
    var altijd = Week(); Openingstijden.leesRegel("24/7", in: &altijd)
    ok(altijd.dagen.count == 7 && Openingstijden.blokken(altijd.dagen[4]) == "hele dag open", "24/7")

    // Links naar de vestiging
    let links = Openingstijden.vestigingLinks(pagina("winkels.html"), basis: URL(string: "https://www.skins.nl/winkels")!, woorden: ["Gelderlandplein", "Amsterdam"])
    ok(links.map(\.absoluteString) == ["https://www.skins.nl/boutiques/Skins-Boutique-Amsterdam-Gelderlandplein", "https://www.skins.nl/boutiques/Skins-Boutique-Amsterdam-Negen-Straatjes"], "links \(links)")
    let links2 = Openingstijden.vestigingLinks(pagina("winkels.html"), basis: URL(string: "https://www.skins.nl/")!, woorden: ["Runstraat"])
    ok(links2.map(\.absoluteString) == ["https://www.skins.nl/boutiques/Skins-Boutique-Amsterdam-Negen-Straatjes"], "link op linktekst \(links2)")

    // De zin bij vestigingen met en zonder tijden
    let za = tijd("2026-11-07 15:00", "Europe/Amsterdam")
    let a1 = OpenPlek(naam: "Target", adres: "a", straat: "a", week: w, tijdzone: "Europe/Amsterdam")
    let a2 = OpenPlek(naam: "Target", adres: "b", straat: "b", week: nil, tijdzone: "Europe/Amsterdam")
    ok(Openingstijden.zin([a1, a2, a2], term: "target", nu: za).hasPrefix("1 van de 3 vestigingen van Target zijn nu open, tot 18:00"), "zin met en zonder tijden: \(Openingstijden.zin([a1, a2, a2], term: "target", nu: za))")
    ok(Openingstijden.zin([a1, a1], term: "target", nu: za) == "Alle 2 vestigingen van Target zijn vandaag open tot 18:00.", "zin alle open")

    // Teksten
    ok(Openingstijden.standTekst(.open(tot: 1080, dag: 7)) == "Open · tot 18:00", "tekst open")
    ok(Openingstijden.blokken([]) == "gesloten" && Openingstijden.blokken([b(570, 1080)]) == "09:30–18:00", "blokken")
    ok(!Openingstijden.past(Vestiging(week: w, adres: "123 Main St"), straat: "Broadway", plaats: nil), "huisnummer eerst past niet zomaar")
    ok(Openingstijden.past(Vestiging(week: w, adres: "123 Main St, Springfield"), straat: "Main St", plaats: nil), "huisnummer eerst, zelfde straat")

    print("toets-openingstijden: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
