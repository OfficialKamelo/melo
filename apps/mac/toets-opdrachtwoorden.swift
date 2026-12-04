// Toets voor Opdrachtwoord (Talen.swift, 17 nov 2026): terug, verslag, ja en nee in alle 15 talen, en de vertaalde zinnen
// noemen precies het woord dat werkt. Zonder model, een paar seconden: sh toets-opdrachtwoorden.sh
import Foundation

@main struct ToetsOpdrachtwoorden {
  static func main() {
    var goed = 0, fout = 0
    func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }
    let zinnen = [("Type undo to undo it.", "terug"), ("Not right? Say undo.", "terug"),
                  ("Keep the lid open. What you send, Melo puts in your calendar right away. Send ‘undo’ to undo it and ‘report’ for what Melo did today.", "beide")]
    for taal in MeloTaal.allCases {
      let t = Opdrachtwoord.terug[taal]!, v = Opdrachtwoord.verslag[taal]!
      check(Opdrachtwoord.isTerug(t) && Opdrachtwoord.isTerug(t.uppercased() + "!") && Opdrachtwoord.isTerug("‘\(t)’"), "\(taal) terug: \(t)")
      check(Opdrachtwoord.isVerslag(v) && Opdrachtwoord.isVerslag(v + "?"), "\(taal) verslag: \(v)")
      for j in Opdrachtwoord.ja[taal]! { check(Opdrachtwoord.isJa(j) && !Opdrachtwoord.isNee(j), "\(taal) ja: \(j)") }
      for n in Opdrachtwoord.nee[taal]! { check(Opdrachtwoord.isNee(n) && !Opdrachtwoord.isJa(n), "\(taal) nee: \(n)") }
      check(!Opdrachtwoord.isTerug("\(t) naar huis om 17:00") && !Opdrachtwoord.isVerslag("lees het \(v) van gisteren"), "\(taal): alleen het hele bericht")
      // De zin in die taal noemt het woord dat werkt (nl en de staan in de code, niet in de tabel).
      guard ![.nl, .en, .de].contains(taal) else { continue }
      for (en, soort) in zinnen {
        let z = MeloTaal.$vraag.withValue(taal) { Vertaling.van(en) }
        check(z != en, "\(taal) vertaald: \(en.prefix(30))")
        if soort != "verslag" { check(z.localizedCaseInsensitiveContains(t), "\(taal) zin noemt '\(t)': \(z)") }
        if soort == "beide" { check(z.localizedCaseInsensitiveContains(v), "\(taal) zin noemt '\(v)': \(z)") }
      }
    }
    check(!Opdrachtwoord.isTerug("ik kom terug") && !Opdrachtwoord.isJa("ja maar hoe laat") && !Opdrachtwoord.isNee("no way"), "zinnen zijn geen opdracht")
    print("toets-opdrachtwoorden: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
