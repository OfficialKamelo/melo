// Nooit het grote model naast een ander model in het geheugen (15 nov 2026). Basis-run op Robin's iPhone 15 Pro (8 GB):
// "waar blijft mn pakketje" ging naar Gemma 4 E4B terwijl de andere modellen nog geladen waren; iOS sloot Melo
// (JetsamEvent 17:40, proc-thrashing, 4,8 GB, piek 5,8 GB). Eerst gaf alleen een toestel met 6 GB het kleine model vrij.
// Nu, op elk toestel: alles wat in het geheugen staat (het kleine model, Phi, EmbeddingGemma) eerst los, wachten tot het echt
// vrij is, en dan alleen laden als er het model plus een marge vrij is. Anders antwoordt het snelle model: liever een gewoon
// antwoord dan dat iOS de app sluit. Na het antwoord gaat het grote model weer los als het iets anders verdrong.
// Alleen de volgorde en de beslissing; het loslaten zelf doen de modellen (App/GrootModel.swift). Toets: toets-grootgeheugen.sh.
import Foundation

/// Iets in het geheugen dat voor het grote model plaats moet maken.
@MainActor protocol Losbaar: AnyObject {
  var naam: String { get }
  /// Laat los; true als er iets losgelaten werd (en dus later terug moet).
  func laatLos() async -> Bool
}

@MainActor enum GrootGeheugen {
  /// Bovenop het model zelf: werkgeheugen voor het antwoord (KV-cache) en de rest van de app en het systeem. De piek op 15 nov
  /// lag ~1,6 GB boven het geladen model.
  static let marge: UInt64 = 1_000_000_000

  struct Uitkomst { var mag: Bool; var losgelaten: [String] }

  /// Maak plaats en beslis. `beschikbaar`: wat de app nu nog mag (os_proc_available_memory). `wacht`: ruim de MLX-cache op en
  /// wacht even (stap n); hooguit `pogingen` keer zolang er te weinig vrij is.
  static func maakRuimte(_ anderen: [any Losbaar], nodig: UInt64, beschikbaar: () -> UInt64,
                         pogingen: Int = 30, wacht: (Int) async -> Void) async -> Uitkomst {
    var los: [String] = []
    for a in anderen where await a.laatLos() { los.append(a.naam) }
    var n = 0
    while beschikbaar() < nodig + marge, n < pogingen { await wacht(n); n += 1 }
    return Uitkomst(mag: beschikbaar() >= nodig + marge, losgelaten: los)
  }
}

// MARK: - één wissel tegelijk, en wachten tot het echt weg is (15 nov, ronde 3)
//
// Ronde 3 op de iPhone 15 Pro (8 GB): na een antwoord van het grote model stopte iOS de app bij de volgende vraag. Oorzaak:
// "losgelaten" was niet weg. Het gesprek hield de sessie van het grote model vast (zwaarSessie, want 8 GB telde als ruim) en
// het kleine model laadde ernaast; naAntwoord, terugNaLezen en een nieuwe vraag liepen ook door elkaar.

/// Eén modelwissel tegelijk: het grote model klaarzetten, het na een antwoord loslaten en het kleine terugzetten.
@MainActor final class ModelWissel {
  static let gedeeld = ModelWissel()
  private var bezet = false
  private var wachtend: [CheckedContinuation<Void, Never>] = []
  private(set) var aantalBezig = 0
  func beurt<T>(_ werk: () async -> T) async -> T {
    if bezet { await withCheckedContinuation { wachtend.append($0) } } else { bezet = true }
    aantalBezig += 1
    let r = await werk()
    aantalBezig -= 1
    if wachtend.isEmpty { bezet = false } else { wachtend.removeFirst().resume() }
    return r
  }
}

extension GrootGeheugen {
  /// Wacht tot een losgelaten model echt weg is: `weg()` (geen verwijzing meer, de zwakke verwijzing is nil) én `actief()`
  /// (MLX) onder `grens`. `wacht(n)`: cache leegmaken en even wachten. Geeft true als het lukte binnen `pogingen`.
  static func wachtTotVrij(weg: () -> Bool, actief: () -> UInt64, grens: UInt64, pogingen: Int = 50,
                           wacht: (Int) async -> Void) async -> Bool {
    var n = 0
    while !(weg() && actief() <= grens), n < pogingen { await wacht(n); n += 1 }
    return weg() && actief() <= grens
  }
  /// Past een model van `nodig` er nu bij (met de marge)?
  static func past(_ nodig: UInt64, beschikbaar: UInt64) -> Bool { beschikbaar >= nodig + marge }
}
