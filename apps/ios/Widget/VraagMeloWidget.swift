// Alleen in de widget (3 dec 2026): de perform van VraagMeloIntent voor de bediening VraagControl. Draait niet: iOS voert een
// LiveActivityIntent uit in de app (App/Intenties.swift). Staat hier omdat de widget de intent moet kennen om hem te starten.
import AppIntents

extension VraagMeloIntent {
  func perform() async throws -> some IntentResult { .result() }
}
