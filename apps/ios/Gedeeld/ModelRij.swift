// Eén antwoord tegelijk op het kleine of grote model (een vraag in de app naast WhatsApp, Praat met Melo of Vraag Melo).
// Twee tegelijk betekent twee keer werkgeheugen naast E4B (~4,2 GB), en dan sluit iOS de app. Ook voorzorg na het
// crashrapport van Melo voor Mac (27 okt, EXC_BAD_ACCESS in Metal tijdens Gemma; op de Mac niet na te spelen, melo-mac
// toets-tegelijk.swift). Kost geen tijd: de GPU doet de antwoorden toch na elkaar.
// 15 nov 2026 (review): hierheen uit App/KleinModel.swift, zuiver zodat toets-modelrij het nakijkt, en `alsVrij` voor werk
// op de achtergrond (Over jou samenvoegen, de geheugenrechter). Dat liep eerst buiten de rij om, naast een antwoord in het
// gesprek. Wachten op de rij mag het niet: zit de rij vol (of komt er een antwoord aan dat de rij al heeft), dan zou het
// achtergrondwerk kunnen blijven hangen. Dus: alleen als de rij vrij is, en nooit langer dan een paar seconden.
import Foundation

actor ModelRij {
  static let gedeeld = ModelRij()
  private var bezet = false
  private var wachtend: [CheckedContinuation<Void, Never>] = []
  func neem() async {
    guard bezet else { bezet = true; return }
    await withCheckedContinuation { wachtend.append($0) }
  }
  func geef() {
    if wachtend.isEmpty { bezet = false } else { wachtend.removeFirst().resume() }
  }
  /// De beurt nemen als niemand hem heeft (en niemand wacht); anders meteen false, zonder wachten.
  func probeer() -> Bool {
    guard !bezet else { return false }
    bezet = true; return true
  }

  /// Werk op de achtergrond: alleen als de rij nu vrij is (anders meteen nil, dan probeert de aanroeper het later) en
  /// hooguit `seconden` (dan nil, en het werk wordt gestopt). De beurt gaat pas terug als het werk echt klaar is, zodat een
  /// antwoord in het gesprek nooit naast een half afgebroken achtergrondbeurt op de GPU loopt.
  static func alsVrij<T: Sendable>(_ seconden: Double, rij: ModelRij = .gedeeld, _ werk: @escaping @Sendable () async -> T?) async -> T? {
    guard await rij.probeer() else { return nil }
    let taak = Task { () -> T? in
      let r = await werk()
      await rij.geef()
      return r
    }
    let een = EenmaalVerder<T?>()
    return await withCheckedContinuation { c in
      een.bij(c)
      Task { een.zet(await taak.value) }
      Task {
        try? await Task.sleep(for: .seconds(seconden))
        if een.zet(nil) { taak.cancel() }
      }
    }
  }
}

/// Een continuation die precies één keer verder gaat: wie eerst komt (het werk of de tijd), wint.
final class EenmaalVerder<T: Sendable>: @unchecked Sendable {
  private let slot = NSLock()
  private var c: CheckedContinuation<T, Never>?
  private var klaar = false
  func bij(_ c: CheckedContinuation<T, Never>) { slot.withLock { self.c = c } }
  @discardableResult func zet(_ w: T) -> Bool {
    let cc: CheckedContinuation<T, Never>? = slot.withLock {
      guard !klaar else { return nil }
      klaar = true; defer { c = nil }; return c
    }
    cc?.resume(returning: w)
    return cc != nil
  }
}
