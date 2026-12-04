// Toets voor Gedeeld/Budget.swift: drie bankformaten (nepgegevens) en de bedragen tot op de cent. Draai: sh toets-budget.sh
import Foundation

var goed = 0, fout = 0
func zie(_ naam: String, _ ok: Bool, _ extra: String = "") {
  if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra)") }
}

@main struct ToetsBudget {
  static func main() {
    // ING: puntkomma, Af Bij, bedrag zonder teken, datum jjjjmmdd.
    let ing = """
    "Datum";"Naam / Omschrijving";"Rekening";"Tegenrekening";"Code";"Af Bij";"Bedrag (EUR)";"Mutatiesoort";"Mededelingen"
    "20261001";"Albert Heijn 1234 AMSTERDAM";"NL00INGB0000000001";"";"BA";"Af";"23,45";"Betaalautomaat";""
    "20261003";"Werkgever BV";"NL00INGB0000000001";"NL00RABO0000000002";"OV";"Bij";"2.450,00";"Overschrijving";"Salaris"
    "20261005";"Albert Heijn 5678 AMSTERDAM";"NL00INGB0000000001";"";"BA";"Af";"11,05";"Betaalautomaat";""
    "20261010";"Vattenfall";"NL00INGB0000000001";"NL00ABNA0000000003";"IC";"Af";"112,50";"Incasso";""
    "20261102";"Huur Woonstichting";"NL00INGB0000000001";"";"IC";"Af";"950,00";"Incasso";""
    """
    if let o = Budget.lees(ing) {
      zie("ING herkend", o.bank == "ING" && o.posten.count == 5, "\(o.bank) \(o.posten.count)")
      zie("ING uit = 1.097,00", o.uitCenten == 109_700, "\(o.uitCenten)")
      zie("ING in = 2.450,00", o.inCenten == 245_000, "\(o.inCenten)")
      let top = o.grootsteUitgaven()
      zie("ING grootste uitgave huur", top.first?.naam == "Huur Woonstichting" && top.first?.centen == 95_000)
      zie("ING Albert Heijn samengevoegd (2×, 34,50)", top.contains { $0.keer == 2 && $0.centen == 3_450 }, "\(top)")
      zie("ING per maand: okt en nov", o.perMaand().map(\.maand) == ["2026-10", "2026-11"])
      zie("ING periode", o.van == "2026-10-01" && o.tot == "2026-11-02")
    } else { zie("ING herkend", false, "nil") }

    // Rabobank: komma, bedrag met + of -, aanhalingstekens, komma in een naam.
    let rabo = """
    "IBAN/BBAN","Munt","BIC","Volgnr","Datum","Rentedatum","Bedrag","Saldo na trn","Tegenrekening IBAN/BBAN","Naam tegenpartij","Omschrijving-1"
    "NL00RABO0000000001","EUR","RABONL2U","1","2026-10-02","2026-10-02","-4,99","100,00","","Spotify AB","abonnement"
    "NL00RABO0000000001","EUR","RABONL2U","2","2026-10-04","2026-10-04","+1.000,00","1100,00","","Jansen, P.","terugbetaling"
    "NL00RABO0000000001","EUR","RABONL2U","3","2026-10-06","2026-10-06","-62,30","1037,70","","Jumbo Utrecht","boodschappen"
    """
    if let o = Budget.lees(rabo) {
      zie("Rabobank herkend", o.bank == "Rabobank" && o.posten.count == 3, "\(o.bank) \(o.posten.count)")
      zie("Rabobank uit = 67,29", o.uitCenten == 6_729, "\(o.uitCenten)")
      zie("Rabobank in = 1.000,00, naam met komma heel", o.inCenten == 100_000 && o.posten.contains { $0.naam == "Jansen, P." })
    } else { zie("Rabobank herkend", false, "nil") }

    // ABN AMRO (.TAB): geen kop, tab, naam in de omschrijving.
    let abn = [
      "123456789\tEUR\t20261007\t500,00\t480,00\t20261007\t-20,00\t/TRTP/SEPA OVERBOEKING/IBAN/NL00/BIC/X/NAME/Bol.com BV/REMI/bestelling",
      "123456789\tEUR\t20261008\t480,00\t1480,00\t20261008\t1000,00\t/TRTP/SEPA OVERBOEKING/IBAN/NL00/BIC/X/NAME/Werkgever BV/REMI/salaris",
      "123456789\tEUR\t20261009\t1480,00\t1475,50\t20261009\t-4,50\tBEA, Apple Pay  Kiosk Centraal,PAS123",
    ].joined(separator: "\n")
    if let o = Budget.lees(abn) {
      zie("ABN AMRO herkend", o.bank == "ABN AMRO" && o.posten.count == 3, "\(o.bank) \(o.posten.count)")
      zie("ABN AMRO uit = 24,50", o.uitCenten == 2_450, "\(o.uitCenten)")
      zie("ABN AMRO naam uit /NAME/", o.posten.first?.naam == "Bol.com BV", o.posten.first?.naam ?? "")
      zie("ABN AMRO naam uit BEA", o.posten.last?.naam == "Kiosk Centraal", o.posten.last?.naam ?? "")
    } else { zie("ABN AMRO herkend", false, "nil") }

    // Geen afschrift: een gewone tekst of tabel zonder bedragen.
    zie("Gewone tekst is geen afschrift", Budget.lees("Hallo,\nIk kom morgen.\nGroet") == nil)
    zie("Tabel zonder bedrag is geen afschrift", Budget.lees("naam,leeftijd\nAnna,30\nBen,40") == nil)

    // Bedragen en weergave.
    zie("bedrag 1.234,56", Budget.bedrag("1.234,56") == 123_456)
    zie("bedrag 12.50", Budget.bedrag("12.50") == 1_250)
    zie("bedrag -0,5", Budget.bedrag("-0,5") == -50)
    zie("bedrag € 3", Budget.bedrag("€ 3") == 300)
    zie("geen bedrag", Budget.bedrag("abc") == nil && Budget.bedrag("") == nil)
    zie("euro nl", Budget.euro(123_456) == "€ 1.234,56", Budget.euro(123_456))
    zie("euro en", Budget.euro(123_456, taal: "en") == "€1,234.56", Budget.euro(123_456, taal: "en"))
    zie("datum 15-10-2026", Budget.datum("15-10-2026") == "2026-10-15")

    // Wat het model krijgt: alle bedragen staan erin, met de regel dat het niets mag uitrekenen.
    if let o = Budget.lees(ing) {
      let t = Budget.voorModel(o, taal: "nl")
      zie("voor het model: bedragen en regel", t.contains("€ 1.097,00") && t.contains("€ 2.450,00") && t.contains("reken zelf niets uit"))
    }
    // Dagtoets 29 okt: een regel zonder datum of bedrag telt niet mee, en de kop zegt dat.
    let metFout = "Datum,Omschrijving,Bedrag\n2026-10-01,Salaris Fictief BV,2800.00\n2026-10-02,Huur,-1150.00\n2026-13-40,Onleesbare regel,abc\n2026-10-07,Supermarkt,-84.60\n"
    if let o = Budget.lees(metFout) {
      zie("foutregel: 3 gelezen, 1 overgeslagen", o.posten.count == 3 && o.overgeslagen == 1, "\(o.posten.count) / \(o.overgeslagen)")
      zie("foutregel: de kop zegt het", Budget.kop(o, taal: "nl").contains("1 regel niet gelezen"), Budget.kop(o, taal: "nl"))
    } else { zie("foutregel: afschrift gelezen", false) }
    if let o = Budget.lees(ing) { zie("zonder foutregel niets erbij", o.overgeslagen == 0 && !Budget.kop(o, taal: "nl").contains("niet gelezen")) }
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
