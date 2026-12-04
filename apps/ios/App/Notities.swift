// Notities (13 nov 2026: "Notities: 'Zet dit in mijn notities', lijstjes → iPhone: via Opdrachten-acties of eigen
// Markdown-map (Obsidian-formaat)", "Lokaal"). Eén plek die bewaart, met drie bestemmingen (Connectors › Notities):
// 1. de Melo-map (standaard): Notities/ in "Op mijn iPhone › Melo" (App/MeloMap.swift), Markdown;
// 2. een eigen map, bijvoorbeeld een Obsidian-kluis: één keer gekozen in Bestanden, onthouden als bladwijzer; "Titel.md";
// 3. Apple Notities via een eigen opdracht: Melo start hem met de tekst als invoer (AppleOpdracht.start, Gedeeld/Koppelingen.swift).
// Een nieuwe notitie maken mag zonder vraag (je vroeg het met zoveel woorden; zoals de Melo-map). Toevoegen alleen achteraan,
// en alleen in de notitiemap zelf. Overschrijven nooit. Ongedaan maken haalt alleen het bestand weg dat Melo net maakte.
// Het herkennen en het Markdown-werk: Gedeeld/Notitie.swift.
import SwiftUI
import UniformTypeIdentifiers
import AppIntents

enum NotitieBestemming: String, CaseIterable, Identifiable {
  case meloMap, eigenMap, opdracht
  var id: String { rawValue }
  var naam: String {
    switch self {
    case .meloMap: L("Melo-map", "Melo folder", "Melo-Ordner")
    case .eigenMap: L("Eigen map (bijv. Obsidian)", "Your own folder (e.g. Obsidian)", "Eigener Ordner (z. B. Obsidian)")
    case .opdracht: L("Apple Notities via een opdracht", "Apple Notes via a shortcut", "Apple Notizen über einen Kurzbefehl")
    }
  }
}

enum Notities {
  static let bestemmingSleutel = "notities.bestemming"
  static let mapSleutel = "notities.map"
  static let opdrachtSleutel = "notities.opdracht"

  static var bestemming: NotitieBestemming {
    get { UserDefaults.standard.string(forKey: bestemmingSleutel).flatMap(NotitieBestemming.init) ?? .meloMap }
    set { UserDefaults.standard.set(newValue.rawValue, forKey: bestemmingSleutel) }
  }
  static var opdrachtNaam: String {
    get { UserDefaults.standard.string(forKey: opdrachtSleutel) ?? "" }
    set { UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: opdrachtSleutel) }
  }

  enum Fout: Error { case geenMap, geenOpdracht, opgeslotenBestanden }

  // MARK: eigen map

  /// De gekozen map (fileImporter geeft een URL met toegang; de bladwijzer houdt die vast na een herstart).
  static func kiesMap(_ u: URL) {
    let mag = u.startAccessingSecurityScopedResource()
    defer { if mag { u.stopAccessingSecurityScopedResource() } }
    if let d = try? u.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) { UserDefaults.standard.set(d, forKey: mapSleutel) }
  }
  static var eigenMap: URL? {
    guard let d = UserDefaults.standard.data(forKey: mapSleutel) else { return nil }
    var oud = false
    guard let u = try? URL(resolvingBookmarkData: d, options: [], relativeTo: nil, bookmarkDataIsStale: &oud) else { return nil }
    if oud, let n = try? u.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) { UserDefaults.standard.set(n, forKey: mapSleutel) }
    return u
  }
  static var eigenMapNaam: String? { eigenMap?.lastPathComponent }

  // MARK: bewaren

  /// Waar het nu heen gaat, voor de zin en de kaart.
  static var waar: String {
    switch bestemming {
    case .meloMap: L("je Melo-map", "your Melo folder", "deinen Melo-Ordner")
    case .eigenMap: eigenMapNaam.map { L("je map \($0)", "your folder \($0)", "deinen Ordner \($0)") } ?? L("je eigen map", "your own folder", "deinen eigenen Ordner")
    case .opdracht: L("Apple Notities", "Apple Notes", "Apple Notizen")
    }
  }

  /// Doe iets met de map, met toegang als het een eigen map is.
  private static func inMap<T>(_ naar: NotitieBestemming, _ doe: (URL, Bool) throws -> T) throws -> T {
    switch naar {
    case .meloMap:
      try MeloMap.maakKlaar()
      guard let m = MeloMap.pad(.notities) else { throw Fout.geenMap }
      return try doe(m, true)
    case .eigenMap:
      guard let m = eigenMap else { throw Fout.geenMap }
      let mag = m.startAccessingSecurityScopedResource()
      defer { if mag { m.stopAccessingSecurityScopedResource() } }
      return try doe(m, false)
    case .opdracht: throw Fout.geenMap
    }
  }

  /// Een nieuwe notitie. In de Melo-map met datum ervoor (de vaste naam daar), in een eigen map "Titel.md" zoals Obsidian.
  static func bewaar(titel: String, tekst: String, datum: Date = Date(), naar: NotitieBestemming? = nil) async throws -> NotitieKaartGegevens {
    // Proef: in -droog nep; in -opruimen echt in een map (journaal), maar niet via Opdrachten naar Apple Notities (dat kan niet terug).
    if Droog.nep || (Droog.opruimen && (naar ?? bestemming) == .opdracht) { return NotitieKaartGegevens(titel: titel, waar: waar, nieuwBestand: nil) }
    let naar = naar ?? bestemming
    if naar == .opdracht { return try await viaOpdracht(titel: titel, tekst: tekst) }
    let u: URL = try inMap(naar) { map, melo in
      let naam = melo ? MeloMap.bestandsnaam(titel: titel, extensie: "md", datum: datum) : NotitieOpdracht.bestandsnaam(titel)
      return try NotitieOpdracht.schrijfNieuw(in: map, naam: naam, titel: titel, tekst: tekst, datum: datum)
    }
    let maat = (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? nil
    return NotitieKaartGegevens(titel: u.deletingPathExtension().lastPathComponent, waar: naar == bestemming ? waar : L("je Melo-map", "your Melo folder", "deinen Melo-Ordner"), nieuwBestand: u, maat: maat)
  }

  /// Toevoegen aan een notitie met die titel; bestaat hij niet, dan een nieuwe met die titel.
  static func voegToe(aan titel: String, tekst: String, datum: Date = Date(), naar: NotitieBestemming? = nil) async throws -> NotitieKaartGegevens {
    if Droog.nep || (Droog.opruimen && (naar ?? bestemming) == .opdracht) { return NotitieKaartGegevens(titel: titel, waar: waar, nieuwBestand: nil) }
    let naar = naar ?? bestemming
    if naar == .opdracht { return try await viaOpdracht(titel: titel, tekst: tekst) }
    let bestaand: URL? = try inMap(naar) { map, _ in
      guard let u = NotitieOpdracht.vind(titel, in: map) else { return nil }
      try NotitieOpdracht.voegToe(aan: u, tekst: tekst)
      return u
    }
    if let u = bestaand { return NotitieKaartGegevens(titel: u.deletingPathExtension().lastPathComponent, waar: waar, nieuwBestand: nil) }
    return try await bewaar(titel: titel, tekst: tekst, datum: datum, naar: naar)
  }

  /// Apple Notities: de opdracht van de gebruiker met de tekst (eerste regel = titel) als invoer.
  private static func viaOpdracht(titel: String, tekst: String) async throws -> NotitieKaartGegevens {
    if Droog.aan { return NotitieKaartGegevens(titel: titel, waar: waar, nieuwBestand: nil) }
    let naam = opdrachtNaam
    guard !naam.isEmpty else { throw Fout.geenOpdracht }
    _ = await AppleOpdracht.start(naam, invoer: titel + "\n\n" + tekst)
    return NotitieKaartGegevens(titel: titel, waar: waar, nieuwBestand: nil)
  }

  enum Ongedaan { case weg, veranderd, nietGelukt }
  /// Ongedaan maken: alleen het bestand dat Melo net maakte, alleen in de notitiemap, en alleen als het sindsdien niet
  /// veranderde (iets toegevoegd, of bewerkt in Obsidian): dan blijft het staan (review 13 nov).
  static func maakOngedaan(_ k: NotitieKaartGegevens) -> Ongedaan {
    if !Droog.mag(.bestand, k.nieuwBestand?.path ?? "") { return .weg }   // proef: alleen wat de proef zelf maakte
    guard let u = k.nieuwBestand else { return .nietGelukt }
    let eigen = eigenMap
    let map = u.deletingLastPathComponent().standardizedFileURL.path
    let toegestaan = [MeloMap.pad(.notities)?.standardizedFileURL.path, eigen?.standardizedFileURL.path].compactMap { $0 }
    guard toegestaan.contains(map) else { return .nietGelukt }
    let mag = eigen?.startAccessingSecurityScopedResource() ?? false
    defer { if mag { eigen?.stopAccessingSecurityScopedResource() } }
    if let m = k.maat, (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) != m { return .veranderd }
    return (try? FileManager.default.removeItem(at: u)) != nil ? .weg : .nietGelukt
  }

  // MARK: uit de chat

  /// "zet dit in mijn notities", "notitie: …": bewaren en de zin met de kaart. Nil: geen notitie-opdracht.
  /// `vorig`: het laatste antwoord van Melo in dit gesprek, voor "dit" of "dat".
  static func actie(_ vraag: String, vorig: String?) async -> (tekst: String, kaart: NotitieKaartGegevens?)? {
    guard KoppelSchakel.aan("notities"), let v = NotitieOpdracht.verzoek(vraag) else { return nil }
    guard let tekst = v.tekst ?? vorig?.trimmingCharacters(in: .whitespacesAndNewlines), !tekst.isEmpty else {
      return (L("Wat wil je bewaren? Zeg bijvoorbeeld: “notitie: bel de huisarts terug”.", "What do you want to save? Say for example: “note: call the doctor back”.", "Was möchtest du speichern? Sag zum Beispiel: „Notiz: Arzt zurückrufen“."), nil)
    }
    do {
      let k: NotitieKaartGegevens
      if let titel = v.titel { k = try await voegToe(aan: titel, tekst: tekst) } else { k = try await bewaar(titel: NotitieOpdracht.titel(uit: tekst), tekst: tekst) }
      if bestemming == .opdracht {
        return (L("Ik geef het aan je opdracht „\(opdrachtNaam)” voor Apple Notities.", "Handing it to your shortcut “\(opdrachtNaam)” for Apple Notes.", "Ich gebe es an deinen Kurzbefehl „\(opdrachtNaam)“ für Apple Notizen."), nil)
      }
      return (k.nieuwBestand == nil ? L("Toegevoegd aan \(k.titel) in \(k.waar).", "Added to \(k.titel) in \(k.waar).", "Zu \(k.titel) in \(k.waar) hinzugefügt.")
                                    : L("Bewaard in \(k.waar): \(k.titel).", "Saved in \(k.waar): \(k.titel).", "In \(k.waar) gespeichert: \(k.titel)."), k)
    } catch Fout.geenOpdracht {
      return (L("Je koos Apple Notities, maar nog geen opdracht. Zet de naam bij Koppelingen › Notities.", "You chose Apple Notes but no shortcut yet. Add its name in Connections › Notes.", "Du hast Apple Notizen gewählt, aber noch keinen Kurzbefehl. Trag den Namen unter Verbindungen › Notizen ein."), nil)
    } catch Fout.geenMap {
      return (L("Ik kan je notitiemap niet openen. Kies hem opnieuw bij Koppelingen › Notities.", "I can’t open your notes folder. Choose it again in Connections › Notes.", "Ich kann deinen Notizordner nicht öffnen. Wähl ihn erneut unter Verbindungen › Notizen."), nil)
    } catch {
      return (L("Bewaren lukte niet: \(error.localizedDescription)", "Saving didn’t work: \(error.localizedDescription)", "Speichern hat nicht geklappt: \(error.localizedDescription)"), nil)
    }
  }
}

/// De kaart onder het antwoord: waar het staat, en Ongedaan maken als Melo net een bestand maakte.
struct NotitieKaart: View {
  let k: NotitieKaartGegevens
  @State private var weg = false
  @State private var veranderd = false
  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    HStack(spacing: 12) {
      Image(systemName: weg ? "trash" : "note.text").font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(MeloGezicht.blauw)
        .frame(width: 36, height: 36).background(Circle().fill(Color(.tertiarySystemFill))).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(k.titel).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(Color(.label)).strikethrough(weg).lineLimit(1)
        Text(weg ? L("Weggehaald", "Removed", "Entfernt") : veranderd ? L("Sindsdien veranderd: blijft staan", "Changed since: kept", "Seitdem geändert: bleibt") : k.waar).font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel)).lineLimit(1)
      }
      Spacer(minLength: 0)
      if k.nieuwBestand != nil, !weg, !veranderd {
        Button {
          switch Notities.maakOngedaan(k) {
          case .weg: withAnimation(Beweging.groei) { weg = true }
          case .veranderd: veranderd = true
          case .nietGelukt: break
          }
        } label: {
          KaartKnop.grijs(L("Ongedaan maken", "Undo", "Rückgängig"), "arrow.uturn.backward")
        }
        .buttonStyle(.plain).accessibilityIdentifier("notitieOngedaan")
      }
    }
    .kaartVlak(breedte: nil)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("notitieKaart")
  }
}

/// Connectors › Notities: waar Melo je notities zet.
struct NotitiesSectie: View {
  @State private var bestemming = Notities.bestemming
  @State private var mapNaam = Notities.eigenMapNaam
  @State private var opdracht = Notities.opdrachtNaam
  @State private var kiezen = false
  var body: some View {
    Section {
      Picker(L("Bewaar in", "Save to", "Speichern in"), selection: $bestemming) {
        ForEach(NotitieBestemming.allCases) { Text($0.naam).tag($0) }
      }
      .onChange(of: bestemming) { Notities.bestemming = bestemming }
      .accessibilityIdentifier("notities.bestemming")
      if bestemming == .eigenMap {
        Button { kiezen = true } label: {
          HStack {
            Text(L("Map", "Folder", "Ordner")).foregroundStyle(.primary)
            Spacer()
            Text(mapNaam ?? L("Kies…", "Choose…", "Auswählen…")).foregroundStyle(.secondary)
          }
        }
        .accessibilityIdentifier("notities.map")
      }
      if bestemming == .opdracht {
        TextField(L("Naam van je opdracht", "Name of your shortcut", "Name deines Kurzbefehls"), text: $opdracht)
          .textInputAutocapitalization(.sentences).autocorrectionDisabled().submitLabel(.done)
          .onSubmit { Notities.opdrachtNaam = opdracht }
          .onChange(of: opdracht) { Notities.opdrachtNaam = opdracht }
          .accessibilityIdentifier("notities.opdracht")
      }
    } header: {
      Text(L("Waar je notities komen", "Where your notes go", "Wohin deine Notizen kommen"))
    } footer: {
      switch bestemming {
      case .meloMap: Text(L("In Bestanden › Op mijn iPhone › Melo › Notities, als Markdown.", "In Files › On My iPhone › Melo › Notes, as Markdown.", "In Dateien › Auf meinem iPhone › Melo › Notizen, als Markdown."))
      case .eigenMap: Text(L("Kies je Obsidian-kluis of een andere map. Elke notitie wordt een eigen .md-bestand.", "Choose your Obsidian vault or another folder. Each note becomes its own .md file.", "Wähl deinen Obsidian-Tresor oder einen anderen Ordner. Jede Notiz wird eine eigene .md-Datei."))
      case .opdracht: Text(L("Maak in Opdrachten een opdracht met één actie: “Maak notitie” met “Opdrachtinvoer”. Zet de naam hierboven.", "In Shortcuts, make a shortcut with one action: “Create Note” with “Shortcut Input”. Put its name above.", "Erstelle in Kurzbefehle einen Kurzbefehl mit einer Aktion: „Notiz erstellen“ mit „Kurzbefehleingabe“. Trag den Namen oben ein."))
      }
    }
    .fileImporter(isPresented: $kiezen, allowedContentTypes: [.folder]) { r in
      if case .success(let u) = r { Notities.kiesMap(u); mapNaam = Notities.eigenMapNaam }
    }
  }
}

// MARK: Opdrachten-actie

/// "Bewaar notitie in Melo" als actie in Opdrachten (13 nov): tekst en een titel (leeg: de eerste woorden). Op de achtergrond,
/// zonder Melo te openen. Gekozen voor Apple Notities? Dan in de Melo-map: wie in Opdrachten zit, heeft daar "Maak notitie" al.
/// Staat niet bij de zinnen voor Siri (MeloSnelkoppelingen zit vol).
struct BewaarNotitieIntent: AppIntent {
  static let title: LocalizedStringResource = "Save note in Melo"
  static let description = IntentDescription("Saves text as a Markdown note in your Melo folder, or in the folder you chose in Melo (such as an Obsidian vault).")
  static let supportedModes: IntentModes = .background

  @Parameter(title: "Text") var tekst: String
  @Parameter(title: "Title") var titel: String?

  static var parameterSummary: some ParameterSummary { Summary("Save \(\.$tekst) in Melo") { \.$titel } }

  enum Fout: Error, CustomLocalizedStringResourceConvertible {
    case vergrendeld, leeg, mislukt(String)
    var localizedStringResource: LocalizedStringResource {
      switch self {
      case .vergrendeld: "Unlock your iPhone first: Melo can’t write notes while it’s locked."
      case .leeg: "There’s no text to save."
      case .mislukt(let m): "Saving didn’t work: \(m)"
      }
    }
  }

  @MainActor func perform() async throws -> some IntentResult & ReturnsValue<String> {
    // Vergrendeld: de bestanden van de app zijn dan dicht (bestandsbescherming). Netjes stoppen, niets half schrijven.
    guard UIApplication.shared.isProtectedDataAvailable else { throw Fout.vergrendeld }
    let x = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !x.isEmpty else { throw Fout.leeg }
    let t = (titel ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    // Siri vraagt eerst om je ja (29 nov, Intentpoort): de tekst kan uit een automatisering komen.
    let naam = t.isEmpty ? NotitieOpdracht.titel(uit: x) : t
    try await requestConfirmation(actionName: .continue, dialog: IntentDialog(stringLiteral: Intentpoort.vraag(L("een notitie bewaren: \(naam)", "save a note: \(naam)", "eine Notiz speichern: \(naam)"))))
    let naar: NotitieBestemming = Notities.bestemming == .opdracht ? .meloMap : Notities.bestemming
    do {
      let k = try await Notities.bewaar(titel: t.isEmpty ? NotitieOpdracht.titel(uit: x) : t, tekst: x, naar: naar)
      return .result(value: k.nieuwBestand?.lastPathComponent ?? k.titel)
    } catch {
      throw Fout.mislukt(error.localizedDescription)
    }
  }
}
