// Proef van de natuurlijke stem zonder luidspreker (stem-supertonic, 10 nov 2026). Alleen in Debug.
//   -supertonicDownload                   het model echt ophalen (zonder de vraag), voortgang in de console
//   -supertonicMap <pad>                  het model uit een map (simulator: een pad op de Mac), geen download nodig
//   -supertonicProef <zinnen.json> <map>  zinnen ([[naam, tekst]]) door Stembron (Spreektekst + Supertonic, terugval Apple)
//                                         naar <map>/<naam>.wav, met tijd tot eerste geluid en geheugen in <map>/meting.json
// De opnames zijn wat de luidspreker zou krijgen; Whisper schrijft ze terug (werkmappen/supertonic-proef/keur2.py).
import Foundation
import AVFoundation
import os
import UIKit

#if DEBUG
@MainActor enum SupertonicProef {
  static func start() {
    if let m = Proef.waarde("-supertonicMap") { SupertonicModel.eigenMap = URL(fileURLWithPath: m, isDirectory: true) }
    // -supertonicDownload: het echte ophalen (zonder de vraag), met voortgang in de console. Om de download en de
    // controle van de hashes te toetsen.
    if CommandLine.arguments.contains("-supertonicDownload") {
      SupertonicDownload.gedeeld.begin()
      let begin = Date()
      Task { @MainActor in
        var vorige = -1
        while true {
          switch SupertonicDownload.gedeeld.stand {
          case .bezig(let d): let p = Int(d * 10); if p != vorige { vorige = p; print("supertonicDownload \(p * 10)%") }
          case .klaar: print(String(format: "supertonicDownload klaar in %.0f s, aanwezig: %@", Date().timeIntervalSince(begin), SupertonicModel.aanwezig ? "ja" : "nee")); return
          case .fout(let f): print("supertonicDownload fout: \(f)"); return
          case .geen: print("supertonicDownload gestopt"); return
          }
          try? await Task.sleep(for: .seconds(1))
        }
      }
    }
    guard let i = CommandLine.arguments.firstIndex(of: "-supertonicProef"), i + 2 < CommandLine.arguments.count else { return }
    // Een pad zonder / staat in Caches van de app (op een echte iPhone: devicectl device copy to/from).
    // Het scherm aan houden tijdens de proef: anders vergrendelt de iPhone na een minuut en stopt iOS de app (signaal 9,
    // echte iPhone 11 nov, zonder jetsam-melding).
    UIApplication.shared.isIdleTimerDisabled = true
    let invoer = Proef.inCaches(CommandLine.arguments[i + 1]), uit = URL(fileURLWithPath: Proef.inCaches(CommandLine.arguments[i + 2]), isDirectory: true)
    Task {
      // -supertonicMetGemma: eerst Gemma 4 E4B laden (GrootModel), dan meten: het geheugen naast elkaar.
      if CommandLine.arguments.contains("-supertonicMetGemma") {
        let begin = Date()
        GrootModel.gedeeld.laad()
        while GrootModel.gedeeld.container == nil, Date().timeIntervalSince(begin) < 240 { try? await Task.sleep(for: .milliseconds(500)) }
        print(String(format: "supertonicProef: Gemma %@ na %.0f s, geheugen %.0f MB, vrij volgens iOS %.0f MB", GrootModel.gedeeld.container == nil ? "niet geladen" : "geladen",
                     Date().timeIntervalSince(begin), geheugen(), Double(os_proc_available_memory()) / 1_048_576))
      }
      await draai(invoer, uit)
    }
  }

  /// Geheugen van de app zoals iOS het telt (phys_footprint), in MB.
  static func geheugen() -> Double {
    var info = task_vm_info_data_t()
    var n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let r = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
    return r == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : -1
  }

  static func draai(_ invoer: String, _ uit: URL) async {
    try? FileManager.default.createDirectory(at: uit, withIntermediateDirectories: true)
    guard let d = FileManager.default.contents(atPath: invoer), let rijen = try? JSONSerialization.jsonObject(with: d) as? [[String]] else {
      print("supertonicProef: kan \(invoer) niet lezen"); return
    }
    var metingen: [[String: Any]] = []
    let voor = geheugen()
    var piek = voor
    var minVrij = Double(os_proc_available_memory()) / 1_048_576
    let bron = Stembron()
    let taal = Proef.waarde("-supertonicTaal") ?? "nl"
    let stem = Proef.waarde("-supertonicStem")
    for r in rijen {
      let naam = r[0], tekst = r[1]
      let begin = Date()
      var golf: [Float] = []
      var omzetter: AVAudioConverter?
      for await deel in bron.delen(Voorlezen.stukken(tekst, taal: taal), taal: taal, stem: stem) {
        switch deel {
        case .geluid(let b):
          if let c = Stembron.zetOm(b, naar: Stembron.formaat, omzetter: &omzetter), let p = c.floatChannelData {
            golf += UnsafeBufferPointer(start: p[0], count: Int(c.frameLength))
          }
        case .stilte(let s): golf += [Float](repeating: 0, count: Int(s * 44100))
        }
        piek = max(piek, geheugen())
      }
      minVrij = min(minVrij, Double(os_proc_available_memory()) / 1_048_576)
      let tijd = Date().timeIntervalSince(begin)
      schrijfWav(golf, uit.appendingPathComponent("\(naam).wav"))
      let duur = Double(golf.count) / 44100
      metingen.append(["naam": naam, "tekst": tekst, "eerste_geluid_s": bron.eersteGeluid ?? -1, "synth_s": tijd, "audio_s": duur,
                       "rtf": duur > 0 ? tijd / duur : -1, "supertonic": bron.supertonicGebruikt])
      print(String(format: "supertonicProef %@: eerste geluid %.2f s, rtf %.2f, %@", naam, bron.eersteGeluid ?? -1, duur > 0 ? tijd / duur : -1,
                   bron.supertonicGebruikt ? "Supertonic" : "Apple"))
    }
    let na = geheugen()
    Supertonic.gedeeld.vrij()
    try? await Task.sleep(for: .seconds(1))
    let vrij = geheugen()
    let samen: [String: Any] = ["opnames": metingen, "geheugen_voor_mb": voor, "geheugen_piek_mb": piek, "geheugen_na_mb": na, "geheugen_na_vrij_mb": vrij,
                                "minst_vrij_volgens_ios_mb": minVrij]
    if let j = try? JSONSerialization.data(withJSONObject: samen, options: [.prettyPrinted]) { try? j.write(to: uit.appendingPathComponent("meting.json")) }
    print(String(format: "supertonicProef klaar: geheugen voor %.0f MB, piek %.0f MB, na vrijgeven %.0f MB, minst vrij volgens iOS %.0f MB", voor, piek, vrij, minVrij))
  }

  static func schrijfWav(_ golf: [Float], _ url: URL) {
    guard let f = try? AVAudioFile(forWriting: url, settings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1,
                                                               AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false]),
          let b = Stembron.buffer(golf) else { return }
    try? f.write(from: b)
  }
}
#endif
