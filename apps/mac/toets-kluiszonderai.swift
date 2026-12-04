// Toets punt 6, Mac (2 dec 2026): chatten zonder Apple Intelligence met Melo Cloud of je eigen AI. Aparte toetsschrijver
// (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht. chat.available (Chat, Melo.swift) is waar als AltijdKluis.aan, ook
// zonder Apple Intelligence; zonder AltijdKluis.aan zoals het was (SystemLanguageModel, of Gemma als die in de bouw zit).
// Met de echte Chat (toets-lijst.sh, -D TOETS). AltijdKluis.toets en UserDefaults "denkplek" worden gezet en hersteld. Geen
// model, geen netwerk, geen venster. Willekeurige invoer: zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
import Foundation
import FoundationModels

// DenkplekLijnen: staat die niet in de bestanden van toets-lijst.sh, dan maakt toets-kluiszonderai.sh een stub (zie daar).

@main struct ToetsKluiszonderai {
  @MainActor static func main() async {
    var goed = 0, fout = 0
    func kijk(_ ok: Bool, _ naam: String, _ extra: String = "") { if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") } }
    let d = UserDefaults.standard
    let sleutels = [DenkplekKeuze.sleutel, DenkplekKeuze.modelSleutel, DenkplekKeuze.serverSleutel]
    let oud = sleutels.map { ($0, d.object(forKey: $0)) }
    let oudToets = AltijdKluis.toets
    func herstel() { for (k, v) in oud { if let v { d.set(v, forKey: k) } else { d.removeObject(forKey: k) } }; AltijdKluis.toets = oudToets }
    func kies(_ s: String?) {
      if let s { d.set(s, forKey: DenkplekKeuze.sleutel) } else { d.removeObject(forKey: DenkplekKeuze.sleutel) }
      d.set("deepseek-v4-1-flash", forKey: DenkplekKeuze.modelSleutel)
    }

    // Eigen kijk op Apple Intelligence, los van Chat.
    let apple: Bool = { if case .available = SystemLanguageModel.default.availability { return true }; return false }()
    print("Deze Mac: Apple Intelligence \(apple ? "beschikbaar" : "niet beschikbaar (\(SystemLanguageModel.default.availability))")")
    if apple { print("  (let op: op deze Mac is Apple klaar, dus \"aan → waar\" valt hier niet te onderscheiden; de broncontrole in toets-kluiszonderai.sh beslist)") }

    let c = Chat(); c.zonderOverJou = true

    print("1. Melo Cloud of je eigen AI: altijd beschikbaar")
    AltijdKluis.toets = true
    for s in ["kluis", "eigenTinfoil", nil] as [String?] {
      kies(s)
      let naam = s ?? "niets gekozen"
      kijk(AltijdKluis.aan, "opzet: \(naam) → AltijdKluis.aan")
      kijk(c.available, "\(naam): chat.available", "Apple \(apple)")
      kijk(Chat().available, "\(naam): ook een nieuwe Chat")
    }

    print("2. Het model op deze Mac gekozen: zoals het was")
    kies("toestel")
    kijk(!AltijdKluis.aan, "opzet: toestel → AltijdKluis.aan onwaar")
    // Zonder AltijdKluis: Apple of Gemma. Gemma zit niet in deze losse bouw, dus precies Apple.
    kijk(c.available == apple, "toestel: chat.available is de stand van Apple Intelligence", "\(c.available) tegen \(apple)")
    AltijdKluis.toets = false
    kies("kluis")
    kijk(!AltijdKluis.aan, "opzet: losse bouw zonder toets-vlag → AltijdKluis.aan onwaar")
    kijk(c.available == apple, "schakelaar uit: chat.available is de stand van Apple Intelligence", "\(c.available) tegen \(apple)")

    print("3. Willekeurig: available volgt de keuze, heen en terug")
    var w = Willekeur()
    let soorten: [String?] = ["kluis", "eigenTinfoil", "toestel", "onzin", "", nil]
    w.eigenschap("available == (keuze niet toestel en toets aan) of Apple", aantal: 200) { k in
      let s = k.kies(soorten), t = k.ja(0.8)
      AltijdKluis.toets = t
      kies(s)
      let verwacht = (t && s != "toestel") || apple
      return c.available == verwacht ? nil : "denkplek \(s.debugDescription), toets \(t): \(c.available), verwacht \(verwacht)"
    }

    herstel()
    print("\n\(goed) goed, \(fout) fout")
    let r = w.klaar("kluiszonderai (Mac, willekeurig)")
    exit(fout == 0 && r == 0 ? 0 : 1)
  }
}
