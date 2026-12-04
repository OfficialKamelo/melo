// Toetst Gedeeld/Geld.swift: csv (ING, Rabobank) en CAMT.053 lezen, samenvoegen zonder dubbele posten, categorieën,
// vaste lasten, duurder, dubbel betaald, tot je salaris. Rekent tot op de cent. Gebruik: sh toets-geld.sh
import Foundation

@main struct ToetsGeld {
  static var goed = 0, fout = 0
  static func zie(_ ok: Bool, _ wat: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(wat)") } }

  // ING: puntkomma, "Af Bij", saldo na mutatie, nieuwste bovenaan.
  static let ing = """
  "Datum";"Naam / Omschrijving";"Rekening";"Tegenrekening";"Code";"Af Bij";"Bedrag (EUR)";"Mutatiesoort";"Mededelingen";"Saldo na mutatie";"Tag"
  "20261103";"Ziggo Services BV";"NL01INGB0001";"NL02";"IC";"Af";"49,00";"Incasso";"Ziggo";"2310,40";""
  "20261101";"Ziggo Services BV";"NL01INGB0001";"NL02";"IC";"Af";"49,00";"Incasso";"Ziggo";"2359,40";""
  "20261028";"Spotify AB";"NL01INGB0001";"NL03";"IC";"Af";"12,99";"Incasso";"Spotify";"2408,40";""
  "20261025";"Werkgever BV";"NL01INGB0001";"NL04";"OV";"Bij";"2850,00";"Overschrijving";"Salaris oktober";"2421,39";""
  "20261020";"Albert Heijn 1234";"NL01INGB0001";"";"BA";"Af";"64,20";"Betaalautomaat";"";"-428,61";""
  "20261012";"Albert Heijn 5678";"NL01INGB0001";"";"BA";"Af";"31,15";"Betaalautomaat";"";"-364,41";""
  "20261005";"Thuisbezorgd.nl";"NL01INGB0001";"";"ID";"Af";"28,50";"iDEAL";"";"-333,26";""
  "20261001";"Woonbron";"NL01INGB0001";"NL05";"IC";"Af";"1050,00";"Incasso";"Huur oktober";"-304,76";""
  "20260930";"Ziggo Services BV";"NL01INGB0001";"NL02";"IC";"Af";"49,00";"Incasso";"Ziggo";"745,24";""
  "20260928";"Spotify AB";"NL01INGB0001";"NL03";"IC";"Af";"11,99";"Incasso";"Spotify";"794,24";""
  "20260925";"Werkgever BV";"NL01INGB0001";"NL04";"OV";"Bij";"2850,00";"Overschrijving";"Salaris september";"806,23";""
  "20260915";"Albert Heijn 1234";"NL01INGB0001";"";"BA";"Af";"80,00";"Betaalautomaat";"";"-2043,77";""
  "20260910";"NS Groep";"NL01INGB0001";"";"ID";"Af";"23,40";"iDEAL";"";"-1963,77";""
  "20260901";"Woonbron";"NL01INGB0001";"NL05";"IC";"Af";"1050,00";"Incasso";"Huur september";"-1940,37";""
  "20260830";"Ziggo Services BV";"NL01INGB0001";"NL02";"IC";"Af";"49,00";"Incasso";"Ziggo";"-890,37";""
  "20260828";"Spotify AB";"NL01INGB0001";"NL03";"IC";"Af";"11,99";"Incasso";"Spotify";"-841,37";""
  "20260825";"Werkgever BV";"NL01INGB0001";"NL04";"OV";"Bij";"2850,00";"Overschrijving";"Salaris augustus";"-829,38";""
  "20260810";"Albert Heijn 1234";"NL01INGB0001";"";"BA";"Af";"70,00";"Betaalautomaat";"";"-3679,38";""
  "20260801";"Woonbron";"NL01INGB0001";"NL05";"IC";"Af";"1050,00";"Incasso";"Huur augustus";"-3609,38";""
  """

  static let camt = """
  <?xml version="1.0" encoding="UTF-8"?>
  <Document xmlns="urn:iso:std:iso:20022:tech:xsd:camt.053.001.02"><BkToCstmrStmt><GrpHdr><MsgId>1</MsgId></GrpHdr><Stmt>
  <Acct><Id><IBAN>NL01RABO0001</IBAN></Id><Svcr><FinInstnId><BIC>RABONL2U</BIC><Nm>Rabobank</Nm></FinInstnId></Svcr></Acct>
  <Bal><Tp><CdOrPrtry><Cd>OPBD</Cd></CdOrPrtry></Tp><Amt Ccy="EUR">100.00</Amt><CdtDbtInd>CRDT</CdtDbtInd><Dt><Dt>2026-11-01</Dt></Dt></Bal>
  <Bal><Tp><CdOrPrtry><Cd>CLBD</Cd></CdOrPrtry></Tp><Amt Ccy="EUR">1234.56</Amt><CdtDbtInd>CRDT</CdtDbtInd><Dt><Dt>2026-11-04</Dt></Dt></Bal>
  <Ntry><Amt Ccy="EUR">45.10</Amt><CdtDbtInd>DBIT</CdtDbtInd><BookgDt><Dt>2026-11-02</Dt></BookgDt>
    <NtryDtls><TxDtls><AmtDtls><TxAmt><Amt Ccy="EUR">999.99</Amt></TxAmt></AmtDtls><RltdPties><Dbtr><Nm>L. de Vries</Nm></Dbtr><Cdtr><Nm>Jumbo Utrecht</Nm></Cdtr></RltdPties>
    <RmtInf><Ustrd>Pinbetaling Jumbo</Ustrd></RmtInf></TxDtls></NtryDtls></Ntry>
  <Ntry><Amt Ccy="EUR">1250.00</Amt><CdtDbtInd>CRDT</CdtDbtInd><BookgDt><Dt>2026-11-03</Dt></BookgDt>
    <NtryDtls><TxDtls><RltdPties><Dbtr><Nm>Belastingdienst</Nm></Dbtr><Cdtr><Nm>L. de Vries</Nm></Cdtr></RltdPties></TxDtls></NtryDtls></Ntry>
  <Ntry><Amt Ccy="EUR">8.75</Amt><CdtDbtInd>DBIT</CdtDbtInd><BookgDt><Dt>2026-11-04</Dt></BookgDt>
    <AddtlNtryInf>BEA, Apple Pay Starbucks Amsterdam,PAS123</AddtlNtryInf></Ntry>
  </Stmt></BkToCstmrStmt></Document>
  """

  static let rabo = """
  "IBAN/BBAN","Munt","BIC","Volgnr","Datum","Rentedatum","Bedrag","Saldo na trn","Tegenrekening IBAN/BBAN","Naam tegenpartij","Omschrijving-1"
  "NL01RABO0001","EUR","RABONL2U","1","2026-10-01","2026-10-01","-1.050,00","+950,00","NL05","Woonbron","Huur"
  "NL01RABO0001","EUR","RABONL2U","2","2026-10-03","2026-10-03","-12,50","+937,50","","Lidl Utrecht",""
  "NL01RABO0001","EUR","RABONL2U","3","2026-10-04","2026-10-04","-100,00","+837,50","NL09","Oranje Spaarrekening","Sparen"
  """

  static func main() {
    // 1. ING lezen
    guard let a = Geld.lees(Data(ing.utf8)) else { zie(false, "ING niet gelezen"); return done() }
    zie(a.boekingen.count == 19, "ING 19 boekingen → \(a.boekingen.count)")
    zie(a.saldo?.centen == 231_040 && a.saldo?.datum == "2026-11-03", "ING saldo 2310,40 op 3 nov → \(String(describing: a.saldo))")
    let oktUit = a.boekingen.filter { $0.datum.hasPrefix("2026-10") && $0.centen < 0 }.reduce(0) { $0 - $1.centen }
    zie(oktUit == 6_420 + 3_115 + 2_850 + 105_000 + 1_299, "oktober uit tot op de cent → \(oktUit)")

    // 2. Categorieën
    let okt = Geld.perCategorie(a.boekingen, maand: "2026-10")
    let c = Dictionary(uniqueKeysWithValues: okt.map { ($0.categorie, $0.centen) })
    zie(c[.wonen] == 105_000, "wonen okt → \(String(describing: c[.wonen]))")
    zie(c[.boodschappen] == 9_535, "boodschappen okt → \(String(describing: c[.boodschappen]))")
    zie(c[.uitEten] == 2_850, "uit eten okt")
    zie(c[.abonnementen] == 1_299, "abonnementen okt")
    zie(okt.reduce(0) { $0 + $1.centen } == oktUit, "categorieën samen = totaal")
    zie(Geld.categorie("Spotify AB", eigen: [Budget.sleutel("Spotify AB"): .overig]) == .overig, "eigen keuze gaat voor")

    // 3. Vergelijken met vorige maanden (sep, aug)
    let v = Geld.vergelijk(a.boekingen, maand: "2026-10")
    let bood = v.first { $0.categorie == .boodschappen }
    zie(bood?.nu == 9_535 && bood?.gemiddeld == 7_500, "boodschappen nu 95,35 vs gem 75,00 → \(String(describing: bood))")

    // 4. Vaste lasten en duurder
    let vast = Geld.vast(a.boekingen)
    let namen = Set(vast.map { Budget.sleutel($0.naam) })
    zie(namen.contains("woonbron") && namen.contains("spotify ab") && namen.contains("werkgever bv"), "vast: huur, spotify, salaris → \(namen)")
    zie(!namen.contains("albert heijn"), "AH is geen vaste last")
    let spotify = vast.first { $0.naam.hasPrefix("Spotify") }
    zie(spotify?.duurder == true && spotify?.centen == -1_299 && spotify?.vorige == -1_199, "Spotify duurder 11,99 → 12,99")
    zie(vast.first { $0.naam == "Woonbron" }?.duurder == false, "huur niet duurder")

    // 5. Dubbel betaald (Ziggo 1 en 3 nov), en niet Ziggo 30 sep / 1 nov (te ver uit elkaar)
    let d = Geld.dubbel(a.boekingen)
    zie(d.count == 1 && d.first?.centen == 4_900 && d.first?.datums == ["2026-11-01", "2026-11-03"], "dubbel Ziggo → \(d)")

    // 6. Tot je salaris (vandaag 5 nov; salaris op de 25e; huur 1 dec valt erna; Spotify 28 nov ervoor)
    let t = Geld.totSalaris(a.boekingen, saldo: a.saldo?.centen, vandaag: "2026-11-05")
    zie(t?.salarisDatum == "2026-11-25" && t?.salaris == 285_000, "salaris 25 nov → \(String(describing: t?.salarisDatum))")
    zie(t?.nogAf.isEmpty == true, "5 nov: tot 25 nov gaat er niets vast af → \(String(describing: t?.nogAf.map(\.naam)))")
    // 26 nov: volgende salaris 25 dec; ervoor gaan Spotify (28 nov), huur (1 dec) en Ziggo (1 dec) af.
    let t2 = Geld.totSalaris(a.boekingen, saldo: 300_000, vandaag: "2026-11-26")
    zie(t2?.salarisDatum == "2026-12-25" && t2?.nogAf.map(\.naam) == ["Spotify AB", "Woonbron", "Ziggo Services BV"], "26 nov → \(String(describing: t2?.nogAf.map { ($0.naam, $0.volgende) }))")
    zie(t2?.totaalAf == 1_299 + 105_000 + 4_900 && t2?.over == 300_000 - 111_199, "26 nov: nog af 1.111,99, over 1.888,01")
    zie(t?.over == (t.map { 231_040 - $0.totaalAf }), "over = saldo − nog af")

    // 7. CAMT.053
    guard let cm = Geld.lees(Data(camt.utf8)) else { zie(false, "CAMT niet gelezen"); return done() }
    zie(cm.boekingen.count == 3, "camt 3 boekingen → \(cm.boekingen.count)")
    zie(cm.boekingen[0].centen == -4_510 && cm.boekingen[0].naam == "Jumbo Utrecht", "camt Jumbo −45,10 (niet de 999,99 uit de details) → \(cm.boekingen[0])")
    zie(cm.boekingen[1].centen == 125_000 && cm.boekingen[1].naam == "Belastingdienst", "camt bij van Belastingdienst")
    zie(cm.boekingen[2].naam.contains("Starbucks") && cm.boekingen[2].centen == -875, "camt naam uit AddtlNtryInf → \(cm.boekingen[2].naam)")
    zie(cm.saldo?.centen == 123_456 && cm.saldo?.datum == "2026-11-04", "camt eindsaldo CLBD → \(String(describing: cm.saldo))")
    zie(cm.bank == "Rabobank", "camt bank → \(cm.bank)")
    zie(Geld.lees(Data("<?xml version=\"1.0\"?><!DOCTYPE x [<!ENTITY e SYSTEM \"file:///etc/passwd\">]><BkToCstmrStmt>&e;</BkToCstmrStmt>".utf8)) == nil, "geen externe entiteiten")

    // 8. Rabobank-csv, spaarrekening telt niet als uitgave
    guard let r = Geld.lees(Data(rabo.utf8)) else { zie(false, "Rabo niet gelezen"); return done() }
    zie(r.boekingen.count == 3 && r.saldo?.centen == 83_750, "rabo 3 boekingen, saldo 837,50 → \(String(describing: r.saldo))")
    let rc = Geld.perCategorie(r.boekingen, maand: "2026-10").reduce(0) { $0 + $1.centen }
    zie(rc == 105_000 + 1_250, "sparen telt niet mee → \(rc)")

    // 9. Samenvoegen: overlap valt weg, twee echte gelijke boekingen blijven
    let een = Array(a.boekingen.prefix(10)), twee = Array(a.boekingen.suffix(12))
    zie(Geld.samen(een, twee).count == 19, "overlap weg → \(Geld.samen(een, twee).count)")
    let koffie = Geld.Boeking(datum: "2026-11-01", naam: "Koffiezaak", centen: -350)
    zie(Geld.samen([], [koffie, koffie]).count == 2, "twee keer koffie blijft twee")
    zie(Geld.samen([koffie, koffie], [koffie, koffie]).count == 2, "zelfde afschrift opnieuw: niets dubbel")

    // 10. Datums
    zie(Geld.plusMaand("2026-01-31") == "2026-02-28", "31 jan + 1 maand")
    done()
  }
  static func done() { print("toets-geld: \(goed) goed, \(fout) fout"); exit(fout == 0 ? 0 : 1) }
}
