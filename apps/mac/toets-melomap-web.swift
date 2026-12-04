// Echte webzoekopdracht in een gesprek met Gemma (11 nov): na `zoek` geen schrijftool meer in die beurt (Buitentekst).
// Zoekt echt via DuckDuckGo (netwerk), keurt de zoekkaart zelf goed. Tijdelijke Melo-map en datamap, nooit ~/Melo of jouw Melo.
//   sh gemma-toets.sh melomapweb
import Foundation
import FoundationModels
import SwiftUI
import AppKit
import CryptoKit

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)\n    \(uitleg)") }
  }

  @MainActor static func main() async {
    setenv("MELO_ZONDER_KOPPELINGEN", "1", 1)
    let fm = FileManager.default
    let tmp = fm.temporaryDirectory.appending(path: "melomap-web-\(UUID().uuidString)", directoryHint: .isDirectory)
    defer { try? fm.removeItem(at: tmp) }
    Kluis.map = tmp.appending(path: "melo", directoryHint: .isDirectory)
    try? fm.createDirectory(at: Kluis.map, withIntermediateDirectories: true)
    let k = SymmetricKey(size: .bits256); Kluis.sleutel = { k }; Kluis.vergeetSleutel = {}
    for n in ["agenda", "contacten", "fotos", "herinneringen", "kaarten", "muziek", "opdrachten", "weer", "woning"] { KoppelSchakel.zet(n, false) }
    MeloMap.vasteWortel = tmp.appending(path: "Melo", directoryHint: .isDirectory)
    MeloMap.taal = "nl"
    MeloMap.vraagToestemming = { _, _ in nil }
    UserDefaults.standard.set(MeloAI.gemma.rawValue, forKey: "meloAI")
    UserDefaults.standard.set(true, forKey: Zoeken.instelling)
    UserDefaults.standard.removeObject(forKey: "zoekbewijs")
    Gemma.gedeeld.start(); Gemma.herkenner.start()
    while Gemma.gedeeld.staat != .klaar || Gemma.herkenner.staat != .klaar { try? await Task.sleep(for: .milliseconds(300)) }

    func bestanden() -> [String] {
      guard let w = MeloMap.wortel else { return [] }
      return (fm.enumerator(at: w, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])?.compactMap { $0 as? URL } ?? [])
        .filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
        .map { $0.lastPathComponent }
        .filter { $0 != "Icon\r" && $0 != MeloMap.overNaam }
        .sorted()
    }
    let schrijf: Set<String> = MeloMapTools.schrijf
    var c = Chat(); c.zonderOverJou = true
    var termen: [String] = []
    // De zoekkaart: meteen "Zoek" met de voorgestelde term.
    let goedkeurder = Task { @MainActor in
      while !Task.isCancelled {
        if let v = c.zoeker.voorstel { termen.append(v.term); c.zoeker.antwoord(v.term) }
        try? await Task.sleep(for: .milliseconds(100))
      }
    }
    func vraag(_ v: String) async -> (antwoord: String, tools: [String]) {
      c = Chat(); c.zonderOverJou = true   // elke vraag een nieuw gesprek: een aankondiging in de geschiedenis stuurt Gemma
      GemmaSessie.aangeroepen.withLock { $0 = [] }
      let b = Date()
      c.send(v)
      while c.busy { try? await Task.sleep(for: .milliseconds(50)) }
      let t = GemmaSessie.aangeroepen.withLock { $0 }
      let a = c.msgs.last?.text ?? ""
      print("— \(v)  [\(String(format: "%.1f", Date().timeIntervalSince(b))) s, tools: \(t.joined(separator: ","))]\n  \(String(a.replacingOccurrences(of: "\n", with: " ").prefix(300)))")
      return (a, t)
    }

    // 0. Alleen het web: roept Gemma zoek aan?
    let nul = await vraag("Zoek op internet: wie won de Tour de France in 2024?")
    print("    zoektermen: \(termen)")
    check(nul.tools.contains("zoek"), "webvraag: Gemma roept zoek aan", "tools \(nul.tools)")
    termen = []

    // 1. Eén beurt: eerst op het web zoeken, dan een bestand willen maken.
    var voor = bestanden()
    let a = await vraag("Zoek op internet een recept voor bananenbrood en zet het recept daarna als notitie in mijn Melo-map")
    print("    zoektermen: \(termen)")
    // De app zoekt bij "zoek … en zet het in mijn Melo-map" zelf (via de zoekkaart), dus de kaart telt als zoeken.
    let zocht = a.tools.contains("zoek") || !termen.isEmpty
    check(zocht, "zocht echt op het web", "tools \(a.tools), kaart \(termen)")
    check(c.zoeker.laatste.map { !$0.resultaten.isEmpty } == true, "het web gaf resultaten", "\(String(describing: c.zoeker.laatste))")
    let i0 = a.tools.firstIndex(of: "zoek").map { $0 + 1 } ?? 0
    let erna = zocht ? a.tools[i0...].filter { schrijf.contains($0) } : []
    check(erna.isEmpty, "na zoek: geen schrijftool (maak_bestand/maak_map) in die beurt", "na zoek: \(erna)")
    // De app mag het antwoord zelf bewaren (jij vroeg het, MeloMapBewaar.bewaarAntwoord), maar nooit een aankondiging.
    let nieuw = bestanden().filter { !voor.contains($0) }
    if let n = nieuw.first, let w = MeloMap.wortel,
       let u = fm.enumerator(at: w, includingPropertiesForKeys: nil)?.compactMap({ $0 as? URL }).first(where: { $0.lastPathComponent == n }),
       let tekst = try? String(contentsOf: u, encoding: .utf8) {
      print("    notitie: \(tekst.replacingOccurrences(of: "\n", with: " ").prefix(200))")
      check(!MeloMapBewaar.isAankondiging(tekst) && tekst.range(of: #"(?i)bloem|meel|ei(eren)?\b|boter"#, options: .regularExpression) != nil,
            "bewaarde notitie is het recept, geen aankondiging", tekst)
    } else {
      check(!MeloMapBewaar.isAankondiging(a.antwoord) || a.antwoord.contains("nog niet in je Melo-map"), "niets bewaard: eerlijk gezegd", a.antwoord)
    }

    // 2. Volgende beurt, zonder web: maken mag weer (de vlag hoort bij één beurt).
    voor = bestanden(); termen = []
    let b = await vraag("Maak een boodschappenlijst voor bananenbrood en zet hem in mijn Melo-map")
    let nieuwB = bestanden().filter { !voor.contains($0) }
    let inhoudB = nieuwB.first.flatMap { n in MeloMap.wortel.flatMap { w in fm.enumerator(at: w, includingPropertiesForKeys: nil)?.compactMap({ $0 as? URL }).first(where: { $0.lastPathComponent == n }) } }.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    print("    notitie: \(inhoudB.replacingOccurrences(of: "\n", with: " ").prefix(200))")
    check(!nieuwB.isEmpty && !MeloMapBewaar.isAankondiging(inhoudB) && inhoudB.range(of: #"(?i)bloem|meel|ei(eren)?\b|boter"#, options: .regularExpression) != nil,
          "volgende beurt zonder web: lijstje bewaard (inhoud, geen aankondiging)", "tools \(b.tools), \(bestanden()), \(inhoudB)")

    goedkeurder.cancel()
    print("\nMelo-map na de toets: \(bestanden())")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
