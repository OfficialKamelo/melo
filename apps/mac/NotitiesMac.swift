// Notities op de Mac (13 nov 2026: "Notities: 'Zet dit in mijn notities', lijstjes → Mac: AppleScript", "Lokaal").
// Herkennen: Notitie.swift (zelfde als melo-ios). Bewaren in Apple Notities, in de map "Melo" (die maakt Melo als hij er
// nog niet is), via AppleScript; macOS vraagt één keer of Melo Notities mag besturen. Of in de Melo-map (Notities/, Markdown),
// te kiezen bij Koppelingen › Notities. Nieuw maken mag zonder vraag (je vroeg het met zoveel woorden). Toevoegen alleen aan
// een notitie met die naam in de map Melo, achteraan. Ongedaan maken verwijdert alleen de notitie die Melo net maakte (op id).
// Alles blijft op deze Mac; Notities zelf synchroniseert via jouw iCloud als je dat zo hebt ingesteld.
// Toets: toets-notities.sh (alleen de AppleScript-tekst en het ontsnappen; nooit tegen de echte Notities).
import SwiftUI

enum NotitieBestemmingMac: String, CaseIterable, Identifiable {
  case appleNotities, meloMap
  var id: String { rawValue }
  var naam: String {
    switch self {
    case .appleNotities: L("Apple Notities (map Melo)", "Apple Notes (folder Melo)", "Apple Notizen (Ordner Melo)")
    case .meloMap: L("Melo-map (Markdown)", "Melo folder (Markdown)", "Melo-Ordner (Markdown)")
    }
  }
}

enum NotitiesMac {
  static let sleutel = "notities.bestemming"
  static var bestemming: NotitieBestemmingMac {
    get { UserDefaults.standard.string(forKey: sleutel).flatMap(NotitieBestemmingMac.init) ?? .appleNotities }
    set { UserDefaults.standard.set(newValue.rawValue, forKey: sleutel) }
  }

  /// Wat Ongedaan maken weghaalt: "notes:<id>" of "bestand:<pad>".
  struct Uitkomst { var tekst: String; var terug: String? }

  /// "zet dit in mijn notities", "notitie: …". Nil: geen notitie-opdracht. `vorig`: het laatste antwoord (voor "dit").
  static func chat(_ vraag: String, vorig: String?) async -> Uitkomst? {
    guard KoppelSchakel.aan("notities"), let v = NotitieOpdracht.verzoek(vraag) else { return nil }
    guard let inhoud = v.tekst ?? vorig?.trimmingCharacters(in: .whitespacesAndNewlines), !inhoud.isEmpty else {
      return Uitkomst(tekst: L("Wat wil je bewaren? Zeg bijvoorbeeld: “notitie: bel de huisarts terug”.", "What do you want to save? Say for example: “note: call the doctor back”.", "Was möchtest du speichern? Sag zum Beispiel: „Notiz: Arzt zurückrufen“."), terug: nil)
    }
    let titel = v.titel ?? NotitieOpdracht.titel(uit: inhoud)
    if bestemming == .appleNotities {
      // De taal van de vraag gaat mee (een losse taak erft hem niet; review 13 nov).
      let taal = MeloTaal.vraag
      return await Task.detached { MeloTaal.$vraag.withValue(taal) { inNotities(titel: titel, tekst: inhoud, toevoegen: v.toevoegen) } }.value
    }
    return inMeloMap(titel: titel, tekst: inhoud, toevoegen: v.toevoegen)
  }

  nonisolated static func inNotities(titel: String, tekst: String, toevoegen: Bool) -> Uitkomst {
    let geen = L("Melo mag Notities nog niet besturen. Zet het aan bij Systeeminstellingen › Privacy en beveiliging › Automatisering › Melo › Notities, of kies de Melo-map bij Koppelingen › Notities.",
                 "Melo isn't allowed to control Notes yet. Turn it on in System Settings › Privacy & Security › Automation › Melo › Notes, or choose the Melo folder in Connections › Notes.",
                 "Melo darf Notizen noch nicht steuern. Schalte es in Systemeinstellungen › Datenschutz & Sicherheit › Automation › Melo › Notizen ein, oder wähl den Melo-Ordner unter Verbindungen › Notizen.")
    let mislukt = L("Bewaren in Notities lukte niet. Probeer het zo nog eens.", "Saving in Notes didn't work. Try again in a moment.", "Speichern in Notizen hat nicht geklappt. Versuch es gleich noch einmal.")
    if toevoegen {
      let r = AppleNotities.voer(AppleNotities.voegToe(titel: titel, tekst: tekst))
      if r.fout != nil { return Uitkomst(tekst: r.geenToestemming ? geen : mislukt, terug: nil) }
      if let id = r.uit, !id.isEmpty { return Uitkomst(tekst: L("Toegevoegd aan \(titel) in Notities.", "Added to \(titel) in Notes.", "Zu \(titel) in Notizen hinzugefügt."), terug: nil) }
    }
    let r = AppleNotities.voer(AppleNotities.maak(titel: titel, tekst: tekst))
    guard let id = r.uit, !id.isEmpty else { return Uitkomst(tekst: r.geenToestemming ? geen : mislukt, terug: nil) }
    return Uitkomst(tekst: L("Bewaard in Notities, map Melo: \(titel).", "Saved in Notes, folder Melo: \(titel).", "In Notizen gespeichert, Ordner Melo: \(titel)."), terug: "notes:" + id)
  }

  static func inMeloMap(titel: String, tekst: String, toevoegen: Bool) -> Uitkomst {
    do {
      try MeloMap.maakKlaar()
      guard let map = MeloMap.pad(.notities) else { throw MeloMap.Fout.geenMap }
      if toevoegen, let u = NotitieOpdracht.vind(titel, in: map) {
        try NotitieOpdracht.voegToe(aan: u, tekst: tekst)
        return Uitkomst(tekst: L("Toegevoegd aan \(u.deletingPathExtension().lastPathComponent) in je Melo-map.", "Added to \(u.deletingPathExtension().lastPathComponent) in your Melo folder.", "Zu \(u.deletingPathExtension().lastPathComponent) in deinem Melo-Ordner hinzugefügt."), terug: nil)
      }
      let u = try NotitieOpdracht.schrijfNieuw(in: map, naam: MeloMap.bestandsnaam(titel: titel, extensie: "md"), titel: titel, tekst: tekst, datum: Date())
      _ = MeloMapBewaar.noteer(u)
      return Uitkomst(tekst: L("Bewaard in je Melo-map: \(u.deletingPathExtension().lastPathComponent).", "Saved in your Melo folder: \(u.deletingPathExtension().lastPathComponent).", "In deinem Melo-Ordner gespeichert: \(u.deletingPathExtension().lastPathComponent)."), terug: "bestand:" + u.path)
    } catch {
      return Uitkomst(tekst: L("Bewaren in je Melo-map lukte niet.", "Saving in your Melo folder didn't work.", "Speichern im Melo-Ordner hat nicht geklappt."), terug: nil)
    }
  }

  /// Ongedaan maken: alleen wat Melo net maakte. Een bestand alleen als het in Notities/ van de Melo-map staat.
  static func maakOngedaan(_ terug: String) async -> Bool {
    if terug.hasPrefix("notes:") {
      let id = String(terug.dropFirst(6))
      return await Task.detached { AppleNotities.voer(AppleNotities.verwijder(id: id)).fout == nil }.value
    }
    if terug.hasPrefix("bestand:") {
      let u = URL(fileURLWithPath: String(terug.dropFirst(8)))
      guard let map = MeloMap.pad(.notities), u.deletingLastPathComponent().standardizedFileURL.path == map.standardizedFileURL.path, MeloMap.binnen(u) else { return false }
      // Naar de Prullenmand, niet weg: wat je er later zelf aan toevoegde, kun je zo terughalen (review 13 nov).
      return (try? FileManager.default.trashItem(at: u, resultingItemURL: nil)) != nil
    }
    return false
  }
}

/// Onder het antwoord: Ongedaan maken, alleen voor wat Melo net maakte.
struct NotitieOngedaan: View {
  let terug: String
  @State private var weg = false
  var body: some View {
    Button {
      Task { if await NotitiesMac.maakOngedaan(terug) { withAnimation(Beweging.groei) { weg = true } } }
    } label: {
      Label(weg ? L("Weggehaald", "Removed", "Entfernt") : L("Ongedaan maken", "Undo", "Rückgängig"), systemImage: weg ? "checkmark" : "arrow.uturn.backward")
        .font(.system(size: 13, weight: .medium))
    }
    .buttonStyle(.bordered).controlSize(.small).disabled(weg)
    .accessibilityIdentifier("notitieOngedaan")
  }
}

/// Connectors › Notities: waar Melo je notities zet.
struct NotitiesMacSectie: View {
  @State private var bestemming = NotitiesMac.bestemming
  var body: some View {
    Section {
      Picker(L("Bewaar in", "Save to", "Speichern in"), selection: $bestemming) {
        ForEach(NotitieBestemmingMac.allCases) { Text($0.naam).tag($0) }
      }
      .onChange(of: bestemming) { NotitiesMac.bestemming = bestemming }
      Text(bestemming == .appleNotities
           ? L("In Notities, in de map Melo. macOS vraagt één keer of Melo Notities mag besturen.", "In Notes, in the folder Melo. macOS asks once whether Melo may control Notes.", "In Notizen, im Ordner Melo. macOS fragt einmal, ob Melo Notizen steuern darf.")
           : L("In je Melo-map › Notities, als Markdown-bestand.", "In your Melo folder › Notes, as a Markdown file.", "In deinem Melo-Ordner › Notizen, als Markdown-Datei."))
        .font(.system(size: 12)).foregroundStyle(.secondary)
    }
  }
}
