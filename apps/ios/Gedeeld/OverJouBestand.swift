// Over jou lezen per regel (17 nov 2026). over-jou.txt werd in één keer als UTF-8 gelezen; één kapotte regel (een half
// geschreven feit, een vreemd teken uit een oudere bouw) maakte het hele bestand onleesbaar. Dan bleef Over jou leeg en schreef
// Melo nooit meer iets weg (Geheugen.geladen bleef false). Nu: elke regel apart; een regel die geen UTF-8 is wordt overgeslagen
// en gelogd, de rest blijft. Het oorspronkelijke bestand komt eenmalig als kopie ernaast (over-jou.txt.kapot), zodat het
// overgeslagen feit niet verloren gaat als Melo het bestand opnieuw schrijft. Alleen Foundation: los te toetsen
// (harnas/basis/toets-betrouwbaar.sh, met een tijdelijke map).
import Foundation

enum OverJouBestand {
  /// De tekst en hoeveel regels niet te lezen waren, of nil als het bestand er niet is of op slot zit (iPhone vergrendeld).
  static func lees(_ url: URL) -> (tekst: String, overgeslagen: Int)? {
    guard let data = try? Data(contentsOf: url) else { return nil }
    if let t = String(data: data, encoding: .utf8) { return (t, 0) }
    var regels: [String] = [], mis = 0
    for stuk in data.split(separator: 0x0A, omittingEmptySubsequences: false) {
      if let r = String(data: Data(stuk), encoding: .utf8) { regels.append(r) } else { mis += 1 }
    }
    print("[Over jou] \(mis) regel(s) niet te lezen: overgeslagen, de rest blijft (kopie: \(url.lastPathComponent).kapot)")
    let kopie = url.appendingPathExtension("kapot")
    if !FileManager.default.fileExists(atPath: kopie.path) {
      try? FileManager.default.copyItem(at: url, to: kopie)
      var u = kopie, v = URLResourceValues(); v.isExcludedFromBackup = true; try? u.setResourceValues(v)
    }
    return (regels.joined(separator: "\n"), mis)
  }
}
