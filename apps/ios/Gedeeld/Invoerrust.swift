// Het invoerveld wacht nooit (2 dec 2026: "lange tekst in Melo plakken maakt het laggy. Zorg ervoor dat dat gewoon
// smooth werkt."). Bij elke toets deed de invoerbalk de typkaart, de zorgcheck, wekker en NS over de hele tekst, op de
// hoofddraad. Gemeten (meet-plakken.sh, -O, simulator): per toets 43 ms bij 1.000 tekens, 0,4 s bij 10.000, 3,9 s bij 100.000.
// Nu: korte tekst meteen, zoals altijd (de kaart verschijnt terwijl je typt); lange tekst pas 250 ms na de laatste wijziging,
// één keer tegelijk, buiten de hoofddraad, en alleen voor de nieuwste tekst. De uitkomst is dezelfde, alleen iets later.
// Alleen Foundation, zodat de toetsen hem los bouwen (toets-plakken.sh). Hetzelfde bestand in melo-mac.
import Foundation

@MainActor final class Invoerrust {
  /// Vanaf zoveel bytes (UTF-8) is de tekst lang: dan gaat het zware werk ontdubbeld en buiten de hoofddraad. utf8.count is
  /// meteen bekend; count (hele tekens) loopt de hele tekst door.
  nonisolated static let langVanaf = 1_000
  nonisolated static func isLang(_ t: String) -> Bool { t.utf8.count >= langVanaf }
  /// Niets of alleen spaties en nieuwe regels. Zelfde als `trimmingCharacters(in: .whitespacesAndNewlines).isEmpty`, maar
  /// zonder een kopie van de tekst: het stopt bij het eerste andere teken.
  nonisolated static func leeg(_ t: String) -> Bool {
    // Eerst de bytes (spatie, tab, nieuwe regel zijn ASCII); pas bij iets anders de tekens zelf (een vaste spatie, U+2028).
    for b in t.utf8 {
      if b == 0x20 || (0x09...0x0D).contains(b) { continue }
      if b < 0x80 { return false }
      return t.unicodeScalars.allSatisfy { CharacterSet.whitespacesAndNewlines.contains($0) }
    }
    return true
  }

  private let wacht: Duration
  /// Hoe vaak het werk voor lange tekst echt draaide.
  private(set) var keer = 0
  private var versie = 0
  private var taak: Task<Void, Never>?

  init(wacht: Duration = .milliseconds(250)) { self.wacht = wacht }

  /// Het werk voor deze tekst. Kort: `werk` en `klaar` meteen. Lang: na `wacht` zonder nieuwe tekst, `werk` buiten de hoofddraad
  /// (na wat er nog liep, nooit twee tegelijk), daarna `klaar` op de hoofddraad, alleen als er intussen niets nieuws kwam.
  func plan<T: Sendable>(_ tekst: String, werk: @escaping @Sendable (String) -> T, klaar: @escaping @MainActor (T) -> Void) {
    versie += 1
    let v = versie
    let vorige = taak
    vorige?.cancel()
    guard Self.isLang(tekst) else { taak = nil; klaar(werk(tekst)); return }
    let wacht = wacht
    taak = Task { [weak self] in
      try? await Task.sleep(for: wacht)
      // Wat nog liep eerst laten eindigen: een regex is niet te onderbreken, en zo staan er nooit twee op de achtergrond.
      await vorige?.value
      guard !Task.isCancelled, let self, self.versie == v else { return }
      self.keer += 1
      let uit = await Task.detached(priority: .userInitiated) { werk(tekst) }.value
      guard self.versie == v else { return }
      klaar(uit)
    }
  }

  /// Wacht tot het geplande werk (en klaar) gedaan is.
  func rust() async {
    while let t = taak {
      await t.value
      if taak == t { taak = nil }
    }
  }

  /// Niets meer afmaken (het veld is leeg gemaakt of het gesprek is weg).
  func stop() { versie += 1; taak?.cancel() }
}
