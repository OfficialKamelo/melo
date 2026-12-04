// Toetst BronZin (Gedeeld/BronZin.swift): de zin naast de kaart komt letterlijk uit de brief en bevat altijd de gekozen
// datum, tijd of het gekozen bedrag. Staat de waarde er niet in, dan geen zin. Op de Mac, zonder model. sh toets-bronzin.sh
import Foundation

@main struct ToetsBronZin {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("FOUT  \(naam) \(uitleg())") }
  }
  static func datum(_ j: Int, _ m: Int, _ d: Int, _ u: Int = 9, _ mi: Int = 0) -> Date {
    Calendar.current.date(from: DateComponents(year: j, month: m, day: d, hour: u, minute: mi))!
  }

  /// Een afspraak: de zin moet letterlijk in de brief staan en `moet` (de gekozen waarden zoals ze in de brief staan) vet hebben.
  static func afspraak(_ naam: String, _ brief: String, _ begin: Date, metTijd: Bool = true, moet: [String], nietVet: [String] = []) {
    guard let g = BronZin.voorAfspraak(brief, begin: begin, metTijd: metTijd) else { check(false, naam, "geen zin"); return }
    let kern = g.zin.replacingOccurrences(of: "… ", with: "").replacingOccurrences(of: " …", with: "")
    check(brief.contains(kern), naam + " letterlijk", "«\(g.zin)»")
    for m in moet { check(g.vet.contains(m), naam + " vet " + m, "vet=\(g.vet) zin=«\(g.zin)»") }
    for n in nietVet { check(!g.vet.contains(n), naam + " niet vet " + n, "vet=\(g.vet)") }
    check(g.zin.count <= BronZin.maxLengte + 4, naam + " kort genoeg", "\(g.zin.count)")
    print("  \(naam): «\(g.markdown)»")
  }
  static func nergens(_ naam: String, _ brief: String, _ begin: Date, metTijd: Bool = true) {
    let g = BronZin.voorAfspraak(brief, begin: begin, metTijd: metTijd)
    check(g == nil, naam + " geen zin", "«\(g?.zin ?? "")»")
  }
  static func betaling(_ naam: String, _ brief: String, bedrag: String, termijn: String?, moet: [String], nietVet: [String] = []) {
    let z = BronZin.voorBetaling(brief, bedrag: bedrag, termijn: termijn)
    guard let eerste = z.first else { check(false, naam, "geen zin"); return }
    for g in z {
      let kern = g.zin.replacingOccurrences(of: "… ", with: "").replacingOccurrences(of: " …", with: "")
      check(brief.contains(kern), naam + " letterlijk", "«\(g.zin)»")
    }
    check(eerste.vet.contains { BronZin.centen($0) == BronZin.centen(bedrag) }, naam + " bedrag vet", "vet=\(eerste.vet)")
    let alleVet = z.flatMap(\.vet)
    for m in moet { check(alleVet.contains(m), naam + " vet " + m, "vet=\(alleVet)") }
    for n in nietVet { check(!alleVet.contains(n), naam + " niet vet " + n, "vet=\(alleVet)") }
    print("  \(naam): " + z.map { "«\($0.markdown)»" }.joined(separator: " + "))
  }

  static func main() {
    print("BronZin: afspraken")
    // 1. Afspraak gewijzigd, twee datums in twee zinnen: de nieuwe is gekozen.
    let gewijzigd = """
    Ziekenhuis Gelderse Vallei
    Polikliniek Dermatologie

    Ede, 3 november 2026

    Beste mevrouw De Vries,

    Uw afspraak op dinsdag 10 november 2026 om 09:15 uur kan helaas niet doorgaan. Wij hebben een nieuwe afspraak voor u gemaakt op donderdag 19 november 2026 om 14:30 uur bij dr. Jansen. Meld u 10 minuten van tevoren bij de balie.

    Met vriendelijke groet,
    Afsprakenbureau
    """
    afspraak("gewijzigd nieuw", gewijzigd, datum(2026, 11, 19, 14, 30), moet: ["19 november 2026", "14:30 uur"], nietVet: ["10 november 2026"])
    afspraak("gewijzigd oud", gewijzigd, datum(2026, 11, 10, 9, 15), moet: ["10 november 2026", "09:15 uur"], nietVet: ["19 november 2026"])
    // Melo koos 19 november maar de tijd van de oude afspraak: dan geen zin (die combinatie staat nergens).
    nergens("gewijzigd mengsel", gewijzigd, datum(2026, 11, 19, 9, 15))

    // 2. Verplaatst, beide datums in één zin.
    let verplaatst = "Geachte heer Bakker, uw afspraak bij de tandarts is verplaatst van maandag 16-11-2026 om 10.00 uur naar woensdag 18-11-2026 om 15.45 uur. Kunt u niet? Bel dan 0318 123 456."
    afspraak("verplaatst één zin", verplaatst, datum(2026, 11, 18, 15, 45), moet: ["18-11-2026", "15.45 uur"], nietVet: ["16-11-2026", "10.00 uur"])

    // 3. Datum en tijd op aparte regels.
    let regels = """
    Uitnodiging keuring rijbewijs CBR

    Datum: vrijdag 27 november 2026
    Tijd: 11.20 uur
    Locatie: CBR Utrecht, Herculesplein 1
    Neem uw identiteitsbewijs mee.
    """
    afspraak("regels", regels, datum(2026, 11, 27, 11, 20), moet: ["27 november 2026", "11.20 uur"])

    // 3b. Oud en nieuw onder elkaar, datum en tijd op aparte regels: de tijd van de oude regel komt niet bij de nieuwe datum.
    let lijst = """
    Wijziging afspraak fysiotherapie
    Oude datum: 12 november 2026
    Oude tijd: 10:00
    Nieuwe datum: 17 november 2026
    """
    afspraak("lijst nieuw zonder tijd", lijst, datum(2026, 11, 17), metTijd: false, moet: ["17 november 2026"], nietVet: ["12 november 2026"])
    nergens("lijst nieuw met oude tijd", lijst, datum(2026, 11, 17, 10, 0))

    // 4. Gemeente, ophalen grofvuil (herinnering zonder tijd).
    let gemeente = "Gemeente Utrecht. Wij halen uw grofvuil op woensdag 25 november op. Zet het vóór 07.30 uur aan de straat."
    afspraak("grofvuil dag", gemeente, datum(2026, 11, 25), metTijd: false, moet: ["25 november"])

    // 5. School, ouderavond met "19 uur".
    let school = "Beste ouders,\nDe ouderavond van groep 6 is op dinsdag 1 december om 19 uur in het speellokaal. Opgeven kan tot 24 november."
    afspraak("ouderavond", school, datum(2026, 12, 1, 19, 0), moet: ["1 december", "19 uur"], nietVet: ["24 november"])

    // 6. Huisarts met afkortingen (dhr., o.v.v.) vlak voor de datum.
    let huisarts = "T.a.v. dhr. P. Smit. U bent ingepland voor de griepprik op za. 14 nov. 2026 om 10:40. Neem uw pas mee o.v.v. uw naam."
    afspraak("griepprik", huisarts, datum(2026, 11, 14, 10, 40), moet: ["14 nov. 2026", "10:40"])

    // 7. Verkeerd gekozen datum (staat niet in de brief): geen zin, de kaart vraagt na te kijken.
    nergens("niet in brief", school, datum(2026, 12, 2, 19, 0))
    // Alleen een weekdag in de brief: geen datum om te tonen.
    nergens("alleen weekdag", "Tot dinsdag om 14:00 bij de fysio!", datum(2026, 11, 10, 14, 0))

    // 8. Lange zin: geknipt rond de datum, met …
    let lang = "In verband met de verbouwing van onze praktijk aan de Stationsstraat, die langer duurt dan wij hadden gehoopt omdat de aannemer vertraging heeft opgelopen door de levering van materialen en het weer van de afgelopen weken, zien wij ons genoodzaakt om alle afspraken van die week te verplaatsen, en daarom is uw nieuwe afspraak bij de fysiotherapeut op maandag 7 december 2026 om 08:30 uur in de tijdelijke ruimte aan de Kerkweg 12, waar u kunt parkeren op het plein achter de kerk."
    afspraak("lange zin", lang, datum(2026, 12, 7, 8, 30), moet: ["7 december 2026", "08:30 uur"])

    // 9. Numerieke datum met punten en Duitse-achtige notatie.
    let punten = "Bevestiging: uw paspoort ligt klaar. Ophalen kan op 03.12.2026 tussen 13.00 en 16.00 uur aan balie 4."
    afspraak("paspoort", punten, datum(2026, 12, 3, 13, 0), moet: ["03.12.2026", "13.00"])

    print("BronZin: dag uit de brief als het model een onbekende dag gaf")
    let nu = datum(2026, 11, 6)
    func dag(_ k: BronZin.Keuze) -> String {
      switch k {
      case .geenDatum: return "geen"
      case .twijfel: return "twijfel"
      case .dag(let d, let u, let m):
        let c = Calendar.current.dateComponents([.day, .month], from: d)
        return "\(c.day!)-\(c.month!)" + (u.map { " \($0):" + String(format: "%02d", m ?? 0) } ?? "")
      }
    }
    // Twee afspraken, het model gaf de tijd van de nieuwe: de nieuwe dag, niet de eerste in de brief.
    check(dag(BronZin.dagUitBron(gewijzigd, tijd: "14:30", nu: nu)) == "19-11 14:30", "dag: tijd nieuwe", dag(BronZin.dagUitBron(gewijzigd, tijd: "14:30", nu: nu)))
    check(dag(BronZin.dagUitBron(gewijzigd, tijd: "09:15", nu: nu)) == "10-11 9:15", "dag: tijd oude", dag(BronZin.dagUitBron(gewijzigd, tijd: "09:15", nu: nu)))
    // Geen tijd van het model, of een tijd die nergens staat: niet gokken.
    check(BronZin.dagUitBron(gewijzigd, tijd: "", nu: nu) == .twijfel, "dag: geen tijd bij twee datums")
    check(BronZin.dagUitBron(gewijzigd, tijd: "16:00", nu: nu) == .twijfel, "dag: tijd staat nergens")
    // Eén datum (de briefdatum telt mee: dan twijfel, behalve met een tijd die erbij staat).
    check(dag(BronZin.dagUitBron(regels, tijd: "", nu: nu)) == "27-11 11:20", "dag: één datum, tijd uit de zin", dag(BronZin.dagUitBron(regels, tijd: "", nu: nu)))
    check(dag(BronZin.dagUitBron("Tandarts do 5/11 14.30", tijd: "", nu: nu)) == "5-11 14:30", "dag: briefje", dag(BronZin.dagUitBron("Tandarts do 5/11 14.30", tijd: "", nu: nu)))
    check(BronZin.dagUitBron("Tot morgen om 10 uur!", tijd: "", nu: nu) == .geenDatum, "dag: geen datum")
    // Zonder jaar en al voorbij: volgend jaar.
    check(dag(BronZin.dagUitBron("Controle op 3 januari om 9:00.", tijd: "", nu: nu)) == "3-1 9:00", "dag: januari")
    if case .dag(let d, _, _) = BronZin.dagUitBron("Controle op 3 januari om 9:00.", tijd: "", nu: nu) { check(Calendar.current.component(.year, from: d) == 2027, "dag: volgend jaar") }

    // Toets van 20 op de Mac (11 nov): een tijdvak op de regel onder de datum is één tijd, en duurt zo lang als er staat.
    let kerst = "Basisschool De Regenboog\nUitnodiging\nKerstviering voor alle ouders en kinderen\nDonderdag 17 december 2026\n17:30 tot 19:00 uur\nIn de aula. Neem een bord en bestek mee."
    check(dag(BronZin.dagUitBron(kerst, tijd: "", nu: nu)) == "17-12 17:30", "dag: tijdvak op de regel eronder", dag(BronZin.dagUitBron(kerst, tijd: "", nu: nu)))
    check(BronZin.minuten(vanaf: 17, 30, in: kerst) == 90, "tijdvak: 17:30 tot 19:00 is 90 minuten", String(describing: BronZin.minuten(vanaf: 17, 30, in: kerst)))
    check(BronZin.minuten(vanaf: 10, 0, in: "Gesprek op 4 december van 10:00 - 11:30.") == 90, "tijdvak: 10:00 - 11:30")
    check(BronZin.minuten(vanaf: 10, 0, in: "Om 10:00 begint het, om 14:00 de lunch.") == nil, "tijdvak: twee losse tijden zijn geen tijdvak")
    check(dag(BronZin.dagUitBron("Woensdag 18 november\nOm 10:00 en om 14:00", tijd: "", nu: nu)) == "18-11", "dag: twee losse tijden, dan geen tijd", dag(BronZin.dagUitBron("Woensdag 18 november\nOm 10:00 en om 14:00", tijd: "", nu: nu)))
    // Het model gaf "donderdag": de donderdag uit de brief (17 december), niet de eerstvolgende (12 november).
    let do12 = datum(2026, 11, 12)
    check(BronZin.datumOpWeekdag(kerst, zoals: do12, woord: "donderdag", nu: nu).map { Calendar.current.isDate($0, inSameDayAs: datum(2026, 12, 17)) } == true, "weekdag: donderdag uit de brief")
    check(BronZin.datumOpWeekdag(kerst, zoals: do12, woord: "morgen", nu: nu) == nil, "weekdag: geen weekdag, niets")
    check(BronZin.datumOpWeekdag(kerst, zoals: datum(2026, 11, 13), woord: "vrijdag", nu: nu) == nil, "weekdag: andere weekdag, niets")
    check(BronZin.datumOpWeekdag("Do 10 dec en do 17 dec 2026 training", zoals: do12, woord: "donderdag", nu: nu) == nil, "weekdag: twee donderdagen, niets")

    print("BronZin: kaart uit het antwoord als Melo geen kaart gaf")
    let antwoord = "De nieuwe afspraak is op donderdag 19 november 2026 om 14:30 uur bij dr. Jansen."
    check(dag(BronZin.uitAntwoord(gewijzigd, antwoord: antwoord, nu: nu)) == "19-11 14:30", "antwoord: nieuwe", dag(BronZin.uitAntwoord(gewijzigd, antwoord: antwoord, nu: nu)))
    // Het antwoord noemt een tijd die niet bij die datum in de brief staat: de tijd uit de brief, niet die van het model.
    check(dag(BronZin.uitAntwoord(gewijzigd, antwoord: "Op 19 november om 15:00.", nu: nu)) == "19-11 14:30", "antwoord: verzonnen tijd", dag(BronZin.uitAntwoord(gewijzigd, antwoord: "Op 19 november om 15:00.", nu: nu)))
    check(BronZin.uitAntwoord(gewijzigd, antwoord: "Je afspraak van 10 november is verzet naar 19 november.", nu: nu) == .twijfel, "antwoord: twee datums")
    check(BronZin.uitAntwoord(gewijzigd, antwoord: "Je hebt een afspraak op 21 november.", nu: nu) == .twijfel, "antwoord: datum niet in brief")
    check(BronZin.titel(gewijzigd) == "Ziekenhuis Gelderse Vallei", "titel", BronZin.titel(gewijzigd) ?? "nil")

    // De tekstlaag van een PDF brak midden in de tijd (simulator 6 nov).
    let gebroken = "Uw afspraak op dinsdag 10 november 2026 om 09:15 uur kan helaas niet doorgaan. W\nij hebben een nieuwe afspraak voor u gemaakt op donderdag 19 november 2026 om 14\n:30 uur bij dr. Jansen."
    afspraak("tijd over regeleinde", gebroken, datum(2026, 11, 19, 14, 30), moet: ["19 november 2026", "14\n:30 uur"])
    check(dag(BronZin.uitAntwoord(gebroken, antwoord: antwoord, nu: nu)) == "19-11 14:30", "antwoord: gebroken pdf", dag(BronZin.uitAntwoord(gebroken, antwoord: antwoord, nu: nu)))

    // Zoals PDFKit diezelfde PDF leest: een spatie in de tijd.
    let pdfkit = "Uw afspraak op dinsdag 10 november 2026 om 09:15 uur kan helaas niet doorgaan. W ij hebben een nieuwe afspraak voor u gemaakt op donderdag 19 november 2026 om 14 :30 uur bij dr. Jansen. Meld u 10 minuten van tevoren bij de balie."
    afspraak("tijd met spatie (PDFKit)", pdfkit, datum(2026, 11, 19, 14, 30), moet: ["19 november 2026", "14 :30 uur"], nietVet: ["10 november 2026"])
    check(dag(BronZin.uitAntwoord(pdfkit, antwoord: antwoord, nu: nu)) == "19-11 14:30", "antwoord: PDFKit", dag(BronZin.uitAntwoord(pdfkit, antwoord: antwoord, nu: nu)))
    // Geen tijd: "om 14 dagen", "pagina 2 : 3" mogen geen tijd worden.
    check(BronZin.klokTijden(in: "Betaal binnen 14 dagen. Bijlage 2 van 3.").isEmpty, "geen tijd in dagen")

    print("BronZin: betalingen")
    // 10. Gecorrigeerde rekening met twee bedragen: het juiste is gekozen.
    let gecorrigeerd = """
    Waterbedrijf Vitens
    Gecorrigeerde factuur 2026-88431

    In onze factuur van 12 oktober stond een te hoog bedrag van € 214,60. Dat was onjuist.
    Het juiste bedrag is € 187,35. Wij verzoeken u dit bedrag vóór 30 november 2026 over te maken op NL91 ABNA 0417 1643 00 o.v.v. 2026-88431.
    """
    let g10 = Betalen.lees(gecorrigeerd)
    print("  (Betalen koos \(g10?.bedrag ?? "niets"), termijn \(g10?.termijn ?? "geen"))")
    if let g = g10 { betaling("gecorrigeerd (Betalen)", gecorrigeerd, bedrag: g.bedrag, termijn: g.termijn, moet: [g.bedrag]) }
    betaling("gecorrigeerd juist", gecorrigeerd, bedrag: "€ 187,35", termijn: "30 november 2026", moet: ["€ 187,35", "30 november 2026"], nietVet: ["€ 214,60"])
    betaling("gecorrigeerd oud", gecorrigeerd, bedrag: "€ 214,60", termijn: nil, moet: ["€ 214,60"], nietVet: ["€ 187,35"])

    // 11. Energierekening, termijn in een andere zin.
    let energie = """
    Eneco Jaarafrekening 2026
    Totaal te betalen: € 342,18
    De betaaltermijn is 14 dagen. Betaal uiterlijk 20-11-2026.
    """
    if let g = Betalen.lees(energie) { betaling("energie (Betalen)", energie, bedrag: g.bedrag, termijn: g.termijn, moet: [g.bedrag]) } else { check(false, "energie Betalen.lees") }
    betaling("energie", energie, bedrag: "€ 342,18", termijn: "20-11-2026", moet: ["€ 342,18", "20-11-2026"])

    // 12. Aanmaning met duizendtallen.
    let aanmaning = "Herinnering. Volgens onze administratie staat er nog een bedrag van € 1.250,00 open. Wij verzoeken u dit binnen 14 dagen te voldoen."
    if let g = Betalen.lees(aanmaning) { betaling("aanmaning (Betalen)", aanmaning, bedrag: g.bedrag, termijn: g.termijn, moet: [g.bedrag]) } else { check(false, "aanmaning Betalen.lees") }

    // 13. Bedrag dat niet in de brief staat: geen zin.
    check(BronZin.voorBetaling(aanmaning, bedrag: "€ 1.205,00", termijn: nil).isEmpty, "bedrag niet in brief")

    // 14. Tandartsnota, bedrag met ,- en bedrag zonder euroteken.
    let nota = "Tandartspraktijk Smile. Nota 4471. Controle en gebitsreiniging. Te betalen: 89,- vóór 15 december 2026."
    betaling("nota", nota, bedrag: "€ 89,-", termijn: "15 december 2026", moet: ["15 december 2026"])

    // Markdown: vet en ontsnapt.
    let m = BronZin.Gevonden(zin: "Op 12 november om *14:00*", nadruk: [3..<14]).markdown
    check(m == "Op **12 november** om \\*14:00\\*", "markdown", m)

    print("BronZin: datums in een Japans, Chinees of Koreaans antwoord (17 nov)")
    let b09 = "Wij hebben een afspraak voor u gemaakt op dinsdag 8 december 2026 om 10:40 bij dr. Kuipers. Datum: 4 november 2026."
    check(BronZin.datumsNagekeken("8月12日（火曜日）の10時40分に予約があります。", bron: b09) == "12月8日（火曜日）の10時40分に予約があります。", "ja: dag en maand omgedraaid", BronZin.datumsNagekeken("8月12日（火曜日）の10時40分に予約があります。", bron: b09))
    check(BronZin.datumsNagekeken("你在11月8日星期二上午10:40看病。", bron: b09) == "你在12月8日星期二上午10:40看病。", "zh: maand verkeerd, dag goed")
    check(BronZin.datumsNagekeken("8월 24일 10시 40분에 약속이 있습니다.", bron: b09) == "12월 8일 10시 40분에 약속이 있습니다.", "ko: de dag als maand gelezen", BronZin.datumsNagekeken("8월 24일 10시 40분에 약속이 있습니다.", bron: b09))
    let b07 = "U gaat terugbetalen vanaf 1 januari 2027. Doe dat vóór 1 december 2026. Datum: 3 november 2026"
    check(BronZin.datumsNagekeken("12月31日までにDUOで申し込む必要があります。", bron: b07) == "12月1日までにDUOで申し込む必要があります。", "ja: zelfde maand, één kandidaat")
    check(BronZin.datumsNagekeken("12月8日に予約があります。", bron: b09) == "12月8日に予約があります。", "ja: goede datum blijft")
    check(!BronZin.datumsNagekeken("予約は3月3日です。それだけです。", bron: b09).contains("3月3日"), "ja: datum zonder kandidaat: zin eruit")
    check(BronZin.datumsNagekeken("Je afspraak is op 8 december.", bron: b09) == "Je afspraak is op 8 december.", "nl: niet geraakt")

    print("BronZin: wat je vóór een datum moet doen (17 nov)")
    let tdB04 = "Woonstichting De Linie\nAan: S. el Amrani, Molenweg 3-bis, 3812 KL Amersfoort\nDatum: 5 november 2026\nOnderwerp: Voorstel huurverhoging per 1 januari 2027\n\nBeste huurder,\n\nWij stellen voor uw kale huur per 1 januari 2027 te verhogen van € 912,50 naar € 948,90 per maand.\nDat is een verhoging van 4,0 procent.\nBent u het niet eens met dit voorstel? Dien dan vóór 1 januari 2027 schriftelijk bezwaar in bij ons.\nDoet u niets, dan betaalt u vanaf 1 januari 2027 het nieuwe bedrag.\n\nMet vriendelijke groet,\nWoonstichting De Linie"
    check(BronZin.teDoen(tdB04)?.zin.contains("bezwaar") == true && BronZin.teDoen(tdB04)?.vet == ["1 januari 2027"], "B04: bezwaar vóór 1 januari 2027", BronZin.teDoen(tdB04).map { $0.markdown } ?? "nil")
    let tdB07 = "DUO\nAan: R. Jansen, Bloemgracht 110-2, 1015 TN Amsterdam\nDatum: 3 november 2026\nOnderwerp: U gaat terugbetalen\n\nBeste R. Jansen,\n\nUw studieschuld is € 18.450,62. U gaat terugbetalen vanaf 1 januari 2027.\nUw maandbedrag is € 86,12. Wij schrijven dit elke maand automatisch af.\nVerdient u weinig? Vraag dan via Mijn DUO een lager maandbedrag aan (terugbetalen naar draagkracht).\nDoe dat vóór 1 december 2026, dan geldt het lagere bedrag meteen vanaf de eerste afschrijving.\n\nMet vriendelijke groet,\nDUO"
    check(BronZin.teDoen(tdB07)?.vet == ["1 december 2026"], "B07: vóór 1 december 2026", BronZin.teDoen(tdB07).map { $0.markdown } ?? "nil")
    check(BronZin.teDoen("Basisschool De Regenboog\nUitnodiging\n\nKerstviering voor alle ouders en kinderen\nDonderdag 17 december 2026\n17:30 tot 19:00 uur\nIn de aula. Neem een bord en bestek mee.\n\nGroet, de ouderraad") == nil, "uitnodiging: geen te doen")
    check(BronZin.teDoenKop(tdB04, taal: "fr")?.hasPrefix("À faire: “") == true, "kop in het Frans", BronZin.teDoenKop(tdB04, taal: "fr") ?? "nil")

    print("BronZin: de brief niet overtypen (17 nov)")
    let ovBrief = "Zorgverzekeraar Gezond Verder\nDagtekening: 3 november 2026\nWij hebben de premie voor september en oktober 2026 nog niet van u ontvangen.\nLukt dat niet? Bel ons dan voor een betalingsregeling: 040 - 000 11 22.\nMet vriendelijke groet,"
    let ovAntwoord = "Bu bir ödeme bildirimidir.\n\n**Zorgverzekeraar Gezond Verder**\n**Dagtekening: 3 november 2026**\nWij hebben de premie voor september en oktober 2026 nog niet van u ontvangen.\nLukt dat niet? Bel ons dan voor een betalingsregeling: 040 - 000 11 22.\n\nÖdeme planı için arayabilirsin."
    check(BronZin.zonderOvergetypteBrief(ovAntwoord, bron: ovBrief) == "Bu bir ödeme bildirimidir.\n\nÖdeme planı için arayabilirsin.", "overgetypte brief eruit", BronZin.zonderOvergetypteBrief(ovAntwoord, bron: ovBrief))
    check(BronZin.zonderOvergetypteBrief("Ze schrijven: \"Lukt dat niet? Bel ons dan voor een betalingsregeling\". Bel ze dus.", bron: ovBrief).contains("Bel ze dus"), "een losse geciteerde zin blijft")

    print("\nBronZin: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
