// Melo-taken voor Siri, Spotlight en Opdrachten op de Mac (App Intents), zoals App/TakenIntents.swift van de iPhone.
// Ze werken ook als Melo niet open is: macOS start Melo, de AI van Apple antwoordt op deze Mac, niets gaat naar een server.
// - Wat staat er vandaag: gratis, net als plannen in de chat (aanname 22 okt, TAKEN.md open besluit).
// - Doe mijn taken, Doe taak en Nieuwe taak: ook gratis (22 okt laat: "voeg taken wel gwn toe aan normale melo"). "Doe mijn taken" zet je in een automatisering ("elke dag om 7:30"):
//   dan draait een taak precies op tijd, ook als Melo op dat moment niet liep.
// De zinnen voor Siri en Spotlight staan in MeloOpdrachten (VraagIntent.swift): een app heeft één AppShortcutsProvider.
// Nederlands is de sleutel, Engels de vertaling: Taal/<taal>.lproj/Localizable.strings en AppShortcuts.strings.
import AppIntents
import Foundation
import FoundationModels

/// Met Melo Cloud of je eigen AI (2 dec) via de gekozen route, ook zonder Apple Intelligence; de kluis eerst klaar
/// (MeloIngang.bereid), zoals in de app.
@MainActor private func zonderAI() async -> String? {
  if AltijdKluis.aan { await MeloIngang.bereid(); return nil }
  if case .available = SystemLanguageModel.default.availability { return nil }
  return L("Melo heeft Apple Intelligence nodig, en die is hier niet klaar.", "Melo needs Apple Intelligence, and it isn’t ready here.", "Melo braucht Apple Intelligence, und die ist hier nicht bereit.")
}

struct VandaagIntent: AppIntent {
  static let title: LocalizedStringResource = "Wat staat er vandaag"
  static let description = IntentDescription("Melo leest je agenda op deze Mac en vat je dag samen.")
  static let openAppWhenRun = false

  func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
    let a: String
    if let n = await zonderAI() { a = n }
    else if let dagen = try? await Taken.lees(vanaf: 0, dagen: 1) { a = BuitenDeApp.kort(await Taken.vat(dagen, soort: .overzicht).tekst) }
    else { a = L("Melo mag je agenda niet lezen. Zet het aan in Systeeminstellingen › Privacy en beveiliging › Agenda’s.", "Melo isn’t allowed to read your calendar. Turn it on in System Settings › Privacy & Security › Calendars.", "Melo darf deinen Kalender nicht lesen. Schalte es in Systemeinstellungen › Datenschutz & Sicherheit › Kalender ein.") }
    return .result(value: a, dialog: "\(a)")
  }
}

struct DoeTakenIntent: AppIntent {
  static let title: LocalizedStringResource = "Doe mijn Melo-taken"
  static let description = IntentDescription("Melo doet de taken die nu klaarstaan, op deze Mac. Zet dit in een automatisering om een taak precies op tijd te doen.")
  static let openAppWhenRun = false

  func perform() async throws -> some IntentResult & ProvidesDialog {
    if let n = await zonderAI() { return .result(dialog: "\(n)") }
    let n = await TakenLijst.gedeeld.doeWatKlaarStaat(bron: .opdracht)
    let a = n == 0 ? L("Er staat nu geen taak klaar.", "No task is due right now.", "Gerade ist keine Aufgabe fällig.")
                   : L("Melo deed \(n) \(n == 1 ? "taak" : "taken"). Je krijgt een melding met de uitkomst.", "Melo ran \(n) \(n == 1 ? "task" : "tasks"). You’ll get a notification with the result.", "Melo hat \(n) \(n == 1 ? "Aufgabe" : "Aufgaben") erledigt. Du bekommst eine Mitteilung mit dem Ergebnis.")
    return .result(dialog: "\(a)")
  }
}

struct DoeTaakIntent: AppIntent {
  static let title: LocalizedStringResource = "Doe een Melo-taak"
  static let description = IntentDescription("Melo doet deze taak nu, op deze Mac.")
  static let openAppWhenRun = false

  @Parameter(title: "Taak")
  var taak: TaakEntity

  func perform() async throws -> some IntentResult & ProvidesDialog {
    if let n = await zonderAI() { return .result(dialog: "\(n)") }
    let id = taak.id
    let a = await MainActor.run { () -> Task<String, Never> in
      Task { @MainActor in
        let lijst = TakenLijst.gedeeld
        await lijst.doe(id, bron: .opdracht)
        guard let t = lijst.taak(id) else { return L("Die taak bestaat niet meer.", "That task no longer exists.", "Diese Aufgabe gibt es nicht mehr.") }
        return t.stand == .wachtOpJou ? L("Ik heb iets klaargezet. Kijk in de melding.", "I’ve set something up. Check the notification.", "Ich habe etwas vorbereitet. Schau in die Mitteilung.") : (t.uitkomst ?? "")
      }
    }.value
    return .result(dialog: "\(a)")
  }
}

struct NieuweTaakIntent: AppIntent {
  static let title: LocalizedStringResource = "Nieuwe Melo-taak"
  static let description = IntentDescription("Geef Melo een taak, zoals elke ochtend om 7:30: wat staat er vandaag?")
  static let openAppWhenRun = false

  @Parameter(title: "Taak")
  var doel: String

  func perform() async throws -> some IntentResult & ProvidesDialog {
    if let n = await zonderAI() { return .result(dialog: "\(n)") }
    let d = doel
    // Siri vraagt eerst om je ja (29 nov, Intentpoort): de tekst kan uit een automatisering komen.
    try await requestConfirmation(actionName: .continue, dialog: IntentDialog(stringLiteral: Intentpoort.vraag(L("een nieuwe taak: \(d)", "a new task: \(d)", "eine neue Aufgabe: \(d)"))))
    let a = await MainActor.run { () -> Task<String, Never> in
      Task { @MainActor in
        let t = await Taken.maak(d)
        await TakenLijst.gedeeld.voegToe(t)
        return L("Taak aangenomen: \(t.titel), \(Taken.wanneer(t).lowercased()).", "Task accepted: \(t.titel), \(Taken.wanneer(t).lowercased()).", "Aufgabe angenommen: \(t.titel), \(Taken.wanneer(t).lowercased()).")
      }
    }.value
    return .result(dialog: "\(a)")
  }
}

struct TaakEntity: AppEntity {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Melo-taak"
  static let defaultQuery = TaakQuery()
  var id: UUID
  var titel: String
  var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(titel)") }
}

struct TaakQuery: EntityQuery {
  func entities(for identifiers: [UUID]) async throws -> [TaakEntity] {
    await MainActor.run { TakenLijst.gedeeld.taken.filter { identifiers.contains($0.id) }.map { TaakEntity(id: $0.id, titel: $0.titel) } }
  }
  func suggestedEntities() async throws -> [TaakEntity] {
    await MainActor.run { TakenLijst.gedeeld.taken.map { TaakEntity(id: $0.id, titel: $0.titel) } }
  }
}
