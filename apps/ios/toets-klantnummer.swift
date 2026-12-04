// Toetst Klantnummer.swift (18 nov 2026, dagfuncties stap 7): klant-, contract-, polis- en lidnummer uit mail (NL, EN, DE), de
// nieuwste mail telt, en Jarig (wie morgen jarig is, leeftijd alleen met geboortejaar, 29 februari). Ook wat NIET mag: een IBAN,
// een datum, een bedrag, verdachte mail, mail van een ander bedrijf. Op de Mac, zonder model.
// Draai: sh toets-klantnummer.sh
import Foundation

@main struct ToetsKlantnummer {
  static var goed = 0, fout = 0
  static func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") }
  }
  static let k = Calendar.current
  static func dag(_ j: Int, _ m: Int, _ d: Int, _ u: Int = 9) -> Date { k.date(from: DateComponents(year: j, month: m, day: d, hour: u))! }

  static func main() {
    func n(_ t: String) -> [String] { Klantnummers.lees(t).map(\.nummer) }
    // MARK: lezen
    zie("nl: klantnummer met spatie", n("Beste klant,\nUw klantnummer: 2045 8812\nFactuurdatum: 12-11-2026") == ["2045 8812"], "\(n("Beste klant,\nUw klantnummer: 2045 8812\nFactuurdatum: 12-11-2026"))")
    zie("nl: 'is' ertussen", n("Je klantnummer is 77120345, bewaar het goed.") == ["77120345"], "\(n("Je klantnummer is 77120345, bewaar het goed."))")
    zie("nl: polisnummer met letters", n("Polisnummer: KL-778812\nIngangsdatum 1 januari 2026") == ["KL-778812"], "\(n("Polisnummer: KL-778812\nIngangsdatum 1 januari 2026"))")
    zie("nl: soort polis", Klantnummers.lees("Polisnummer: KL-778812").first?.soort == .polis)
    zie("nl: contract en klant in één mail", n("Klantnummer: 300112\nContractnummer: 9981-22-310") == ["300112", "9981-22-310"], "\(n("Klantnummer: 300112\nContractnummer: 9981-22-310"))")
    zie("en: customer number", n("Your customer number is 55 120 998.") == ["55 120 998"], "\(n("Your customer number is 55 120 998."))")
    zie("en: membership number", Klantnummers.lees("Membership number: 0047712").first.map { $0.soort == .lid && $0.nummer == "0047712" } == true)
    zie("de: Kundennummer", n("Ihre Kundennummer lautet 4711-0815.") == ["4711-0815"], "\(n("Ihre Kundennummer lautet 4711-0815."))")
    zie("de: Versicherungsnummer", n("Versicherungsnummer: 12.345.678") == ["12.345.678"], "\(n("Versicherungsnummer: 12.345.678"))")
    // niet
    zie("niet: IBAN", n("Rekeningnummer: NL91 ABNA 0417 1643 00") == [])
    zie("niet: IBAN na 'klantnummer' woord in de zin", n("Betaal naar NL91ABNA0417164300 o.v.v. uw naam.") == [])
    zie("niet: datum", n("Klantnummer: 12-11-2026") == [])
    zie("niet: bedrag", n("Klantnummer: 145,00") == [])
    zie("niet: te kort", n("Klantnummer: 12") == [])
    zie("niet: woord zonder nummer", n("Vermeld altijd uw klantnummer bij betaling.") == [])

    // MARK: nieuwste mail
    let mails = [
      Klantnummers.Mail(bedrijf: "Ziggo", adres: "noreply@ziggo.nl", datum: dag(2026, 3, 1), tekst: "Klantnummer: 1111 2222"),
      Klantnummers.Mail(bedrijf: "Ziggo Klantenservice", adres: "service@mail.ziggo.nl", datum: dag(2026, 10, 1), tekst: "Uw klantnummer: 3333 4444"),
      Klantnummers.Mail(bedrijf: "Ziggo", adres: "ziggo@ziggo-veilig.com", datum: dag(2026, 11, 10), tekst: "Uw klantnummer: 9999 9999 is geblokkeerd", verdacht: true),
      Klantnummers.Mail(bedrijf: "Eneco", adres: "noreply@eneco.nl", datum: dag(2026, 11, 12), tekst: "Klantnummer: 5555 6666"),
      Klantnummers.Mail(bedrijf: "Klantenservice", adres: "no-reply@centraalbeheer.nl", datum: dag(2026, 9, 1), tekst: "Polisnummer: 88-12345-01\nKlantnummer: 7001234"),
    ]
    let z = Klantnummers.meestRecent(mails, bedrijf: "Ziggo")
    zie("nieuwste niet-verdachte Ziggo-mail", z?.nummer == "3333 4444", "\(String(describing: z))")
    zie("niet de mail van een ander bedrijf", Klantnummers.meestRecent(mails, bedrijf: "Eneco")?.nummer == "5555 6666")
    let cb = Klantnummers.meestRecent(mails, bedrijf: "Centraal Beheer", soort: .polis)
    zie("op domein (centraalbeheer.nl), soort polis", cb?.nummer == "88-12345-01", "\(String(describing: cb))")
    zie("onbekend bedrijf: nil", Klantnummers.meestRecent(mails, bedrijf: "Vattenfall") == nil)

    // MARK: Jarig
    let lijst = [
      Jarig.Verjaardag(naam: "Tom", dag: 19, maand: 11, jaar: nil),
      Jarig.Verjaardag(naam: "Anna", dag: 19, maand: 11, jaar: 1992),
      Jarig.Verjaardag(naam: "Oma", dag: 20, maand: 11, jaar: 1941),
      Jarig.Verjaardag(naam: "Sam", dag: 29, maand: 2, jaar: 2000),
      Jarig.Verjaardag(naam: "Lisa", dag: 1, maand: 1, jaar: 1990),
    ]
    let m = Jarig.morgen(lijst, nu: dag(2026, 11, 18, 20))
    zie("jarig: Anna en Tom morgen", m.map(\.naam) == ["Anna", "Tom"], "\(m)")
    zie("jarig: Anna wordt 34", m.first?.leeftijd == 34)
    zie("jarig: Tom zonder jaar, geen leeftijd", m.last?.leeftijd == nil)
    zie("jarig: zin nl", Jarig.zin(m, taal: "nl") == "Morgen jarig: Anna (34) en Tom", Jarig.zin(m, taal: "nl") ?? "nil")
    zie("jarig: zin en", Jarig.zin(m, taal: "en") == "Birthday tomorrow: Anna (34) and Tom")
    zie("jarig: 29 feb in gewoon jaar op 28 feb", Jarig.morgen(lijst, nu: dag(2027, 2, 27)).map(\.naam) == ["Sam"])
    zie("jarig: 29 feb in schrikkeljaar op 29 feb", Jarig.morgen(lijst, nu: dag(2028, 2, 28)).map(\.naam) == ["Sam"] && Jarig.morgen(lijst, nu: dag(2028, 2, 27)).isEmpty)
    zie("jarig: over de jaargrens", Jarig.morgen(lijst, nu: dag(2026, 12, 31, 23)).first == Jarig.Morgen(naam: "Lisa", leeftijd: 37))
    zie("jarig: niemand", Jarig.morgen(lijst, nu: dag(2026, 6, 5)).isEmpty && Jarig.zin([]) == nil)

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
