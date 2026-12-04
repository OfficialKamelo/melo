// Toetst TermijnVondsten.swift (18 nov 2026, dagfuncties stap 2): Retour, Garantie en Verloopt, en hoe MailVondsten ze kiest.
// Elke tekst is nieuw geschreven voor deze toets, in het Nederlands, Engels en Duits. Ook wat NIET mag: reclame, annulering,
// een retour die al loopt, datum voorbij, twee datums, twee termijnen, geen termijn. Op de Mac, zonder model.
// Draai: sh toets-termijnvondsten.sh
import Foundation

@main struct ToetsTermijnVondsten {
  static var goed = 0, fout = 0
  static func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") }
  }
  static let k = Calendar.current
  static func dag(_ j: Int, _ m: Int, _ d: Int, _ u: Int = 0) -> Date { k.date(from: DateComponents(year: j, month: m, day: d, hour: u))! }
  static let nu = dag(2026, 11, 18, 9)
  static func r(_ t: String, _ md: Date = nu) -> Retouren.Retour? { Retouren.lees(t, naam: "Winkel", maildatum: md, taal: "nl", nu: nu) }
  static func g(_ t: String, _ md: Date = nu) -> Garanties.Garantie? { Garanties.lees(t, naam: "Winkel", maildatum: md, taal: "nl", nu: nu) }
  static func v(_ t: String) -> Verloopt.Verloop? { Verloopt.lees(t, nu: nu, taal: "nl") }

  static func main() {
    // MARK: Retour: wel
    let r1 = r("Je bestelling is verzonden! Ordernummer 88123.\nRetourneren kan tot en met 18 december 2026 via je account.")
    zie("retour nl: tot 18 dec", r1?.tot == dag(2026, 12, 18), "\(String(describing: r1))")
    zie("retour nl: niet wettelijk", r1?.wettelijk == false)
    zie("retour nl: melding 3 dagen vooraf", r1?.vooraf == 3 * 86400 - 9 * 3600)
    let r2 = r("Bedankt voor je bestelling bij Fietsenwinkel.nl. Je hebt 30 dagen bedenktijd.", dag(2026, 11, 17, 20))
    zie("retour nl: 30 dagen vanaf de mail", r2?.tot == dag(2026, 12, 17), "\(String(describing: r2?.tot))")
    zie("retour nl: notitie zegt berekend", r2?.notitie.contains("30 dagen") == true, r2?.notitie ?? "")
    let r3 = r("Goed nieuws: je bestelling 4471 is onderweg en wordt morgen bezorgd.", dag(2026, 11, 16, 14))
    zie("retour nl: geen termijn = wettelijk 14 dagen", r3?.tot == dag(2026, 11, 30) && r3?.wettelijk == true, "\(String(describing: r3))")
    let r4 = r("Your order has shipped. Order number 55120.\nReturn by 5 January 2027 for a full refund of the item price.")
    zie("retour en: return by 5 jan", r4?.tot == dag(2027, 1, 5), "\(String(describing: r4))")
    let r5 = r("Thanks for your order! Remember: you have 100 days to return anything.")
    zie("retour en: 100 days", r5?.tot == dag(2027, 2, 26), "\(String(describing: r5?.tot))")
    let r6 = r("Deine Bestellung wurde versendet. Bestellnummer 99812.\nRückgabe bis zum 20. Dezember 2026 kostenlos.")
    zie("retour de: Rückgabe bis 20 Dez", r6?.tot == dag(2026, 12, 20), "\(String(describing: r6))")
    let r7 = r("Vielen Dank für deine Bestellung. Du hast 30 Tage Rückgaberecht.")
    zie("retour de: 30 Tage", r7?.tot == dag(2026, 12, 18), "\(String(describing: r7?.tot))")

    // MARK: Retour: niet
    zie("retour: reclame", r("Black Friday: 40% korting op alles! Bestel nu, je hebt 30 dagen bedenktijd.") == nil)
    zie("retour: geannuleerd", r("Je bestelling 4471 is geannuleerd. Het bedrag staat binnen 3 dagen weer op je rekening.") == nil)
    zie("retour: retour al ontvangen", r("We hebben je retour van bestelling 4471 ontvangen. De terugbetaling volgt binnen 5 dagen.") == nil)
    zie("retour: datum voorbij", r("Je bestelling is verzonden. Retourneren kan tot 10 november 2026.") == nil)
    zie("retour: twee datums", r("Je bestelling is verzonden. Retourneren kan tot 1 december 2026.\nReturn by 3 December 2026.") == nil)
    zie("retour: oude mail, wettelijk voorbij", r("Je bestelling 3310 is onderweg.", dag(2026, 11, 1, 10)) == nil)
    zie("retour: niet retourneerbaar", r("Je bestelling is verzonden. Let op: dit artikel is niet retourneerbaar.") == nil)
    zie("retour: geen bestelling", r("Hoi! Zin om zaterdag te komen eten? 30 dagen vakantie klinkt goed trouwens.") == nil)
    zie("retour en: refund", r("Your order 5512 was cancelled and refunded.") == nil)

    // MARK: Garantie: wel
    let g1 = g("Factuur F-2026-1182\nAankoopdatum: 12-11-2026\nSamsung wasmachine WW90, 2 jaar garantie\nTotaal € 649,00")
    zie("garantie nl: 2 jaar vanaf aankoopdatum", g1?.tot == dag(2028, 11, 11), "\(String(describing: g1))")
    zie("garantie nl: 24 maanden", g1?.maanden == 24)
    zie("garantie nl: melding 4 weken vooraf", g1?.vooraf == 28 * 86400 - 9 * 3600)
    let g2 = g("Order confirmation #A7781\nSony WH-1000XM6 headphones\nWarranty: 1 year")
    zie("garantie en: 1 year vanaf de mail", g2?.tot == dag(2027, 11, 17), "\(String(describing: g2?.tot))")
    let g3 = g("Rechnung 2026-4471\nRechnungsdatum: 10.11.2026\nKaffeevollautomat, 24 Monate Garantie")
    zie("garantie de: 24 Monate", g3?.tot == dag(2028, 11, 9), "\(String(describing: g3?.tot))")
    let g4 = g("Kassabon Hornbach\nBoormachine Bosch\nGarantie tot 1 maart 2028")
    zie("garantie nl: garantie tot 1 maart 2028", g4?.tot == dag(2028, 3, 1) && g4?.maanden == nil, "\(String(describing: g4))")

    // MARK: Garantie: niet
    zie("garantie: reclame verlengde garantie", g("Bedankt voor je bestelling! Koop nu verlengde garantie voor maar € 49.") == nil)
    zie("garantie: geen termijn", g("Factuur 2026-11\nLaptop inclusief garantie.") == nil)
    zie("garantie: twee termijnen", g("Factuur 7781\n1 jaar garantie op de accu, 2 jaar garantie op het toestel.") == nil)
    zie("garantie: al voorbij", g("Receipt\nPurchase date: 1 March 2024\nWarranty: 2 years") == nil)
    zie("garantie: geen aankoop", g("Wist je dat elk apparaat 2 jaar garantie heeft? Lees meer in ons blog.") == nil)

    // MARK: MailVondsten
    let mails = [
      MailInvoer(id: "1", vanNaam: "Coolblue", vanAdres: "noreply@coolblue.nl", onderwerp: "Je bestelling is verzonden",
                 tekst: "Ordernummer 77110. Philips airfryer, 2 jaar garantie. Retourneren kan tot en met 18 december 2026.", datum: dag(2026, 11, 17)),
      MailInvoer(id: "2", vanNaam: "bol", vanAdres: "noreply@bol.com", onderwerp: "Je pakket is onderweg",
                 tekst: "Je bestelling 3381 wordt morgen bezorgd.", datum: dag(2026, 11, 16, 10)),
      MailInvoer(id: "3", vanNaam: "Shop", vanAdres: "deals@shop.nl", onderwerp: "Alleen vandaag",
                 tekst: "Bestel nu met 50% korting! 30 dagen bedenktijd.", datum: dag(2026, 11, 18)),
    ]
    let vs = MailVondsten.vondsten(in: mails, taal: "nl", nu: nu)
    zie("mail: drie vondsten", vs.count == 3, "\(vs.map(\.sleutel))")
    zie("mail: coolblue retour en garantie", Set(vs.filter { $0.mail == "1" }.map(\.sleutel)) == ["retour|1", "garantie|1"])
    zie("mail: bol wettelijk vanaf maildatum", vs.contains { if case .retour("2", let r) = $0 { r.wettelijk && r.tot == dag(2026, 11, 30) } else { false } })
    zie("mail: reclame niets", !vs.contains { $0.mail == "3" })
    zie("kandidaat: bestelling verzonden", MailVondsten.kandidaat(onderwerp: "Je bestelling is verzonden", stukje: ""))
    zie("kandidaat: warranty", MailVondsten.kandidaat(onderwerp: "Your warranty registration", stukje: ""))

    // MARK: Verloopt: wel
    let v1 = v("KONINKRIJK DER NEDERLANDEN\nPASPOORT / PASSPORT\nGeboortedatum / Date of birth\n03 JAN/JAN 1990\nDatum van afgifte / Date of issue\n12 MAA/MAR 2021\nGeldig tot / Date of expiry\n12 MAA/MAR 2031")
    zie("verloopt: paspoort 12 mrt 2031", v1?.tot == dag(2031, 3, 12) && v1?.soort == .paspoort, "\(String(describing: v1))")
    zie("verloopt: paspoort 12 weken vooraf", v1?.vooraf == 84 * 86400 - 9 * 3600)
    let v2 = v("Rijbewijs categorie B, geldig tot 05.06.2034")
    zie("verloopt: rijbewijs 8 weken", v2?.tot == dag(2034, 6, 5) && v2?.soort == .rijbewijs && v2?.vooraf == 56 * 86400 - 9 * 3600, "\(String(describing: v2))")
    let v3 = v("Your travel insurance policy TR-88123 is valid until 31 March 2027.")
    zie("verloopt en: verzekering", v3?.tot == dag(2027, 3, 31) && v3?.soort == .verzekering, "\(String(describing: v3))")
    let v4 = v("PERSONALAUSWEIS\nGültig bis 14.08.2029")
    zie("verloopt de: Personalausweis", v4?.tot == dag(2029, 8, 14) && v4?.soort == .idkaart, "\(String(describing: v4))")
    let v5 = v("Huurcontract Kerkstraat 4\nIngangsdatum: 1 juli 2026\nEinddatum: 30 juni 2027")
    zie("verloopt: huurcontract einddatum", v5?.tot == dag(2027, 6, 30) && v5?.soort == .contract, "\(String(describing: v5))")
    let v6 = v("Uw polis loopt af op 1 januari 2027.")
    zie("verloopt: polis loopt af op", v6?.tot == dag(2027, 1, 1) && v6?.soort == .verzekering, "\(String(describing: v6))")
    zie("verloopt: titel", v1?.titel == "Paspoort verloopt", v1?.titel ?? "")

    // MARK: Verloopt: niet
    zie("verloopt: al verlopen", v("Identiteitskaart, geldig tot 1 januari 2026") == nil)
    zie("verloopt: twee einddatums", v("Geldig tot 1 mei 2030. Valid until 1 June 2030.") == nil)
    zie("verloopt: alleen afgifte", v("Paspoort, datum van afgifte 12 maart 2021") == nil)
    zie("verloopt: datum in volgende zin", v("Geldig tot. Afgegeven op 3 maart 2030.") == nil)

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
