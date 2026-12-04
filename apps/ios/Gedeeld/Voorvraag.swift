// Toegang op het moment zelf (9 nov 2026, ontwerprapport punt 1): niet meer alles bij de eerste start, maar pas als een klus
// erom vraagt. Vóór de vraag van iOS laat Melo eerst een eigen blad zien ("Je agenda" en waar Melo hem voor gebruikt) met één
// knop, Doorgaan, en daarna altijd de vraag van iOS (App Review 5.1.1). Alleen als iOS het nog nooit vroeg.
// Hier alleen de poort, zonder scherm: de app zet `toon` (App/Toegang.swift). Zonder `toon` (toetsen, extensies) gaat het
// meteen door naar iOS, zoals vroeger.
import Foundation
import EventKit
import Contacts
import CoreLocation
import UserNotifications

enum Voorvraag {
  enum Soort: String, Identifiable, Sendable {
    case agenda, herinneringen, contacten, locatie, meldingen
#if MELO_GEZONDHEID
    case gezondheid   // 12 nov: de Gezondheid-kaart op het startscherm en de tool gezondheid (App/Gezondheid.swift)
#endif
    var id: String { rawValue }
  }

#if MELO_GEZONDHEID
  /// Moet HealthKit zijn blad nog tonen? Gezet door de app (ToegangVraag.zetAan).
  nonisolated(unsafe) static var gezondheidNogNiet: (@Sendable () async -> Bool)?
#endif

  /// Laat het blad zien en wacht op Doorgaan (true). Gezet door de app.
  @MainActor static var toon: (@MainActor (Soort) async -> Bool)?

  /// iOS besliste al (aan of uit). De iPhone-app kijkt dan of het uit staat, voor de regel "Agenda staat uit" in het antwoord
  /// (App/MeloToegang.swift, 15 nov). Zonder haak (Mac, Watch, toetsen) gebeurt er niets.
  @MainActor static var besloten: (@MainActor (Soort) async -> Void)?

  /// True: ga door naar de vraag van iOS (of iOS besliste al).
  static func mag(_ s: Soort) async -> Bool {
    guard await nogNietGevraagd(s) else { await besloten?(s); return true }
    return await vraag(s)
  }

  @MainActor private static func vraag(_ s: Soort) async -> Bool {
    guard let toon else { return true }
    return await toon(s)
  }

  static func nogNietGevraagd(_ s: Soort) async -> Bool {
    switch s {
    case .agenda: return EKEventStore.authorizationStatus(for: .event) == .notDetermined
    case .herinneringen: return EKEventStore.authorizationStatus(for: .reminder) == .notDetermined
    case .contacten: return CNContactStore.authorizationStatus(for: .contacts) == .notDetermined
    case .locatie: return await MainActor.run { CLLocationManager().authorizationStatus == .notDetermined }
    case .meldingen: return await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .notDetermined
#if MELO_GEZONDHEID
    // HealthKit zegt zelf of zijn blad nog moet komen (Gezondheid.moetVragen, gezet in App/Toegang.swift). Via een haak: dit
    // bestand zit ook in de Watch-app, en iphone.sh zet de vlag voor alle targets.
    case .gezondheid: return await gezondheidNogNiet?() ?? true
#endif
    }
  }
}
