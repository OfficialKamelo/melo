// De zin over de kluis die Melo bij het volgende antwoord zegt (28 nov 2026): een weigering of de terugval naar deze Mac
// (DenkplekModel.maak in Denkplek.swift). Los bestand zonder Tinfoil, zodat de swiftc-toetsen met Melo.swift (toets-lijst.txt)
// blijven bouwen. Thread-veilig: `meld` komt uit de takenmotor.
import Foundation

final class DenkplekMelder: @unchecked Sendable {
  static let gedeeld = DenkplekMelder()
  private let slot = NSLock()
  private var zin: String?
  private var gezegd: Set<String> { Set(UserDefaults.standard.stringArray(forKey: "denkplek.eenKeerGezegd") ?? []) }

  /// `eenKeer`: deze zin hooguit één keer ooit (zoals "Melo Kluis zit in Pro"), daarna stil.
  func meld(_ z: String, eenKeer: Bool = false) {
    if eenKeer {
      if gezegd.contains(z) { return }
      UserDefaults.standard.set(Array(gezegd.union([z])), forKey: "denkplek.eenKeerGezegd")
    }
    slot.withLock { zin = z }
  }

  /// De zin, één keer.
  func neem() -> String? { slot.withLock { defer { zin = nil }; return zin } }
}
