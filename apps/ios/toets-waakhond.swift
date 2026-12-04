// Toets van de waakhond en de tijdslimieten (13 nov: "op veel plekken stopt melo met werken"). Met het echte Gesprek
// (Gedeeld/MeloGesprek.swift); het model is nep (KleinModelRoute.maak), zodat de toets op de Mac draait zonder model,
// zonder simulator en zonder scherm. sh toets-waakhond.sh, ongeveer een halve minuut.
import Foundation
import FoundationModels

/// Een nepmodel: zegt `woorden` (de tekst groeit, zoals bij het echte model), en blijft daarna stil als `stil`.
/// `doof`: reageert ook niet op stoppen.
final class NepModel: KleineAI, @unchecked Sendable {
  let woorden: [String], stil: Bool, doof: Bool
  init(_ woorden: [String], stil: Bool = false, doof: Bool = false) { self.woorden = woorden; self.stil = stil; self.doof = doof }
  func stroom(_ prompt: String, maxTokens: Int?, temperatuur: Double?) -> AsyncThrowingStream<String, Error> {
    let woorden = woorden, stil = stil, doof = doof
    return AsyncThrowingStream { c in
      let t = Task {
        var tot = ""
        for w in woorden { try? await Task.sleep(for: .milliseconds(40)); tot += w; c.yield(tot) }
        if stil { while doof || !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) } }
        c.finish()
      }
      c.onTermination = { _ in if !doof { t.cancel() } }
    }
  }
}

@MainActor func nooit<T>() async -> T? { await withCheckedContinuation { (_: CheckedContinuation<Void, Never>) in }; return nil }

@main @MainActor struct ToetsWaakhond {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ extra: String = "") { if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") } }
  static func wacht(_ g: Gesprek, max: Double) async -> Double {
    let t0 = Date(); while g.bezig, Date().timeIntervalSince(t0) < max { try? await Task.sleep(for: .milliseconds(50)) }
    return Date().timeIntervalSince(t0)
  }
  static func main() async {
    Gesprek.eersteGrens = 2; Gesprek.stilGrens = 2; Gesprek.traagNa = 1

    print("Tijdslimiet")
    do {
      let t0 = Date()
      let r: String? = await Tijdslimiet.binnen(0.5) { await nooit() }
      let d = Date().timeIntervalSince(t0)
      check(r == nil && d < 1.5, "iets dat nooit terugkomt: nil na de limiet", String(format: "%.1f s", d))
      let s = await Tijdslimiet.binnen(2) { () async -> String? in try? await Task.sleep(for: .milliseconds(100)); return "klaar" }
      check(s == "klaar", "iets dat op tijd klaar is: de uitkomst")
    }

    print("1. Het model zegt nooit iets")
    do {
      KleinModelRoute.maak = { _, _ in NepModel([], stil: true) }
      let g = Gesprek(instructies: "toets")
      g.stel("Wat eten we vanavond?")
      let ids1 = g.berichten.map(\.id)
      try? await Task.sleep(for: .milliseconds(2300))
      check(g.bezig && g.traag, "na traagNa: de ballon zegt dat het langer duurt")
      let d = await wacht(g, max: 15)
      check(!g.bezig, "Melo stopt vanzelf", String(format: "nog bezig na %.1f s", d))
      check(g.berichten.count == 2, "eerst één keer vanzelf opnieuw, zonder dubbele vraag", "\(g.berichten.count) berichten")
      check(g.berichten.map(\.id) == ids1, "de herkansing houdt de id's van vraag en antwoord (review 15 nov)")
      check(g.berichten.last?.tekst == MeloRegels.vastZin, "daarna de eerlijke zin, niet leeg of Gestopt.", (g.berichten.last?.tekst ?? "").debugDescription)
      check(d >= 3.5, "de eerlijke zin pas na de tweede poging", String(format: "%.1f s", d))
      check(!g.traag, "daarna geen \"duurt langer\" meer")
      KleinModelRoute.maak = { _, _ in NepModel(["Hallo", ", ik ben er."]) }
      g.stel("Zeg hallo.")
      _ = await wacht(g, max: 10)
      check(!g.bezig && g.berichten.last?.tekst == "Hallo, ik ben er.", "een nieuwe vraag werkt daarna gewoon", (g.berichten.last?.tekst ?? "").debugDescription)
    }

    print("2. Het model begint en valt dan stil (ook niet te stoppen)")
    do {
      KleinModelRoute.maak = { _, _ in NepModel(["Eerst ", "dit."], stil: true, doof: true) }
      let g = Gesprek(instructies: "toets")
      g.stel("Vertel iets.")
      let d = await wacht(g, max: 10)
      let t = g.berichten.last?.tekst ?? ""
      check(!g.bezig, "Melo laat los", String(format: "%.1f s", d))
      check(t.hasPrefix("Eerst dit.") && t.hasSuffix(MeloRegels.vastZin), "wat er stond blijft, met de eerlijke zin erachter", t.debugDescription)
      check(g.berichten.count == 2, "niet opnieuw als er al tekst stond")
    }

    print("3. Een kaart wacht op jouw tik")
    do {
      KleinModelRoute.maak = { _, _ in NepModel([], stil: true) }
      let g = Gesprek(instructies: "toets")
      var kaart = true
      g.wachtOpJou = { kaart }
      g.stel("Zet morgen om 10 uur de tandarts in mijn agenda")
      try? await Task.sleep(for: .seconds(4))
      check(g.bezig && !g.traag, "zolang de kaart wacht: geen time-out")
      kaart = false
      let d = await wacht(g, max: 12)
      check(!g.bezig && g.berichten.last?.tekst == MeloRegels.vastZin, "kaart weg en model stil: dan wel", String(format: "%.1f s", d))
    }

    print("4. De herkenner hangt")
    do {
      KleinModelRoute.maak = { _, _ in NepModel(["Pasta", " met pesto."]) }
      KleinModelRoute.herken = { _ in await nooit() }
      let g = Gesprek(instructies: "toets")
      let t0 = Date()
      g.stel("Wat eten we vanavond?")
      _ = await wacht(g, max: 15)
      let d = Date().timeIntervalSince(t0)
      check(g.berichten.last?.tekst == "Pasta met pesto.", "het antwoord komt toch, na hooguit 4 s", String(format: "%.1f s: %@", d, (g.berichten.last?.tekst ?? "").debugDescription))
      KleinModelRoute.herken = nil
    }

    print("5. Phi rekent lang: dat is geen vastlopen")
    do {
      KleinModelRoute.maak = { _, _ in NepModel(["$x = 5$"]) }
      KleinModelRoute.herken = { _ in "wiskunde" }
      KleinModelRoute.reken = { _ in try? await Task.sleep(for: .seconds(4)); return "Answer: x = 5" }
      let g = Gesprek(instructies: "toets")
      g.stel("Los op: 3x + 5 = 20")
      try? await Task.sleep(for: .seconds(3))
      check(g.bezig && (g.berichten.last?.tekst ?? "").contains(MeloRegels.rekentNa), "na 3 s nog \"Melo rekent het na…\", geen time-out")
      _ = await wacht(g, max: 10)
      check(g.berichten.last?.tekst == "$x = 5$", "daarna het antwoord", (g.berichten.last?.tekst ?? "").debugDescription)
      KleinModelRoute.herken = nil; KleinModelRoute.reken = nil
    }

    print("6. Stoppen en verder")
    do {
      KleinModelRoute.maak = { _, _ in NepModel(["Lang", " verhaal"], stil: true) }
      let g = Gesprek(instructies: "toets")
      g.stel("Vertel een lang verhaal")
      try? await Task.sleep(for: .milliseconds(500))
      g.stop()
      check(!g.bezig && !g.traag, "stoppen: meteen klaar")
      try? await Task.sleep(for: .seconds(3))
      check(g.berichten.last?.tekst == "Lang verhaal", "de waakhond komt na stoppen niet meer langs", (g.berichten.last?.tekst ?? "").debugDescription)
      KleinModelRoute.maak = { _, _ in NepModel(["Oké."]) }
      g.stel("Nog iets")
      _ = await wacht(g, max: 5)
      check(g.berichten.last?.tekst == "Oké.", "de volgende vraag werkt")
    }

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
