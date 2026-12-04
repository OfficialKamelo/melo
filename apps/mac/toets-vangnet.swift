// Toets voor het vangnet van Melo voor Mac (sh toets-vangnet.sh): elke crisiszin uit vangnet.json raakt Chat.crisis, geen
// gewone zin. Leest de patronen letterlijk uit Melo.swift (de app bouwt niet los van App.swift) en maakt dezelfde
// NSRegularExpression als Chat.crisis (joined "|", caseInsensitive); Chat.needsCare is alleen firstMatch daarop.
import Foundation

@main struct ToetsVangnet {
  static func main() {
    guard let bron = try? String(contentsOfFile: "Melo.swift", encoding: .utf8),
          let begin = bron.range(of: "static let crisis = try! NSRegularExpression(pattern: ["),
          let eind = bron.range(of: "].joined(separator: \"|\"), options: [.caseInsensitive])", range: begin.upperBound..<bron.endIndex) else {
      print("  ✗ Chat.crisis niet gevonden in Melo.swift"); exit(1)
    }
    let blok = String(bron[begin.upperBound..<eind.lowerBound])
    let rauw = try! NSRegularExpression(pattern: ##"#"(.*?)"#"##)
    let patronen = rauw.matches(in: blok, range: NSRange(blok.startIndex..., in: blok)).compactMap { Range($0.range(at: 1), in: blok).map { String(blok[$0]) } }
    let crisis = try! NSRegularExpression(pattern: patronen.joined(separator: "|"), options: [.caseInsensitive])
    func zorg(_ t: String) -> Bool { crisis.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
    guard let d = try? Data(contentsOf: URL(fileURLWithPath: "vangnet.json")),
          let v = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let lijst = v["crisis"] as? [String],
          let raak = v["moetRaken"] as? [String], let stil = v["moetStil"] as? [String] else {
      print("  ✗ vangnet.json ontbreekt of is kapot"); exit(1)
    }
    var fout = 0
    if patronen != lijst { print("  ✗ Melo.swift en vangnet.json verschillen (\(patronen.count) tegen \(lijst.count) patronen)"); fout += 1 }
    for q in raak where !zorg(q) { print("  ✗ geen hulplijn: \(q)"); fout += 1 }
    for q in stil where zorg(q) { print("  ✗ vals alarm: \(q)"); fout += 1 }
    print("  \(patronen.count) patronen; \(raak.filter(zorg).count)/\(raak.count) crisiszinnen raak, \(stil.filter { !zorg($0) }.count)/\(stil.count) gewone zinnen stil")
    print(fout == 0 ? "vangnet goed" : "\(fout) fout"); exit(fout == 0 ? 0 : 1)
  }
}
