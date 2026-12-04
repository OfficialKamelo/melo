// Beweging (23 nov 2026, Mobbin-bord "Beweging in Melo": "oke letsgo dit is top"). Drie snelheden, meer niet:
// snel (vinkje, schakelaar, knop), groei (kaart, blad, scherm) en rust (alleen de orb, 3 s ademen).
// Alles in de app haalt zijn kromme hier; toets-beweging.sh zoekt losse krommes. Met Minder beweging (Toegankelijkheid) is
// elke soort een zachte overvloeier van 0,2 s: niets schuift, niets groeit, de orb staat stil.
// Gedeeld tussen iPhone (Gedeeld/Beweging.swift) en Mac (Beweging.swift).
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

@MainActor enum Beweging {
  /// Minder beweging staat aan (Instellingen › Toegankelijkheid).
  static var rustig: Bool {
#if os(macOS)
    NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
#else
    UIAccessibility.isReduceMotionEnabled
#endif
  }
  /// Vinkje, schakelaar, knop, een regel tekst die wisselt.
  static var snel: Animation { snel(rustig) }
  /// Kaart, blad, bericht of zijbalk: komt op, groeit of krimpt.
  static var groei: Animation { groei(rustig) }

  nonisolated static func snel(_ rustig: Bool) -> Animation { rustig ? faden : .snappy(duration: snelTijd) }
  nonisolated static func groei(_ rustig: Bool) -> Animation { rustig ? faden : .spring(duration: groeiTijd, bounce: 0.15) }
  /// Wat overblijft bij Minder beweging.
  nonisolated static var faden: Animation { .easeInOut(duration: snelTijd) }
  nonisolated static let snelTijd: Double = 0.2
  nonisolated static let groeiTijd: Double = 0.35
  /// Rust: zo lang duurt één keer ademen van de orb (Gedeeld/MeloOrb.swift).
  nonisolated static let ademTijd: Double = 3

  // Geen beweging, wel tijd: deze drie schuiven en groeien niet.
  /// Een balk, teller of tekst die met de tijd meeloopt (laden, aftellen, een antwoord dat verschijnt).
  nonisolated static func loopt(_ tijd: Double) -> Animation { .linear(duration: tijd) }
  /// De achtergrond van de eerste start vloeit van blauw naar wit (23 nov: "een smooth overgang").
  static var achtergrond: Animation { rustig ? faden : .easeInOut(duration: 1.2) }

  /// Hoe iets in beeld komt: bij Minder beweging altijd alleen zacht in- en uitfaden.
  static func komt(_ t: AnyTransition) -> AnyTransition { rustig ? .opacity : t }
  // Eigen krommes van de strakke schermen (30 nov, toets-beweging): allemaal hierlangs, zodat Minder beweging overal geldt
  // (dan een korte fade in plaats van de beweging).
  static func uit(_ tijd: Double) -> Animation { rustig ? faden : .easeOut(duration: tijd) }
  static func inUit(_ tijd: Double) -> Animation { rustig ? faden : .easeInOut(duration: tijd) }
  static func veer(_ tijd: Double, _ veerkracht: Double = 0) -> Animation { rustig ? faden : .spring(duration: tijd, bounce: veerkracht) }
  static func snap(_ tijd: Double) -> Animation { rustig ? faden : .snappy(duration: tijd) }
  /// Iets dat rustig blijft ademen (de orb op het welkom): bij Minder beweging stil.
  static func adem(_ tijd: Double) -> Animation { rustig ? faden : .easeInOut(duration: tijd).repeatForever(autoreverses: true) }
  static func kromme(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ tijd: Double) -> Animation { rustig ? faden : .timingCurve(a, b, c, d, duration: tijd) }
  /// De kaart: van onder omhoog, uit zijn onderkant gegroeid.
  static var kaart: AnyTransition { komt(.scale(scale: 0.96, anchor: .bottom).combined(with: .offset(y: 16)).combined(with: .opacity)) }
  /// De bon: de kaart krimpt tot één regel.
  static var bon: AnyTransition { komt(.scale(scale: 0.94, anchor: .top).combined(with: .opacity)) }
  /// De donkere balk onderin.
  static var balk: AnyTransition { komt(.move(edge: .bottom).combined(with: .opacity)) }

  /// Een lichte klik bij een vinkje en bij Ja.
  static func klik() {
#if os(iOS)
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
#elseif os(macOS)
    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
#endif
  }
}
