// Toets van de nep-rekening (28 nov 2026, Rekeningcheck.swift en Dringend): nieuw of ander rekeningnummer van een afzender,
// of geen afzender: waarschuwen en nooit Time Sensitive. Opslag in het geheugen.
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
  if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") }
}

@main struct ToetsRekeningcheck {
  static func main() {
    let o = Rekeningcheck.Opslag.geheugen()
    let r = Rekeningcheck(opslag: o)
    let afz = "Vattenfall <factuur@mail.vattenfall.nl>"
    check(Rekeningcheck.domein(afz) == "vattenfall.nl", "domein", Rekeningcheck.domein(afz) ?? "nil")
    check(Rekeningcheck.domein("Bank <x@bank.co.uk>") == "bank.co.uk", "domein co.uk")
    let t0 = Date(timeIntervalSince1970: 1_800_000_000), dag: TimeInterval = 86400
    check(r.kijk(iban: "NL91 ABNA 0417 1643 00", afzender: afz, nu: t0) == .nieuw, "eerste keer: nieuw")
    check(r.kijk(iban: "NL91ABNA0417164300", afzender: afz, nu: t0 + 60) == .nieuw, "nog eens dezelfde dag: nog steeds nieuw (een nep-rekening wordt niet bekend door twee keer vragen)")
    check(r.kijk(iban: "NL91ABNA0417164300", afzender: "Vattenfall <noreply@vattenfall.nl>", nu: t0 + 30 * dag) == .bekend, "een maand later: bekend (ander adres, zelfde domein)")
    check(r.kijk(iban: "NL20 INGB 0001 2345 67", afzender: afz, nu: t0 + 31 * dag) == .nieuw, "ander nummer, nieuw voor deze afzender")
    check(r.kijk(iban: "NL91ABNA0417164300", afzender: afz, nu: t0 + 60 * dag) == .anders, "terug naar het oude: anders dan de vorige keer")
    check(r.kijk(iban: "NL91ABNA0417164300", afzender: nil) == .onbekendeAfzender, "geen afzender: onbekend")
    check(r.kijk(iban: "NL91ABNA0417164300", afzender: "Vattenfall <factuur@vattenfaII.nl>") == .nieuw, "lookalike-domein is een ander domein")
    // Blijft na opnieuw laden
    let r2 = Rekeningcheck(opslag: o)
    check(r2.kijk(iban: "NL91ABNA0417164300", afzender: afz, nu: t0 + 61 * dag) == .bekend, "na opnieuw laden: bekend")
    check(!Rekeningcheck.waarschuwt(.bekend) && Rekeningcheck.waarschuwt(.nieuw) && Rekeningcheck.waarschuwt(.anders) && Rekeningcheck.waarschuwt(.onbekendeAfzender), "wanneer waarschuwen")
    check(Rekeningcheck.zin == "Dit rekeningnummer ken ik niet van deze afzender. Controleer het bij het bedrijf zelf, niet via deze mail.", "de vaste zin")
    check(Rekeningcheck.afzender(in: "From: Vattenfall <factuur@vattenfall.nl>\nSubject: Factuur\n\nBetaal…") == "Vattenfall <factuur@vattenfall.nl>", "afzender uit de mail")
    // Dringend: met een onbekend rekeningnummer nooit .betaaltermijn
    let k = Calendar.current
    let morgen = k.date(byAdding: .day, value: 1, to: Date())!
    let f = DateFormatter(); f.locale = Locale(identifier: "nl_NL"); f.dateFormat = "d MMMM yyyy"
    let brief = "Te betalen: € 145,00 uiterlijk \(f.string(from: morgen)) op NL91ABNA0417164300"
    let gewoon = Dringend.soort(letOp: brief)
    check(Dringend.soort(letOp: brief, rekeningOnbekend: true) == .gewoon, "onbekend rekeningnummer: geen Time Sensitive", "\(gewoon)")
    print(fout == 0 ? "✓ rekeningcheck \(goed)/0" : "rekeningcheck \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
