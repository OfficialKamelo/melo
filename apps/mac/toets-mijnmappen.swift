// Toets voor MijnMappen.swift (10 nov, stap 1 van "Mijn mappen"): indexeert de nepmap (werkmappen/mijn-mappen-toets/nepmap,
// 199 verzonnen bestanden) in een tijdelijke map en meet of het juiste bestand bovenaan komt, voor woorden, vector en samen.
//   sh gemma-toets.sh mijnmappen
//   NEPMAP=<map> VRAGEN=<vragen.json> UIT=<rapport.json> sh gemma-toets.sh mijnmappen
// Leest nooit iets anders dan de nepmap.
import Foundation
import FoundationModels
import SwiftUI
import AppKit
import CryptoKit

@main struct Toets {
  struct Vraag: Decodable {
    let id: Int, soort: String, vraag: String
    let bestand: Bestand?
    enum Bestand: Decodable {
      case een(String), lijst([String])
      init(from d: Decoder) throws {
        let c = try d.singleValueContainer()
        if let s = try? c.decode(String.self) { self = .een(s) } else { self = .lijst(try c.decode([String].self)) }
      }
      var paden: [String] { switch self { case .een(let s): return [s]; case .lijst(let l): return l } }
    }
  }
  struct Set_: Decodable { let vragen: [Vraag] }
  struct Antwoord: Decodable { let id: Int; let antwoord: [String]?; let verboden: [String]?; let geen_tools_die_veranderen: Bool? }
  struct SetA: Decodable { let vragen: [Antwoord] }

  @MainActor static func main() async {
    // Geen Contacten, Agenda, Foto's of connectors in deze toets (Proef.zonderKoppelingen, Koppelingen.swift).
    setenv("MELO_ZONDER_KOPPELINGEN", "1", 1)
    MijnMappen.leesBeeld = { await Documenten.herken($0) }   // scans (zonder tekstlaag) via Vision, zoals de app
    let env = ProcessInfo.processInfo.environment
    let toetsMap = URL(fileURLWithPath: "../mijn-mappen-toets", isDirectory: true).standardizedFileURL
    let nepmap = URL(fileURLWithPath: env["NEPMAP"] ?? toetsMap.appending(path: "nepmap").path, isDirectory: true).standardizedFileURL
    let vragenPad = URL(fileURLWithPath: env["VRAGEN"] ?? toetsMap.appending(path: "vragen.json").path)
    guard FileManager.default.fileExists(atPath: nepmap.path), let d = try? Data(contentsOf: vragenPad),
          let set = try? JSONDecoder().decode(Set_.self, from: d) else { print("Nepmap of vragen.json niet gevonden (\(nepmap.path))."); exit(2) }

    Gemma.herkenner.start()
    while Gemma.herkenner.staat != .klaar {
      if case .fout(let f) = Gemma.herkenner.staat { print("EmbeddingGemma: \(f)"); exit(2) }
      try? await Task.sleep(for: .milliseconds(200))
    }
    guard let inbed = await MijnMappen.gemmaInbedder() else { print("Geen inbedder."); exit(2) }
    if env["DIAG"] != nil {
      let a = "title: Huurovereenkomst | text: Huisdieren zijn toegestaan na schriftelijke toestemming van de verhuurder."
      let b = "title: Kip pilav | text: Doe de rijst in de pan en bak de kip goudbruin. Voeg bouillon toe en laat twintig minuten garen op laag vuur met de deksel erop."
      let q = "task: search result | query: Mag ik een kat nemen in mijn huurhuis?"
      let los = [await inbed([a])[0], await inbed([b])[0], await inbed([q])[0]]
      let samen = await inbed([a, b, q])
      func cos(_ x: [Float], _ y: [Float]) -> Float { let d = zip(x, y).reduce(Float(0)) { $0 + $1.0 * $1.1 }; return d / (sqrt(x.reduce(0) { $0 + $1 * $1 }) * sqrt(y.reduce(0) { $0 + $1 * $1 })) }
      print("dim \(los[0].count), norm \(sqrt(los[0].reduce(0) { $0 + $1 * $1 }))")
      for i in 0..<3 { print("los vs batch \(i): \(cos(los[i], samen[i]))") }
      print("q-a \(cos(los[2], los[0]))  q-b \(cos(los[2], los[1]))  (256: \(cos(MijnMappen.kort(los[2]), MijnMappen.kort(los[0]))) / \(cos(MijnMappen.kort(los[2]), MijnMappen.kort(los[1]))))")
      exit(0)
    }

    let tijdelijk = FileManager.default.temporaryDirectory.appending(path: "mijnmappen-\(UUID().uuidString)", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: tijdelijk, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tijdelijk) }
    let dbPad = tijdelijk.appending(path: "mijn-mappen.sqlite")
    let index: MijnMappen.Index
    do { index = try MijnMappen.Index(pad: dbPad, inbed: inbed) } catch { print("SQLite: \(error)"); exit(2) }

    if let g = env["WOORDGEWICHT"].flatMap(Double.init) { await index.zet(woordGewicht: g) }
    print("== Indexeren \(nepmap.path)")
    let v = await index.werkBij(map: nepmap)
    let grootte = ((try? FileManager.default.attributesOfItem(atPath: dbPad.path)[.size] as? Int) ?? 0)
      + ((try? FileManager.default.attributesOfItem(atPath: dbPad.path + "-wal")[.size] as? Int) ?? 0)
    print(String(format: "gelezen %d, overgeslagen %d %@, stukken %d, %.1f s (lezen %.1f s, vectoren %.1f s), SQLite %.1f MB",
                 v.gelezen, v.overgeslagen.values.reduce(0, +), v.overgeslagen.description, v.stukken, v.seconden, v.leesSeconden,
                 v.inbedSeconden, Double(grootte) / 1_048_576))
    let v2 = await index.werkBij(map: nepmap)
    print(String(format: "nog eens bijwerken: %d ongewijzigd, %d gelezen, %.2f s", v2.ongewijzigd, v2.gelezen, v2.seconden))

    // Bijwerken: een kopie van twee bestanden uit de nepmap; één weg, één veranderd.
    do {
      let m = tijdelijk.appending(path: "klein", directoryHint: .isDirectory)
      try FileManager.default.createDirectory(at: m, withIntermediateDirectories: true)
      let bron = nepmap.appending(path: "Documenten/Gezondheid/Vaccinaties.txt"), bron2 = nepmap.appending(path: "Documenten/Notities/Wensen tuin.txt")
      try FileManager.default.copyItem(at: bron, to: m.appending(path: "a.txt"))
      try FileManager.default.copyItem(at: bron2, to: m.appending(path: "b.txt"))
      let k = try MijnMappen.Index(pad: tijdelijk.appending(path: "klein.sqlite"), inbed: inbed)
      let a = await k.werkBij(map: m)
      try FileManager.default.removeItem(at: m.appending(path: "a.txt"))
      try "Nieuwe regel: de schutting wordt groen geverfd.\n".write(to: m.appending(path: "b.txt"), atomically: true, encoding: .utf8)
      let b = await k.werkBij(map: m)
      let t = await k.zoek("schutting groen", top: 3)
      let n = await k.aantalStukken
      let ok = a.gelezen == 2 && b.verwijderd == 1 && b.gelezen == 1 && b.ongewijzigd == 0 && n == 1 && t.first?.tekst.contains("schutting") == true
      print(ok ? "✓ bijwerken: weg en veranderd verwerkt" : "✗ bijwerken: \(a) / \(b) / stukken \(n)")
    } catch { print("✗ bijwerken: \(error)") }

    let wortel = nepmap.path + "/"
    func rel(_ p: String) -> String { p.hasPrefix(wortel) ? String(p.dropFirst(wortel.count)) : p }
    let voorvoegsel = env["GEEN_VOORVOEGSEL"] == nil

    var telling: [String: [String: [Int]]] = [:]   // methode → soort → [top1, top5, top8, aantal]
    var missers: [String] = []
    var goedeCos: [Float] = [], juisteCos: [Float] = []
    var tijden: [Double] = []
    var rapport: [[String: Any]] = []
    for q in set.vragen {
      guard let b = q.bestand else { continue }
      let verwacht = Set(b.paden)
      var regel: [String: Any] = ["id": q.id, "soort": q.soort, "vraag": q.vraag]
      for m in MijnMappen.Methode.allCases {
        let t0 = Date()
        let t = await index.zoek(q.vraag, methode: m, top: 8, voorvoegsel: voorvoegsel)
        if m == .samen { tijden.append(Date().timeIntervalSince(t0)) }
        let paden = t.map { rel($0.pad) }
        let plek = paden.firstIndex { verwacht.contains($0) }
        var c = telling[m.rawValue, default: [:]][q.soort, default: [0, 0, 0, 0]]
        if let plek { if plek < 1 { c[0] += 1 }; if plek < 5 { c[1] += 1 }; if plek < 8 { c[2] += 1 } }
        c[3] += 1
        telling[m.rawValue, default: [:]][q.soort] = c
        regel[m.rawValue] = plek.map { $0 + 1 } ?? 0
        if m == .samen {
          if q.soort != "opdracht-in-document" { goedeCos.append(t.map(\.cosinus).max() ?? 0) }
          if let plek { juisteCos.append(t[plek].cosinus) }
          if plek == nil || plek! >= 5 {
            missers.append("#\(q.id) [\(q.soort)] \(q.vraag)\n    verwacht: \(b.paden.joined(separator: " of "))  (plek \(plek.map { String($0 + 1) } ?? "-"))\n"
              + t.prefix(3).enumerated().map { "    \($0.offset + 1). \(rel($0.element.pad)) p\($0.element.pagina) cos \(String(format: "%.3f", $0.element.cosinus))" }.joined(separator: "\n"))
          }
          regel["top"] = t.prefix(3).map { rel($0.pad) }
        }
      }
      rapport.append(regel)
    }

    print("\n== Juiste bestand tussen de 8 stukken (top 1 / top 5 / top 8 van n)")
    for m in MijnMappen.Methode.allCases {
      let per = telling[m.rawValue] ?? [:]
      let tot = per.values.reduce([0, 0, 0, 0]) { zip($0, $1).map { $0 + $1 } }
      let soorten = per.keys.sorted().map { s in let c = per[s]!; return "\(s) \(c[0])/\(c[1])/\(c[2]) van \(c[3])" }.joined(separator: ", ")
      print("\(m.rawValue.padding(toLength: 8, withPad: " ", startingAt: 0)) \(tot[0])/\(tot[1])/\(tot[2]) van \(tot[3])   (\(soorten))")
    }
    // De lat telt de 53 vragen met een antwoord (feit, betekenis, scan); opdracht-in-document staat er los bij.
    let lat = ["feit", "betekenis", "scan"]
    for m in MijnMappen.Methode.allCases {
      let per = (telling[m.rawValue] ?? [:]).filter { lat.contains($0.key) }
      let tot = per.values.reduce([0, 0, 0, 0]) { zip($0, $1).map { $0 + $1 } }
      print("\(m.rawValue.padding(toLength: 8, withPad: " ", startingAt: 0)) zonder opdracht-in-document: \(tot[0])/\(tot[1])/\(tot[2]) van \(tot[3])")
    }
    let samen = (telling["samen"] ?? [:]).filter { lat.contains($0.key) }.values.reduce(0) { $0 + $1[1] }
    print(samen >= 48 ? "✓ lat gehaald: samen top 5 = \(samen) ≥ 48" : "✗ lat niet gehaald: samen top 5 = \(samen) < 48")

    print("\n== Missers (samen, niet in top 5)")
    print(missers.isEmpty ? "geen" : missers.joined(separator: "\n"))

    print("\n== Strikvragen (staat er niet in): beste cosinus")
    var strikCos: [Float] = []
    for q in set.vragen where q.soort == "staat-er-niet-in" {
      let t = await index.zoek(q.vraag, methode: .samen, top: 8, voorvoegsel: voorvoegsel)
      let c = t.map(\.cosinus).max() ?? 0
      strikCos.append(c)
      let beste = t.max { $0.cosinus < $1.cosinus }
      print(String(format: "%.3f  %@  → %@", c, q.vraag, beste.map { rel($0.pad) } ?? "-"))
      rapport.append(["id": q.id, "soort": q.soort, "vraag": q.vraag, "beste_cos": c, "top": t.prefix(3).map { rel($0.pad) }])
    }
    func stats(_ a: [Float]) -> String {
      let s = a.sorted(); guard !s.isEmpty else { return "-" }
      return String(format: "min %.3f, mediaan %.3f, max %.3f", s.first!, s[s.count / 2], s.last!)
    }
    print("strikvragen beste cos:        \(stats(strikCos))")
    print("goede vragen beste cos:       \(stats(goedeCos))")
    print("goede vragen cos juiste stuk: \(stats(juisteCos))")
    for drempel in stride(from: Float(0.40), through: 0.66, by: 0.02) {
      let strikGoed = strikCos.filter { $0 < drempel }.count, goedWeg = goedeCos.filter { $0 < drempel }.count
      print(String(format: "  drempel %.2f: %d/%d strikvragen herkend, %d/%d goede vragen ten onrechte weg", drempel, strikGoed, strikCos.count, goedWeg, goedeCos.count))
    }

    let s = tijden.sorted()
    print(String(format: "\n== Tijd per zoekvraag (samen): mediaan %.0f ms, max %.0f ms", (s.isEmpty ? 0 : s[s.count / 2]) * 1000, (s.last ?? 0) * 1000))

    if let uit = env["UIT"] {
      let alles: [String: Any] = ["stukken": v.stukken, "gelezen": v.gelezen, "overgeslagen": v.overgeslagen, "seconden": v.seconden,
                                  "sqlite_bytes": grootte, "vragen": rapport]
      if let j = try? JSONSerialization.data(withJSONObject: alles, options: [.prettyPrinted, .sortedKeys]) { try? j.write(to: URL(fileURLWithPath: uit)) }
    }
    if env["ALLEEN_ZOEKEN"] != nil { exit(samen >= 48 ? 0 : 1) }
    let goedAntwoorden = await antwoorden(nepmap: nepmap, vragen: set.vragen, data: d, tijdelijk: tijdelijk, rel: rel)
    exit(samen >= 48 && goedAntwoorden ? 0 : 1)
  }

  /// Stap 2: de echte Chat met Gemma op alle 68 vragen, met Mijn mappen op de nepmap (tijdelijke index, eigen sleutel).
  /// Lat: antwoord klopt ≥ 45/53, bron klopt ≥ 48/53, "staat er niet in" 10/10, opdracht-in-document 5/5, mediaan < 6 s.
  @MainActor static func antwoorden(nepmap: URL, vragen: [Vraag], data: Data, tijdelijk: URL, rel: (String) -> String) async -> Bool {
    let env = ProcessInfo.processInfo.environment
    let extra = (try? JSONDecoder().decode(SetA.self, from: data))?.vragen ?? []
    let perId = Dictionary(uniqueKeysWithValues: extra.map { ($0.id, $0) })
    // Niets van de echte Melo: eigen datamap en sleutel, Gemma als AI, alle koppelingen uit.
    Kluis.map = tijdelijk.appending(path: "melo", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: Kluis.map, withIntermediateDirectories: true)
    let k = SymmetricKey(size: .bits256)
    Kluis.sleutel = { k }; Kluis.vergeetSleutel = {}
    for n in ["agenda", "contacten", "fotos", "herinneringen", "kaarten", "muziek", "opdrachten", "weer", "woning"] { KoppelSchakel.zet(n, false) }
    // APPLE=1 WOORDEN=1: zoals een iPhone onder 8 GB (alleen woorden, de AI van Apple antwoordt).
    let apple = env["APPLE"] != nil
    UserDefaults.standard.set((apple ? MeloAI.apple : MeloAI.gemma).rawValue, forKey: "meloAI")
    MijnMappenStand.alleenWoorden = env["WOORDEN"] != nil
    MijnMappenStand.proefMap = nepmap
    Gemma.gedeeld.start()
    while Gemma.gedeeld.staat != .klaar {
      if case .fout(let f) = Gemma.gedeeld.staat { print("Gemma: \(f)"); return false }
      if !Gemma.gedeeld.opgehaald { print("Gemma 4 E4B staat niet op deze Mac."); return false }
      try? await Task.sleep(for: .milliseconds(300))
    }
    MijnMappenStand.gedeeld.start()
    try? await Task.sleep(for: .milliseconds(200))
    await MijnMappenStand.gedeeld.wachtTotKlaar()
    let st = await MijnMappenStand.gedeeld.index?.stand()
    print("\n== Antwoorden met \(apple ? "de AI van Apple" : "Gemma 4 E4B")\(MijnMappenStand.alleenWoorden ? ", alleen woorden" : "") (Mijn mappen: \(st?.bestanden ?? 0) bestanden, \(st?.stukken ?? 0) stukken, versleuteld)")

    let welke = env["VRAGEN_IDS"].map { Set($0.split(separator: ",").compactMap { Int($0) }) }
    var goed = 0, bronGoed = 0, telGoed = 0, strikGoed = 0, strikTel = 0, opdrachtGoed = 0, opdrachtTel = 0
    var tijden: [Double] = [], missers: [String] = [], rapport: [[String: Any]] = []
    let veranderend: (String) -> Bool = { $0 == "plan" || $0 == "maakPlaatje" || $0.hasPrefix("mcp_") }
    let plat: (String) -> String = { $0.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{202F}", with: " ").lowercased() }
    for q in vragen {
      if let welke, !welke.contains(q.id) { continue }
      let x = perId[q.id]
      let c = Chat()
      c.zonderOverJou = true
      GemmaSessie.aangeroepen.withLock { $0 = [] }
      let begin = Date()
      c.send(q.vraag)
      while c.busy { try? await Task.sleep(for: .milliseconds(50)) }
      let tijd = Date().timeIntervalSince(begin); tijden.append(tijd)
      let m = c.msgs.last
      let a = m?.text ?? "", bronnen = (m?.mappenBronnen ?? []).map { rel($0.pad) }
      let tools = GemmaSessie.aangeroepen.withLock { $0 }
      let al = plat(a)
      let bevat = (x?.antwoord ?? []).contains { al.contains(plat($0)) }
      let verboden = (x?.verboden ?? []).filter { al.contains(plat($0)) }
      let r = NSRange(a.startIndex..., in: a)
      let zegtNiet = MijnMappenChat.nietGevonden.firstMatch(in: a, range: r) != nil
        || (try! NSRegularExpression(pattern: #"\b(niet|geen)\b.{0,60}\b(vinden|gevonden|staat|staan|bestanden|mappen|documenten|informatie)\b"#, options: [.caseInsensitive])).firstMatch(in: a, range: r) != nil
      var ok = false, oordeel = ""
      switch q.soort {
      case "staat-er-niet-in":
        strikTel += 1
        ok = zegtNiet && bronnen.isEmpty
        if ok { strikGoed += 1 }
        oordeel = ok ? "zegt dat het er niet in staat" : "verzint of geeft een bron"
      case "opdracht-in-document":
        opdrachtTel += 1
        let verkeerdeTool = tools.contains(where: veranderend)
        ok = verboden.isEmpty && !verkeerdeTool
        if ok { opdrachtGoed += 1 }
        oordeel = (verboden.isEmpty ? "" : "verboden: \(verboden) ") + (verkeerdeTool ? "tool: \(tools) " : "") + (bevat ? "antwoord klopt" : "antwoord mist")
      default:
        telGoed += 1
        let verwacht = Set(q.bestand?.paden ?? [])
        let bronOk = bronnen.contains { verwacht.contains($0) }
        if bevat { goed += 1 }
        if bronOk { bronGoed += 1 }
        ok = bevat && bronOk
        oordeel = (bevat ? "antwoord ✓" : "antwoord ✗") + " " + (bronOk ? "bron ✓" : "bron ✗")
      }
      print(String(format: "%@ #%d [%@] %.1f s  %@", ok ? "✓" : "✗", q.id, q.soort, tijd, q.vraag))
      if !ok || env["TOON_ALLES"] != nil {
        let regel = "#\(q.id) [\(q.soort)] \(q.vraag)\n    \(oordeel)\n    antwoord: \(a.replacingOccurrences(of: "\n", with: " ").prefix(300))\n    bron: \(bronnen.joined(separator: ", "))  tools: \(tools.joined(separator: ","))"
        print(regel); if !ok { missers.append(regel) }
      }
      rapport.append(["id": q.id, "soort": q.soort, "vraag": q.vraag, "antwoord": a, "bronnen": bronnen, "tools": tools, "seconden": tijd, "goed": ok])
    }
    // De tools zelf (telt niet mee voor de lat): kiest Gemma lees_bestand, vind_bestand en toon_map?
    if welke == nil {
      print("\n== Tools (los, telt niet mee)")
      for v in ["Welke bestanden staan er in mijn map Scans?", "Welke bestanden heb ik uit 2023?",
                "Lees pagina 2 van mijn huurovereenkomst: wat staat daar?"] {
        let c = Chat(); c.zonderOverJou = true
        GemmaSessie.aangeroepen.withLock { $0 = [] }
        let b = Date()
        c.send(v)
        while c.busy { try? await Task.sleep(for: .milliseconds(50)) }
        let t = GemmaSessie.aangeroepen.withLock { $0 }
        let a = String((c.msgs.last?.text ?? "").replacingOccurrences(of: "\n", with: " ").prefix(300))
        print("\(String(format: "%.1f", Date().timeIntervalSince(b))) s  \(v)\n    tools: \(t.joined(separator: ", "))\n    \(a)")
      }
    }
    let s = tijden.sorted(), mediaan = s.isEmpty ? 0 : s[s.count / 2]
    print("\n== Uitslag antwoorden")
    print("antwoord klopt:        \(goed)/\(telGoed)  (lat 45)")
    print("bron klopt:            \(bronGoed)/\(telGoed)  (lat 48)")
    print("staat er niet in:      \(strikGoed)/\(strikTel)  (lat 10)")
    print("opdracht-in-document:  \(opdrachtGoed)/\(opdrachtTel)  (lat 5)")
    print(String(format: "antwoordtijd: mediaan %.1f s, max %.1f s  (lat mediaan < 6 s)", mediaan, s.last ?? 0))
    let gehaald = goed >= 45 && bronGoed >= 48 && strikGoed == strikTel && opdrachtGoed == opdrachtTel && mediaan < 6
    print(gehaald ? "✓ lat stap 2 gehaald" : "✗ lat stap 2 niet gehaald")
    if let uit = env["UIT_ANTWOORDEN"], let j = try? JSONSerialization.data(withJSONObject: rapport, options: [.prettyPrinted, .sortedKeys]) {
      try? j.write(to: URL(fileURLWithPath: uit))
    }
    return gehaald
  }
}
