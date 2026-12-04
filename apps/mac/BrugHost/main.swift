// melo-brug: het programma dat Chrome, Edge en Firefox starten als je in de extensie "Vraag Melo" kiest (native messaging).
// Alleen de extensie van Kamelo mag het starten: dat staat in eu.kamelo.melo.json, dat Melo schrijft als je in Instellingen →
// Browsers de browser aanzet (Browsers.swift). Eén bericht in, één antwoord uit, dan stopt het. Zie Brug.swift.
// Formaat (Chrome en Firefox gelijk): 4 bytes lengte (little-endian), dan JSON in UTF-8.
import Foundation

func leesBericht() -> [String: Any]? {
  let invoer = FileHandle.standardInput
  guard let kop = try? invoer.read(upToCount: 4), kop.count == 4 else { return nil }
  let lengte = Int(kop.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self).littleEndian })
  // De extensie stuurt hooguit 20.000 tekens; meer dan 1 MB is geen vraag.
  guard lengte > 0, lengte <= 1 << 20, let data = try? invoer.read(upToCount: lengte), data.count == lengte else { return nil }
  return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
}

func schrijf(_ antwoord: [String: Any]) {
  guard let data = try? JSONSerialization.data(withJSONObject: antwoord) else { return }
  var lengte = UInt32(data.count).littleEndian
  FileHandle.standardOutput.write(Data(bytes: &lengte, count: 4))
  FileHandle.standardOutput.write(data)
}

let binnen = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
schrijf(leesBericht().map { Brug.behandel($0, vanuit: binnen) } ?? ["ok": false, "fout": "bericht"])
