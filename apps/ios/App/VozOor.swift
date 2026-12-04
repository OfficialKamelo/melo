// Voz als oor van Melo (9 nov 2026: "Ja, bouw het"). Spraak naar tekst met Parakeet TDT 0.6B v3 van NVIDIA, door
// Desert Ant omgezet naar Core ML (desert-ant-core 4.3.0), op de Neural Engine. Gemeten op Nederlands
// (KAMELO/docs/testen/spraak-9nov/RAPPORT.md): 8 % fouten bij echte sprekers, Apple's DictationTranscriber 22 %; bij Melo-
// opdrachten maakte Apple van "verdeel 84,60 euro over 6 personen" een tijd.
// - Ophalen pas na een tik op "Haal op" in Instellingen, met de grootte erbij (App Review 4.2.3(ii), 10 nov; was vanzelf).
// - Het model (337 MB) komt één keer van Hugging Face, op de achtergrond en alleen op wifi zonder Weinig-datamodus. Er gaat
//   niets van jou mee: alleen de bestanden van het model komen binnen. Daarna werkt het zonder internet.
// - Tot het model er is, luistert Apple zoals voorheen (Gedeeld/Spraak.swift). Geen wachtscherm, geen melding.
// - Laden kost de eerste keer 10 tot 30 s (Core ML bereidt het voor), daarna ~0,2 s. Bij weinig geheugen laat Melo het los.
import AVFoundation
import DesertAnt
import Foundation
import Network
import UIKit
import Voz

@MainActor final class VozOor {
  static let gedeeld = VozOor()

  private var voz: Voz?
  /// "Melo" spreek je uit als "Mello": Voz krijgt de naam mee, dan schrijft hij hem goed (Gedeeld/Opschonen.swift vangt de rest).
  static let instelling: Voz.LiveConfiguration = { var c = Voz.LiveConfiguration(); c.vocabulary = ["Melo"]; return c }()
  private var bezig: Task<Void, Never>?
  private var geheugen: NSObjectProtocol?

  private init() {
    // Alleen openbare API's van Apple (App Review 2.5.1): de snellere voorbereiding gebruikt een private Core ML-API. Zonder
    // duurt het eerste laden langer (Desert Ant: 9,5 s tegen 33 s op een iPhone 18 Pro); daarna is het gelijk.
    DesertAnt.fasterNeuralEngineCompile = false
    geheugen = NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { _ in
      Task { @MainActor in VozOor.gedeeld.voz = nil }
    }
  }

  /// De gebruiker tikte op "Haal op" (Instellingen). Zonder dat haalt Melo het model niet op.
  nonisolated static var mag: Bool {
    get { UserDefaults.standard.bool(forKey: "vozOphalen") }
    set { UserDefaults.standard.set(newValue, forKey: "vozOphalen") }
  }
  nonisolated static let grootte = "337 MB"
  /// Staat het model al op het toestel.
  static var opgehaald: Bool { Voz.isDownloaded() }
  /// Bezig met ophalen of laden.
  var bezigMet: Bool { bezig != nil }

  /// "Haal op" in Instellingen: vanaf nu mag het, en meteen beginnen (de tik is de toestemming, dus ook buiten wifi).
  func haalOp() {
    Self.mag = true
    bereid(ookMobiel: true)
  }

  /// Voz kent de taal van Melo (Nederlands, Engels, Duits staan er alle drie in).
  static var kentTaal: Bool { Voz.supportedLanguages.contains(MeloTaal.nu.rawValue) }

  /// Een live-sessie met Voz, of nil: dan luistert Apple. Staat het model al op de iPhone maar is het nog niet geladen, dan nu
  /// laden (~0,2 s na de eerste keer). Staat het er nog niet, dan op de achtergrond ophalen; deze keer luistert Apple.
  func live() async -> LiveTranscriber? {
    guard Self.kentTaal else { return nil }
    if let voz { return voz.liveTranscriber(configuration: Self.instelling) }
    if bezig == nil, Voz.isDownloaded() {
      voz = try? await Voz()
      return voz?.liveTranscriber(configuration: Self.instelling)
    }
    bereid()
    return nil
  }

  /// Ophalen (alleen op wifi) en laden, op de achtergrond. Mag vaker; doet dan niets.
  func bereid(ookMobiel: Bool = false) {
    guard voz == nil, bezig == nil, Self.kentTaal else { return }
    // Nog niet op het toestel en geen tik op "Haal op": niets ophalen; Apple luistert.
    if !Voz.isDownloaded(), !Self.mag { return }
    bezig = Task {
      defer { bezig = nil }
      if !Voz.isDownloaded() {
        if !ookMobiel { guard await Self.goedkoopNetwerk() else { return } }
        guard (try? await Voz.download()) != nil else { return }
      }
      voz = try? await Voz()
    }
  }

  /// Wifi of kabel, en geen Weinig-datamodus: dan mag een download van 337 MB.
  private static func goedkoopNetwerk() async -> Bool {
    await withCheckedContinuation { c in
      let m = NWPathMonitor()
      // De handler kan vaker komen (op dezelfde seriële rij); alleen de eerste telt.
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

#if DEBUG
/// Proef: `-vozProef <pad naar wav>` stuurt een bestand in stukjes van 0,25 s door dezelfde live-route als de microfoon
/// (Spraak.beginVoz) en schrijft de tussenstanden en de eindtekst naar de console en Proef.schrijf. Eerst ophalen en laden.
enum VozProef {
  @MainActor static func start() async {
    guard let pad = Proef.waarde("-vozProef") else { return }
    Proef.schrijf("[Voz] ophalen en laden…")
    let t0 = Date()
    VozOor.gedeeld.bereid()
    var live: LiveTranscriber?
    for _ in 0..<600 { if let l = await VozOor.gedeeld.live() { live = l; break }; try? await Task.sleep(for: .seconds(1)) }
    guard let live else { Proef.schrijf("[Voz] niet geladen"); return }
    Proef.schrijf("[Voz] klaar na \(Int(Date().timeIntervalSince(t0))) s")
    guard let f = try? AVAudioFile(forReading: URL(fileURLWithPath: pad)),
          let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)),
          (try? f.read(into: b)) != nil, let k = b.floatChannelData else { Proef.schrijf("[Voz] bestand niet te lezen"); return }
    let alles = Array(UnsafeBufferPointer(start: k[0], count: Int(b.frameLength))), rate = f.processingFormat.sampleRate
    let lezer = Task { var laatste = ""; for await u in live.updates { laatste = u.text; Proef.schrijf("[Voz] … \(u.text)") }; return laatste }
    let stuk = Int(rate / 4)
    for i in stride(from: 0, to: alles.count, by: stuk) {
      await live.append(Array(alles[i..<min(i + stuk, alles.count)]), sampleRate: rate)
      try? await Task.sleep(for: .milliseconds(250))
    }
    await live.finish()
    Proef.schrijf("[Voz] eind: \(await lezer.value)")
  }
}
#endif
