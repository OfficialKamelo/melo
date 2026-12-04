// Toetst Gedeeld/Reizen.swift: herkennen, data, personen, tijd, steden, de links op de kaarten en de zin. Op de Mac, zonder
// netwerk en zonder model. Draaien: sh toets-reizen.sh
import Foundation

@main struct ToetsReizen {
  static var goed = 0, fout = 0
  static func ok(_ c: Bool, _ naam: String) { if c { goed += 1 } else { fout += 1; print("FOUT: \(naam)") } }
  static func d(_ s: String) -> Date { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; return f.date(from: s)! }
  static func iso(_ x: Date?) -> String { x.map(Reizen.iso) ?? "-" }

  static func main() {
    // Woensdag 4 november 2026, 12:00.
    let nu = d("2026-11-04").addingTimeInterval(12 * 3600)
    func h(_ t: String) -> ReisVraag? { Reizen.herken(t, nu: nu) }
    func m(_ t: String) -> ReisVraag { if let v = h(t) { return v }; ok(false, "niet herkend: \(t)"); return ReisVraag(soort: .reis) }

    // Soorten
    let soorten: [(String, ReisVraag.Soort?)] = [
      ("Plan een weekend Barcelona van 14 tot 16 november met z'n tweeën", .reis),
      ("plan een trip naar Rome", .reis),
      ("Kun je een stedentrip naar Lissabon regelen in december?", .reis),
      ("zoek een vlucht naar Málaga op 20 december", .vlucht),
      ("boek vliegtickets van Eindhoven naar Porto 3 tot 10 januari voor 4 personen", .vlucht),
      ("vlucht naar New York 12 dec", .vlucht),
      ("boek een hotel in Parijs voor 3 nachten vanaf 12 december", .hotel),
      ("ik heb een hotel nodig in Utrecht morgen", .hotel),
      ("reserveer een tafel bij De Kas vrijdag om half 8 voor 4", .tafel),
      ("Reserveer een tafeltje voor 2 bij Rijks in Amsterdam morgen om 19:00", .tafel),
      ("kun je een etentje boeken bij Ciel Bleu zaterdag om 8 uur", .tafel),
      ("book a table at Moeders tomorrow at 7 for 3", .tafel),
      ("plan a trip to Paris next weekend", .reis),
      // Geen boeking: naar de chat.
      ("waar is KL1234?", nil),
      ("is mijn vlucht van morgen op tijd?", nil),
      ("hoe lang is de vlucht naar New York", nil),
      ("wat mag ik meenemen in mijn handbagage", nil),
      ("vliegen is slecht voor het klimaat", nil),
      ("ons weekend in Barcelona was geweldig", nil),
      ("goede pizza in Utrecht", nil),
      ("hotel in Rome", nil),
      ("wat is het lekkerste restaurant in Utrecht?", nil),
      ("plan deze week drie keer sporten", nil),
      ("tips voor Barcelona", nil),
    ]
    for (t, s) in soorten { ok(h(t)?.soort == s, "soort \(t): \(String(describing: h(t)?.soort)) ≠ \(String(describing: s))") }

    // Data
    var v = m("Plan een weekend Barcelona van 14 tot 16 november met z'n tweeën")
    ok(v.naar?.code == "BCN" && iso(v.heen) == "2026-11-14" && iso(v.terug) == "2026-11-16" && v.personen == 2, "bcn data \(iso(v.heen)) \(iso(v.terug)) \(String(describing: v.personen))")
    v = m("boek vliegtickets van Eindhoven naar Porto 3 tot 10 januari voor 4 personen")
    ok(v.van.code == "EIN" && v.vanGenoemd && v.naar?.code == "OPO" && iso(v.heen) == "2027-01-03" && iso(v.terug) == "2027-01-10" && v.personen == 4, "porto \(v.van.naam) \(iso(v.heen)) \(iso(v.terug))")
    v = m("boek een hotel in Parijs voor 3 nachten vanaf 12 december")
    ok(v.naar?.naam == "Parijs" && iso(v.heen) == "2026-12-12" && iso(v.terug) == "2026-12-15" && v.personen == nil, "parijs 3 nachten \(iso(v.terug)) \(String(describing: v.personen))")
    v = m("ik heb een hotel nodig in Utrecht morgen")
    ok(iso(v.heen) == "2026-11-05" && iso(v.terug) == "2026-11-06", "hotel morgen één nacht")
    v = m("plan een weekendje Praag")
    ok(iso(v.heen) == "2026-11-06" && iso(v.terug) == "2026-11-08", "dit weekend vr-zo \(iso(v.heen)) \(iso(v.terug))")
    v = m("plan een lang weekend Kopenhagen")
    ok(iso(v.heen) == "2026-11-06" && iso(v.terug) == "2026-11-09", "lang weekend vr-ma")
    v = m("plan volgend weekend een trip naar Berlijn")
    ok(iso(v.heen) == "2026-11-13" && iso(v.terug) == "2026-11-15", "volgend weekend \(iso(v.heen))")
    v = m("zoek een vlucht naar Málaga op 20 december")
    ok(v.naar?.code == "AGP" && iso(v.heen) == "2026-12-20" && v.terug == nil, "malaga enkele reis")
    v = m("plan een reis naar Lissabon van 28 dec tot 3 jan")
    ok(iso(v.heen) == "2026-12-28" && iso(v.terug) == "2027-01-03", "over de jaargrens \(iso(v.terug))")
    v = m("plan een trip naar Rome van vrijdag tot maandag")
    ok(iso(v.heen) == "2026-11-06" && iso(v.terug) == "2026-11-09", "vrijdag tot maandag")
    v = m("plan een reis naar Wenen op 2 november voor een week")
    ok(iso(v.heen) == "2027-11-02" && iso(v.terug) == "2027-11-09", "voorbij = volgend jaar, een week \(iso(v.heen)) \(iso(v.terug))")
    v = m("plan een trip naar Athene 5 dagen vanaf 1 mei")
    ok(iso(v.heen) == "2027-05-01" && iso(v.terug) == "2027-05-05", "5 dagen = 4 nachten")
    v = m("plan een trip naar Rome")
    ok(v.heen == nil && v.terug == nil, "geen datum")

    // Tafel: naam, tijd, personen, dag
    v = m("reserveer een tafel bij De Kas vrijdag om half 8 voor 4")
    ok(v.restaurant == "De Kas" && v.uur == 19 && v.minuut == 30 && v.personen == 4 && iso(v.heen) == "2026-11-06", "de kas \(String(describing: v.restaurant)) \(String(describing: v.uur)):\(v.minuut)")
    v = m("Reserveer een tafeltje voor 2 bij Rijks in Amsterdam morgen om 19:00")
    ok(v.restaurant == "Rijks" && v.naar?.naam == "Amsterdam" && v.uur == 19 && v.personen == 2 && iso(v.heen) == "2026-11-05", "rijks \(String(describing: v.restaurant))")
    v = m("kun je een etentje boeken bij Ciel Bleu zaterdag om 8 uur")
    ok(v.restaurant == "Ciel Bleu" && v.uur == 20 && iso(v.heen) == "2026-11-07", "ciel bleu 20:00")
    v = m("reserveer een brunch bij Bakers & Roasters zondag om 11 uur voor 3")
    ok(v.uur == 11 && v.restaurant == "Bakers & Roasters" && v.personen == 3, "brunch blijft 11:00 \(String(describing: v.uur)) \(String(describing: v.restaurant))")
    v = m("reserveer vanavond een tafel voor 2")
    ok(v.restaurant == nil && v.naar == nil && iso(v.heen) == "2026-11-04", "vanavond zonder naam")
    ok(Reizen.kaarten(v).isEmpty && Reizen.zin(v).contains("welk restaurant"), "zonder naam: vraag")
    v = m("plan een etentje volgende vrijdag om 19:30 bij Rijks")
    ok(iso(v.heen) == "2026-11-13", "volgende vrijdag op woensdag = over 9 dagen? \(iso(v.heen))")

    // Personen
    ok(Reizen.personen("met mijn vriendin naar parijs") == 2, "met vriendin")
    ok(Reizen.personen("voor 3 nachten") == nil, "3 nachten is geen 3 personen")
    ok(Reizen.personen("met z'n vieren") == 4, "z'n vieren")
    ok(Reizen.personen("voor 14 november") == nil, "datum is geen personen")

    // Kaarten en links
    v = m("Plan een weekend Barcelona van 14 tot 16 november met z'n tweeën")
    var k = Reizen.kaarten(v)
    ok(k.map(\.soort) == [.vlucht, .hotel, .agenda], "reis: vlucht, hotel, agenda \(k.map(\.soort))")
    let g = k[0].url!.absoluteString.removingPercentEncoding!
    ok(g.hasPrefix("https://www.google.com/travel/flights") && g.contains("Flights from AMS to BCN on 2026-11-14 through 2026-11-16 2 adults"), "google flights \(g)")
    ok(k[0].tweedeURL?.absoluteString == "https://www.skyscanner.nl/transport/vluchten/ams/bcn/261114/261116/?adultsv2=2&cabinclass=economy&rtn=1", "skyscanner \(k[0].tweedeURL?.absoluteString ?? "-")")
    let bk = k[1].url!.absoluteString
    ok(bk.contains("booking.com") && bk.contains("ss=Barcelona") && bk.contains("checkin=2026-11-14") && bk.contains("checkout=2026-11-16") && bk.contains("group_adults=2"), "booking \(bk)")
    ok(k[2].heleDag && iso(k[2].begin) == "2026-11-14" && iso(k[2].eind) == "2026-11-17" && k[2].agendaTitel == "Reis naar Barcelona", "agenda hele dagen t/m zondag")
    ok(Reizen.zin(v).contains("klaargezet") && Reizen.zin(v).contains("zelf"), "zin: klaargezet en zelf boeken")

    v = m("plan een trip naar Parijs met de trein van 14 tot 16 november")
    k = Reizen.kaarten(v)
    ok(k.map(\.soort) == [.trein, .hotel, .agenda], "parijs met trein: geen vlucht \(k.map(\.soort))")
    v = m("plan een weekendje Londen")
    ok(Reizen.kaarten(v).map(\.soort) == [.vlucht, .trein, .hotel, .agenda], "londen: vlucht en trein")
    v = m("plan een weekend weg naar Maastricht")
    ok(!Reizen.kaarten(v).contains { $0.soort == .vlucht }, "binnenland: geen vlucht")
    v = m("zoek een vlucht naar Málaga op 20 december")
    k = Reizen.kaarten(v)
    ok(k.map(\.soort) == [.vlucht, .agenda] && k[0].url!.absoluteString.removingPercentEncoding!.contains("one way"), "vlucht: enkele reis")
    v = m("vlucht naar Bergamo 12 dec")
    k = Reizen.kaarten(v)
    ok(v.naar?.naam == "Bergamo" && k[0].tweedeURL == nil && k[0].url!.absoluteString.removingPercentEncoding!.contains("to Bergamo"), "onbekende stad: wel Google, geen Skyscanner")
    v = m("plan een trip naar Rome")
    ok(Reizen.zin(v).contains("Voor welke data"), "zonder data: vraag")
    ok(Reizen.kaarten(v)[0].regel.contains("datum kies je daar"), "zonder data: eerlijk op de kaart")
    v = m("plan een reis")
    ok(v.naar == nil && Reizen.kaarten(v).isEmpty && Reizen.zin(v).contains("Waar wil je heen"), "zonder bestemming: vraag")

    v = m("reserveer een tafel bij De Kas vrijdag om half 8 voor 4")
    k = Reizen.kaarten(v)
    ok(k.map(\.soort) == [.tafel, .agenda], "tafel + agenda")
    ok(k[0].kopieer == "Hallo, ik wil graag een tafel reserveren voor 4 personen op vrijdag 6 november om 19:30. Kan dat?", "bericht: \(k[0].kopieer ?? "-")")
    ok(k[0].url?.scheme == "maps", "reserveer opent Kaarten")
    ok(!k[1].heleDag && k[1].eind!.timeIntervalSince(k[1].begin!) == 7200 && k[1].agendaTitel == "Eten bij De Kas", "agenda 2 uur")
    v = m("reserveer een tafel bij De Kas")
    ok(Reizen.kaarten(v).map(\.soort) == [.tafel] && Reizen.zin(v).contains("Welke dag"), "tafel zonder tijd: vraag, geen agenda")

    // Niets in de links behalve bestemming, data en aantal (geen naam, geen tekst van de gebruiker).
    v = m("Plan een weekend Barcelona met mijn vriendin Sanne van 14 tot 16 november")
    let alles = Reizen.kaarten(v).compactMap { $0.url?.absoluteString.removingPercentEncoding }.joined()
    ok(!alles.lowercased().contains("sanne") && !alles.contains("vriendin"), "geen persoonlijke woorden in de links")

    // Weekend op zaterdag 7 november
    let za = d("2026-11-07").addingTimeInterval(15 * 3600)
    var w = Reizen.herken("plan een lang weekend Londen", nu: za)!
    ok(iso(w.heen) == "2026-11-13" && iso(w.terug) == "2026-11-16", "op zaterdag: volgend weekend \(iso(w.heen))")
    w = Reizen.herken("plan dit weekend een trip naar Antwerpen", nu: za)!
    ok(iso(w.heen) == "2026-11-07" && iso(w.terug) == "2026-11-08", "dit weekend op zaterdag: vandaag tot zondag")
    w = Reizen.herken("plan volgend weekend een trip naar Antwerpen", nu: za)!
    ok(iso(w.heen) == "2026-11-13", "volgend weekend op zaterdag")

    // Aanvullen na de vraag van Melo
    v = m("plan een trip naar Rome")
    var a = Reizen.aanvulling("14 tot 17 november, met z'n drieën", op: v, nu: nu)
    ok(a.map { iso($0.heen) == "2026-11-14" && iso($0.terug) == "2026-11-17" && $0.personen == 3 } == true, "aanvulling data en personen")
    a = Reizen.aanvulling("vanaf 20 november", op: a!, nu: nu)
    ok(a.map { iso($0.heen) == "2026-11-20" && iso($0.terug) == "2026-11-23" } == true, "nieuwe vertrekdag, zelfde lengte \(iso(a?.terug))")
    v = m("plan een reis")
    ok(Reizen.aanvulling("naar Lissabon", op: v, nu: nu)?.naar?.code == "LIS", "aanvulling bestemming")
    v = m("reserveer een tafel bij De Kas")
    a = Reizen.aanvulling("zaterdag om 8 uur", op: v, nu: nu)
    ok(a.map { $0.uur == 20 && iso($0.heen) == "2026-11-07" } == true, "aanvulling tafel tijd")
    ok(Reizen.kaarten(a!).map(\.soort) == [.tafel, .agenda], "na aanvulling ook agenda")
    ok(Reizen.aanvulling("dank je!", op: v, nu: nu) == nil, "bedankje is geen aanvulling")
    ok(Reizen.aanvulling("wat is de hoofdstad van Spanje?", op: v, nu: nu) == nil, "andere vraag is geen aanvulling")
    // Gaat naar plan of de chat, niet naar reizen
    ok(h("You have dinner at 6 PM.") == nil, "dinner at 6 is geen restaurant")
    ok(h("ik wil dit weekend naar mijn ouders") == nil, "naar je ouders is geen reis om te boeken")
    ok(m("reserveer een tafel bij 't Schiereiland zaterdag om 7 uur").restaurant == "'t Schiereiland", "'t als naam")
    ok(h("plan een lunch met Sanne morgen om 12") == nil, "lunch met iemand is een afspraak")
    ok(h("zet een etentje bij mijn moeder in de agenda zondag") == nil, "bij mijn moeder is geen restaurant")

    // Van de iPhone van Robin (7 nov)
    v = m("Book a tabel for two at troef amsterdam")
    ok(v.soort == .tafel && v.restaurant == "Troef" && v.naar?.naam == "Amsterdam" && v.personen == 2, "tabel troef amsterdam \(v.soort) \(String(describing: v.restaurant)) \(String(describing: v.naar?.naam))")
    v = m("Haal voor mij een ticket voor Rijksmuseum 12 december")
    ok(v.soort == .ticket && v.restaurant == "Rijksmuseum" && iso(v.heen) == "2026-12-12", "ticket rijksmuseum \(v.soort) \(String(describing: v.restaurant))")
    ok(Reizen.kaarten(v).map(\.soort) == [.ticket, .agenda] && Reizen.zin(v).contains("kaartjes voor Rijksmuseum"), "ticket kaarten en zin")
    v = m("koop 2 kaartjes voor de Efteling zaterdag")
    ok(v.soort == .ticket && v.restaurant == "Efteling" && v.personen == 2 && iso(v.heen) == "2026-11-07", "efteling \(String(describing: v.restaurant)) \(String(describing: v.personen))")
    v = m("get tickets for the Van Gogh Museum on Friday")
    ok(v.soort == .ticket && v.restaurant == "Van Gogh Museum", "van gogh \(String(describing: v.restaurant))")
    ok(h("koop een treinkaartje naar Utrecht") == nil, "treinkaartje is geen ticket")
    ok(h("boek een ticket naar Barcelona")?.soort != .ticket, "ticket naar een stad is reizen")
    ok(h("reserveer een tafel bij mijn moeder") == nil || h("reserveer een tafel bij mijn moeder")?.restaurant == nil, "bij mijn moeder is geen restaurant")

    print("toets-reizen: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
