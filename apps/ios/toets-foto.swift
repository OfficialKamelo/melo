// Toets: een foto die je zelf meestuurt (MeloBericht.beeld) blijft bij het bewaarde gesprek (keuze 1 van Robin, 8 nov). Op
// dezelfde plek als gemaakte bestanden: Gesprekken/<id>.bestanden/<bericht>/foto.jpg, versleuteld, niet in de back-up, weg
// bij wissen. Zonder scherm, in een eigen map: je echte gesprekken blijven onaangeroerd.
//   sh toets-foto.sh
import Foundation

@main @MainActor struct ToetsFoto {
  static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ naam: String) {
    if ok { goed += 1; print("ok    \(naam)") } else { fout += 1; print("FOUT  \(naam)") }
  }

  static func main() async {
    let fm = FileManager.default
    let plek = fm.temporaryDirectory.appending(path: "toets-foto-\(UUID().uuidString)", directoryHint: .isDirectory)
    defer { try? fm.removeItem(at: plek) }
    UserDefaults.standard.set(true, forKey: Bewaard.instelling)

    // Een klein JPEG (begin en eind van een echt JPEG; de app bewaart de bytes zoals ze zijn).
    let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0] + Array(repeating: UInt8(7), count: 2000) + [0xFF, 0xD9])
    let v1 = MeloBericht(ik: true, tekst: "Wat staat hierop?", beeld: jpeg), a1 = MeloBericht(ik: false, tekst: "Een brief van de gemeente.")
    let v2 = MeloBericht(ik: true, tekst: "En wat moet ik doen?"), a2 = MeloBericht(ik: false, tekst: "Voor 1 december betalen.")
    let gesprek = UUID()
    let b = Bewaard(map: plek)
    b.bewaar(id: gesprek, berichten: [v1, a1, v2, a2])

    let pad = b.bijlageMap(gesprek).appending(path: v1.id.uuidString + "/foto.jpg")
    kijk(fm.fileExists(atPath: pad.path), "foto staat in <gesprek>.bestanden/<bericht>/foto.jpg")
    kijk((try? Data(contentsOf: pad)) == jpeg, "dezelfde bytes als in je ballon")
    let bescherming = (try? fm.attributesOfItem(atPath: pad.path))?[.protectionKey] as? FileProtectionType
    kijk(bescherming == nil || bescherming == .complete, "versleuteld zoals de gesprekken (complete, of geen bescherming in de simulator: \(bescherming?.rawValue ?? "geen"))")
    let backup = try? plek.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup
    kijk(backup == true, "de map van de gesprekken staat niet in de back-up")
    // Alleen in de map van het gesprek: nergens anders een kopie.
    let alles = fm.enumerator(at: plek, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL }.filter { $0.pathExtension == "jpg" } ?? []
    kijk(alles.count == 1, "precies één kopie van de foto (\(alles.count))")
    kijk(!(try! String(contentsOf: plek.appending(path: gesprek.uuidString + ".json"), encoding: .utf8)).contains("/9j/"), "de foto zit niet als tekst in het gesprek zelf")

    // Opnieuw inlezen, zoals bij een herstart: de foto komt terug bij het goede bericht.
    let her = Bewaard(map: plek)
    guard let g = her.lijst.first(where: { $0.id == gesprek }) else { kijk(false, "gesprek terug"); exit(1) }
    kijk(g.regels[0].foto?.naam == v1.id.uuidString + "/foto.jpg" && g.regels[0].foto?.soort == "jpg", "regel weet welke foto erbij hoort")
    kijk(her.foto(g.regels[0], gesprek: gesprek) == jpeg, "na heropenen staat de foto weer in je ballon")
    kijk(g.regels[1...].allSatisfy { $0.foto == nil }, "andere berichten krijgen geen foto")

    // Opnieuw bewaren met dezelfde berichten: niet opnieuw geschreven, en nog steeds één foto.
    let ander = UUID()
    her.bewaar(id: ander, berichten: [MeloBericht(ik: true, tekst: "Hoi"), MeloBericht(ik: false, tekst: "Hallo!")])
    let terug = g.regels.map { r -> MeloBericht in var m = MeloBericht(ik: r.ik, tekst: r.tekst, beeld: her.foto(r, gesprek: gesprek)); m.id = r.id!; return m }
    her.bewaar(id: gesprek, berichten: terug)
    kijk(her.lijst.first?.id == ander, "alleen openen schuift het gesprek niet naar boven")
    kijk((try? fm.contentsOfDirectory(atPath: her.bijlageMap(gesprek).path))?.count == 1, "nog steeds één map met de foto")

    // Een nieuw antwoord zonder die foto (bijv. alles opnieuw): de oude foto gaat weg.
    her.bewaar(id: gesprek, berichten: [MeloBericht(ik: true, tekst: "Nieuwe vraag"), MeloBericht(ik: false, tekst: "Nieuw antwoord")])
    kijk(!fm.fileExists(atPath: pad.path), "een foto die bij geen bericht meer hoort, gaat weg")

    // Foto weg uit de map: geen foto, geen kapotte ballon.
    let g2 = UUID(), v3 = MeloBericht(ik: true, tekst: "Kijk", beeld: jpeg)
    her.bewaar(id: g2, berichten: [v3, MeloBericht(ik: false, tekst: "Een kat.")])
    try? fm.removeItem(at: her.bijlageMap(g2))
    let r3 = Bewaard(map: plek).lijst.first { $0.id == g2 }!.regels[0]
    kijk(r3.foto != nil && her.foto(r3, gesprek: g2) == nil, "foto weg uit de map: ballon zonder foto")

    // Een oud gesprek van vóór vandaag (zonder foto) leest gewoon.
    let oud = UUID()
    let json = #"{"id":"\#(oud.uuidString)","datum":800000000,"titel":"Oud","regels":[{"ik":true,"tekst":"Hoe laat?"},{"ik":false,"tekst":"14:00"}]}"#
    try? Data(json.utf8).write(to: plek.appending(path: oud.uuidString + ".json"))
    kijk(Bewaard(map: plek).lijst.first { $0.id == oud }?.regels.allSatisfy { $0.foto == nil } == true, "oud gesprek zonder foto leest")

    // Gesprek wissen haalt de foto mee weg; alles wissen ook.
    let g3 = UUID(), v4 = MeloBericht(ik: true, tekst: "Wat is dit?", beeld: jpeg)
    her.bewaar(id: g3, berichten: [v4, MeloBericht(ik: false, tekst: "Een plant.")])
    kijk(fm.fileExists(atPath: her.bijlageMap(g3).path), "foto bewaard voor wissen")
    her.wis(g3)
    kijk(!fm.fileExists(atPath: her.bijlageMap(g3).path), "gesprek wissen haalt de foto weg")
    her.bewaar(id: g3, berichten: [v4, MeloBericht(ik: false, tekst: "Een plant.")])
    her.wisAlles()
    let over = fm.enumerator(at: plek, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL }.filter { $0.pathExtension == "jpg" } ?? []
    kijk(over.isEmpty, "alles wissen: geen foto meer")

    // Bewaren uit: geen foto op schijf.
    UserDefaults.standard.set(false, forKey: Bewaard.instelling)
    let g4 = UUID()
    her.bewaar(id: g4, berichten: [MeloBericht(ik: true, tekst: "Wat is dit?", beeld: jpeg), MeloBericht(ik: false, tekst: "Een boom.")])
    kijk(!fm.fileExists(atPath: her.bijlageMap(g4).path), "gesprekken bewaren uit: de foto wordt niet bewaard")
    UserDefaults.standard.set(true, forKey: Bewaard.instelling)

    // De uitleg klopt: Instellingen-tekst en Wat kan Melo.
    let met = Mogelijkheden.lijst(MeloStand(), t: { nl, _, _ in nl }).map(\.tekst)
    var zonder = MeloStand(); zonder.bewaren = false
    let zonderLijst = Mogelijkheden.lijst(zonder, t: { nl, _, _ in nl }).map(\.tekst)
    kijk(met.contains { $0.contains("foto's die je meestuurt") }, "Wat kan Melo noemt de bewaarde foto's")
    kijk(!zonderLijst.contains { $0.contains("foto's die je meestuurt") }, "met bewaren uit belooft Wat kan Melo het niet")
    kijk(Bewaard.bijgesteld("Dit gesprek bewaar ik niet: wat je hier typt blijft op je iPhone en is weg zodra je de app sluit.").contains("foto's die je meestuurt"), "het vaste privacyantwoord noemt de foto's")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
