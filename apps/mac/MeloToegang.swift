// MeloToegang.swift — de toestemmingen van Melo voor Mac op één plek (onboarding, port van melo-ios `onboarding` 17 nov 2026).
// - `vraag()` toont meteen de vraag van macOS (alleen als macOS nog nooit vroeg).
// - `vraagAlles()` vraagt ze achter elkaar voor het paneel "Geef Melo toegang".
// - ToegangUitRegel: "Agenda staat uit" met Zet aan, dat het juiste paneel van Systeeminstellingen opent.
// Anders dan op de iPhone: geen camera (de Mac-app gebruikt hem niet). De klussen zelf vragen nog steeds zelf om toegang
// (Plannen.zetErin, Koppelingen); macOS toont dan dezelfde vraag, dus een aparte poort ervoor is hier niet nodig.

import AVFoundation
import Contacts
import CoreLocation
import EventKit
import Photos
import SwiftUI
import UserNotifications

enum Toegang: String, CaseIterable, Identifiable, Sendable {
  case agenda, taken, meldingen, contacten, fotos, locatie, microfoon
  var id: String { rawValue }

  var naam: String {
    switch self {
    case .agenda: L("Agenda", "Calendar")
    case .taken: L("Taken", "Reminders")
    case .meldingen: L("Meldingen", "Notifications")
    case .contacten: L("Contacten", "Contacts")
    case .fotos: L("Foto's", "Photos")
    case .locatie: L("Locatie", "Location")
    case .microfoon: L("Microfoon", "Microphone")
    }
  }

  var symbool: String {
    switch self {
    case .agenda: "calendar"
    case .taken: "list.bullet"
    case .meldingen: "bell"
    case .contacten: "person"
    case .fotos: "photo"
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
    case .locatie: Color(red: 0.01, green: 0.41, blue: 0.63)
    case .microfoon: Color(red: 0.80, green: 0.15, blue: 0.35)
    }
  }

  /// Het paneel in Systeeminstellingen › Privacy en beveiliging (of Meldingen).
  var instellingenURL: URL? {
    let pagina: String
    switch self {
    case .meldingen: return URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
    case .agenda: pagina = "Privacy_Calendars"
    case .taken: pagina = "Privacy_Reminders"
    case .contacten: pagina = "Privacy_Contacts"
    case .fotos: pagina = "Privacy_Photos"
    case .locatie: pagina = "Privacy_LocationServices"
    case .microfoon: pagina = "Privacy_Microphone"
    }
    return URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pagina)")
  }
}

enum ToegangStand: Sendable { case nooitGevraagd, aan, uit }

@MainActor
final class MeloToegang: NSObject, ObservableObject {
  static let gedeeld = MeloToegang()

  @Published private(set) var stand: [Toegang: ToegangStand] = [:]
  /// De toestemming die macOS nu vraagt (voor de rand om de tegel).
  @Published private(set) var bezig: Toegang?

  private let locatieBeheer = CLLocationManager()
  private var locatieWacht: CheckedContinuation<Void, Never>?

  override init() {
    super.init()
    locatieBeheer.delegate = self
    Task { await ververs() }
  }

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
#if VOORBEELD
      return .nooitGevraagd   // voorbeeld.sh draait zonder bundel; daar kan UNUserNotificationCenter niet
#endif
      switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
      case .notDetermined: return .nooitGevraagd
      case .authorized, .provisional: return .aan
      default: return .uit
      }
    case .contacten:
      let s = CNContactStore.authorizationStatus(for: .contacts)
      if s == .notDetermined { return .nooitGevraagd }
      return s == .authorized ? .aan : .uit
    case .fotos:
      switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
      case .notDetermined: return .nooitGevraagd
      case .authorized, .limited: return .aan
      default: return .uit
      }
    case .microfoon:
      switch AVCaptureDevice.authorizationStatus(for: .audio) {
      case .notDetermined: return .nooitGevraagd
      case .authorized: return .aan
      default: return .uit
      }
    case .locatie:
      // Ruwe waarden: 0 nog niet, 1 beperkt, 2 geweigerd, 3 altijd, 4 tijdens gebruik (de namen verschillen per macOS-versie).
      let r = locatieBeheer.authorizationStatus.rawValue
      return r == 0 ? .nooitGevraagd : (r >= 3 ? .aan : .uit)
    }
  }

  /// Toont de vraag van macOS als die nog nooit kwam. Geeft de stand daarna.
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
    case .microfoon: _ = await AVCaptureDevice.requestAccess(for: .audio)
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

  func nodig(_ t: Toegang) async -> ToegangStand { await vraag(t) }

  /// "Geef Melo toegang": alles wat nog nooit gevraagd is, achter elkaar.
  func vraagAlles() async {
    for t in Toegang.allCases {
      guard await leesStand(t) == .nooitGevraagd else { continue }
      await vraag(t)
      try? await Task.sleep(for: .milliseconds(250))   // laat de vorige vraag eerst weggaan
    }
    await ververs()
  }

  var allesGevraagd: Bool { stand.count == Toegang.allCases.count && stand.values.allSatisfy { $0 != .nooitGevraagd } }

  static func openInstellingen(_ t: Toegang) {
    if let u = t.instellingenURL { NSWorkspace.shared.open(u) }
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

/// Eén regel in een antwoord als macOS de vraag niet meer toont: "Agenda staat uit" + Zet aan (opent Systeeminstellingen).
struct ToegangUitRegel: View {
  let toegang: Toegang
  var body: some View {
    HStack(spacing: Ruimte.bij) {
      Image(systemName: toegang.symbool).foregroundStyle(toegang.kleur)
      Text(L("\(toegang.naam) staat uit", "\(toegang.naam) is off")).font(.system(size: 13))
      Spacer(minLength: Ruimte.groep)
      Button(L("Zet aan", "Turn on")) { MeloToegang.openInstellingen(toegang) }
        .font(.system(size: 13, weight: .semibold))
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
    }
    .padding(Ruimte.groep)
    .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
  }
}
