// Toetst Gedeeld/Dringend.swift: welke meldingen door een Focus heen mogen (Time Sensitive, 12 nov 2026). Draai: sh toets-dringend.sh
import Foundation

@main struct ToetsDringend {
  static func main() {
    var goed = 0, fout = 0
    func zie(_ naam: String, _ ok: Bool) { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)") } }
    let k = Calendar.current
    let nu = k.date(from: DateComponents(year: 2026, month: 11, day: 12, hour: 10))!
    let rekening = "Factuur 2026-1042\nTotaal te betalen € 145,00\nGraag betalen vóór 14 november 2026 op rekening NL00 BANK 0000 0000 00."
    let ver = "Factuur 2026-1043\nTotaal te betalen € 145,00\nGraag betalen vóór 1 december 2026."
    let voorbij = "Factuur 2026-1044\nTotaal te betalen € 145,00\nGraag betalen vóór 3 november 2026."
    let dagtekening = "Aanslag\nDagtekening: 13 oktober 2026\nTe betalen € 80,00\nBetaal binnen 30 dagen na de dagtekening."
    let twee = "Factuur\nTotaal te betalen € 50,00\nUiterlijk 1 december 2026, of binnen 14 dagen (uiterlijk 13 november 2026)."
    zie("over twee dagen: dringend", Dringend.betaaltermijn(rekening, nu: nu))
    zie("over drie weken: gewoon", !Dringend.betaaltermijn(ver, nu: nu))
    zie("al voorbij: gewoon", !Dringend.betaaltermijn(voorbij, nu: nu))
    zie("30 dagen na dagtekening 13 okt = 12 nov: dringend", Dringend.betaaltermijn(dagtekening, nu: nu))
    zie("twee datums: de vroegste telt", Dringend.betaaltermijn(twee, nu: nu))
    zie("geen rekening: gewoon", Dringend.soort(letOp: "📅 Je afspraken overlappen. Zal ik er een verzetten?", nu: nu) == .gewoon)
    zie("let op met rekening: betaaltermijn", Dringend.soort(letOp: rekening, nu: nu) == .betaaltermijn)
    zie("gewoon breekt niet door", !Dringend.doorbreekt(.gewoon) && Dringend.doorbreekt(.vertrekken))
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
