// Meet de stemmen van het toestel (af-spraak, 8 nov 2026): welke er zijn per taal (compact, verbeterd, premium) en hoe snel
// elke stem het eerste geluid maakt (AVSpeechSynthesizer.write, zonder af te spelen). Niets gaat van het toestel af.
//   sh meet-stemmen.sh          op deze Mac en in de simulator die aan staat
//   sh meet-stemmen.sh mac      alleen de Mac
import Foundation
import AVFoundation

@main struct MeetStemmen {
  static let zinnen = [
    "nl": "Morgen om tien uur heb je de tandarts. Zal ik een herinnering zetten?",
    "en": "You have the dentist tomorrow at ten. Shall I set a reminder?",
    "de": "Morgen um zehn hast du den Zahnarzt. Soll ich eine Erinnerung setzen?",
  ]
  static func kwaliteit(_ v: AVSpeechSynthesisVoice) -> String {
    switch v.quality { case .premium: "premium"; case .enhanced: "verbeterd"; default: "compact" }
  }
  /// Tijd tot het eerste stukje geluid en tot het laatste, in ms; en de lengte van de zin in seconden geluid.
  static func meet(_ v: AVSpeechSynthesisVoice, _ zin: String) async -> (eerste: Double, alles: Double, duur: Double) {
    let s = AVSpeechSynthesizer()
    let u = AVSpeechUtterance(string: zin)
    u.voice = v
    let begin = Date()
    var eerste = -1.0, frames = 0.0, rate = 0.0
    return await withCheckedContinuation { c in
      var klaar = false
      s.write(u) { b in
        guard let p = b as? AVAudioPCMBuffer else { return }
        if p.frameLength == 0 {
          if !klaar { klaar = true; c.resume(returning: (eerste, Date().timeIntervalSince(begin) * 1000, rate > 0 ? frames / rate : 0)) }
          return
        }
        if eerste < 0 { eerste = Date().timeIntervalSince(begin) * 1000 }
        frames += Double(p.frameLength); rate = p.format.sampleRate
      }
      DispatchQueue.global().asyncAfter(deadline: .now() + 20) { if !klaar { klaar = true; c.resume(returning: (-1, -1, 0)) } }
      _ = s
    }
  }
  static func main() async {
    let alle = AVSpeechSynthesisVoice.speechVoices()
    print("stemmen in totaal: \(alle.count)")
    for taal in ["nl", "en", "de"] {
      let hier = alle.filter { $0.language.hasPrefix(taal) }
        .sorted { ($0.quality.rawValue, $0.language, $0.name) > ($1.quality.rawValue, $1.language, $1.name) }
      print("\n== \(taal): \(hier.count) stemmen")
      for v in hier {
        var kenmerken: [String] = []
        if v.voiceTraits.contains(.isPersonalVoice) { kenmerken.append("persoonlijk") }
        if v.voiceTraits.contains(.isNoveltyVoice) { kenmerken.append("gek") }
        print(String(format: "%-10@ %-12@ %-28@ %@ %@", kwaliteit(v), v.language, v.name, v.identifier, kenmerken.joined(separator: ",")))
      }
      // Meet per kwaliteit één stem, voor nl ook elke niet-gekke stem.
      let teMeten = taal == "nl" ? hier.filter { !$0.voiceTraits.contains(.isNoveltyVoice) }
        : Dictionary(grouping: hier.filter { !$0.voiceTraits.contains(.isNoveltyVoice) }, by: \.quality).values.compactMap(\.first)
      for v in teMeten {
        // Twee keer: de eerste keer laadt de stem (koud), de tweede is warm.
        let koud = await meet(v, zinnen[taal]!)
        let warm = await meet(v, zinnen[taal]!)
        print(String(format: "  meting %-24@ %-9@ koud eerste %5.0f ms, warm eerste %5.0f ms, alles %5.0f ms, zin %.1f s",
                     v.name, kwaliteit(v), koud.eerste, warm.eerste, warm.alles, warm.duur))
      }
    }
  }
}
