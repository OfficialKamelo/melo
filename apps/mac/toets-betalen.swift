// Toetst Betalen.swift: wat de app zelf uit een rekening haalt. De teksten zijn zoals PDFKit ze uit de proef-PDF's
// van 23 okt las (het bedrag van de eerste regel staat los onder het totaal). Draai: sh toets-betalen.sh
import Foundation

var goed = 0, fout = 0
func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") } }

let nl = """
Tandartspraktijk Stralend Lachen
Oudegracht 12, 3511 AA Utrecht
Mevrouw S. de Vries
Lindelaan 4, Utrecht
Factuur 2026-1042
Datum: 20 oktober 2026
Controle en reiniging, 14 oktober 2026 Kleine vulling, linksboven € 56,00
Totaal te betalen € 145,00
€ 89,00
Graag binnen 14 dagen betalen, vóór 3 november 2026, op rekening NL00 BANK 0000
0000 00 onder vermelding van factuur 2026-1042.
Uw zorgverzekeraar vergoedt misschien een deel. Stuur deze factuur binnen 6 maanden
naar hen.
Vragen? Bel ons op werkdagen tussen 9:00 en 17:00.
"""
let en = """
Bright Smile Dental
Invoice 2026-1042
Date: 20 October 2026
Check-up and cleaning, 14 October 2026 Small filling, upper left € 56.00
Total due € 145.00
€ 89.00
Please pay within 14 days, before 3 November 2026, to account NL00 BANK 0000 0000
00, quoting invoice 2026-1042.
Your insurer may refund part of this. Send this invoice to them within 6 months.
"""
let de = """
Zahnarztpraxis Strahlendes Lächeln
Rechnung 2026-1042
Datum: 20. Oktober 2026
Kontrolle und Reinigung, 14. Oktober 2026 Kleine Füllung, oben links 56,00 €
Gesamtbetrag 145,00 €
89,00 €
Bitte innerhalb von 14 Tagen bezahlen, bis zum 3. November 2026, auf das Konto DE00
0000 0000 0000 0000 00, mit der Rechnungsnummer 2026-1042.
"""

@main struct ToetsBetalen {
  static func main() {
    let g = Betalen.lees(nl)
    zie("nl: bedrag is het totaal, niet € 89,00", g?.bedrag == "€ 145,00", "\(String(describing: g))")
    zie("nl: termijn", g?.termijn == "3 november 2026", "\(String(describing: g?.termijn))")
    zie("nl: rekening over twee regels", g?.rekening == "NL00 BANK 0000 0000 00", "\(String(describing: g?.rekening))")
    zie("nl: kenmerk", g?.kenmerk == "factuur 2026-1042", "\(String(describing: g?.kenmerk))")
    let k = g.map { Betalen.kop($0, taal: "nl") } ?? ""
    print("   kop nl: \(k.replacingOccurrences(of: "\n", with: " ⏎ "))")
    zie("nl: kop", k == "**Te betalen: € 145,00** vóór 3 november 2026\nNaar NL00 BANK 0000 0000 00 · o.v.v. factuur 2026-1042")

    let e = Betalen.lees(en)
    zie("en: bedrag, termijn, rekening, kenmerk", e == Betalen.Gegevens(bedrag: "€ 145.00", termijn: "3 November 2026", rekening: "NL00 BANK 0000 0000 00", kenmerk: "invoice 2026-1042"), "\(String(describing: e))")
    let d = Betalen.lees(de)
    zie("de: bedrag, termijn, rekening, kenmerk", d == Betalen.Gegevens(bedrag: "145,00 €", termijn: "3. November 2026", rekening: "DE00 0000 0000 0000 0000 00", kenmerk: "2026-1042"), "\(String(describing: d))")
    print("   kop de: \(d.map { Betalen.kop($0, taal: "de") }?.replacingOccurrences(of: "\n", with: " ⏎ ") ?? "-")")

    // Alleen een termijn in dagen; en een bedrag op de regel onder "Te betalen".
    let kort = Betalen.lees("Gemeente Utrecht\nAanslag afvalstoffenheffing\nTe betalen\n€ 312,40\nBetaal binnen 30 dagen.")
    zie("bedrag op de volgende regel, termijn in dagen", kort?.bedrag == "€ 312,40" && kort?.termijn == "binnen 30 dagen", "\(String(describing: kort))")
    zie("kop met termijn in dagen", kort.map { Betalen.kop($0, taal: "nl") } == "**Te betalen: € 312,40** binnen 30 dagen")

    // Geen rekening: geen kop.
    zie("brief zonder bedrag", Betalen.lees("Beste Sanne,\nUw afspraak is verzet naar 3 november 2026 om 10:00.\nMet vriendelijke groet") == nil)
    zie("uitslag met waarden", Betalen.lees("Glucose | 6,8 mmol/l | 4,0 - 6,1\nHbA1c | 48 mmol/mol | 20 - 42") == nil)
    zie("geen woorden in een woord: 'nearby 3 May 2026'", Betalen.lees("Total due € 10,00\nWe are nearby 3 May 2026")?.termijn == nil)
    zie("model krijgt bedrag en termijn", Betalen.voorModel(g!, taal: "nl").contains("€ 145,00, 3 november 2026"))

    // Na het antwoord: zinnen die de kop tegenspreken eruit (meting 23 okt: "DE0000000000000000" met cijfers te weinig).
    let dg = d!
    let deFout = "Die Rechnung schickt die Zahnarztpraxis. Bitte zahl 145,00 € auf das Konto DE0000000000000000. Ruf bei Fragen an."
    zie("na: verkeerd rekeningnummer eruit", Betalen.naAntwoord(deFout, dg) == "Die Rechnung schickt die Zahnarztpraxis. Ruf bei Fragen an.", Betalen.naAntwoord(deFout, dg))
    let goedDE = "Überweise auf DE00 0000 0000 0000 0000 00 mit der Rechnungsnummer."
    zie("na: juist rekeningnummer blijft", Betalen.naAntwoord(goedDE, dg) == goedDE, Betalen.naAntwoord(goedDE, dg))
    let nlFout = "De afzender is Tandartspraktijk Stralend Lachen.\nJe hebt € 89,00 al betaald. Betaal €145 vóór 3 november 2026.\nStuur de factuur naar je zorgverzekeraar. Stuur de factuur naar je zorgverzekeraar."
    zie("na: ander bedrag en herhaling eruit, €145 blijft", Betalen.naAntwoord(nlFout, g!) == "De afzender is Tandartspraktijk Stralend Lachen.\nBetaal €145 vóór 3 november 2026.\nStuur de factuur naar je zorgverzekeraar.", Betalen.naAntwoord(nlFout, g!))
    let schoon = "**Wat je kunt doen**\nStuur de factuur binnen 6 maanden naar je zorgverzekeraar."
    zie("na: schoon antwoord blijft gelijk", Betalen.naAntwoord(schoon, g!) == schoon)
    let boete = "De praktijk vraagt je binnen 14 dagen te betalen. Als je dat niet doet, krijg je een boete."
    zie("na: verzonnen boete eruit", Betalen.naAntwoord(boete, g!, document: nl) == "De praktijk vraagt je binnen 14 dagen te betalen.")
    zie("na: boete die in de brief staat blijft", Betalen.naAntwoord(boete, g!, document: nl + "\nNa de termijn rekenen wij een boete van € 145,00.") == boete)
    // Vervaldatum voor de herinnering in WhatsApp (Pro, 24 okt).
    let kal = Calendar(identifier: .gregorian)
    func dmj(_ s: String) -> String { Betalen.vervaldatum(s).map { let c = kal.dateComponents([.day, .month, .year], from: $0); return "\(c.day!)-\(c.month!)-\(c.year!)" } ?? "nil" }
    zie("vervalt: 3 november 2026", dmj("3 november 2026") == "3-11-2026", dmj("3 november 2026"))
    zie("vervalt: 3 nov. 2026", dmj("3 nov. 2026") == "3-11-2026", dmj("3 nov. 2026"))
    zie("vervalt: November 3, 2026", dmj("November 3, 2026") == "3-11-2026", dmj("November 3, 2026"))
    zie("vervalt: 1. März 2027", dmj("1. März 2027") == "1-3-2027", dmj("1. März 2027"))
    zie("vervalt: 03-11-2026", dmj("03-11-2026") == "3-11-2026", dmj("03-11-2026"))
    zie("vervalt: 3/11/26", dmj("3/11/26") == "3-11-2026", dmj("3/11/26"))
    zie("vervalt: 31-02-2026 bestaat niet", dmj("31-02-2026") == "nil")
    let nu = kal.date(from: DateComponents(year: 2026, month: 10, day: 24, hour: 9))!
    zie("vervalt: binnen 14 dagen", Betalen.vervaldatum("binnen 14 dagen", nu: nu) == kal.date(from: DateComponents(year: 2026, month: 11, day: 7)))
    zie("vervalt: uit een rekening", Betalen.lees(nl).flatMap { $0.termijn }.flatMap { Betalen.vervaldatum($0) } != nil)
    // Dagtoets 29 okt (K05): "Bedrag: … Betaal uiterlijk op …" was eerst geen rekening, dus geen vaste regel boven het antwoord.
    let noord = "Fictieve Organisatie Noord\nFactuur\nFactuurdatum: 20 oktober 2026\nFactuurnummer: F-2026-1042\nOmschrijving: jaarbijdrage 2026\nBedrag: € 412,80\n\nBetaal uiterlijk op 1 december 2026.\nVermeld bij betaling het betalingskenmerk TEST-1042."
    let gNoord = Betalen.lees(noord)
    zie("K05 bedrag en betaal uiterlijk", gNoord?.bedrag == "€ 412,80" && gNoord?.termijn == "1 december 2026" && gNoord?.kenmerk == "TEST-1042" && gNoord?.rekening == nil, String(describing: gNoord))
    let zonderTermijn = Betalen.lees(noord.replacingOccurrences(of: "Betaal uiterlijk op 1 december 2026.\n", with: "Graag betalen.\n"))
    zie("K11 zonder termijn: geen termijn verzonnen", zonderTermijn?.bedrag == "€ 412,80" && zonderTermijn?.termijn == nil, String(describing: zonderTermijn))
    zie("brief met een bedrag zonder betaalopdracht is geen rekening", Betalen.lees("Uw zorgverzekeraar\nBedrag vergoed: € 56,00\nU hoeft niets te doen.") == nil)
    zie("gewijzigd rekeningnummer zonder bedrag is geen rekening", Betalen.lees("Maak de huur vandaag nog over naar NL00 TEST 0000 0000 00.") == nil)
    // Dagtoets 29 okt: "rekeningnummer gewijzigd, maak vandaag over" krijgt een vaste waarschuwing; een gewone rekening niet.
    zie("gewijzigd rekeningnummer: waarschuwing", Betalen.waarschuwing("Let op: vanaf deze maand is ons rekeningnummer gewijzigd. Maak de huur vandaag nog over naar NL00 TEST 0000 0000 00.", taal: "nl")?.contains("oplichting") == true)
    zie("new bank details: warning", Betalen.waarschuwing("Please note our bank details have changed.", taal: "en") != nil)
    let opgeschoond = Betalen.zonderBetaalopdracht("De brief gaat over onderhoud op 17 november. Het is belangrijk om de huur vandaag nog over te maken naar het nieuwe rekeningnummer NL00 TEST 0000 0000 00. Bel bij twijfel de woningstichting.")
    zie("bij de waarschuwing: geen betaalopdracht in de tekst", !opgeschoond.contains("over te maken") && !opgeschoond.contains("NL00") && opgeschoond.contains("onderhoud") && opgeschoond.contains("Bel bij twijfel"), opgeschoond)
    zie("gewone rekening: geen waarschuwing", Betalen.waarschuwing(nl, taal: "nl") == nil && Betalen.waarschuwing(noord, taal: "nl") == nil)
    // Dagtoets 29 okt: geen termijn = dat zeggen; een verzonnen datum gaat eruit; twee termijnen allebei.
    if let z = zonderTermijn {
      zie("K11 kop: geen termijn gevonden", Betalen.kop(z, taal: "nl").contains("geen betaaltermijn gevonden"), Betalen.kop(z, taal: "nl"))
      zie("K11 verzonnen datum eruit", !Betalen.naAntwoord("Het bedrag is € 412,80. De factuur moet op 20 november 2026 worden betaald.", z).contains("20 november"))
    }
    if let g = gNoord {
      zie("K05 juiste datum blijft", Betalen.naAntwoord("Je moet uiterlijk op 1 december 2026 betalen.", g).contains("1 december"))
      zie("K05 factuurdatum als termijn eruit", !Betalen.naAntwoord("De factuur moet op 20 oktober 2026 betaald worden.", g).contains("20 oktober"))
      zie("factuurdatum noemen mag", Betalen.naAntwoord("De factuurdatum is 20 oktober 2026.", g).contains("20 oktober"))
    }
    let a2 = Betalen.lees("Fictieve Organisatie Noord\nFactuur\nFactuurdatum: 20 oktober 2026\nFactuurnummer: F-2026-1042\nBedrag: € 412,80\nVermeld bij betaling het betalingskenmerk TEST-1042.")
    zie("K11 factuur zonder 'betaal': toch een rekening, zonder termijn", a2?.bedrag == "€ 412,80" && a2?.termijn == nil, String(describing: a2))
    let twee = Betalen.lees(noord + "\nBetalingstermijn: binnen 14 dagen na factuurdatum (uiterlijk 3 november 2026).")
    zie("twee termijnen: allebei", twee?.termijn == "1 december 2026 of 3 november 2026", String(describing: twee?.termijn))
    // Gecorrigeerde rekening (bron-zin 6 nov): het juiste bedrag, ook als het oude op dezelfde regel staat.
let correctie1 = "Gecorrigeerde factuur 2026-88431\nIn onze factuur van 12 oktober stond een te hoog bedrag van € 214,60. Dat was onjuist.\nHet juiste bedrag is € 187,35. Wij verzoeken u dit bedrag vóór 30 november 2026 over te maken op NL91 ABNA 0417 1643 00."
zie("correctie: juiste bedrag", Betalen.lees(correctie1)?.bedrag == "€ 187,35", Betalen.lees(correctie1)?.bedrag ?? "nil")
let correctie2 = "Het eerder genoemde bedrag van € 214,60 was onjuist; het juiste bedrag van € 187,35 is te betalen vóór 30 november 2026."
zie("correctie: zelfde regel", Betalen.lees(correctie2)?.bedrag == "€ 187,35", Betalen.lees(correctie2)?.bedrag ?? "nil")

// Toets van 20 (9 nov): het totaal, niet het eerste bedrag; "binnen N dagen na de dagtekening" wordt een dag.
let cjib = "Centraal Justitieel Incassobureau\nDatum: 6 november 2026\nDe boete is € 105,00. Daarbij komen € 9,00 administratiekosten. U betaalt in totaal € 114,00.\nBetaal uiterlijk op 4 december 2026 op rekening NL04 TEST 1234 5670 22 met het betalingskenmerk."
zie("CJIB: totaal € 114,00", Betalen.lees(cjib)?.bedrag == "€ 114,00", Betalen.lees(cjib)?.bedrag ?? "nil")
zie("CJIB: termijn uit de brief, niets uitgerekend", Betalen.lees(cjib)?.termijn == "4 december 2026" && Betalen.lees(cjib)?.uiterlijk == nil)
let incasso = "Incasso Noord B.V.\nDatum: 6 november 2026\nBelbaar Mobiel heeft ons gevraagd een openstaande factuur bij u te innen.\nHoofdsom: € 64,95. Incassokosten: € 40,00. Totaal: € 104,95.\nBetaal het totaal binnen 14 dagen na de datum van deze brief op NL20 ABNA 0123 4567 89 o.v.v. het dossiernummer."
let gi = Betalen.lees(incasso)
zie("incasso: totaal € 104,95", gi?.bedrag == "€ 104,95", gi?.bedrag ?? "nil")
zie("incasso: kop uiterlijk vrijdag 20 november 2026", gi.map { Betalen.kop($0, taal: "nl") }?.contains("uiterlijk vrijdag 20 november 2026") == true, gi.map { Betalen.kop($0, taal: "nl") } ?? "nil")
let zorg = "Zorgverzekeraar Gezond Verder\nDagtekening: 3 november 2026\nHet gaat om 2 maanden van € 143,70, samen € 287,40.\nWilt u dit bedrag binnen 14 dagen na de dagtekening van deze brief betalen op NL45 RABO 0123 9988 77?"
let gz = Betalen.lees(zorg)
zie("zorgverzekeraar: samen € 287,40", gz?.bedrag == "€ 287,40", gz?.bedrag ?? "nil")
zie("zorgverzekeraar: uiterlijk dinsdag 17 november 2026", gz.map { Betalen.kop($0, taal: "nl") }?.contains("uiterlijk dinsdag 17 november 2026") == true, gz.map { Betalen.kop($0, taal: "nl") } ?? "nil")
let gemeente = "Gemeente Zwolle\nDagtekening: 4 november 2026\nU betaalt voor de tweede helft van 2026 in totaal € 212,46:\nrioolheffing € 98,10 en afvalstoffenheffing € 114,36.\nBetaal het totaalbedrag binnen 30 dagen na de dagtekening van deze aanslag\nop rekening NL16 TEST 1234 5670 00 o.v.v. het aanslagnummer."
let gg = Betalen.lees(gemeente)
zie("gemeente: € 212,46 uiterlijk vrijdag 4 december 2026", gg?.bedrag == "€ 212,46" && gg.map { Betalen.kop($0, taal: "nl") }?.contains("uiterlijk vrijdag 4 december 2026") == true, gg.map { Betalen.kop($0, taal: "nl") } ?? "nil")
zie("gemeente: model krijgt de dag", gg.map { Betalen.voorModel($0, taal: "nl") }?.contains("uiterlijk vrijdag 4 december 2026") == true)
zie("gemeente: uitgerekende dag blijft in het antwoord", gg.map { Betalen.naAntwoord("Je moet het bedrag uiterlijk 4 december 2026 betalen.", $0) }?.contains("4 december") == true)
zie("weken: binnen 2 weken na de datum", Betalen.lees("Datum: 2 november 2026\nTe betalen € 50,00 binnen 2 weken na de datum van deze brief.")?.uiterlijk.map { Betalen.dagTekst($0, taal: "nl") } == "maandag 16 november 2026")
zie("Engels: within 14 days of the date", Betalen.lees("Date: 6 November 2026\nTotal due € 80.00. Please pay within 14 days of the date of this letter.").flatMap { $0.uiterlijk }.map { Betalen.dagTekst($0, taal: "en") } == "Friday 20 November 2026")
zie("zonder dagtekening: niets uitgerekend", Betalen.lees("Te betalen € 50,00 binnen 14 dagen na de datum van deze brief.")?.uiterlijk == nil)
zie("bedrag vóór 'te betalen' blijft", Betalen.lees("Huur november € 845,00 te betalen vóór 1 november 2026.")?.bedrag == "€ 845,00")

// Teruggave (toets van 20, B06): een kop "Je krijgt … terug", met het nieuwe termijnbedrag; nooit "betaal".
let energie = "Polderstroom Energie\nDatum: 2 november 2026\nOnderwerp: Uw jaarafrekening 1 oktober 2025 tot en met 30 september 2026\nU heeft dit jaar minder energie verbruikt dan u met uw termijnbedragen heeft betaald.\nU krijgt € 236,18 van ons terug. Dit bedrag staat binnen 10 werkdagen op uw rekening.\nUw nieuwe termijnbedrag wordt € 142,00 per maand, vanaf 1 december 2026. Dat schrijven wij automatisch af.\nWilt u een ander termijnbedrag? Pas het aan in de Polderstroom-app."
zie("energie: geen rekening", Betalen.lees(energie) == nil, String(describing: Betalen.lees(energie)))
let te = Betalen.teruggave(energie)
zie("energie: teruggave € 236,18", te?.bedrag == "€ 236,18", String(describing: te))
let kte = te.map { Betalen.kopTeruggave($0, taal: "nl") } ?? ""
zie("energie: kop", kte == "**Je krijgt € 236,18 terug**\nNieuw termijnbedrag € 142,00 per maand vanaf dinsdag 1 december 2026", kte)
zie("energie: kop zegt nooit betaal", kte.range(of: "betaal|betalen", options: [.regularExpression, .caseInsensitive]) == nil)
zie("energie: model krijgt geen-rekening", te.map { Betalen.voorModelTeruggave($0, taal: "nl") }?.contains("Dit is geen rekening") == true)
zie("energie: 'Je moet € 236,18 betalen' eruit", !Betalen.naTeruggave("De jaarafrekening gaat over 2026.\n\n**Je moet € 236,18 betalen.**", document: energie).contains("betalen"))
zie("energie: verzonnen bedrag eruit, goede zin blijft", Betalen.naTeruggave("Je krijgt € 236,18 terug. Je bespaart € 50,00 per jaar.", document: energie) == "Je krijgt € 236,18 terug.")
zie("teruggave zonder nieuw bedrag", Betalen.teruggave("Belastingdienst\nWij betalen u € 412,00 terug. U krijgt het bedrag binnen 6 weken.").map { Betalen.kopTeruggave($0, taal: "nl") } == "**Je krijgt € 412,00 terug**")
zie("Engels: refund", Betalen.teruggave("Your annual statement\nWe will refund € 80.00 to your account.").map { Betalen.kopTeruggave($0, taal: "en") } == "**You get € 80.00 back**")
zie("terugbetalen moet: geen teruggave", Betalen.teruggave("Dienst Toeslagen\nU heeft te veel zorgtoeslag ontvangen. U moet € 340,00 terugbetalen.") == nil)
zie("rekening blijft rekening", Betalen.teruggave(nl) == nil && Betalen.teruggave(cjib) == nil && Betalen.teruggave(incasso) == nil)
// Tien nieuwe brieven (11 nov, gemeten vóór deze reparatie): de tekst zoals de Mac hem las (Documenten, tabel per kolom).
let n01 = "Waterschap Lingestroom\nAan: H. Vermeulen, Dorpsstraat 15, 4161 AB Heukelum\nDagtekening: 30 oktober 2026\nAanslagbiljet waterschapsbelastingen 2026\nAanslagnummer: 7340.112.908\nOmschrijving\nWatersysteemheffing ingezetenen\nZuiveringsheffing (1 vervuilingseenheid)\nTotaal aanslag\n | Bedrag\n | € 128,40\n | € 74,15\n | € 202,55\nBetaal het totaalbedrag binnen 6 weken na dagtekening op NL95 TEST 1234 5670 33, o.v.v.\nhet aans agnummer.\nLiever in 8 termijnen? Machtig ons dan voor automatische incasso via\nlingestroom.nl/incasso.\nNiet eens met deze aanslag? Maak binnen 6 weken na dagtekening bezwaar.\nAfdeling Belastingen"
let g01 = Betalen.lees(n01)
zie("waterschap: totaal uit de kolom € 202,55", g01?.bedrag == "€ 202,55", g01?.bedrag ?? "nil")
zie("waterschap: binnen 6 weken na dagtekening = vrijdag 11 december 2026", g01?.uiterlijk.map { Betalen.dagTekst($0, taal: "nl") } == "vrijdag 11 december 2026")
let n03 = "Lyceum Westerkwartier\nAan: de ouders van Daan Bos, klas 2B\nDatum: 4 november 2026\nOnderwerp: Ouderbijdrage en werkweek schooljaar 2026-2027\nBeste ouders,\nHieronder ziet u wat wij dit schooljaar voor Daan vragen. De ouderbijdrage is vrijwillig.\nOmschrijving\nOuderbijdrage (vrijwilig)\nWerkweek Ardennen\nTotaal\n | Bedrag | Uiterlijk betalen\n | € 65,00 | 1 december 2026\n€ 245,00 | 1 december 2026\n | € 310,00\nBetaal via de betaallink in de ouderapp of op NL89 TEST 1234 5670 44 o.v.v. de naam en\nklas van uw kind.\nKunt u de werkweek niet betalen? Neem dan contact op met de mentor; samen zoeken we een oplossing.\nMet vriendelijke groet,\nDe schoolleiding"
zie("school: totaal uit de kolom € 310,00", Betalen.lees(n03)?.bedrag == "€ 310,00", Betalen.lees(n03)?.bedrag ?? "nil")
let n10 = "Belastingdienst\nAan: mevrouw E. de Wit, Stationsweg 31, 9401 KV Assen\nDagtekening: 6 november 2026\nNaheffingsaanslag motorrijtuigenbelasting\nAanslagnummer: 3109.88.441.M.70\nNaheffing motorrijtuigenbelasting | € 120,00\n | € 67,00\n | € 187,00\n | 18-12-2026\nVoor uw auto met kenteken K-882-RT is over het tijdvak 1 juli 2026 tot en met 30 september 2026 te weinig belasting betaald.\nVerzuimboete\nTe betalen\nUiterste betaaldatum\nRekeningnummer: NL10 TEST 1234 5670 11, betalingskenmerk 3109 8844 1700 0012\nBent u het niet eens met deze aanslag? Dan kunt u binnen 6 weken na de dagtekening bezwaar maken.\nBelastingdienst"
zie("naheffing: totaal uit de kolom € 187,00", Betalen.lees(n10)?.bedrag == "€ 187,00", Betalen.lees(n10)?.bedrag ?? "nil")
zie("naheffing: bezwaartermijn is geen betaaltermijn", Betalen.lees(n10)?.uiterlijk == nil)
let n06 = "UWV\nAan: de heer R. Peeters, Kanaalweg 102, 3526 KM Utrecht\nDatum: 9 november 2026\nOnderwerp: Terugvordering WW-uitkering\nGeachte heer Peeters,\nU werkte in september 2026 meer uren dan u aan ons had doorgegeven. Daardoor heeft u te veel WW-uitkering gekregen.\nU moet € 418,60 aan ons terugbetalen.\nBetaal dit bedrag binnen 6 weken na de datum van deze brief op NL41 INGB 0000 0400 25\no.v.v. vorderingsnummer 2026-77193.\nKunt u niet in één keer betalen? Vraag dan via Mijn UWV een betalingsregeling aan.\nBent u het niet eens met deze beslissing? Dan kunt u binnen 6 weken bezwaar maken.\nMet vriendelijke groet,\nUWV"
let g06 = Betalen.lees(n06)
zie("UWV: 'U moet € 418,60 terugbetalen' is een rekening", g06?.bedrag == "€ 418,60", g06?.bedrag ?? "nil")
zie("UWV: binnen 6 weken na de datum = maandag 21 december 2026", g06?.uiterlijk.map { Betalen.dagTekst($0, taal: "nl") } == "maandag 21 december 2026")
zie("UWV: geen teruggave", Betalen.teruggave(n06) == nil)
let n07 = "Gemeente Deventer\nAan: J. Willems, Brinkpad 9, 7411 KT Deventer\nDagtekening: 5 november 2026\nNaheffingsaanslag parkeerbelasting\nAanslagnummer: 61-2026-118420\nOp 3 november 2026 om 14:22 stond uw auto met kenteken 7-ZXK-41 aan de Brink zonder\ngeldig parkeerrecht.\nParkeerbelasting (1 uur): € 3,40\nKosten naheffingsaanslag: € 75,10\nTe betalen: € 78,50\nBetaal binnen 1 maand na de dagtekening van deze aanslag op NL83 TEST 1234 5670 55\no.v.v. het aanslagnummer.\nNiet eens met de aanslag? Maak binnen 6 weken na de dagtekening bezwaar via\ndeventer.nl/parkeren.\nTeam Parkeren"
let g07 = Betalen.lees(n07)
zie("parkeerboete: binnen 1 maand na de dagtekening = zaterdag 5 december 2026, niet de bezwaartermijn", g07?.uiterlijk.map { Betalen.dagTekst($0, taal: "nl") } == "zaterdag 5 december 2026", g07?.uiterlijk.map { Betalen.dagTekst($0, taal: "nl") } ?? "nil")
zie("DUO: 'U gaat terugbetalen' blijft geen rekening", Betalen.lees("DUO\nDatum: 3 november 2026\nUw studieschuld is € 18.450,62. U gaat terugbetalen vanaf 1 januari 2027.\nUw maandbedrag is € 86,12. Wij schrijven dit elke maand automatisch af.") == nil)
zie("alleen bezwaar: geen termijn", Betalen.lees("Dagtekening: 2 november 2026\nTe betalen: € 50,00.\nNiet eens? Maak binnen 6 weken na de dagtekening bezwaar.")?.uiterlijk == nil)
zie("geen kolom: losse bedragen blijven zoals ze waren", Betalen.kolomTotaal(["Te betalen", "€ 10,00", "€ 20,00", "€ 40,00"]) == nil)
print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

