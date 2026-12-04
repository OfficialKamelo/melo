// Toetst Schoolmail.swift (18 nov 2026, dagfuncties stap 3): studiedag, uitje, schoolreis, ouderavond en sportdag uit mail van
// school, opvang of club, met "Neem mee" in de notitie. Elke mail is nieuw geschreven voor deze toets (NL, EN, DE). Ook wat NIET
// mag: reclame, afgelast, twee dagen, datum voorbij, geen school, geen gebeurtenis. Op de Mac, zonder model.
// Draai: sh toets-schoolmail.sh
import Foundation

@main struct ToetsSchoolmail {
  static var goed = 0, fout = 0
  static func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") }
  }
  static let k = Calendar.current
  static func dag(_ j: Int, _ m: Int, _ d: Int, _ u: Int = 0, _ mi: Int = 0) -> Date {
    k.date(from: DateComponents(year: j, month: m, day: d, hour: u, minute: mi))!
  }
  static let nu = dag(2026, 11, 18, 9)
  static func s(_ t: String, _ naam: String = "De Regenboog", taal: String = "nl") -> Schoolmail.Punt? {
    Schoolmail.lees(t, naam: naam, taal: taal, nu: nu)
  }

  static func main() {
    // MARK: wel
    let a = s("Beste ouders,\nOp vrijdag 4 december 2026 is er een studiedag. Alle leerlingen zijn die dag vrij.")
    zie("studiedag: hele dag 4 dec", a?.begin == dag(2026, 12, 4) && a?.metTijd == false && a?.minuten == 24 * 60, "\(String(describing: a))")
    zie("studiedag: titel", a?.titel == "Studiedag: De Regenboog", a?.titel ?? "")
    zie("studiedag: melding avond ervoor 19:00", a?.vooraf == 5 * 3600)

    let b = s("Beste ouders van groep 5,\nWoensdag 10 juni 2027 gaan we op schoolreis naar Artis. We vertrekken om 8:30 uur.\nNeem mee: lunchpakket, drinken en een regenjas.")
    zie("schoolreis: 10 juni 8:30", b?.begin == dag(2027, 6, 10, 8, 30) && b?.metTijd == true, "\(String(describing: b))")
    zie("schoolreis: meenemen", b?.meenemen == "lunchpakket, drinken en een regenjas", b?.meenemen ?? "")
    zie("schoolreis: notitie heeft meenemen", b?.notitie.hasPrefix("Meenemen: lunchpakket") == true, b?.notitie ?? "")
    zie("schoolreis: melding avond ervoor", b?.vooraf == 8.5 * 3600 + 5 * 3600)

    let c = s("Beste ouders,\nDe ouderavond van groep 7 is op dinsdag 24 november om 19:30. U bent van harte welkom.")
    zie("ouderavond: 24 nov 19:30", c?.begin == dag(2026, 11, 24, 19, 30), "\(String(describing: c))")
    zie("ouderavond: melding 1 uur", c?.vooraf == 3600)
    zie("ouderavond: titel", c?.titel.hasPrefix("Ouderavond") == true, c?.titel ?? "")

    let d = s("Hallo spelers en ouders,\nZaterdag 12 december 2026 is ons toernooi in Amersfoort. Verzamelen om 9:00 bij de club.\nMeenemen: tenue en bidon.", "VV Hoogland")
    zie("club: toernooi 12 dec 9:00", d?.begin == dag(2026, 12, 12, 9) && d?.titel == "Toernooi: VV Hoogland", "\(String(describing: d))")
    zie("club: meenemen", d?.meenemen == "tenue en bidon", d?.meenemen ?? "")

    let e = s("Beste ouders,\nDe BSO is gesloten op 24 december 2026 vanwege de kerst.", "BSO Zonnetje")
    zie("opvang: vrije dag 24 dec", e?.begin == dag(2026, 12, 24) && e?.titel == "Vrije dag: BSO Zonnetje", "\(String(describing: e))")

    let f = s("Dear parents,\nMonday 4 January 2027 is an inset day. School will be closed to pupils.", "Oakfield Primary", taal: "en")
    zie("en: inset day 4 jan", f?.begin == dag(2027, 1, 4) && f?.titel == "Inset day: Oakfield Primary", "\(String(describing: f))")

    let g = s("Dear parents,\nClass 3 will go on a field trip to the Science Museum on 27 November.\nPlease bring: a packed lunch and a coat.", "Oakfield Primary", taal: "en")
    zie("en: field trip 27 nov", g?.begin == dag(2026, 11, 27) && g?.meenemen == "a packed lunch and a coat", "\(String(describing: g))")

    let h = s("Liebe Eltern,\nder Elternabend der Klasse 4b findet am 2. Dezember 2026 um 19:30 Uhr statt.", "Grundschule am Park", taal: "de")
    zie("de: Elternabend 2 Dez 19:30", h?.begin == dag(2026, 12, 2, 19, 30) && h?.titel == "Elternabend: Grundschule am Park", "\(String(describing: h))")

    let i = s("Liebe Eltern,\nam 9. Dezember 2026 ist Wandertag. Bitte mitbringen: feste Schuhe und Proviant.", "Grundschule am Park", taal: "de")
    zie("de: Wandertag mitbringen", i?.begin == dag(2026, 12, 9) && i?.meenemen == "feste Schuhe und Proviant" && i?.titel.hasPrefix("Ausflug") == true, "\(String(describing: i))")

    let j = s("Beste ouders,\nDe vorige ouderavond was op 3 oktober 2026. De sportdag is op vrijdag 19 juni 2027.")
    zie("voorbije datum ernaast: sportdag 19 juni", j?.begin == dag(2027, 6, 19), "\(String(describing: j))")
    // Zonder jaar leest BronZin "3 oktober" als volgend jaar (meer dan een week voorbij): twee dagen, dus twijfel, geen kaart.
    zie("voorbije datum zonder jaar: twijfel", s("Beste ouders,\nDe vorige ouderavond was op 3 oktober. De sportdag is op vrijdag 19 juni 2027.") == nil)

    // MARK: niet
    zie("niet: reclame schoolfoto", s("Beste ouders,\nBestel nu de schoolfoto's met 20% korting, alleen tot 1 december 2026!") == nil)
    zie("niet: afgelast", s("Beste ouders,\nDe sportdag van 5 december 2026 gaat niet door vanwege het weer.") == nil)
    zie("niet: twee studiedagen", s("Beste ouders,\nOp 3 december 2026 en 4 december 2026 zijn er studiedagen.") == nil)
    zie("niet: datum voorbij", s("Beste ouders,\nOp 13 november 2026 was er een studiedag.") == nil)
    zie("niet: geen school (werk)", s("Hoi Mark, ik neem op 4 december 2026 een vrije dag.", "Sanne") == nil)
    zie("niet: geen gebeurtenis", s("Beste ouders,\nHet rapport van groep 5 komt op 12 februari 2027 mee naar huis.") == nil)
    zie("niet: geen datum", s("Beste ouders,\nBinnenkort is er een studiedag, de datum volgt nog.") == nil)
    zie("niet en: cancelled", s("Dear parents,\nThe school trip on 27 November has been cancelled.", taal: "en") == nil)
    zie("niet de: fällt aus", s("Liebe Eltern,\nder Elternabend am 2. Dezember 2026 fällt aus.", taal: "de") == nil)
    zie("niet: tijd voorbij vandaag", s("Beste ouders,\nVandaag 18 november 2026 om 8:00 is de sportdag.") == nil)

    // MARK: MailVondsten
    let mails = [
      MailInvoer(id: "1", vanNaam: "De Regenboog", vanAdres: "noreply@parro.com", onderwerp: "Studiedag",
                 tekst: "Beste ouders,\nOp vrijdag 4 december 2026 is er een studiedag."),
      MailInvoer(id: "2", vanNaam: "De Regenboog", vanAdres: "noreply@parro.com", onderwerp: "Schoolreis",
                 tekst: "Beste ouders,\nOp 10 juni 2027 schoolreis!", verdacht: true),
    ]
    let vs = MailVondsten.vondsten(in: mails, taal: "nl", nu: nu)
    zie("mail: studiedag als school", vs.map(\.sleutel) == ["school|1"], "\(vs.map(\.sleutel))")
    zie("mail: open tot de dag", vs.first?.openstaand(nu: dag(2026, 12, 4, 20)) == true && vs.first?.openstaand(nu: dag(2026, 12, 5, 8)) == false)
    zie("kandidaat: studiedag", MailVondsten.kandidaat(onderwerp: "Studiedag 4 december", stukje: ""))
    zie("kandidaat: Elternabend", MailVondsten.kandidaat(onderwerp: "Einladung zum Elternabend", stukje: ""))

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
