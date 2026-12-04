// Toets punt 6, iPhone (2 dec 2026): chatten zonder Apple Intelligence met Melo Cloud of je eigen AI. Aparte toetsschrijver
// (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht. Ingang.kanAntwoorden(appleKlaar:kluis:) = kluis || appleKlaar, met
// kluis standaard AltijdKluis.aan. Intenties.swift bouwt niet los op de Mac (UIKit, AppIntents): toets-kluiszonderai.sh knipt de
// echte functie uit App/Intenties.swift en bouwt die met de echte AltijdKluis.swift, Denkplek.swift, DenkplekMelder.swift,
// EigenServer.swift en Talen.swift. Geen netwerk, geen model, geen simulator. UserDefaults "denkplek" wordt gezet en hersteld.
// Willekeurige invoer: zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
import Foundation

typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

@main @MainActor struct ToetsKluiszonderai {
  static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ naam: String, _ extra: String = "") {
    if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") }
  }

  static func main() {
    let d = UserDefaults.standard
    let sleutels = [DenkplekKeuze.sleutel, DenkplekKeuze.modelSleutel, DenkplekKeuze.serverSleutel]
    let oud = sleutels.map { ($0, d.object(forKey: $0)) }
    let oudToets = AltijdKluis.toets
    func herstel() {
      for (k, v) in oud { if let v { d.set(v, forKey: k) } else { d.removeObject(forKey: k) } }
      AltijdKluis.toets = oudToets
    }
    defer { herstel() }

    print("1. Expliciet: kluis of Apple klaar")
    kijk(Ingang.kanAntwoorden(appleKlaar: false, kluis: true), "Melo Cloud aan, geen Apple Intelligence: kan antwoorden")
    kijk(Ingang.kanAntwoorden(appleKlaar: true, kluis: true), "Melo Cloud aan, Apple klaar: kan antwoorden")
    kijk(Ingang.kanAntwoorden(appleKlaar: true, kluis: false), "model op dit toestel, Apple klaar: kan antwoorden (zoals het was)")
    kijk(!Ingang.kanAntwoorden(appleKlaar: false, kluis: false), "model op dit toestel, geen Apple Intelligence: niet (zoals het was)")

    print("2. Standaard: AltijdKluis.aan")
    AltijdKluis.toets = true
    for (soort, model, server) in [("kluis", "deepseek-v4-1-flash", nil), ("eigenTinfoil", "deepseek-v4-1-flash", nil),
                                   ("eigenServer", "llama3", "https://ai.voorbeeld.test"), (nil, nil, nil)] as [(String?, String?, String?)] {
      if let soort { d.set(soort, forKey: DenkplekKeuze.sleutel) } else { d.removeObject(forKey: DenkplekKeuze.sleutel) }
      if let model { d.set(model, forKey: DenkplekKeuze.modelSleutel) } else { d.removeObject(forKey: DenkplekKeuze.modelSleutel) }
      if let server { d.set(server, forKey: DenkplekKeuze.serverSleutel) } else { d.removeObject(forKey: DenkplekKeuze.serverSleutel) }
      let naam = soort ?? "niets gekozen"
      kijk(AltijdKluis.aan, "opzet: \(naam) → AltijdKluis.aan")
      kijk(Ingang.kanAntwoorden(appleKlaar: false), "\(naam), geen Apple Intelligence: kan antwoorden")
      kijk(Ingang.kanAntwoorden(appleKlaar: true), "\(naam), Apple klaar: kan antwoorden")
    }
    d.set("toestel", forKey: DenkplekKeuze.sleutel)
    kijk(!AltijdKluis.aan, "opzet: toestel → AltijdKluis.aan onwaar")
    kijk(!Ingang.kanAntwoorden(appleKlaar: false), "toestel gekozen, geen Apple Intelligence: niet (zoals het was)")
    kijk(Ingang.kanAntwoorden(appleKlaar: true), "toestel gekozen, Apple klaar: wel")
    AltijdKluis.toets = false
    d.set("kluis", forKey: DenkplekKeuze.sleutel)
    kijk(!AltijdKluis.aan, "opzet: losse bouw zonder toets-vlag → AltijdKluis.aan onwaar")
    kijk(!Ingang.kanAntwoorden(appleKlaar: false) && Ingang.kanAntwoorden(appleKlaar: true), "schakelaar uit: alleen met Apple")

    print("3. Willekeurig")
    var w = Willekeur()
    w.eigenschap("kanAntwoorden is waar precies als kluis of Apple klaar") { k in
      let a = k.ja(), kl = k.ja()
      let verwacht: Bool
      switch (kl, a) { case (false, false): verwacht = false; default: verwacht = true }
      let kreeg = Ingang.kanAntwoorden(appleKlaar: a, kluis: kl)
      return kreeg == verwacht ? nil : "appleKlaar \(a), kluis \(kl): \(kreeg)"
    }
    AltijdKluis.toets = true
    let soorten = ["kluis", "eigenTinfoil", "toestel", "onzin", ""]
    w.eigenschap("standaard volgt de opgeslagen keuze", aantal: 100) { k in
      let s = k.kies(soorten), a = k.ja()
      d.set(s, forKey: DenkplekKeuze.sleutel)
      d.set("deepseek-v4-1-flash", forKey: DenkplekKeuze.modelSleutel)
      let verwacht = s == "toestel" ? a : true   // alles behalve "het model op dit toestel" gaat via de kluis of je eigen AI
      let kreeg = Ingang.kanAntwoorden(appleKlaar: a)
      return kreeg == verwacht ? nil : "denkplek \(s.debugDescription), appleKlaar \(a): \(kreeg)"
    }
    herstel()

    print("\n\(goed) goed, \(fout) fout")
    let r = w.klaar("kluiszonderai (willekeurig)")
    exit(fout == 0 && r == 0 ? 0 : 1)
  }
}
