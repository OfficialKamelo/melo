// Toets voor zoeken in gesprekken (GesprekZoeken.swift, Muse-functies stap 2). sh toets-zoekgesprekken.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }

@main struct ToetsZoek {
  static func main() {
    let nu = Date()
    let a = UUID(), b = UUID(), c = UUID()
    let bronnen: [GesprekZoeken.Bron] = [
      .init(id: a, titel: "Etentje zaterdag", datum: nu.addingTimeInterval(-3600), berichten: [
        (true, "Zoek een café in Utrecht voor zaterdag"),
        (false, "Ik vond drie plekken. Café Het Hoekje heeft om 19:00 nog een tafel voor vier personen."),
      ]),
      .init(id: b, titel: "Belasting", datum: nu, berichten: [
        (true, "Wanneer moet mijn aangifte inkomstenbelasting binnen zijn?"),
        (false, "Vóór 1 mei. Met uitstel heb je tot 1 september. " + String(repeating: "Meer uitleg over de aangifte. ", count: 10)),
      ]),
      .init(id: c, titel: "Één ding", datum: nu.addingTimeInterval(-86400 * 3), berichten: [(true, "Hoe lang kookt een ei?"), (false, "Zeven minuten voor hard.")]),
    ]

    check(GesprekZoeken.zoek("", in: bronnen).isEmpty, "lege vraag: niets")
    check(GesprekZoeken.zoek("   ", in: bronnen).isEmpty, "alleen spaties: niets")
    check(GesprekZoeken.zoek("giraf", in: bronnen).isEmpty, "geen treffer: leeg")

    let cafe = GesprekZoeken.zoek("cafe", in: bronnen)
    check(cafe.count == 2 && cafe.allSatisfy { $0.gesprek == a }, "cafe vindt Café (accent), twee berichten", "\(cafe.count)")
    check(cafe.first?.bericht == 0 && cafe.first?.vanMij == true, "eerste treffer is jouw vraag")
    if let t = cafe.last, let v = t.vondst {
      let s = Array(t.stukje)
      check(String(s[v]) == "Café", "vet staat op het woord zelf", String(s[v]))
    } else { check(false, "vondst gemarkeerd") }

    let hoofd = GesprekZoeken.zoek("UTRECHT", in: bronnen)
    check(hoofd.count == 1 && hoofd.first?.gesprek == a, "hoofdletters maken niet uit")

    let een = GesprekZoeken.zoek("een ding", in: bronnen)
    check(een.first?.gesprek == c && een.first?.bericht == -1, "titel 'Één ding' via 'een ding' (accenten in de titel)", een.first.map { "\($0.bericht)" } ?? "geen")

    let tafel = GesprekZoeken.zoek("tafel vier", in: bronnen)
    check(tafel.count == 1 && tafel.first?.bericht == 1, "twee woorden in één bericht")
    check(GesprekZoeken.zoek("tafel aangifte", in: bronnen).isEmpty, "woorden in verschillende gesprekken: niets")

    let vor = GesprekZoeken.zoek("voor 1 mei", in: bronnen)
    check(vor.first?.gesprek == b, "'voor' vindt 'Vóór'")

    let aangifte = GesprekZoeken.zoek("aangifte", in: bronnen)
    check(aangifte.first?.gesprek == b, "nieuwste gesprek eerst")
    check(aangifte.filter { $0.gesprek == b }.count <= GesprekZoeken.perGesprek, "hooguit drie per gesprek")
    check(aangifte.allSatisfy { $0.stukje.count <= 124 }, "stukje kort", aangifte.map { "\($0.stukje.count)" }.joined(separator: ","))

    let lang = String(repeating: "woord ", count: 40) + "naald " + String(repeating: "hooi ", count: 40)
    let (s, v) = GesprekZoeken.stukje(lang, rond: lang.range(of: "naald"))
    check(s.hasPrefix("…") && s.hasSuffix("…"), "stukje uit het midden met … aan beide kanten")
    if let v { check(String(Array(s)[v]) == "naald", "vondst in het midden klopt", String(Array(s)[v])) } else { check(false, "vondst in het midden") }

    let veel = (0..<100).map { i in GesprekZoeken.Bron(id: UUID(), titel: "g\(i)", datum: nu.addingTimeInterval(Double(-i)), berichten: [(true, "zoekwoord")]) }
    check(GesprekZoeken.zoek("zoekwoord", in: veel).count == 60, "hooguit 60 treffers")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
