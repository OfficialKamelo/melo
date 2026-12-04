// MLX mag Melo nooit laten crashen (15 nov 2026, crash 23:45:20 op de iPhone 15 Pro: "[METAL] Command buffer execution failed:
// Insufficient Permission (to submit GPU work from background)" → MLX ErrorHandler → fatalError). Twee dingen:
// 1. Eén eigen ErrorHandler voor heel MLX (generatie, asyncEval, inbedden): loggen en een vlag zetten, nooit fatalError.
//    Wie genereert, kijkt naar de vlag en stopt met een gewone fout.
// 2. In de achtergrond (of als de app niet meer actief is) geen GPU-werk: KleineSessie en Phi stoppen dan netjes met
//    "even gepauzeerd". iOS staat GPU-werk in de achtergrond niet toe.
import Foundation
import MLX
import UIKit

enum MLXVeilig {
  private static let slot = NSLock()
  nonisolated(unsafe) private static var fout: String?
  nonisolated(unsafe) private static var weg = false

  /// Bij het starten van de app (App.swift), één keer.
  @MainActor static func start() {
    setErrorHandler({ bericht, _ in
      MLXVeilig.meld(bericht.map { String(cString: $0) } ?? "onbekende MLX-fout")
    }, data: nil, dtor: nil)
    let nc = NotificationCenter.default
    nc.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { _ in MLXVeilig.zetWeg(true) }
    nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in MLXVeilig.zetWeg(true) }
    nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in MLXVeilig.zetWeg(false) }
  }

  static func meld(_ bericht: String) {
    slot.withLock { fout = bericht }
    KleinModel.logboek.error("MLX-fout (opgevangen): \(bericht, privacy: .public)")
    print("[MLX] fout opgevangen: \(bericht)")
  }
  static func zetWeg(_ w: Bool) { slot.withLock { weg = w } }

  /// De app is niet (meer) voorop: geen GPU-werk beginnen of doorzetten.
  static var nietVoorop: Bool { slot.withLock { weg } }
  /// Een MLX-fout sinds de vorige keer (en meteen weer leeg).
  static func neemFout() -> String? { slot.withLock { defer { fout = nil }; return fout } }

  static var pauzeZin: String {
    L("Even gepauzeerd: Melo ging naar de achtergrond terwijl hij schreef. Vraag het opnieuw.",
      "Paused: Melo went to the background while writing. Ask again.",
      "Kurz pausiert: Melo ging in den Hintergrund, während er schrieb. Frag noch einmal.")
  }
  static var foutZin: String {
    L("Dat lukte me nu even niet. Vraag het nog een keer, dan probeer ik het opnieuw.",
      "That didn’t work just now. Ask me again and I’ll try once more.",
      "Das hat gerade nicht geklappt. Frag mich noch einmal, dann versuche ich es erneut.")
  }
}
