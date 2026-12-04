// Toetst de talen van Melo (Gedeeld/Talen.swift) op deze Mac, zonder model. Per taal: kiest Melo de goede taal, staat de
// tabel er, geeft L() de vertaling, en vult elk sjabloon met tussenvoegsels goed in. sh toets-talen.sh.
import Foundation

@main struct ToetsTalen {
  static func main() {
    let verwacht = ProcessInfo.processInfo.environment["TAAL"] ?? ""
    var fout = 0, goed = 0
    func toets(_ ok: Bool, _ wat: @autoclosure () -> String) { if ok { goed += 1 } else { fout += 1; if fout <= 15 { print("  FOUT:", wat()) } } }

    toets(MeloTaal.nu.rawValue == verwacht, "taal is \(MeloTaal.nu.rawValue), verwacht \(verwacht)")
    let t = Vertaling.tabel
    if MeloTaal.nu == .nl || MeloTaal.nu == .en {
      toets(L("Nieuw gesprek", "New chat", "Neues Gespräch") == (MeloTaal.nu == .nl ? "Nieuw gesprek" : "New chat"), "L() in nl/en")
    } else {
      toets(t.count > 1000 || (MeloTaal.nu == .de && t.count > 300), "tabel heeft maar \(t.count) teksten")
      toets(L("Nieuw gesprek", "New chat", "Neues Gespräch") == (MeloTaal.nu == .de ? "Neues Gespräch" : t["New chat"] ?? "?"), "L(nl, en, de) geeft niet de vertaling")
      toets(L("Instellingen", "Settings") == t["Settings", default: "?"] && L("Instellingen", "Settings") != "Settings", "L(nl, en) geeft niet de vertaling: \(L("Instellingen", "Settings"))")
      toets(L("x", "Dit staat niet in de tabel 123") == "Dit staat niet in de tabel 123", "onbekende tekst wordt niet Engels")
      // Elk sjabloon: vul het Engels in zoals de app dat doet, en kijk of de vertaling dezelfde stukken krijgt.
      for (sleutel, doel) in t where sleutel.contains("%@") {
        let n = sleutel.components(separatedBy: "%@").count - 1
        let stukken = (1...n).map { "«\($0)»" }
        var en = sleutel
        for s in stukken { en = en.replacingOccurrences(of: "%@", with: s, options: [], range: en.range(of: "%@")) }
        let uit = Vertaling.van(en)
        toets(uit == Vertaling.invullen(doel, stukken) && stukken.allSatisfy(uit.contains), "sjabloon \(sleutel) → \(uit)")
      }
      // Datum en getallen in de taal van Melo.
      let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.dateFormat = "EEEE"
      toets(f.string(from: Date(timeIntervalSince1970: 0)).lowercased() != "thursday" || MeloTaal.nu == .en, "weekdag niet in de taal: \(f.string(from: Date(timeIntervalSince1970: 0)))")
    }
    print("\(verwacht): \(goed)/\(goed + fout)")
    exit(fout == 0 ? 0 : 1)
  }
}
