// Toets voor Gedeeld/ModelRij.swift (15 nov 2026, review): achtergrondwerk op de GPU nooit naast een antwoord, en nooit
// blijven wachten. sh toets-modelrij.sh
import Foundation

@main struct ToetsModelRij {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(kreeg)") } }

  static func main() async {
    do {
      let rij = ModelRij()
      let r = await ModelRij.alsVrij(2, rij: rij) { "klaar" }
      check(r == "klaar", "rij vrij: het werk loopt")
      check(await rij.probeer(), "daarna is de rij weer vrij")
      await rij.geef()
    }
    do {
      let rij = ModelRij()
      await rij.neem()   // een antwoord in het gesprek heeft de rij
      let t0 = Date()
      let r = await ModelRij.alsVrij(5, rij: rij) { "mag niet" }
      check(r == nil && Date().timeIntervalSince(t0) < 0.5, "rij bezet: meteen nil, zonder wachten", String(format: "%.2f s", Date().timeIntervalSince(t0)))
      await rij.geef()
    }
    do {
      let rij = ModelRij()
      let t0 = Date()
      let r = await ModelRij.alsVrij(0.5, rij: rij) { () async -> String? in try? await Task.sleep(for: .seconds(3)); return Task.isCancelled ? "gestopt" : "te laat" }
      let d = Date().timeIntervalSince(t0)
      check(r == nil && d < 1.5, "te traag: na de grens nil", String(format: "%.2f s", d))
      try? await Task.sleep(for: .seconds(0.2))
      check(await rij.probeer(), "het werk is gestopt: de rij is weer vrij")
      await rij.geef()
    }
    do {
      // Werk dat niet op stoppen let (zoals een model dat zijn beurt afmaakt): de beurt blijft tot het echt klaar is.
      let rij = ModelRij()
      let r = await ModelRij.alsVrij(0.3, rij: rij) { () async -> String? in Thread.sleep(forTimeInterval: 1.0); return "laat" }
      check(r == nil, "te traag en niet te stoppen: toch na de grens nil")
      check(!(await rij.probeer()), "de beurt is nog niet terug: niets naast het lopende werk op de GPU")
      try? await Task.sleep(for: .seconds(1.0))
      check(await rij.probeer(), "zodra het werk klaar is, is de rij weer vrij")
      await rij.geef()
    }
    do {
      // Een antwoord dat wacht (neem) komt aan de beurt zodra het achtergrondwerk klaar is.
      let rij = ModelRij()
      async let achter: String? = ModelRij.alsVrij(2, rij: rij) { () async -> String? in try? await Task.sleep(for: .milliseconds(300)); return "achter" }
      try? await Task.sleep(for: .milliseconds(50))
      let t0 = Date()
      await rij.neem()
      let d = Date().timeIntervalSince(t0)
      check(d < 1, "een antwoord in het gesprek wacht hooguit tot het korte achtergrondwerk klaar is", String(format: "%.2f s", d))
      await rij.geef()
      check(await achter == "achter", "het achtergrondwerk gaf zijn uitkomst")
    }
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
