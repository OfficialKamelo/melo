// Automatische updates voor Melo van kamelo.eu (23 okt 2026: "bouw eerst automatische updates in (Sparkle)").
// Alleen in de versie van kamelo.eu (project-direct.yml); de App Store werkt Melo daar zelf bij.
// Sparkle kijkt één keer per dag op kamelo.eu/mac/appcast.xml, haalt een nieuwe versie stil op en zet die erop zodra je
// Melo afsluit. Een update gaat alleen erin als hij met de sleutel van Kamelo is ondertekend (EdDSA, SUPublicEDKey) én met
// hetzelfde Developer ID als deze app. Er gaat niets over je Mac mee: geen systeemprofiel, alleen het verzoek om de lijst.
// Elke stap staat in het logboek van macOS (subsystem eu.kamelo.melo, categorie updates), zonder iets over de gebruiker:
// alleen versies, wachttijden en fouten. Zo is een update na te gaan zonder in de app te klikken (proef 23 okt).
#if canImport(Sparkle)
import Sparkle
import SwiftUI
import os

@MainActor final class Updates: NSObject, ObservableObject, SPUUpdaterDelegate {
  static let gedeeld = Updates()
  /// Een nieuwe versie staat klaar (27 okt: "hz zegt ie niet in de app dat er een update is"): de bel en de zijbalk
  /// laten het zien, met Opnieuw starten. Zonder klik gaat hij er nog steeds in bij afsluiten.
  @Published private(set) var klaar: String?
  private var nu: (() -> Void)?
  /// Opnieuw starten met de nieuwe versie.
  func installeer() { nu?() }
  private let logboek = Logger(subsystem: "eu.kamelo.melo", category: "updates")
  private lazy var regelaar = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)

  /// Bij het opstarten aanroepen (MeloDelegate), zodat de dagelijkse controle loopt.
  func start() {
#if DEBUG
    // Testversies (Debug, 28 nov: "zet de update-melding van Sparkle uit voor deze testversie"): geen controle en geen
    // melding, zodat een klik op Update de testversie niet vervangt door de versie van kamelo.eu. Met -updates toch aan.
    guard ProcessInfo.processInfo.arguments.contains("-updates") else { logboek.notice("testversie: updates uit"); return }
#endif
    do {
      try regelaar.updater.start()
      logboek.notice("gestart; automatisch kijken: \(self.regelaar.updater.automaticallyChecksForUpdates, privacy: .public), vorige keer: \(self.regelaar.updater.lastUpdateCheckDate?.description ?? "nooit", privacy: .public)")
    } catch {
      logboek.error("niet gestart: \(error.localizedDescription, privacy: .public)")
    }
  }
  /// Instellingen → Algemeen: dagelijks zelf kijken (standaard aan).
  var automatisch: Bool {
    get { regelaar.updater.automaticallyChecksForUpdates }
    set { regelaar.updater.automaticallyChecksForUpdates = newValue }
  }
  /// Testversies (3 dec: "zorg dat op mijn laptop automatisch de laatste versie komt en ook bij alle testflighters"):
  /// Sparkle-kanaal "beta" op kamelo.eu/mac/appcast.xml (naar-kamelo-eu.sh met KANAAL=beta). Wie het aanzet, krijgt elke
  /// testbouw vanzelf; zonder krijg je alleen de gewone versie (een item zonder kanaal). Standaard uit, behalve in de bouw voor
  /// Robin's eigen toestellen (MELO_ALTIJD_KLUIS).
  nonisolated static let betaSleutel = "melo.updates.beta"
  nonisolated static var beta: Bool {
    get {
      if UserDefaults.standard.object(forKey: betaSleutel) == nil {
#if MELO_ALTIJD_KLUIS
        return true
#else
        return false
#endif
      }
      return UserDefaults.standard.bool(forKey: betaSleutel)
    }
    set { UserDefaults.standard.set(newValue, forKey: betaSleutel) }
  }
  nonisolated func allowedChannels(for updater: SPUUpdater) -> Set<String> { Updates.beta ? ["beta"] : [] }

  /// Melo → Zoek naar updates…
  func zoek() {
    logboek.notice("zoek naar updates (menu)")
#if DEBUG
    guard ProcessInfo.processInfo.arguments.contains("-updates") else { return }   // testversie: zie start()
#endif
    regelaar.checkForUpdates(nil)
  }

  // MARK: SPUUpdaterDelegate: alleen meeschrijven wat er gebeurt.
  nonisolated func updater(_ updater: SPUUpdater, willScheduleUpdateCheckAfterDelay delay: TimeInterval) {
    Logger(subsystem: "eu.kamelo.melo", category: "updates").notice("volgende controle over \(Int(delay), privacy: .public) s")
  }
  nonisolated func updaterWillNotScheduleUpdateCheck(_ updater: SPUUpdater) {
    Logger(subsystem: "eu.kamelo.melo", category: "updates").notice("geen controle ingepland")
  }
  nonisolated func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
    Logger(subsystem: "eu.kamelo.melo", category: "updates").notice("update gevonden: \(item.displayVersionString, privacy: .public) (\(item.versionString, privacy: .public))")
  }
  nonisolated func updaterDidNotFindUpdate(_ updater: SPUUpdater) {
    Logger(subsystem: "eu.kamelo.melo", category: "updates").notice("geen nieuwere versie")
  }
  nonisolated func updater(_ updater: SPUUpdater, didDownloadUpdate item: SUAppcastItem) {
    Logger(subsystem: "eu.kamelo.melo", category: "updates").notice("gedownload: \(item.versionString, privacy: .public)")
  }
  nonisolated func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem, immediateInstallationBlock: @escaping () -> Void) -> Bool {
    Logger(subsystem: "eu.kamelo.melo", category: "updates").notice("klaar om te installeren bij afsluiten: \(item.versionString, privacy: .public)")
    let versie = "\(item.displayVersionString) (\(item.versionString))"
    Task { @MainActor in self.nu = immediateInstallationBlock; self.klaar = versie }
    return true   // wij laten het zien (bel en zijbalk); bij afsluiten gaat hij er alsnog in
  }
  nonisolated func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
    Logger(subsystem: "eu.kamelo.melo", category: "updates").error("gestopt: \(error.localizedDescription, privacy: .public)")
  }
}

/// In de zijbalk, boven je profiel: alleen als er een nieuwe versie klaarstaat. Eén klik start Melo opnieuw.
struct UpdateRij: View {
  @ObservedObject private var updates = Updates.gedeeld
  var body: some View {
    if updates.klaar != nil {
      Button { updates.installeer() } label: {
        HStack(spacing: 8) {
          Image(systemName: "arrow.down.circle.fill").font(.system(size: 14)).foregroundStyle(Color(hex: 0x1A8CFF))
          Text(L("Nieuwe versie klaar", "New version ready")).font(.system(size: 12.5))
          Spacer(minLength: 4)
          Text(L("Opnieuw starten", "Restart")).font(.system(size: 12, weight: .medium)).foregroundStyle(Color(hex: 0x1A8CFF))
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(Color(hex: 0x1A8CFF).opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain).padding(.horizontal, 4).padding(.top, 6)
      .transition(.opacity)
    }
  }
}
#endif
