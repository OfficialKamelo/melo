// Toets in de App Sandbox (sh zandbak-toets.sh): dezelfde code, handtekening en container als Melo.app, maar zonder venster.
// Kijkt of de sandbox echt dicht zit (niets buiten de container, behalve de mappen voor de browsers), of zoeken en de brug werken, of de sleutel in de keychain staat, of je eigen
// "Over jou" opent (zonder iets te tonen of te veranderen), of bewaren en teruglezen werkt en of Melo praat. Zit niet in Melo.app.
#if ZELFTOETS
import Foundation
import CryptoKit
import FoundationModels

@main @MainActor struct Zelftoets {
  static var fout = 0
  static func check(_ ok: Bool, _ naam: String, _ detail: String = "") {
    if !ok { fout += 1 }
    print("\(ok ? "✓" : "✗") \(naam)\(detail.isEmpty ? "" : "\n    \(detail)")")
  }

  static func main() async {
    // 1. De sandbox zelf.
    let thuis = NSHomeDirectory()
    check(ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil && thuis.contains("/Library/Containers/eu.kamelo.melo"),
          "in de App Sandbox", thuis)
    check(Kluis.map.path.contains("/Library/Containers/eu.kamelo.melo/"), "Over jou staat in de container", Kluis.map.path)
    let echtThuis = String(cString: getpwuid(getuid())!.pointee.pw_dir)
    let buiten = URL(fileURLWithPath: echtThuis).appendingPathComponent("Documents/melo-zandbak-\(UUID().uuidString).txt")
    let magBuiten = (try? Data("x".utf8).write(to: buiten)) != nil
    if magBuiten { try? FileManager.default.removeItem(at: buiten) }
    check(!magBuiten, "kan niet schrijven buiten de container", buiten.deletingLastPathComponent().path)
    check(!FileManager.default.fileExists(atPath: echtThuis + "/Library/Application Support/Melo") || !FileManager.default.isReadableFile(atPath: echtThuis + "/Library/Application Support/Melo"),
          "kan de oude map buiten de container niet lezen")
    // Internet alleen voor Zoeken op het web (sinds 22 okt; toets.sh controleert dat er nergens anders netwerkcode staat).
    do { let r = try await ZoekDienst.wikipedia("Rijksmuseum"); check(!r.isEmpty, "zoeken in Wikipedia werkt in de sandbox", r.map(\.titel).joined(separator: " · ")) }
    catch { check(false, "zoeken in Wikipedia werkt in de sandbox", "\(error)") }

    // Melo in je browser (Browsers.swift): de bestanden voor Chrome, Edge en Firefox schrijven en weer weghalen, en de
    // gedeelde map met melo-brug (Brug.swift). Stond het al aan, dan blijft het aan.
    let browsers = Browsers()
    let was = browsers.aan
    browsers.zet(true)
    let geschreven = Browsers.alle.filter { b in FileManager.default.fileExists(atPath: Browsers.thuis.appendingPathComponent(b.map).appendingPathComponent("\(Browsers.host).json").path) }
    check(browsers.fout == nil && !geschreven.isEmpty, "browsers: bestand geschreven voor " + geschreven.map(\.naam).joined(separator: ", "), browsers.gevonden.map(\.naam).joined(separator: ", "))
    if !was {
      browsers.zet(false)
      check(Browsers.alle.allSatisfy { b in !FileManager.default.fileExists(atPath: Browsers.thuis.appendingPathComponent(b.map).appendingPathComponent("\(Browsers.host).json").path) }, "browsers: uitzetten haalt ze weg")
    }
    do {
      try Brug.leg(Brug.Vraag(tekst: "toets", direct: false, op: Date()))
      check(Brug.pak()?.tekst == "toets" && Brug.pak() == nil, "brug: vraag in de gedeelde map, één keer op te pakken", Brug.bestand?.path ?? "")
    } catch { check(false, "brug: gedeelde map", "\(error)") }

    // 2. De sleutel en je eigen Over jou (alleen openen, niets tonen, niets veranderen).
    let echt = Geheugen()
    check(Sleutel.plek == L("de sleutelhanger", "keychain"), "sleutel in de data protection keychain", Sleutel.plek ?? "(nog geen sleutel)")
    check(!FileManager.default.fileExists(atPath: Sleutel.enclaveBestand.path), "geen sleutel.se meer (overgezet naar de keychain)")
    check(!echt.opSlot, "je eigen Over jou opent", Kluis.bestaat ? "\(echt.profiel.feiten.count) onthouden feit(en), naam \(echt.profiel.naam.isEmpty ? "leeg" : "ingevuld")" : "(nog geen bestand)")

    // 3. Bewaren en teruglezen met de echte sleutel, in een eigen map in de container (je profiel blijft onaangeroerd).
    let echteMap = Kluis.map
    Kluis.map = FileManager.default.temporaryDirectory.appendingPathComponent("melo-zelftoets-\(UUID().uuidString)")
    let g = Geheugen()
    g.zetNaam("Sanne"); g.zetOverJou("Ik werk in de zorg."); g.onthoud("Mijn dochter heet Noor.")
    let terug = Geheugen()
    check(terug.profiel == g.profiel && terug.profiel.naam == "Sanne" && !terug.opSlot, "Over jou bewaren en teruglezen (nieuwe Geheugen)", "\(terug.profiel.feiten.count) feit(en)")
    let ruw = (try? Data(contentsOf: Kluis.bestand)) ?? Data()
    check(!ruw.isEmpty && String(decoding: ruw, as: UTF8.self).range(of: "Sanne") == nil, "versleuteld op schijf", "\(ruw.count) bytes")
    try? FileManager.default.removeItem(at: Kluis.map)
    Kluis.map = echteMap

    // 4. Praten met de AI van Apple op deze Mac.
    switch SystemLanguageModel.default.availability {
    case .available:
      let s = LanguageModelSession(instructions: Chat.instructies(met: Profiel()))
      do {
        let a = try await s.respond(to: L("Zeg in één korte zin hallo.", "Say hello in one short sentence."), options: Chat.opties).content
        check(!a.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "Melo praat in de sandbox", a)
      } catch { check(false, "Melo praat in de sandbox", "\(error)") }
    case .unavailable(let r): check(false, "Apple Intelligence beschikbaar", "\(r)")
    }
    print(fout == 0 ? "\nAlles goed." : "\n\(fout) fout(en).")
    exit(fout == 0 ? 0 : 1)
  }
}
#endif
