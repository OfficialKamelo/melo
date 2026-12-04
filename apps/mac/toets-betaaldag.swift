// Toetst Betaaldag (Gedeeld/Betaaldag.swift): de datum en het bedrag op de agendakaart komen letterlijk uit de brief, twee
// datums laten jou kiezen, en bij oplichting, geld terug, een medische brief of een datum die voorbij is komt er geen kaart.
// Op de Mac, zonder model, zonder simulator en zonder agenda. Draai: sh toets-betaaldag.sh
import Foundation

@main struct ToetsBetaaldag {
  static var goed = 0, fout = 0
  static func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") }
  }
  static let k = Calendar.current
  static func dag(_ j: Int, _ m: Int, _ d: Int) -> Date { k.date(from: DateComponents(year: j, month: m, day: d))! }
  static let nu = k.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 10))!

  static let tandarts = """
  Tandartspraktijk Stralend Lachen
  Oudegracht 12, 3511 AA Utrecht
  Factuur 2026-1042
  Datum: 20 oktober 2026
  Controle en reiniging, 14 oktober 2026 Kleine vulling, linksboven € 56,00
  Totaal te betalen € 145,00
  € 89,00
  Graag binnen 14 dagen betalen, vóór 3 november 2026, op rekening NL00 BANK 0000
  0000 00 onder vermelding van factuur 2026-1042.
  """
  static let engels = """
  Bright Smile Dental
  Invoice 2026-1042
  Date: 20 October 2026
  Total due € 145.00
  Please pay within 14 days, before 3 November 2026, to account NL00 BANK 0000 0000
  00, quoting invoice 2026-1042.
  """
  static let duits = """
  Zahnarztpraxis Strahlendes Lächeln
  Rechnung 2026-1042
  Datum: 20. Oktober 2026
  Gesamtbetrag 145,00 €
  Bitte innerhalb von 14 Tagen bezahlen, bis zum 3. November 2026, auf das Konto DE00
  0000 0000 0000 0000 00, mit der Rechnungsnummer 2026-1042.
  """
  static let tweeDatums = """
  Gemeente Utrecht
  Aanmaning afvalstoffenheffing
  U heeft het bedrag van € 412,60 nog niet betaald. Betaal uiterlijk 1 december 2026.
  Betaalt u in termijnen, maak dan de eerste termijn over vóór 3 december 2026.
  """
  static let naDagtekening = """
  Belastingdienst
  Aanslag motorrijtuigenbelasting
  Dagtekening: 4 november 2026
  Te betalen: € 212,46
  Betaal binnen 30 dagen na de dagtekening van deze aanslag.
  """
  static let zonderDatum = """
  Fietsenmaker De Spaak
  Factuur 77
  Totaal te betalen € 64,50
  Graag binnen 14 dagen betalen.
  """
  static let nieuwRekeningnummer = """
  Woningstichting Thuis
  Ons rekeningnummer is gewijzigd. Maak de huur van € 845,00 vóór 5 november 2026 over naar NL12 BANK 0123 4567 89.
  """
  static let terug = """
  Energiebedrijf Groen
  Jaarafrekening 2026
  U krijgt € 236,18 van ons terug. Wij betalen dit vóór 20 november 2026 aan u uit.
  """
  static let voorbij = """
  Sportschool Fit
  Factuur 12
  Te betalen € 39,95 vóór 15 oktober 2026.
  """
  static let bezwaar = """
  Gemeente Utrecht
  Besluit huurtoeslag
  Bent u het niet eens met dit besluit? Dien dan vóór 1 januari 2027 schriftelijk bezwaar in bij ons.
  """
  static let formulier = """
  DUO
  Stuur het formulier vóór 1 december 2026 terug.
  Lukt dat niet, bel ons dan uiterlijk 15 december 2026.
  """

  /// Elke dag op de kaart staat letterlijk in de brief.
  static func inBrief(_ v: Betaaldag.Voorstel, _ brief: String) -> Bool {
    v.dagen.allSatisfy { d in
      let c = k.dateComponents([.year, .month, .day], from: d)
      return BronZin.datums(in: brief).contains { $0.dag == c.day && $0.maand == c.month && ($0.jaar == nil || $0.jaar == c.year) }
    }
  }

  static func main() {
    let nl = Betaaldag.lees(tandarts, taal: "nl", nu: nu)
    zie("nl: één dag, 3 november 2026", nl?.dagen == [dag(2026, 11, 3)], "\(String(describing: nl))")
    zie("nl: bedrag uit de brief", nl?.bedrag == "€ 145,00", "\(String(describing: nl?.bedrag))")
    zie("nl: titel met afzender", nl?.titel == "Betalen: Tandartspraktijk Stralend Lachen · € 145,00", "\(String(describing: nl?.titel))")
    zie("nl: notitie met rekening en kenmerk", nl?.notitie.contains("NL00 BANK 0000 0000 00") == true && nl?.notitie.contains("factuur 2026-1042") == true, "\(String(describing: nl?.notitie))")
    zie("nl: datum staat in de brief", nl.map { inBrief($0, tandarts) } == true)
    zie("nl: een rekening", nl?.betalen == true)

    let en = Betaaldag.lees(engels, taal: "en", nu: nu)
    zie("en: 3 November 2026, € 145.00", en?.dagen == [dag(2026, 11, 3)] && en?.bedrag == "€ 145.00", "\(String(describing: en))")
    let de = Betaaldag.lees(duits, taal: "de", nu: nu)
    zie("de: 3. November 2026, 145,00 €", de?.dagen == [dag(2026, 11, 3)] && de?.bedrag == "145,00 €", "\(String(describing: de))")

    let twee = Betaaldag.lees(tweeDatums, taal: "nl", nu: nu)
    zie("twee datums: jij kiest", twee?.dagen == [dag(2026, 12, 1), dag(2026, 12, 3)], "\(String(describing: twee?.dagen))")
    zie("twee datums: bedrag", twee?.bedrag == "€ 412,60", "\(String(describing: twee?.bedrag))")

    let na = Betaaldag.lees(naDagtekening, taal: "nl", nu: nu)
    zie("na dagtekening: 4 nov + 30 dagen = 4 december", na?.dagen == [dag(2026, 12, 4)], "\(String(describing: na?.dagen))")
    zie("na dagtekening: bedrag", na?.bedrag == "€ 212,46", "\(String(describing: na?.bedrag))")

    zie("binnen 14 dagen zonder datum: geen kaart", Betaaldag.lees(zonderDatum, taal: "nl", nu: nu) == nil)
    zie("nieuw rekeningnummer: geen kaart", Betaaldag.lees(nieuwRekeningnummer, taal: "nl", nu: nu) == nil)
    zie("oplichting (nep): geen kaart", Betaaldag.lees(tandarts, nep: true, taal: "nl", nu: nu) == nil)
    zie("medisch: geen kaart", Betaaldag.lees(tandarts, medisch: true, taal: "nl", nu: nu) == nil)
    zie("geld terug: geen kaart", Betaaldag.lees(terug, taal: "nl", nu: nu) == nil, "\(String(describing: Betaaldag.lees(terug, taal: "nl", nu: nu)))")
    zie("datum voorbij: geen kaart", Betaaldag.lees(voorbij, taal: "nl", nu: nu) == nil)
    zie("leeg: geen kaart", Betaaldag.lees("", taal: "nl", nu: nu) == nil)

    let bz = Betaaldag.lees(bezwaar, taal: "nl", nu: nu)
    zie("bezwaar: te doen op 1 januari 2027", bz?.dagen == [dag(2027, 1, 1)] && bz?.betalen == false && bz?.bedrag == nil, "\(String(describing: bz))")
    zie("bezwaar: zin uit de brief in de notitie", bz?.notitie.contains("schriftelijk bezwaar") == true, "\(String(describing: bz?.notitie))")
    let fo = Betaaldag.lees(formulier, taal: "nl", nu: nu)
    zie("formulier: twee termijnen, jij kiest", fo?.dagen == [dag(2026, 12, 1), dag(2026, 12, 15)], "\(String(describing: fo?.dagen))")

    // Nooit een dag of bedrag die niet in de brief staat, bij alle brieven hierboven.
    for (naam, b) in [("tandarts", tandarts), ("engels", engels), ("duits", duits), ("twee", tweeDatums), ("bezwaar", bezwaar), ("formulier", formulier)] {
      if let v = Betaaldag.lees(b, taal: "nl", nu: nu) {
        zie("\(naam): dagen in de brief", inBrief(v, b))
        zie("\(naam): bedrag in de brief", v.bedrag.map { b.contains($0) } ?? true)
      }
    }
    zie("melding de dag ervoor om 09:00", k.date(byAdding: .second, value: -Int(Betaaldag.meldingVooraf), to: dag(2026, 11, 3)) == k.date(from: DateComponents(year: 2026, month: 11, day: 2, hour: 9)))

    let zin = Betaaldag.gezetZin(dag(2026, 11, 3), taal: "nl")
    zie("zin na Zet erin", zin.hasPrefix("Staat in je agenda op ") && zin.contains("3 november 2026"), zin)

    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
