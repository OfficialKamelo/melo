// Doorwerken op de achtergrond (12 nov 2026, BGContinuedProcessingTask, iOS 26). Start jij een lange klus (een document of
// brief laten samenvatten, een moeilijke vraag) en wissel je van app, dan werkt Melo door. iOS toont dan
// zelf een balk met de voortgang; daar kun je hem ook stoppen. Met het eigen model (Gemma, MLX) vraagt Melo de GPU, als dit
// toestel dat op de achtergrond kan en Melo het recht heeft (MELO_ACHTERGROND_GPU, zie project.yml). Zonder dat recht werkt
// het eigen model niet door op de achtergrond (iOS zou het stoppen); de AI van Apple wel.
// Loopt de tijd af (iOS beslist, of jij tikt op stop): Melo stopt het model netjes en houdt wat er al stond.
// De regels: Gedeeld/DoorwerkenRegels.swift.
import BackgroundTasks
import Foundation

@MainActor enum Doorwerken {
  /// De klussen die nu lopen, op identifier: wat iOS moet stoppen en hoe ver ze zijn.
  private struct Klus {
    let taak: Task<Void, Never>
    /// Netjes stoppen: wat er al stond blijft (Gesprek.stop, of de klus zelf cancelen).
    let stop: @MainActor () -> Void
    let soort: DoorwerkenRegels.Soort
    let tekens: @MainActor () -> Int
  }
  private static var klussen: [String: Klus] = [:]

  /// Mag Melo de GPU op de achtergrond vragen? Alleen in een bouw met het recht
  /// com.apple.developer.background-tasks.continued-processing.gpu (anders weigert iOS de hele klus).
  static var gpuRecht: Bool {
#if MELO_ACHTERGROND_GPU
    true
#else
    false
#endif
  }

  /// Draait het antwoord op het eigen model (MLX, GPU)? Dan is het kleine model de route, of gaat een moeilijke vraag naar
  /// het grotere model.
  static func eigenModel(moeilijk: Bool) -> Bool { KleinModelRoute.maak != nil || (moeilijk && KleinModelRoute.zwaar != nil) }

  /// Een klus die jij net startte aan iOS melden, zodat hij doorloopt als je van app wisselt. `taak` is de klus zelf (stoppen =
  /// cancel, of `stop`), `tekens` zegt hoe ver hij is. Doet niets als het geen lange klus is of als het niet mag.
  /// Geeft terug of iOS de klus aannam.
  @discardableResult
  static func meld(_ soort: DoorwerkenRegels.Soort, moeilijk: Bool = false, titel: String, taak: Task<Void, Never>,
                   stop: (@MainActor () -> Void)? = nil, tekens: @escaping @MainActor () -> Int) -> Bool {
    guard DoorwerkenRegels.magDoorwerken(soort: soort, doorGebruiker: true, moeilijk: moeilijk) else { return false }
    let gpuOpToestel = BGTaskScheduler.supportedResources.contains(.gpu)
    let middelen = DoorwerkenRegels.middelen(gebruiktGPU: soort != .ophalen && eigenModel(moeilijk: moeilijk || soort == .document), gpuOpToestel: gpuOpToestel, gpuRecht: gpuRecht)
    guard middelen != .niet else { return false }
    let id = DoorwerkenRegels.identifier(soort, id: UUID())
    guard DoorwerkenRegels.past(id) else { return false }
    // Eerst een handler op precies deze naam, dan pas indienen. Met alleen een handler op "….doorwerken.*" vond iOS 26 er
    // geen bij de ingediende naam en stopte submit de app met een uitzondering die Swift niet kan vangen (14 nov: 
    // "'schrijf mijn week' closed de app"). Lukt het aanmelden niet, dan werkt Melo gewoon door zolang hij vooraan staat.
    guard meldAan(id) else {
      print("[Doorwerken] geen handler voor \(id)")
      return false
    }
    let r = BGContinuedProcessingTaskRequest(identifier: id, title: titel, subtitle: L("Melo werkt door op je iPhone", "Melo keeps working on your iPhone", "Melo arbeitet auf deinem iPhone weiter"))
    // Meteen of niet: een klus die pas later zou beginnen heeft geen zin, jij wacht er nu op.
    r.strategy = .fail
    if middelen == .gpu { r.requiredResources = .gpu }
    klussen[id] = Klus(taak: taak, stop: stop ?? { taak.cancel() }, soort: soort, tekens: tekens)
    do { try BGTaskScheduler.shared.submit(r) } catch {
      klussen[id] = nil
      print("[Doorwerken] niet aangemeld: \(error)")
      return false
    }
    // Klaar (of gestopt) terwijl Melo vooraan stond: iOS hoeft niets meer te doen.
    Task { _ = await taak.value; klussen[id] = nil }
    return true
  }

  /// Een handler voor precies deze klus (mag na het opstarten: uitzondering voor BGContinuedProcessingTask). Elke klus heeft
  /// een eigen naam, dus nooit twee keer dezelfde (iOS stopt de app bij een tweede handler op dezelfde naam). false: iOS
  /// weigert de naam (staat niet onder BGTaskSchedulerPermittedIdentifiers); dan niet indienen.
  private static func meldAan(_ id: String) -> Bool {
    // @Sendable: iOS roept dit aan op de queue hieronder (.main), niet via Swift; zo zet Swift er geen MainActor-controle in.
    BGTaskScheduler.shared.register(forTaskWithIdentifier: id, using: .main) { @Sendable t in
      guard let taak = t as? BGContinuedProcessingTask else { t.setTaskCompleted(success: false); return }
      nonisolated(unsafe) let bg = taak
      MainActor.assumeIsolated { volg(bg) }
    }
  }

  /// Klussen die iOS liet aflopen (of die jij in de balk stopte).
  private static var afgelopen: Set<String> = []

  /// iOS stopt de klus: het model stoppen; wat er al stond, blijft staan (het antwoord schrijft onderweg).
  private static func stop(_ id: String) {
    afgelopen.insert(id)
    klussen[id]?.stop()
  }

  /// iOS draait de klus: voortgang bijhouden tot hij klaar is.
  private static func volg(_ bg: BGContinuedProcessingTask) {
    let id = bg.identifier
    guard let k = klussen[id] else { bg.setTaskCompleted(success: true); return }
    // @Sendable: iOS roept dit op een eigen queue aan. Zonder zou Swift 6 de closure op de MainActor zetten en de app stoppen
    // zodra iOS de klus laat aflopen of jij in de balk op stop tikt.
    bg.expirationHandler = { @Sendable in Task { @MainActor in Doorwerken.stop(id) } }
    let verwacht = DoorwerkenRegels.verwacht(k.soort)
    let meter = Task { @MainActor in
      while !Task.isCancelled {
        let v = DoorwerkenRegels.voortgang(tekens: k.tekens(), verwacht: verwacht, klaar: false)
        bg.progress.totalUnitCount = v.totaal
        bg.progress.completedUnitCount = v.gedaan
        try? await Task.sleep(for: .milliseconds(500))
      }
    }
    Task { @MainActor in
      _ = await k.taak.value
      meter.cancel()
      let v = DoorwerkenRegels.voortgang(tekens: k.tekens(), verwacht: verwacht, klaar: true)
      bg.progress.totalUnitCount = v.totaal; bg.progress.completedUnitCount = v.gedaan
      klussen[id] = nil
      bg.setTaskCompleted(success: afgelopen.remove(id) == nil)
    }
  }
}
