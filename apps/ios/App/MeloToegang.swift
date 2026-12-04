// MeloToegang.swift — alle iOS-toestemmingen op één plek (onboarding 15 nov 2026).
// - `vraag()` toont meteen de melding van Apple (alleen als iOS nog nooit vroeg).
// - `nodig()` gebruikt het gesprek: nooit gevraagd -> Apple-melding; eerder geweigerd -> .uit,
//   dan zet Melo één regel "Agenda staat uit" met een knop naar Instellingen in het antwoord.
// - `vraagAlles()` vraagt ze achter elkaar voor het scherm "Geef Melo toegang".
// Geen eigen scherm vóór een iOS-vraag met Later-knop (Apple 5.1.1).

import AVFoundation
import Contacts
import CoreLocation
import EventKit
import Photos
import SwiftUI
import UserNotifications

enum Toegang: String, CaseIterable, Identifiable, Sendable {
  case agenda, taken, meldingen, contacten, fotos, camera, locatie, microfoon
  var id: String { rawValue }

  var naam: String {
    switch self {
    case .agenda: L("Agenda", "Calendar", "Kalender")
    case .taken: L("Taken", "Reminders", "Erinnerungen")
    case .meldingen: L("Meldingen", "Notifications", "Mitteilungen")
    case .contacten: L("Contacten", "Contacts", "Kontakte")
    case .fotos: L("Foto's", "Photos", "Fotos")
    case .camera: L("Camera", "Camera", "Kamera")
    case .locatie: L("Locatie", "Location", "Standort")
    case .microfoon: L("Microfoon", "Microphone", "Mikrofon")
    }
  }

  var symbool: String {
    switch self {
    case .agenda: "calendar"
    case .taken: "list.bullet"
    case .meldingen: "bell"
    case .contacten: "person"
    case .fotos: "photo"
    case .camera: "camera"
    case .locatie: "location"
    case .microfoon: "mic"
    }
  }

  var kleur: Color {
    switch self {
    case .agenda: Color(red: 0.04, green: 0.37, blue: 0.84)
    case .taken: Color(red: 0.91, green: 0.35, blue: 0.05)
    case .meldingen: Color(red: 0.06, green: 0.64, blue: 0.50)
    case .contacten: Color(red: 0.43, green: 0.25, blue: 0.82)
    case .fotos: Color(red: 0.85, green: 0.45, blue: 0.10)
    case .camera: Color(red: 0.25, green: 0.27, blue: 0.30)
    case .locatie: Color(red: 0.01, green: 0.41, blue: 0.63)
    case .microfoon: Color(red: 0.80, green: 0.15, blue: 0.35)
    }
  }
}

extension Toegang {
  /// De poort van Gedeeld/Voorvraag.swift. Gezondheid heeft zijn eigen blad van Apple (HealthKit), dus nil.
  init?(_ s: Voorvraag.Soort) {
    switch s {
    case .agenda: self = .agenda
    case .herinneringen: self = .taken
    case .contacten: self = .contacten
    case .locatie: self = .locatie
    case .meldingen: self = .meldingen
#if MELO_GEZONDHEID
    case .gezondheid: return nil
#endif
    }
  }
}

enum ToegangStand: Sendable { case nooitGevraagd, aan, uit }

@MainActor
final class MeloToegang: NSObject, ObservableObject {
  static let gedeeld = MeloToegang()

  @Published private(set) var stand: [Toegang: ToegangStand] = [:]
  /// De toestemming die iOS nu vraagt (voor de rand om de tegel).
  @Published private(set) var bezig: Toegang?

  private let locatieBeheer = CLLocationManager()
  private var locatieWacht: CheckedContinuation<Void, Never>?

  override init() {
    super.init()
    locatieBeheer.delegate = self
    Task { await ververs() }
  }

  // MARK: Stand lezen

  func ververs() async {
    var nieuw: [Toegang: ToegangStand] = [:]
    for t in Toegang.allCases { nieuw[t] = await leesStand(t) }
    stand = nieuw
  }

  func leesStand(_ t: Toegang) async -> ToegangStand {
    switch t {
    case .agenda:
      switch EKEventStore.authorizationStatus(for: .event) {
      case .notDetermined: return .nooitGevraagd
      case .fullAccess, .writeOnly: return .aan
      default: return .uit
      }
    case .taken:
      switch EKEventStore.authorizationStatus(for: .reminder) {
      case .notDetermined: return .nooitGevraagd
      case .fullAccess: return .aan
      default: return .uit
      }
    case .meldingen:
      let s = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
      switch s {
      case .notDetermined: return .nooitGevraagd
      case .authorized, .provisional, .ephemeral: return .aan
      default: return .uit
      }
    case .contacten:
      switch CNContactStore.authorizationStatus(for: .contacts) {
      case .notDetermined: return .nooitGevraagd
      case .authorized, .limited: return .aan
      default: return .uit
      }
    case .fotos:
      switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
      case .notDetermined: return .nooitGevraagd
      case .authorized, .limited: return .aan
      default: return .uit
      }
    case .camera:
      return Self.av(AVCaptureDevice.authorizationStatus(for: .video))
    case .microfoon:
      switch AVAudioApplication.shared.recordPermission {
      case .undetermined: return .nooitGevraagd
      case .granted: return .aan
      default: return .uit
      }
    case .locatie:
      switch locatieBeheer.authorizationStatus {
      case .notDetermined: return .nooitGevraagd
      case .authorizedWhenInUse, .authorizedAlways: return .aan
      default: return .uit
      }
    }
  }

  private static func av(_ s: AVAuthorizationStatus) -> ToegangStand {
    switch s {
    case .notDetermined: .nooitGevraagd
    case .authorized: .aan
    default: .uit
    }
  }

  // MARK: Vragen

  /// Toont de melding van Apple als iOS nog nooit vroeg. Geeft de stand daarna.
  @discardableResult
  func vraag(_ t: Toegang) async -> ToegangStand {
    let nu = await leesStand(t)
    guard nu == .nooitGevraagd else { stand[t] = nu; return nu }
    bezig = t
    defer { bezig = nil }
    switch t {
    case .agenda: _ = try? await EKEventStore().requestFullAccessToEvents()
    case .taken: _ = try? await EKEventStore().requestFullAccessToReminders()
    case .meldingen: _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    case .contacten: _ = try? await CNContactStore().requestAccess(for: .contacts)
    case .fotos: _ = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    case .camera: _ = await AVCaptureDevice.requestAccess(for: .video)
    case .microfoon: _ = await AVAudioApplication.requestRecordPermission()
    case .locatie:
      await withCheckedContinuation { c in
        locatieWacht = c
        locatieBeheer.requestWhenInUseAuthorization()
      }
    }
    let na = await leesStand(t)
    stand[t] = na
    return na
  }

  /// Voor het gesprek: zorgt dat Melo toegang heeft, of meldt dat het uit staat.
  func nodig(_ t: Toegang) async -> ToegangStand { await vraag(t) }

  /// "Geef Melo toegang": alles wat nog nooit gevraagd is, achter elkaar.
  func vraagAlles() async {
    for t in Toegang.allCases {
      guard await leesStand(t) == .nooitGevraagd else { continue }
      await vraag(t)
      try? await Task.sleep(for: .milliseconds(250)) // laat de vorige melding eerst wegglijden
    }
    await ververs()
  }

  var allesGevraagd: Bool { stand.values.allSatisfy { $0 != .nooitGevraagd } && stand.count == Toegang.allCases.count }

  // MARK: Het gesprek

  /// Wat bij de laatste klus uit stond: de chat zet dan ToegangUitRegel onder het antwoord en zet dit terug op nil.
  @Published var laatsteUit: Toegang?

  /// Bij de start van de app (App.swift), in plaats van ToegangVraag.zetAan (het blad vóór de vraag van iOS, 9 nov):
  /// elke klus die Voorvraag.mag aanroept (Plannen, Vorm, Bestaand, Taken, Koppelingen, Meldingen…) krijgt nu meteen de
  /// vraag van iOS, en een klus waarvoor het al uit staat meldt dat in het gesprek.
  static func zetAan() {
    Voorvraag.toon = { soort in
      guard let t = Toegang(soort) else { return true }
      if await gedeeld.nodig(t) == .uit { gedeeld.laatsteUit = t }
      return true
    }
    Voorvraag.besloten = { soort in
      guard let t = Toegang(soort), await gedeeld.leesStand(t) == .uit else { return }
      gedeeld.laatsteUit = t
    }
#if MELO_GEZONDHEID
    Voorvraag.gezondheidNogNiet = { await Gezondheid.moetVragen() }
#endif
  }

  static func openInstellingen() {
    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
  }
}

extension MeloToegang: CLLocationManagerDelegate {
  nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    let s = manager.authorizationStatus
    Task { @MainActor in
      guard s != .notDetermined, let c = locatieWacht else { return }
      locatieWacht = nil
      c.resume()
    }
  }
}

/// Eén regel in een antwoord als iOS de melding niet meer mag tonen: "Agenda staat uit" + Zet aan.
struct ToegangUitRegel: View {
  let toegang: Toegang
  var body: some View {
    HStack(spacing: Ruimte.bij) {
      Image(systemName: toegang.symbool).foregroundStyle(toegang.kleur)
      Text(L("\(toegang.naam) staat uit", "\(toegang.naam) is off", "\(toegang.naam) ist aus")).font(.subheadline)
      Spacer(minLength: Ruimte.groep)
      Button(L("Zet aan", "Turn on", "Einschalten")) { MeloToegang.openInstellingen() }
        .font(.subheadline.weight(.semibold))
    }
    .padding(Ruimte.groep)
    .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16))
  }
}

/// In de chat: staat de toegang voor een klus uit, dan komt ToegangUitRegel onder het antwoord waar Melo nu aan werkt.
struct ToegangUitHaak: ViewModifier {
  let zet: (Toegang) -> Void
  @ObservedObject private var toegang = MeloToegang.gedeeld
  func body(content: Content) -> some View {
    content.onChange(of: toegang.laatsteUit) { _, t in
      guard let t else { return }
      zet(t)
      toegang.laatsteUit = nil
    }
  }
}
