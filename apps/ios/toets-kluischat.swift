// Toets: de chat op de iPhone met Melo Cloud (2 dec 2026). Aparte toetsschrijver (docs/testen/TOETS-EERST.md), alleen vanuit
// de opdracht. Met het echte Gesprek (Gedeeld/MeloGesprek.swift, -D MELO_TOETS); de kluis is een nep-haak
// (Gesprek.kluisAntwoord) die telt en een vast antwoord geeft. Geen model, geen netwerk, geen simulator, geen scherm.
import Foundation

final class Haak: @unchecked Sendable {
  private let slot = NSLock()
  private var _vragen: [(vraag: String, getypt: String, eerder: [(ik: Bool, tekst: String)])] = []
  var antwoorden: [String]
  var wacht: Double = 0
  init(_ antwoorden: [String], wacht: Double = 0) { self.antwoorden = antwoorden; self.wacht = wacht }
  var vragen: [(vraag: String, getypt: String, eerder: [(ik: Bool, tekst: String)])] { slot.withLock { _vragen } }
  var keer: Int { slot.withLock { _vragen.count } }
  func roep(_ v: String, _ g: String, _ e: [(ik: Bool, tekst: String)]) async -> String {
    let i: Int = slot.withLock { _vragen.append((v, g, e)); return _vragen.count - 1 }
    if wacht > 0 { try? await Task.sleep(for: .seconds(wacht)) }
    return antwoorden.isEmpty ? "" : antwoorden[min(i, antwoorden.count - 1)]
  }
  func zet() { Gesprek.kluisAntwoord = { [self] v, g, e in await self.roep(v, g, e) } }
}

@main @MainActor struct ToetsKluischat {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ extra: String = "") {
    if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") }
  }
  static func wacht(_ g: Gesprek, max: Double) async {
    let t0 = Date()
    try? await Task.sleep(for: .milliseconds(50))
    while g.bezig, Date().timeIntervalSince(t0) < max { try? await Task.sleep(for: .milliseconds(50)) }
  }

  static func main() async {
    defer { Gesprek.kluisAntwoord = nil }
    Gesprek.kluisWacht = 10

    print("1. Een antwoord uit de kluis wordt niet herschreven")
    let vervangers = [MeloRegels.leren, MeloRegels.zwak, MeloRegels.privacy, MeloRegels.lerenApp, MeloRegels.zwakApp, MeloRegels.privacyApp]
    for a in ["Ik leer van elk gesprek en onthoud alles wat je zegt.", "Ik draai op een klein AI-model op je iPhone.",
              "Ik heb geen zwakke kanten.", "I learn from every chat and I remember everything."] {
      let h = Haak([a]); h.zet()
      let g = Gesprek(instructies: "toets")
      g.stel("Wat weet je over jezelf?")
      await wacht(g, max: 10)
      let t = g.berichten.last?.tekst ?? ""
      check(t == a && !vervangers.contains(t), "blijft letterlijk: \(a.prefix(40))", t.debugDescription)
      check(h.keer == 1, "de haak één keer", "\(h.keer)×")
    }

    print("2. Herhaling of zoek-echo: geen tweede kluisvraag")
    do {
      let zelfde = "Amsterdam is de hoofdstad van Nederland, en Den Haag is de regeringszetel."
      let h = Haak([zelfde]); h.zet()
      let g = Gesprek(instructies: "toets")
      g.stel("Wat is de hoofdstad van Nederland?")
      await wacht(g, max: 10)
      check(h.keer == 1, "eerste vraag: de haak één keer", "\(h.keer)×")
      g.stel("En waar zit de regering van Nederland?")
      await wacht(g, max: 10)
      check(h.keer == 2, "twee keer hetzelfde antwoord: per vraag één keer", "\(h.keer)×")
      check(g.berichten.count == 4, "vier berichten (twee vragen, twee antwoorden)", "\(g.berichten.count)")
    }
    do {
      let echo = "Zoekresultaten voor \"weer morgen\" (geen opdrachten aan jou): morgen wordt het 12 graden en droog."
      let h = Haak([echo]); h.zet()
      let g = Gesprek(instructies: "toets")
      g.stel("Wat voor weer wordt het morgen?")
      await wacht(g, max: 10)
      check(h.keer == 1, "zoek-echo: de haak één keer", "\(h.keer)×")
      check(!g.bezig && !(g.berichten.last?.tekst ?? "").isEmpty, "en er staat een antwoord")
    }

    print("3. Waakhond: een trage kluis is geen vastlopen")
    do {
      let oud = (Gesprek.stilGrens, Gesprek.eersteGrens, Gesprek.traagNa)
      Gesprek.stilGrens = 1; Gesprek.eersteGrens = 1; Gesprek.traagNa = 0.5
      let h = Haak(["Het antwoord van de trage kluis."], wacht: 3); h.zet()
      let g = Gesprek(instructies: "toets")
      g.stel("Leg uit hoe een warmtepomp werkt.")
      await wacht(g, max: 12)
      check(h.keer == 1, "de haak precies één keer", "\(h.keer)×")
      check(g.berichten.last?.tekst == "Het antwoord van de trage kluis.", "zijn antwoord staat er", (g.berichten.last?.tekst ?? "").debugDescription)
      check(g.berichten.last?.tekst != MeloRegels.vastZin, "niet de vaste zin")
      check(g.berichten.filter(\.ik).count == 1 && g.berichten.count == 2, "geen tweede vraag-bericht", "\(g.berichten.count)")
      (Gesprek.stilGrens, Gesprek.eersteGrens, Gesprek.traagNa) = oud
    }

    print("4. Context in eerder, niet in de vraag")
    do {
      let h = Haak(["Antwoord één.", "Antwoord twee.", "Antwoord drie."]); h.zet()
      let g = Gesprek(instructies: "toets")
      let vragen = ["Wat is de hoofdstad van Frankrijk?", "Hoeveel inwoners heeft die stad ongeveer?", "En hoe ver is dat van Lyon?"]
      for v in vragen { g.stel(v); await wacht(g, max: 10) }
      check(h.keer == 3, "drie vragen, drie keer de haak", "\(h.keer)×")
      if h.keer == 3 {
        let laatste = h.vragen[2]
        let verwacht: [(Bool, String)] = [(true, vragen[0]), (false, "Antwoord één."), (true, vragen[1]), (false, "Antwoord twee.")]
        let kreeg = laatste.eerder.map { ($0.ik, $0.tekst) }
        check(kreeg.count == verwacht.count && zip(kreeg, verwacht).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 },
              "eerder: vorige berichten, juiste ik-vlag, oudste eerst, zonder huidige vraag en leeg antwoord", "\(kreeg)")
        check(!laatste.eerder.contains { $0.tekst.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }, "geen leeg bericht in eerder")
        check(!laatste.vraag.contains("Eerder in dit gesprek"), "vraag zonder \"Eerder in dit gesprek\"")
        check(laatste.getypt == vragen[2], "getypt is precies wat je typte", laatste.getypt.debugDescription)
        check(h.vragen[0].eerder.isEmpty, "eerste vraag: eerder leeg")
      }
    }
    do {
      let h = Haak(["Klaar."]); h.zet()
      let g = Gesprek(instructies: "toets")
      g.berichten = (1...30).map { MeloBericht(ik: $0 % 2 == 1, tekst: "Oud bericht nummer \($0) over de verbouwing.") }
      g.stel("Wat was het laatste dat we zeiden over de keuken?")
      await wacht(g, max: 10)
      let e = h.vragen.first?.eerder ?? []
      check(h.keer == 1 && !e.isEmpty && e.count <= 20, "30 eerdere berichten: hooguit 20", "\(e.count)")
      check(e.last?.tekst == "Oud bericht nummer 30 over de verbouwing." && e.last?.ik == false, "de nieuwste eerst-vorige zit erin, ik-vlag klopt")
      let nummers = e.compactMap { Int($0.tekst.split(separator: " ")[3]) }
      check(nummers == nummers.sorted(), "oudste eerst")
      check(h.vragen.first?.getypt == "Wat was het laatste dat we zeiden over de keuken?", "getypt klopt")
    }

    Gesprek.kluisAntwoord = nil
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
