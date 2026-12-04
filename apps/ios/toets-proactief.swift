// Toetst Gedeeld/Vlucht.swift en Gedeeld/ProactiefRegels.swift: vluchtnummers herkennen, Schiphol en adsb.lol lezen, volgen
// (elke verandering één keer), de dagstart (wanneer, wat, hooguit één per dag, zomertijd) en de regenmelding (wanneer wel,
// wanneer niet). Op de Mac, zonder netwerk, zonder model. Draaien: sh toets-proactief.sh
// toets-proactief/: adsb-lucht.json en adsb-leeg.json zijn echte antwoorden van api.adsb.lol (8 nov 2026, ingekort);
// adsb-grond/oud en alle schiphol-*.json zijn nagemaakt in de vorm van die diensten (Schiphol: Public Flight API v4).
import Foundation

@main struct ToetsProactief {
  static var goed = 0, fout = 0
  static func ok(_ c: Bool, _ naam: String) { if c { goed += 1 } else { fout += 1; print("FOUT: \(naam)") } }
  static func lees(_ n: String) -> Data { (try? Data(contentsOf: URL(fileURLWithPath: "toets-proactief/" + n))) ?? Data() }
  static var ams: Calendar = { var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!; return k }()
  static func t(_ s: String, _ k: Calendar = ams) -> Date {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = k.timeZone; f.dateFormat = "yyyy-MM-dd HH:mm"
    return f.date(from: s)!
  }

  static func main() {
    NSTimeZone.default = TimeZone(identifier: "Europe/Amsterdam")!
    herkennen()
    bronnen()
    volgen()
    dagstart()
    regen()
    regenTijd()
    print("toets-proactief: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }

  // MARK: vluchtnummers

  static func herkennen() {
    let wel: [(String, String)] = [
      ("KL1234", "KL1234"), ("kl 1234", "KL1234"), ("KLM1234", "KL1234"), ("HV 5131", "HV5131"), ("vlucht KL 1234 morgen", "KL1234"),
      ("waar is de vlucht van Transavia HV6123", "HV6123"), ("volg KL1234", "KL1234"), ("Is BA 431 op tijd?", "BA431"),
      ("is mijn vlucht U2 1234 vertraagd", "U21234"), ("track flight LH 993", "LH993"), ("Wo ist der Flug LH993?", "LH993"),
      ("Flight KL 641 Amsterdam - New York", "KL641"), ("TRA5131", "HV5131"), ("klm 1001", "KL1001"),
    ]
    for (zin, naam) in wel { ok(Vlucht.herken(zin)?.naam == naam, "herken \(zin) → \(naam), kreeg \(Vlucht.herken(zin)?.naam ?? "niets")") }
    let niet = ["A4", "BTW 21", "PSV 2", "bus 22", "spoor 5b", "1234 AB", "postcode 1234 AB", "neem de A4 richting Den Haag", "PSV 2 Ajax 1",
                "at 12 I'm free", "we spreken om 12 af", "or 15 if you want", "het kost 25 euro", "ik ben er om 9", "CO2 uitstoot",
                "Zet MELOTEST Kapper op de 3e om 2 uur", "ik loop 10 km", "bel me op 0612345678", "kamer B12", "MP3 speler"]
    for zin in niet { ok(Vlucht.herken(zin) == nil, "geen vlucht: \(zin), kreeg \(Vlucht.herken(zin)?.naam ?? "")") }

    // Vragen
    ok(Vlucht.vraag("volg KL1234") == .nummer(VluchtNummer(iata: "KL", nummer: 1234), dag: nil), "volg KL1234")
    ok(Vlucht.vraag("is KL1234 morgen op tijd?") == .nummer(VluchtNummer(iata: "KL", nummer: 1234), dag: 1), "KL1234 morgen")
    ok(Vlucht.vraag("waar is KL1234") != nil, "waar is KL1234")
    ok(Vlucht.vraag("KL1234") != nil, "alleen het nummer")
    ok(Vlucht.vraag("is mijn vlucht op tijd") == .mijn(dag: nil), "mijn vlucht op tijd")
    ok(Vlucht.vraag("is mijn vlucht van morgen op tijd?") == .mijn(dag: 1), "mijn vlucht morgen")
    ok(Vlucht.vraag("is my flight delayed?") == .mijn(dag: nil), "my flight delayed")
    ok(Vlucht.vraag("Ist mein Flug pünktlich?") == .mijn(dag: nil), "mein Flug pünktlich")
    ok(Vlucht.vraag("zoek een vlucht naar Málaga op 20 december") == nil, "boekvraag blijft bij Reizen")
    ok(Vlucht.vraag("boek KL1234 voor mij") == nil, "boeken is niet volgen")
    ok(Vlucht.vraag("mijn vlucht was echt fijn") == nil, "geen statusvraag")
    ok(Vlucht.vraag("Mijn vlucht van Amsterdam naar Lissabon kwam 4 uur te laat aan. Waar heb ik recht op?") == nil, "compensatie achteraf is geen volgvraag")
    ok(Vlucht.vraag("KL1234 was gisteren vertraagd, krijg ik compensatie?") == nil, "achteraf met nummer")
    ok(Vlucht.vraag("Hoe laat landt mijn vlucht in New York?") == .mijn(dag: nil), "hoe laat landt mijn vlucht")
    ok(Vlucht.vraag("wat is de hoofdstad van Spanje") == nil, "gewone vraag")
    ok(Vlucht.vraag("Zet vrijdag 15:00 tandarts erin") == nil, "afspraak")

    // Agenda
    let k = Vlucht.uitAgenda(titel: "Flight KL 1234 Amsterdam - Barcelona", notitie: "", plek: "AMS → BCN", begin: t("2026-11-09 10:05"), eind: t("2026-11-09 12:20"))
    ok(k?.nummer.naam == "KL1234" && k?.van == "AMS" && k?.naar == "BCN" && k?.datum == "2026-11-09", "agenda KLM: \(String(describing: k))")
    ok(Vlucht.uitAgenda(titel: "Vlucht naar Málaga", notitie: "HV 5131 AMS-AGP", plek: "", begin: t("2026-11-12 06:40"), eind: t("2026-11-12 09:40"))?.nummer.naam == "HV5131", "agenda Transavia in notitie")
    ok(Vlucht.uitAgenda(titel: "Tandarts", notitie: "kamer B12", plek: "Oudegracht 12", begin: t("2026-11-09 10:00"), eind: t("2026-11-09 11:00")) == nil, "tandarts is geen vlucht")
    ok(VluchtNummer(iata: "KL", nummer: 1234).roepnaam == "KLM1234" && VluchtNummer(iata: "HV", nummer: 5131).roepnaam == "TRA5131", "roepnaam")
  }

  // MARK: Schiphol en adsb.lol

  static func bronnen() {
    let kl = VluchtNummer(iata: "KL", nummer: 1234), nu = t("2026-11-09 08:00")
    let g = Vlucht.schiphol(lees("schiphol-gepland.json"), nummer: kl, nu: nu)
    ok(g?.van == "AMS" && g?.naar == "BCN" && g?.fase == .gepland && g?.gate == nil && g?.vertraging == 0 && g?.terminal == "2", "schiphol gepland: \(String(describing: g))")
    ok(g.map { Vlucht.uur($0.vertrekGepland!) } == "10:05", "schiphol tijd in Amsterdamse tijd")
    let v = Vlucht.schiphol(lees("schiphol-vertraagd.json"), nummer: kl, nu: nu)
    ok(v?.vertraging == 25 && v?.gate == "D7" && v?.fase == .vertraagd, "schiphol vertraagd: \(String(describing: v?.vertraging)) \(String(describing: v?.fase))")
    ok(Vlucht.schiphol(lees("schiphol-geannuleerd.json"), nummer: kl, nu: nu)?.fase == .geannuleerd, "schiphol geannuleerd")
    let aan = Vlucht.schiphol(lees("schiphol-geland.json"), nummer: VluchtNummer(iata: "KL", nummer: 1236), nu: nu)
    ok(aan?.naar == "AMS" && aan?.van == "BCN" && aan?.fase == .geland && aan?.vertraging == 15, "schiphol aankomst geland: \(String(describing: aan))")
    ok(Vlucht.schiphol(lees("schiphol-gepland.json"), nummer: VluchtNummer(iata: "DL", nummer: 9604), nu: nu)?.nummer.naam == "DL9604", "codeshare DL9604")
    ok(Vlucht.schiphol(lees("schiphol-leeg.json"), nummer: kl, nu: nu) == nil, "schiphol leeg")
    ok(Vlucht.schiphol(lees("kapot.json"), nummer: kl, nu: nu) == nil, "schiphol kapot")
    ok(Vlucht.schiphol(Data(), nummer: kl, nu: nu) == nil, "schiphol niets")
    ok(Vlucht.schiphol(lees("schiphol-gepland.json"), nummer: VluchtNummer(iata: "KL", nummer: 999), nu: nu) == nil, "schiphol ander nummer")

    let l = Vlucht.adsb(lees("adsb-lucht.json"), roepnaam: "KLM133", nu: nu)
    ok(l != nil && l?.grond == false && (l?.hoogte ?? 0) > 1000, "adsb in de lucht (echt antwoord): \(String(describing: l))")
    ok(Vlucht.adsb(lees("adsb-grond.json"), roepnaam: "KLM1234", nu: nu)?.grond == true, "adsb op de grond")
    ok(Vlucht.adsb(lees("adsb-oud.json"), roepnaam: "KLM1234", nu: nu) == nil, "adsb signaal van 10 min oud telt niet")
    ok(Vlucht.adsb(lees("adsb-leeg.json"), roepnaam: "KLM1001", nu: nu) == nil, "adsb leeg (echt antwoord)")
    ok(Vlucht.adsb(lees("adsb-lucht.json"), roepnaam: "KLM1234", nu: nu) == nil, "adsb andere roepnaam")
    ok(Vlucht.adsb(lees("kapot.json"), roepnaam: "KLM133", nu: nu) == nil, "adsb kapot")

    // Samen: positie zonder Schiphol zegt in de lucht; met agenda alleen: gepland.
    let agenda = Vlucht.uitAgenda(titel: "KL 1234 AMS-BCN", notitie: "", plek: "", begin: t("2026-11-09 10:05"), eind: t("2026-11-09 12:20"))
    let s1 = Vlucht.samen(agenda: agenda, schiphol: nil, positie: nil, nummer: kl, datum: "2026-11-09", nu: nu)
    ok(s1.fase == .gepland && s1.bronnen == [.agenda], "alleen agenda: gepland")
    let lucht = VluchtPositie(lat: 48, lon: 3, hoogte: 34000, grond: false, snelheid: 440, gezien: nu)
    let s2 = Vlucht.samen(agenda: agenda, schiphol: nil, positie: lucht, nummer: kl, datum: "2026-11-09", nu: nu)
    ok(s2.fase == .inDeLucht && s2.bronnen.contains(.adsb), "agenda + positie: in de lucht")
    let s3 = Vlucht.samen(agenda: agenda, schiphol: v, positie: nil, nummer: kl, datum: "2026-11-09", nu: nu)
    ok(s3.gate == "D7" && s3.aankomstGepland != nil && s3.bronnen.first == .agenda && s3.bronnen.contains(.schiphol), "agenda + schiphol vult aan")
    let s4 = Vlucht.samen(agenda: nil, schiphol: nil, positie: nil, nummer: kl, datum: "2026-11-09", nu: nu)
    ok(s4.fase == .onbekend && s4.bronnen.isEmpty, "niets bekend: onbekend, niets verzonnen")
  }

  // MARK: volgen

  static func volgen() {
    let kl = VluchtNummer(iata: "KL", nummer: 1234), nu = t("2026-11-09 07:00")
    let begin = Vlucht.schiphol(lees("schiphol-gepland.json"), nummer: kl, nu: nu)!
    var w = VluchtWacht(stand: begin, sinds: nu)
    // Niets veranderd: geen melding.
    var u = Vlucht.wachtStap(w, nieuw: begin, nu: nu)
    ok(u.melding == nil && u.wacht != nil, "geen verandering, geen melding")
    // 0 → 25 min vertraging en gate D7: één melding met beide.
    let vt = Vlucht.schiphol(lees("schiphol-vertraagd.json"), nummer: kl, nu: nu)!
    u = Vlucht.wachtStap(w, nieuw: vt, nu: nu.addingTimeInterval(600))
    ok(u.melding?.contains("25 min") == true && u.melding?.contains("D7") == true, "vertraging + gate: \(u.melding ?? "-")")
    w = u.wacht!
    // Nog eens 25: geen tweede melding.
    u = Vlucht.wachtStap(w, nieuw: vt, nu: nu.addingTimeInterval(1200))
    ok(u.melding == nil, "zelfde vertraging geen tweede melding: \(u.melding ?? "-")")
    w = u.wacht!
    // Gatewissel D7 → D9 en boarding: melding met de wissel en boarding, vertraging niet opnieuw.
    let gw = Vlucht.schiphol(lees("schiphol-gatewissel.json"), nummer: kl, nu: nu)!
    u = Vlucht.wachtStap(w, nieuw: gw, nu: nu.addingTimeInterval(1800))
    ok(u.melding?.contains("Gatewissel") == true && u.melding?.contains("D9") == true && u.melding?.contains("Boarding") == true && u.melding?.contains("vertraging") == false, "gatewissel + boarding: \(u.melding ?? "-")")
    w = u.wacht!
    u = Vlucht.wachtStap(w, nieuw: gw, nu: nu.addingTimeInterval(2400))
    ok(u.melding == nil, "boarding niet twee keer")
    // Ophalen mislukt: niets verandert, geen melding.
    let mis = Vlucht.wachtStap(w, nieuw: nil, nu: nu.addingTimeInterval(2500))
    ok(mis.melding == nil && mis.wacht == w, "ophalen mislukt: wacht blijft")
    // Vertraging loopt op naar 45: wel een melding (15 min of meer erbij).
    var meer = gw; meer.vertrekVerwacht = t("2026-11-09 10:50")
    u = Vlucht.wachtStap(w, nieuw: meer, nu: nu.addingTimeInterval(2600))
    ok(u.melding?.contains("45 min") == true, "vertraging 25 → 45: \(u.melding ?? "-")")
    // Geannuleerd stopt het volgen.
    let cx = Vlucht.schiphol(lees("schiphol-geannuleerd.json"), nummer: kl, nu: nu)!
    u = Vlucht.wachtStap(w, nieuw: cx, nu: nu.addingTimeInterval(3000))
    ok(u.wacht == nil && u.melding?.contains("geannuleerd") == true, "geannuleerd stopt: \(u.melding ?? "-")")
    // Geland stopt het volgen.
    let kl6 = VluchtNummer(iata: "KL", nummer: 1236)
    let ld = Vlucht.schiphol(lees("schiphol-geland.json"), nummer: kl6, nu: nu)!
    var w6 = VluchtWacht(stand: ld, sinds: nu); w6.stand.fase = .inDeLucht
    u = Vlucht.wachtStap(w6, nieuw: ld, nu: t("2026-11-09 15:00"))
    ok(u.wacht == nil && u.melding?.contains("geland om 14:55") == true, "geland stopt: \(u.melding ?? "-")")
    // Lang na de landing zonder antwoord: de wacht stopt vanzelf.
    ok(Vlucht.wachtStap(w, nieuw: nil, nu: t("2026-11-10 08:00")).wacht == nil, "oud: stopt vanzelf")
    // Wanneer weer kijken: 3 uur voor vertrek, dan 90 min…
    let w0 = VluchtWacht(stand: begin, sinds: nu)
    ok(Vlucht.volgende(w0, nu: t("2026-11-09 06:00")).map(Vlucht.uur) == "07:05", "eerste kijkmoment 3 uur ervoor")
    ok(Vlucht.volgende(w0, nu: t("2026-11-09 08:00")).map(Vlucht.uur) == "08:35", "daarna 90 min ervoor")
    ok(Vlucht.volgende(w0, nu: t("2026-11-09 10:30")).map(Vlucht.uur) == "10:45", "na vertrek: elk kwartier")
  }

  // MARK: dagstart

  static func dagstart() {
    // Zondag 8 nov 23:00: plan voor maandag 7:30.
    var a = Dagstart.actie(nu: t("2026-11-08 23:00"), uur: 7, minuut: 30, gepland: [:], overgeslagen: [], kal: ams)
    ok(a == .plan(dag: t("2026-11-09 00:00"), om: t("2026-11-09 07:30")), "avond: plan morgen 7:30 \(String(describing: a))")
    // Maandag 06:50: de melding van vandaag (opnieuw) klaarzetten, met vers weer.
    a = Dagstart.actie(nu: t("2026-11-09 06:50"), uur: 7, minuut: 30, gepland: ["2026-11-09": t("2026-11-09 07:30")], overgeslagen: [], kal: ams)
    ok(a == .plan(dag: t("2026-11-09 00:00"), om: t("2026-11-09 07:30")), "06:50: vandaag opnieuw klaarzetten")
    // 08:00, de klaargezette melding is om 7:30 afgegaan: niet nog eens, plan morgen.
    a = Dagstart.actie(nu: t("2026-11-09 08:00"), uur: 7, minuut: 30, gepland: ["2026-11-09": t("2026-11-09 07:30")], overgeslagen: [], kal: ams)
    ok(a == .plan(dag: t("2026-11-10 00:00"), om: t("2026-11-10 07:30")), "na de melding: morgen, nooit twee keer")
    // 08:00, er stond niets klaar (iPhone op slot na herstart): nu sturen.
    a = Dagstart.actie(nu: t("2026-11-09 08:00"), uur: 7, minuut: 30, gepland: [:], overgeslagen: [], kal: ams)
    ok(a == .nuSturen(dag: t("2026-11-09 00:00")), "te laat en niets gestuurd: nu")
    // 10:00: te laat om nog een ochtendmelding te sturen.
    a = Dagstart.actie(nu: t("2026-11-09 10:00"), uur: 7, minuut: 30, gepland: [:], overgeslagen: [], kal: ams)
    ok(a == .plan(dag: t("2026-11-10 00:00"), om: t("2026-11-10 07:30")), "na 9:30: niet meer, morgen")
    // Overgeslagen (niets te melden): niet alsnog.
    a = Dagstart.actie(nu: t("2026-11-09 08:00"), uur: 7, minuut: 30, gepland: [:], overgeslagen: ["2026-11-09"], kal: ams)
    ok(a == .plan(dag: t("2026-11-10 00:00"), om: t("2026-11-10 07:30")), "overgeslagen blijft overgeslagen")
    // Tijd verzet van 9:00 naar 7:30 om 8:00, melding van 9:00 nog niet af: nu sturen (en die van 9:00 vervalt).
    a = Dagstart.actie(nu: t("2026-11-09 08:00"), uur: 7, minuut: 30, gepland: ["2026-11-09": t("2026-11-09 09:00")], overgeslagen: [], kal: ams)
    ok(a == .nuSturen(dag: t("2026-11-09 00:00")), "tijd vervroegd: nu")
    // Zomertijd: 29 maart 2026 (02:00 → 03:00) en 25 oktober 2026 (03:00 → 02:00): 7:30 blijft 7:30 op de klok.
    for d in ["2026-03-28 22:00", "2026-10-24 22:00"] {
      if case .plan(_, let om)? = Dagstart.actie(nu: t(d), uur: 7, minuut: 30, gepland: [:], overgeslagen: [], kal: ams) {
        ok(Dagstart.hhmm(om, kal: ams) == "07:30" && om.timeIntervalSince(t(d)) > 8 * 3600 && om.timeIntervalSince(t(d)) < 11 * 3600, "zomertijd \(d): \(om)")
      } else { ok(false, "zomertijd \(d)") }
    }
    // Andere tijdzone (op reis in New York): 7:30 daar.
    var ny = Calendar(identifier: .gregorian); ny.timeZone = TimeZone(identifier: "America/New_York")!
    if case .plan(_, let om)? = Dagstart.actie(nu: t("2026-11-09 06:00", ny), uur: 7, minuut: 30, gepland: [:], overgeslagen: [], kal: ny) {
      ok(Dagstart.hhmm(om, kal: ny) == "07:30" && Dagstart.hhmm(om, kal: ams) == "13:30", "New York: 7:30 daar")
    } else { ok(false, "New York") }

    // Inhoud
    let om = t("2026-11-09 07:30")
    let afspr = [Dagstart.Afspraak(titel: "Stand-up", begin: t("2026-11-09 09:00"), eind: t("2026-11-09 09:15")),
                 Dagstart.Afspraak(titel: "Tandarts", begin: t("2026-11-09 16:00"), eind: t("2026-11-09 16:30"), plek: "Oudegracht 12, 3511 AP Utrecht"),
                 Dagstart.Afspraak(titel: "Stage", begin: t("2026-11-09 00:00"), eind: t("2026-11-10 00:00"), heleDag: true)]
    let weer = Dagstart.DagWeer(laag: 6.4, hoog: 11.2, regen: 0.7, soort: "buien", opgehaald: t("2026-11-09 07:12"))
    let i = Dagstart.inhoud(om: om, afspraken: afspr, herinneringen: [.init(titel: "Vuilnis buiten", tijd: nil), .init(titel: "Bel de huisarts", tijd: nil), .init(titel: "Plantjes", tijd: nil)],
                            weer: weer, trein: .init(vertrek: t("2026-11-09 08:12"), naar: "Utrecht Centraal", spoor: "5", vertraging: 4), vluchten: [], kal: ams)
    let tekst = i?.tekst ?? ""
    // Je dag en de dagstart niet dubbel (8 nov)
    ok(Dagstart.taakIsDubbel(overzicht: true, vanaf: 0, uur: 7, minuut: 30, dagstartAan: true, dagstartUur: 7, dagstartMinuut: 30), "Je dag 07:30 + dagstart 07:30: alleen dagstart")
    ok(Dagstart.taakIsDubbel(overzicht: true, vanaf: 0, uur: 8, minuut: 0, dagstartAan: true, dagstartUur: 7, dagstartMinuut: 0), "binnen twee uur: dubbel")
    ok(!Dagstart.taakIsDubbel(overzicht: true, vanaf: 0, uur: 7, minuut: 30, dagstartAan: false, dagstartUur: 7, dagstartMinuut: 30), "dagstart uit: Je dag meldt")
    ok(!Dagstart.taakIsDubbel(overzicht: true, vanaf: 1, uur: 21, minuut: 0, dagstartAan: true, dagstartUur: 7, dagstartMinuut: 30), "Klaar voor morgen ('s avonds) blijft")
    ok(!Dagstart.taakIsDubbel(overzicht: false, vanaf: 0, uur: 7, minuut: 30, dagstartAan: true, dagstartUur: 7, dagstartMinuut: 30), "andere taak blijft")
    ok(!Dagstart.taakIsDubbel(overzicht: true, vanaf: 0, uur: 12, minuut: 0, dagstartAan: true, dagstartUur: 7, dagstartMinuut: 30), "middag-overzicht blijft")
    // Cityhopper: positie op registratie (8 nov)
    let regAntwoord = Data(#"{"ac":[{"r":"PH-EXA","flight":"KLC52G  ","lat":52.3,"lon":4.76,"alt_baro":12000,"gs":310.5,"seen_pos":3.2}],"now":1}"#.utf8)
    ok(Vlucht.adsb(regAntwoord, registratie: "PH-EXA", nu: Date())?.hoogte == 12000, "registratie PH-EXA gevonden")
    ok(Vlucht.adsb(regAntwoord, registratie: "PHEXA", nu: Date()) != nil, "registratie zonder streepje")
    ok(Vlucht.adsb(regAntwoord, roepnaam: "KLM1234", nu: Date()) == nil, "roepnaam KLM1234 zit er niet in")
    ok(Vlucht.adsb(regAntwoord, roepnaam: "KLC52G", nu: Date()) != nil, "roepnaam met spaties eromheen")
    print("Dagstart-voorbeeld:\n\(tekst)\n")
    ok(tekst.contains("3 afspraken. Eerst 09:00 Stand-up.") && tekst.contains("Hele dag: Stage."), "afspraken in de melding")
    ok(tekst.contains("Herinneringen: Vuilnis buiten, Bel de huisarts en 1 meer."), "herinneringen")
    ok(tekst.contains("6° tot 11°, buien, 70% kans op regen (Apple Weer, 07:12)."), "weer met tijd")
    ok(tekst.contains("Trein 08:12 (+4) naar Utrecht Centraal, spoor 5."), "trein")
    ok(i?.titel == "Je ochtend" && !tekst.contains("—") && !tekst.contains("–"), "titel, geen gedachtestreepje")
    // Weer van gisteravond gaat niet mee.
    let oud = Dagstart.DagWeer(laag: 6, hoog: 11, regen: 0.7, soort: "buien", opgehaald: t("2026-11-08 22:00"))
    ok(Dagstart.inhoud(om: om, afspraken: afspr, herinneringen: [], weer: oud, trein: nil, vluchten: [], kal: ams)?.tekst.contains("Apple Weer") == false, "oud weer niet in de melding")
    // Niets te melden: geen melding. Alleen gewoon weer: geen melding. Regen of vorst: wel.
    ok(Dagstart.inhoud(om: om, afspraken: [], herinneringen: [], weer: nil, trein: nil, vluchten: [], kal: ams) == nil, "leeg: geen melding")
    let gewoon = Dagstart.DagWeer(laag: 8, hoog: 13, regen: 0.1, soort: "bewolkt", opgehaald: t("2026-11-09 07:00"))
    ok(Dagstart.inhoud(om: om, afspraken: [], herinneringen: [], weer: gewoon, trein: nil, vluchten: [], kal: ams) == nil, "alleen gewoon weer: geen melding")
    let vorst = Dagstart.DagWeer(laag: -3, hoog: 2, regen: 0.1, soort: "zonnig", opgehaald: t("2026-11-09 07:00"))
    ok(Dagstart.inhoud(om: om, afspraken: [], herinneringen: [], weer: vorst, trein: nil, vluchten: [], kal: ams)?.tekst.contains("Geen afspraken.") == true, "vorst: wel melding")
    ok(Dagstart.inhoud(om: om, afspraken: [], herinneringen: [], weer: nil, trein: nil, vluchten: ["Vlucht KL1234 om 10:05."], kal: ams)?.tekst.contains("KL1234") == true, "vlucht in de agenda")
    // De eerste afspraak die nog komt.
    let laat = Dagstart.inhoud(om: t("2026-11-09 10:00"), afspraken: afspr, herinneringen: [], weer: nil, trein: nil, vluchten: [], kal: ams)?.tekst ?? ""
    ok(laat.contains("Eerst 16:00 Tandarts (Oudegracht 12)"), "eerste die nog komt, met korte plek: \(laat)")
  }

  // MARK: regen

  static func regen() {
    let nu = t("2026-11-09 08:10")   // maandag, spits
    func min(_ start: String, nat vanaf: Int?, nu: Date = t("2026-11-09 08:10")) -> [Regenmelding.Minuut] {
      (0..<60).map { i in Regenmelding.Minuut(tijd: nu.addingTimeInterval(Double(i) * 60), mmPerUur: (vanaf.map { i >= $0 } ?? false) ? 1.2 : 0, kans: (vanaf.map { i >= $0 } ?? false) ? 0.8 : 0.05) }
    }
    let b = Regenmelding.begin(nu: nu, minuten: min("", nat: 25), uren: [])
    ok(b.map { Dagstart.hhmm($0, kal: ams) } == "08:35", "regen begint 08:35")
    ok(Regenmelding.begin(nu: nu, minuten: min("", nat: 0), uren: []) == nil, "regent al: geen melding")
    ok(Regenmelding.begin(nu: nu, minuten: min("", nat: nil), uren: []) == nil, "droog: geen melding")
    // Zonder minuten: uren.
    let uren = [Regenmelding.Uur(tijd: t("2026-11-09 08:00"), regen: 0.1), .init(tijd: t("2026-11-09 09:00"), regen: 0.7)]
    ok(Regenmelding.begin(nu: nu, minuten: nil, uren: uren).map { Dagstart.hhmm($0, kal: ams) } == "09:00", "uurverwachting")
    let opgehaald = t("2026-11-09 08:05")
    // Spits op maandag: wel.
    let s = Regenmelding.beslis(nu: nu, begin: b, afspraken: [], gemeld: [], opgehaald: opgehaald, kal: ams)
    ok(s?.sleutel == "2026-11-09-ochtend" && s?.tekst.contains("Apple Weer, 08:05") == true, "spits: melding \(s?.tekst ?? "-")")
    // Hetzelfde dagdeel nog eens: niet.
    ok(Regenmelding.beslis(nu: t("2026-11-09 09:00"), begin: t("2026-11-09 09:20"), afspraken: [], gemeld: ["2026-11-09-ochtend"], opgehaald: t("2026-11-09 08:55"), kal: ams) == nil, "één per dagdeel")
    // Weer te oud: niet.
    ok(Regenmelding.beslis(nu: nu, begin: b, afspraken: [], gemeld: [], opgehaald: t("2026-11-09 07:00"), kal: ams) == nil, "weer van 7:00 te oud")
    // Zondag 11:00 zonder afspraak: niet. Met een afspraak buiten de deur: wel.
    let zo = t("2026-11-08 11:00")
    ok(Regenmelding.beslis(nu: zo, begin: zo.addingTimeInterval(1200), afspraken: [], gemeld: [], opgehaald: zo, kal: ams) == nil, "zondag zonder afspraak: niet")
    let buiten = Regenmelding.Afspraak(titel: "Koffie met Noor", begin: t("2026-11-08 12:00"), plek: "Café de Zaak, Utrecht")
    let z = Regenmelding.beslis(nu: zo, begin: zo.addingTimeInterval(1200), afspraken: [buiten], gemeld: [], opgehaald: zo, kal: ams)
    ok(z?.tekst.contains("Koffie met Noor") == true && z?.tekst.contains("12:00") == true && z?.tekst.contains("Café de Zaak") == true, "afspraak buiten: \(z?.tekst ?? "-")")
    // Een videogesprek of thuis is niet buiten.
    let teams = Regenmelding.Afspraak(titel: "Overleg", begin: t("2026-11-08 12:00"), plek: "Microsoft Teams-vergadering")
    ok(Regenmelding.beslis(nu: zo, begin: zo.addingTimeInterval(1200), afspraken: [teams], gemeld: [], opgehaald: zo, kal: ams) == nil, "Teams is niet buiten")
    ok(!Regenmelding.buiten(.init(titel: "Gesprek", begin: zo, plek: "https://zoom.us/j/123")), "zoom-link is niet buiten")
    // Afspraak over 3 uur: nog niet.
    let later = Regenmelding.Afspraak(titel: "Koffie", begin: t("2026-11-08 14:30"), plek: "Café de Zaak")
    ok(Regenmelding.beslis(nu: zo, begin: zo.addingTimeInterval(1200), afspraken: [later], gemeld: [], opgehaald: zo, kal: ams) == nil, "afspraak over 3,5 uur: nog niet")
    // 's Nachts nooit.
    ok(Regenmelding.beslis(nu: t("2026-11-09 23:30"), begin: t("2026-11-09 23:45"), afspraken: [buiten], gemeld: [], opgehaald: t("2026-11-09 23:30"), kal: ams) == nil, "nacht: nooit")
    ok(Regenmelding.dagdeel(t("2026-11-09 06:59"), kal: ams) == nil && Regenmelding.dagdeel(t("2026-11-09 07:00"), kal: ams) == .ochtend && Regenmelding.dagdeel(t("2026-11-09 18:00"), kal: ams) == .avond, "dagdelen")
  }

  // MARK: hoe lang het regent (17 nov)

  static func regenTijd() {
    let nu = t("2026-11-17 10:17")
    func m(_ nat: (Int) -> Bool) -> [RegenTijd.Minuut] {
      (0..<60).map { i in RegenTijd.Minuut(tijd: nu.addingTimeInterval(Double(i) * 60), mmPerUur: nat(i) ? 1.2 : 0, kans: nat(i) ? 0.8 : 0.05) }
    }
    func u(_ kansen: [(String, Double)]) -> [RegenTijd.Uur] { kansen.map { RegenTijd.Uur(tijd: t("2026-11-17 " + $0.0), regen: $0.1) } }
    func regel(_ b: RegenTijd.Bui?) -> (lang: String, kort: String) { RegenTijd.kaartRegel(b, nu: nu, soort: "bewolkt", kal: ams) }
    let uur = [("10:00", 0.9), ("11:00", 0.8), ("12:00", 0.8), ("13:00", 0.7), ("14:00", 0.6), ("15:00", 0.2), ("16:00", 0.1)]

    // Het regent nu, tot 15:00 (het scherm van Robin, 17 nov).
    let a = RegenTijd.bui(nu: nu, minuten: m { _ in true }, uren: u(uur))
    ok(a?.nuAl == true && a?.eind.map { RegenTijd.hhmm($0, kal: ams) } == "15:00", "regent nu tot 15:00: \(String(describing: a))")
    ok(regel(a).lang == "Regen tot 15:00 · nog 4,5 uur" && regel(a).kort == "Regen tot 15:00", "kaart: \(regel(a))")
    // Stopt over 25 minuten en blijft droog.
    let b = RegenTijd.bui(nu: nu, minuten: m { $0 < 25 }, uren: u(uur))
    ok(regel(b).lang == "Regen tot 10:42 · nog 25 min", "stopt over 25 min: \(regel(b))")
    // Een droog gat van 5 minuten is niet het eind.
    let c = RegenTijd.bui(nu: nu, minuten: m { !(20..<25).contains($0) }, uren: u([("10:00", 0.9), ("11:00", 0.8), ("12:00", 0.3)]))
    ok(c?.eind.map { RegenTijd.hhmm($0, kal: ams) } == "12:00", "kort droog gat telt niet: \(String(describing: c))")
    // Droog aan het eind van de minuten (5 min) en het uur erna droog: daar houdt het op.
    let d = RegenTijd.bui(nu: nu, minuten: m { $0 < 55 }, uren: u([("10:00", 0.9), ("11:00", 0.2)]))
    ok(d?.eind.map { RegenTijd.hhmm($0, kal: ams) } == "11:12", "droog aan het eind: \(String(describing: d))")
    // Nu droog, over 30 minuten nat tot 13:00.
    let e = RegenTijd.bui(nu: nu, minuten: m { $0 >= 30 }, uren: u([("10:00", 0.2), ("11:00", 0.7), ("12:00", 0.6), ("13:00", 0.2)]))
    ok(e?.nuAl == false && regel(e).lang == "Regen 10:47–13:00 · 2 uur" && regel(e).kort == "Regen 10:47–13:00", "straks: \(regel(e))")
    // Zonder minuten (buiten Nederland): alleen uren.
    let f = RegenTijd.bui(nu: nu, minuten: nil, uren: u([("10:00", 0.1), ("11:00", 0.1), ("14:00", 0.7), ("15:00", 0.7), ("16:00", 0.3)]))
    ok(regel(f).lang == "Regen 14:00–16:00 · 2 uur", "alleen uren: \(regel(f))")
    // Nat tot na middernacht: de rest van de dag.
    let laat = (10...23).map { (String(format: "%02d:00", $0), 0.8) }
    let g = RegenTijd.bui(nu: nu, minuten: nil, uren: u(laat))
    ok(regel(g).lang == "Regen de rest van de dag", "rest van de dag: \(regel(g))")
    // Droog: de soort.
    ok(regel(RegenTijd.bui(nu: nu, minuten: m { _ in false }, uren: u([("10:00", 0.1), ("11:00", 0.2)]))).lang == "Bewolkt", "droog: de soort")
    // Regen pas morgen: vandaag de soort.
    let morgen = [RegenTijd.Uur(tijd: t("2026-11-18 09:00"), regen: 0.9)]
    ok(regel(RegenTijd.bui(nu: nu, minuten: nil, uren: u([("10:00", 0.1)]) + morgen)).lang == "Bewolkt", "regen morgen: vandaag niet")
    // Duur.
    ok(RegenTijd.duur(25 * 60) == "25 min" && RegenTijd.duur(90 * 60) == "1,5 uur" && RegenTijd.duur(60 * 60) == "1 uur" && RegenTijd.duur(3 * 60) == "5 min", "duur")
    // De regenmelding zegt hoe lang.
    let mn = t("2026-11-09 08:10")
    let mb = Regenmelding.beslis(nu: mn, begin: t("2026-11-09 08:35"), eind: t("2026-11-09 09:40"), afspraken: [], gemeld: [], opgehaald: t("2026-11-09 08:05"), kal: ams)
    ok(mb?.tekst == "Rond 08:35 gaat het regenen waar je bent, tot ongeveer 09:40 (1 uur). Apple Weer, 08:05.", "melding met duur: \(mb?.tekst ?? "-")")
    // Zonder eind: zoals eerst.
    let mc = Regenmelding.beslis(nu: mn, begin: t("2026-11-09 08:35"), afspraken: [], gemeld: [], opgehaald: t("2026-11-09 08:05"), kal: ams)
    ok(mc?.tekst == "Rond 08:35 gaat het regenen waar je bent. Apple Weer, 08:05.", "melding zonder eind: \(mc?.tekst ?? "-")")
    // De melding rekent het eind uit de minuten en uren.
    let me = RegenTijd.eind(na: t("2026-11-09 08:35"), minuten: (0..<60).map { i in RegenTijd.Minuut(tijd: mn.addingTimeInterval(Double(i) * 60), mmPerUur: i >= 25 ? 1.2 : 0, kans: i >= 25 ? 0.8 : 0.05) },
                            uren: [.init(tijd: t("2026-11-09 08:00"), regen: 0.3), .init(tijd: t("2026-11-09 09:00"), regen: 0.8), .init(tijd: t("2026-11-09 10:00"), regen: 0.2)])
    ok(me.map { RegenTijd.hhmm($0, kal: ams) } == "10:00", "eind voor de melding: \(String(describing: me))")
  }
}
