#if DEBUG
import Foundation
import AppKit

/// Meet hoe snel Melo antwoordt (29 nov: "dit duurde letterlijk 10 seconde"): -snelheidProef stelt een paar vragen in
/// een nieuw gesprek en schrijft per vraag de tijd tot het eerste woord en de totale tijd naar stderr. Geen inhoud, alleen tijden.
@MainActor enum SnelheidProef {
  static let vragen = [
    "hey melo wat kan je allemaal?",
    "hoi",
    "Wat is de hoofdstad van Frankrijk?",
    "Geef me drie tips om beter te slapen",
    "Leg in twee zinnen uit hoe een regenboog ontstaat",
  ]
  static func draai(_ chat: Chat) async {
    try? await Task.sleep(for: .seconds(8))   // zoals iemand die het venster opent en begint te typen
    for v in vragen {
      while chat.busy { try? await Task.sleep(for: .milliseconds(50)) }
      let voor = chat.msgs.count
      let begin = Date()
      Stip.start()
      chat.send(v)
      var eerste: Double?
      while true {
        if eerste == nil, chat.msgs.count > voor + 1, let m = chat.msgs.last, !m.me, !m.text.isEmpty { eerste = Date().timeIntervalSince(begin) }
        if eerste != nil, !chat.busy { break }
        if Date().timeIntervalSince(begin) > 120 { break }
        try? await Task.sleep(for: .milliseconds(10))
      }
      let totaal = Date().timeIntervalSince(begin)
      let woorden = chat.msgs.last?.text.split(separator: " ").count ?? 0
      FileHandle.standardError.write(Data(String(format: "[snelheid] %@ | eerste woord %.2f s | totaal %.2f s | %d woorden\n", v, eerste ?? -1, totaal, woorden).utf8))
    }
    NSApp.terminate(nil)
  }
}
#endif

import Foundation
/// Tijdstippen in één beurt (alleen met -snelheidProef): waar gaan de seconden heen vóór het eerste woord.
enum Stip {
  nonisolated(unsafe) static var begin = Date()
  nonisolated(unsafe) static var vorige = Date()
  nonisolated static let aan = CommandLine.arguments.contains("-snelheidProef")
  nonisolated static func start() { guard aan else { return }; begin = Date(); vorige = begin }
  nonisolated static func zet(_ s: String) {
    guard aan else { return }
    let nu = Date()
    FileHandle.standardError.write(Data(String(format: "[stip] %@ +%.2f (%.2f)\n", s, nu.timeIntervalSince(vorige), nu.timeIntervalSince(begin)).utf8))
    vorige = nu
  }
}
