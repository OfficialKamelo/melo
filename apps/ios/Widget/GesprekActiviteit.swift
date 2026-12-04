// De Live Activity van het spraakgesprek (af-schermuit, 8 nov 2026, docs/melo-ios/SPRAAK-SCHERM-UIT.md). Met het scherm uit
// praat je door met Melo. Op het toegangsscherm en in de Dynamic Island zie je dan dat Melo luistert, met een stopknop.
// Dit bestand zit in de app én in de widget (project.yml): de widget tekent de knop, de app voert de intent uit.
//
// Wat er op het toegangsscherm staat: alleen wat Melo doet (luistert, denkt na, spreekt). Nooit wat je zei of wat Melo
// antwoordt: het toegangsscherm kan iedereen zien.
import ActivityKit
import AppIntents
import Foundation

struct GesprekAttributen: ActivityAttributes {
  enum Stand: String, Codable, Hashable, Sendable { case luistert, denkt, spreekt, wachtOpKaart }
  struct ContentState: Codable, Hashable, Sendable { var stand: Stand }
}

/// De stopknop in de Live Activity. Een LiveActivityIntent draait in het proces van de app zonder die te openen, dus het
/// gesprek stopt ook met het scherm op slot.
struct StopGesprekIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "End the conversation with Melo"
  static let description = IntentDescription("Stops Melo's voice conversation and turns off the microphone, without opening the app.")
  // Alleen voor de knop in de Live Activity, niet als losse opdracht in Opdrachten of Spotlight.
  static let isDiscoverable = false

  init() {}

  func perform() async throws -> some IntentResult {
    await MainActor.run { GesprekStopper.stop?() }
    // Ook als de app intussen opnieuw gestart is (geen gesprek meer): de Live Activity hoort dan weg.
    await GesprekStopper.eindigAlles()
    return .result()
  }
}

enum GesprekStopper {
  /// De app zet dit bij het opstarten (App.swift): stop het gesprek. In de widget blijft het nil.
  @MainActor static var stop: (() -> Void)?

  /// Alle Live Activities van het gesprek meteen weg.
  static func eindigAlles() async {
    for a in Activity<GesprekAttributen>.activities {
      await a.end(nil, dismissalPolicy: .immediate)
    }
  }
}
