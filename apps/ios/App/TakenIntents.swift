// Melo voor Siri, Spotlight en Opdrachten (App Intents; TAKEN.md stap 2). Ze werken met de app dicht: iOS start de app op
// de achtergrond en de AI van Apple antwoordt daar (proef 22 okt, werkmappen/melo-taken-proef: 24 modelstappen in 80 s).
// - Vraag Melo en Wat staat er vandaag: gratis, in App/Intenties.swift (launch 1.1: één versie van elk, met het vangnet
//   eerst en de agendazin van de eerste keer). Daar staat ook de enige AppShortcutsProvider, met deze intents erin.
// - Doe mijn taken, Doe taak en Nieuwe taak: Melo Pro. "Doe mijn taken" is wat je in een automatisering zet ("elke dag om
//   7:30"): dan draait een taak precies op tijd, ook als iOS de app zelf later zou wekken.
// Antwoorden komen als gesproken of getoonde tekst van Siri, niet via een server. Titels en zinnen: Localizable.strings en
// AppShortcuts.strings in App/<taal>.lproj.
import AppIntents
import Foundation

/// Met Melo Cloud of je eigen AI (2 dec) doen de taken het via de gekozen route, ook zonder Apple Intelligence; de kluis eerst
/// klaar, net als in de app (MeloIngang.bereid).
@MainActor private func zonderAI() async -> String? {
  if Ingang.kanAntwoorden(appleKlaar: AIStand.nu == .klaar) { await MeloIngang.bereid(); return nil }
  return L("Melo heeft Apple Intelligence nodig, en die is hier niet klaar.", "Melo needs Apple Intelligence, and it isn’t ready here.", "Melo braucht Apple Intelligence, und die ist hier nicht bereit.")
}

struct DoeTakenIntent: AppIntent {
  static let title: LocalizedStringResource = "Do my Melo tasks"
  static let description = IntentDescription("Melo does the tasks that are due now, on the device. Put this in an automation to run a task right on time.")
  static let openAppWhenRun = false

  func perform() async throws -> some IntentResult & ProvidesDialog {
    if let n = await zonderAI() { return .result(dialog: "\(n)") }
    let lijst = await TakenLijst.gedeeld
    let n = await lijst.doeWatKlaarStaat(bron: .opdracht)
    let a = n == 0 ? L("Er staat nu geen taak klaar.", "No task is due right now.", "Gerade ist keine Aufgabe fällig.")
                   : L("Melo deed \(n) \(n == 1 ? "taak" : "taken"). Je krijgt een melding met de uitkomst.", "Melo ran \(n) \(n == 1 ? "task" : "tasks"). You’ll get a notification with the result.", "Melo hat \(n) \(n == 1 ? "Aufgabe" : "Aufgaben") erledigt. Du bekommst eine Mitteilung mit dem Ergebnis.")
    return .result(dialog: "\(a)")
  }
}

struct DoeTaakIntent: AppIntent {
  static let title: LocalizedStringResource = "Do a Melo task"
  /// Niet op een vergrendelde iPhone (security-audit 17 nov): Siri op het toegangsscherm kon anders je agenda voorlezen of
  /// er iets in zetten voor wie je iPhone vasthoudt. Face ID of je code eerst; met de iPhone open merk je daar niets van.
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  static let description = IntentDescription("Melo does this task now, on the device.")
  static let openAppWhenRun = false

  @Parameter(title: "Task")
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
  static let title: LocalizedStringResource = "New Melo task"
  /// Niet op een vergrendelde iPhone (security-audit 17 nov): Siri op het toegangsscherm kon anders je agenda voorlezen of
  /// er iets in zetten voor wie je iPhone vasthoudt. Face ID of je code eerst; met de iPhone open merk je daar niets van.
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  static let description = IntentDescription("Give Melo a task, like every morning at 7:30: what’s on today?")
  static let openAppWhenRun = false

  @Parameter(title: "Task")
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
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Melo task"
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
