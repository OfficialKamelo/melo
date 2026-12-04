// Toets: kaarten tekenen in de taal van de vraag (8 nov, Gedeeld/KaartTaal.swift). Een Duitse vraag op een Nederlandse iPhone
// gaf "Vrijdag 13 nov" en "Zet erin" op de kaart. Zonder scherm: de opmaak met een expliciete taal, MeloTaal.inTaal, en dat
// een bericht de taal van zijn vraag onthoudt (ook in een taak die binnen de vraag begint).
//   sh toets-kaarttaal.sh   (iOS-simulator, zoals toets-vorm.sh)
import Foundation

@main @MainActor struct ToetsKaartTaal {
  static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ naam: String, _ kreeg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(kreeg())") }
  }

  static func main() async {
    let k = Calendar.current
    // Dinsdag 27 oktober 2026, 14:00; vrijdag 13 november 2026 14:30.
    let nu = k.date(from: DateComponents(year: 2026, month: 10, day: 27, hour: 14))!
    let vr = k.date(from: DateComponents(year: 2026, month: 11, day: 13, hour: 14, minute: 30))!
    let morgen = k.date(from: DateComponents(year: 2026, month: 10, day: 28, hour: 9))!

    // Opmaak met een expliciete taal: wat het toestel ook is.
    let de = KaartOpmaak.dag(vr, taal: .de), nl = KaartOpmaak.dag(vr, taal: .nl), en = KaartOpmaak.dag(vr, taal: .en)
    kijk(de.contains("Fr") && de.contains("13") && de.contains("Nov"), "dag Duits", de)
    kijk(nl.contains("vr") && nl.contains("nov"), "dag Nederlands", nl)
    kijk(en.contains("Fri") && en.contains("Nov"), "dag Engels", en)
    kijk(KaartOpmaak.dagLang(vr, taal: .de).contains("Freitag"), "lange dag Duits", KaartOpmaak.dagLang(vr, taal: .de))
    kijk(KaartOpmaak.dagLang(vr, taal: .nl).contains("vrijdag"), "lange dag Nederlands", KaartOpmaak.dagLang(vr, taal: .nl))
    kijk(KaartOpmaak.maand(vr, taal: .de) == "NOV" && KaartOpmaak.maand(k.date(from: DateComponents(year: 2026, month: 3, day: 3))!, taal: .nl) == "MRT",
         "maand op de reiskaart", KaartOpmaak.maand(vr, taal: .de))
    kijk(KaartOpmaak.uur(vr, taal: .de) == "14:30", "uur Duits", KaartOpmaak.uur(vr, taal: .de))
    kijk(KaartOpmaak.uur(vr, taal: .en).contains("PM"), "uur Engels", KaartOpmaak.uur(vr, taal: .en))

    // De typkaart en de klaar-kaart (Vorm.swift).
    kijk(Vormen.dagTekst(vr, nu: nu, taal: .de).hasPrefix("Freitag"), "typkaart dag Duits", Vormen.dagTekst(vr, nu: nu, taal: .de))
    kijk(Vormen.dagTekst(vr, nu: nu, taal: .nl).hasPrefix("Vrijdag"), "typkaart dag Nederlands", Vormen.dagTekst(vr, nu: nu, taal: .nl))
    kijk(Vormen.dagTekst(vr, nu: nu, taal: .en).hasPrefix("Friday"), "typkaart dag Engels", Vormen.dagTekst(vr, nu: nu, taal: .en))
    kijk(Vormen.dagTekst(morgen, nu: nu, taal: .de) == "Morgen" && Vormen.dagTekst(morgen, nu: nu, taal: .en) == "Tomorrow", "morgen in de taal")
    kijk(Vormen.tijdTekst(vr, taal: .en).contains("PM") && Vormen.tijdTekst(vr, taal: .nl) == "14:30", "tijd in de taal")
    kijk(MeloTaal.inTaal(.de) { VormSoort.afspraak.knop } == "Eintragen", "knop op de typkaart Duits")
    kijk(MeloTaal.inTaal(.en) { VormHerhaling(elke: .week, weekdagen: [6]).tekst(vr) } == "Every Friday", "herhaling Engels")
    kijk(MeloTaal.inTaal(.de) { VormHerhaling(elke: .week, weekdagen: [6]).tekst(vr) } == "Jeden Freitag", "herhaling Duits")

    // Openingstijden en reizen tekenen met MeloTaal.nu: binnen inTaal is dat de taal van de vraag.
    let zondag = MeloTaal.inTaal(.de) { Openingstijden.dagNaam(1) }
    kijk(zondag.lowercased().hasPrefix("so"), "openingstijden: zondag in het Duits", zondag)
    kijk(MeloTaal.inTaal(.nl) { Openingstijden.dagNaam(1) }.lowercased().hasPrefix("zo"), "openingstijden: zondag in het Nederlands")
    let reis = MeloTaal.inTaal(.de) { Reizen.wanneer(vr, nil) } ?? ""
    kijk(reis.contains("Nov") && reis.contains("Fr"), "reiskaart: datum Duits", reis)
    kijk(MeloTaal.inTaal(.en) { L("Zet erin", "Add", "Eintragen") } == "Add", "L() binnen inTaal")
    kijk(MeloTaal.inTaal(nil) { MeloTaal.nu } == MeloTaal.toestel, "nil is de taal van het toestel")
    // Buiten inTaal weer de taal van het toestel (knoppen onder het antwoord, Instellingen).
    _ = MeloTaal.inTaal(.de) { 0 }
    kijk(MeloTaal.nu == MeloTaal.toestel, "daarna weer het toestel")

    // Een bericht onthoudt de taal van zijn vraag, ook als het later in een taak ontstaat (Chat.stuur zet $vraag.withValue).
    let los = MeloBericht(ik: false, tekst: "x")
    kijk(los.taal == nil, "bericht buiten een vraag: geen eigen taal")
    let binnen = MeloTaal.$vraag.withValue(.de) { MeloBericht(ik: false, tekst: "x") }
    kijk(binnen.taal == .de, "bericht binnen een Duitse vraag: Duits")
    let later = await MeloTaal.$vraag.withValue(.en) { await Task { MeloBericht(ik: false, tekst: "x") }.value }
    kijk(later.taal == .en, "bericht in een taak binnen een Engelse vraag: Engels")
    // En dan tekent de kaart in die taal.
    kijk(MeloTaal.inTaal(binnen.taal) { Vormen.dagTekst(vr, nu: nu) }.hasPrefix("Freitag"), "kaart van het Duitse bericht: Freitag")

    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
