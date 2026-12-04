// "Vraag Melo" (22 okt 2026; 3 dec: ook de bediening en met het Dynamic Island). De beschrijving van de intent staat hier, in de
// app én in de widget (project.yml), zodat de bediening VraagControl hem kan starten. Wat hij doet (perform) staat alleen in de
// app: App/Intenties.swift. In de widget staat een lege perform (Widget/VraagMeloWidget.swift) die nooit draait: het is een
// LiveActivityIntent, en zo'n intent voert iOS altijd uit in het proces van de app, zonder de app te openen.
//
// Zo werkt hij zoals de Actieknop van Claude (de maker 2-3 dec): je drukt, iOS vraagt in zijn eigen venster "Wat wil je Melo
// vragen?" (praten of typen), het Dynamic Island toont wat Melo doet, en het antwoord staat als kaart in het venster.
import AppIntents

struct VraagMeloIntent: AppIntent, LiveActivityIntent {
  static let title: LocalizedStringResource = "Ask Melo"
  /// Niet op een vergrendelde iPhone (security-audit 17 nov): Siri op het toegangsscherm kon anders je agenda voorlezen of
  /// er iets in zetten voor wie je iPhone vasthoudt. Face ID of je code eerst; met de iPhone open merk je daar niets van.
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  static let description = IntentDescription("Ask Melo something. Melo answers right here, on the device.")
  /// Antwoorden kan op de achtergrond: de app hoeft niet open. "Verder in Melo" opent hem wel (continueInForeground).
  static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

  @Parameter(title: "Question")
  var vraag: String?

  static var parameterSummary: some ParameterSummary { Summary("Ask Melo \(\.$vraag)") }

  init() {}
}
