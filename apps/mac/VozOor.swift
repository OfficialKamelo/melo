// Voz als oor van Melo op de Mac (9 nov 2026, "dicteer overal", Dicteren.swift). Dezelfde Parakeet TDT 0.6B v3 als op de
// iPhone (melo-ios App/VozOor.swift): Core ML op de Neural Engine, Nederlands 8 % fouten tegen 22 % bij Apple's
// DictationTranscriber (KAMELO/docs/testen/spraak-9nov/RAPPORT.md).
// - Het model (337 MB) komt één keer van Hugging Face, op de achtergrond en alleen op een netwerk zonder datalimiet. Er gaat
//   niets van jou mee: alleen de bestanden van het model komen binnen. Daarna werkt het zonder internet.
// - Tot het model er is, schrijft Apple uit (Opname.schrijfUit). Geen wachtscherm.
// - Verschil met de iPhone: dicteren neemt eerst op en schrijft bij loslaten in één keer uit (transcribe), geen live-sessie.
//   Op een Mac met Neural Engine duurt 10 s spraak zo ruim onder een seconde.
import AVFoundation
import DesertAnt
import Foundation
import Network
import Voz

@MainActor final class VozOor {
  static let gedeeld = VozOor()

  private var voz: Voz?
  private var bezig: Task<Void, Never>?

  private init() {
    // Alleen openbare API's van Apple, net als op de iPhone.
    DesertAnt.fasterNeuralEngineCompile = false
  }

  /// Voz kent de taal van Melo (Nederlands, Engels, Duits).
  static var kentTaal: Bool { Voz.supportedLanguages.contains(MeloTaal.nu.rawValue) }

  /// Staat het model klaar (geladen)? Dan schrijft Voz uit, anders Apple.
  var klaar: Bool { voz != nil }

  /// Schrijft 16 kHz mono uit met Voz, of nil (geen model, andere taal, of een fout): dan doet Apple het.
  func schrijfUit(_ stukken: [Float], sampleRate: Double) async -> String? {
    guard Self.kentTaal else { return nil }
    if voz == nil, bezig == nil, Voz.isDownloaded() { voz = try? await Voz() }
    guard let voz else { bereid(); return nil }
    // Voz wil zijn eigen sampleRate (16 kHz); Dicteren levert dat al.
    guard abs(voz.sampleRate - sampleRate) < 1 else { return nil }
    // De naam meegeven: anders schrijft Voz "Mello" (9 nov: "je zegt melo als 'mello'").
    let t = try? await voz.transcribe(samples: stukken, vocabulary: ["Melo"]).text
    return t?.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Ophalen (alleen zonder datalimiet) en laden, op de achtergrond. Mag vaker; doet dan niets.
  func bereid() {
    guard voz == nil, bezig == nil, Self.kentTaal else { return }
    bezig = Task {
      defer { bezig = nil }
      if !Voz.isDownloaded() {
        guard await Self.goedkoopNetwerk() else { return }
        guard (try? await Voz.download()) != nil else { return }
      }
      voz = try? await Voz()
    }
  }

  /// Bij weinig geheugen of als dicteren uit gaat: het model loslaten (opnieuw laden kost ~0,2 s).
  func laatLos() { voz = nil }

  /// Geen datalimiet en geen Weinig-datamodus: dan mag een download van 337 MB.
  private static func goedkoopNetwerk() async -> Bool {
    await withCheckedContinuation { c in
      let m = NWPathMonitor()
      let een = Eenmalig()
      m.pathUpdateHandler = { p in
        guard !een.gedaan else { return }
        een.gedaan = true
        m.cancel()
        c.resume(returning: p.status == .satisfied && !p.isExpensive && !p.isConstrained)
      }
      m.start(queue: DispatchQueue(label: "melo.voz.netwerk"))
    }
  }
}

/// Alleen gebruikt op de seriële rij van NWPathMonitor hierboven.
private final class Eenmalig: @unchecked Sendable { var gedaan = false }
