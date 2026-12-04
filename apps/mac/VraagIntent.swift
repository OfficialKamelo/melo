// "Vraag Melo" in Opdrachten, Spotlight en Siri op de Mac (22 okt 2026, top 5, onderdeel 1 voor de Mac): een App Shortcut die
// het kleine vraagvenster opent (VraagVenster.swift), met je vraag er meteen in. Zelfde Melo: zelfde vangnet, zelfde Over jou,
// alles op deze Mac. Bewust klein: geen antwoord in Opdrachten zelf, maar het venster, zodat de hulplijn en de kaarten
// (agenda, zoeken) gewoon te zien zijn. Teksten in Taal/<taal>.lproj/Localizable.strings, de zinnen voor Siri en Spotlight in
// Taal/<taal>.lproj/AppShortcuts.strings (Nederlands is de sleutel, Engels de vertaling).
import AppIntents

struct VraagMeloIntent: AppIntent {
  static let title: LocalizedStringResource = "Vraag Melo"
  static let description = IntentDescription("Melo beantwoordt je vraag, met alles wat Melo in de app kan. Het gesprek staat daarna in Melo.")
  static let openAppWhenRun = false

  @Parameter(title: "Vraag", requestValueDialog: "Wat wil je Melo vragen?")
  var vraag: String?

  /// Sinds 2 dec ("hetzelfde op de computer") antwoordt Melo hier zelf, zoals op de iPhone, via één ingang
  /// (MeloIngang.swift): dezelfde Chat als het hoofdvenster, met route, Over jou, koppelingen, connectors en takenmotor. Agenda
  /// en herinneringen gaan meteen erin met Terugdraaien in de melding; versturen, wissen en betalen vragen je ja in het
  /// venster van Melo (BuitenDeApp.regel). Van 28 nov tot 2 dec zette deze intent de tekst alleen in het vraagvenster.
  /// Duurt het langer dan Siri wacht, dan de eerlijke zin en het antwoord als melding.
  @MainActor func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
    var v = (vraag ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let uitOpdrachten = !v.isEmpty
    if v.isEmpty { v = (try await $vraag.requestValue("Wat wil je Melo vragen?")).trimmingCharacters(in: .whitespacesAndNewlines) }
    guard !v.isEmpty else { return .result(value: "", dialog: "Wat wil je Melo vragen?") }
    let t = v
    let bron: BuitenDeApp.Bron = uitOpdrachten ? .opdrachten : .siri
    let doos = MeloIngang.Terugdoos()
    let klus = Task { @MainActor () -> String in
      let (a, terug) = await MeloIngang.vraag(t, bron: bron)
      doos.terug = terug
      return a
    }
    let uit = await BuitenDeApp.lever(klus, wacht: BuitenDeApp.siriWacht) { kort in
      await MeloIngang.meld(kort, terug: await doos.terug)
    }
    // Op tijd en iets meteen gezet: Siri kan geen knop tonen, dus Terugdraaien in een melding.
    if uit != BuitenDeApp.werktEraan, let terug = doos.terug { await MeloIngang.meld(uit, terug: terug) }
    return .result(value: uit, dialog: IntentDialog(stringLiteral: uit))
  }
}

/// De enige AppShortcutsProvider van de app (launch 1.1: top5 en taken hadden er elk een). Vraag Melo hier, Wat staat er
/// vandaag en de taken in TakenIntents.swift.
struct MeloOpdrachten: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(intent: VraagMeloIntent(),
                phrases: ["Vraag \(.applicationName)", "Stel \(.applicationName) een vraag"],
                shortTitle: "Vraag Melo", systemImageName: "bubble.left.and.text.bubble.right")
    AppShortcut(intent: VandaagIntent(), phrases: ["Wat staat er vandaag in \(.applicationName)", "Mijn dag in \(.applicationName)"], shortTitle: "Wat staat er vandaag", systemImageName: "calendar")
    AppShortcut(intent: DoeTakenIntent(), phrases: ["Doe mijn \(.applicationName)-taken"], shortTitle: "Doe mijn taken", systemImageName: "checklist")
    AppShortcut(intent: NieuweTaakIntent(), phrases: ["Nieuwe \(.applicationName)-taak", "Geef \(.applicationName) een taak"], shortTitle: "Nieuwe taak", systemImageName: "plus.circle")
  }
}
