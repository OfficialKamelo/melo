// MLX mag Melo nooit laten crashen (15 nov 2026, gelijk met melo-ios App/MLXVeilig.swift): één eigen ErrorHandler voor heel
// MLX die logt en een vlag zet, nooit fatalError. Gemma en Phi kijken naar de vlag en stoppen met een gewone zin. (Op de Mac
// mag GPU-werk in de achtergrond wel; daar is de iPhone-pauze niet nodig.)
import Foundation
#if canImport(MLXLLM)
import MLX

enum MLXVeilig {
  private static let slot = NSLock()
  nonisolated(unsafe) private static var fout: String?

  /// Bij het starten (MeloDelegate), één keer.
  static func start() {
    setErrorHandler({ bericht, _ in
      MLXVeilig.meld(bericht.map { String(cString: $0) } ?? "onbekende MLX-fout")
    }, data: nil, dtor: nil)
  }
  static func meld(_ bericht: String) {
    slot.withLock { fout = bericht }
    print("[MLX] fout opgevangen: \(bericht)")
  }
  /// Een MLX-fout sinds de vorige keer (en meteen weer leeg).
  static func neemFout() -> String? { slot.withLock { defer { fout = nil }; return fout } }
  static var foutZin: String {
    L("Dat lukte me nu even niet. Vraag het nog een keer, dan probeer ik het opnieuw.", "That didn’t work just now. Ask me again and I’ll try once more.")
  }
}
#endif
