// Instellingen › Mijn mappen op de iPhone (11 nov 2026, stap 3): de Melo-map, mappen die jij kiest uit Bestanden, de stand en
// eerlijk wat waar draait. De logica staat in App/MijnMappenIPhone.swift.
import SwiftUI
import UniformTypeIdentifiers

struct MijnMappenScherm: View {
  @ObservedObject var stand = MijnMappenStand.gedeeld
  @State private var kiezen = false

  var body: some View {
    // Spacing (15 nov): kopje 8 boven zijn kaart, kaarten 32 uit elkaar (InstKaart); alleen de uitleg onderaan is een InstGroep.
    InstPaginaScherm(titel: L("Mijn mappen", "My folders", "Meine Ordner")) {
      InstKaart(kop: L("Je Melo-map", "Your Melo folder", "Dein Melo-Ordner"),
                voet: L("In Bestanden onder Op mijn iPhone › Melo. Alles wat Melo voor je maakt staat hier netjes per soort: Documenten, Presentaties, Spreadsheets, Notities, Plaatjes en Bewaard. Melo zoekt er ook in.",
                        "In Files under On My iPhone › Melo. Everything Melo makes for you is here, sorted by kind: Documents, Presentations, Spreadsheets, Notes, Pictures and Saved. Melo also searches it.",
                        "In Dateien unter Auf meinem iPhone › Melo. Alles, was Melo für dich macht, liegt hier nach Art sortiert. Melo sucht auch darin.")) {
        InstPijlRij(icoon: "folder.fill", tint: InstKleur.teal, titel: L("Toon in Bestanden", "Show in Files", "In Dateien zeigen")) {
          // shareddocuments:// opent de map van deze app in Bestanden.
          if let w = MeloMap.wortel, let u = URL(string: "shareddocuments://" + w.path) { UIApplication.shared.open(u) }
        }
      }
      InstKaart(kop: L("Jouw mappen", "Your folders", "Deine Ordner"),
                voet: L("Kies een map uit Bestanden met brieven, contracten of rekeningen. Melo leest daar alleen: het verandert er nooit iets.",
                        "Choose a folder in Files with letters, contracts or bills. Melo only reads there: it never changes anything.",
                        "Wähle einen Ordner in Dateien. Melo liest dort nur und ändert nie etwas.")) {
        ForEach(stand.mappen.filter { !stand.isMeloMap($0) }, id: \.self) { u in
          InstRij(icoon: "folder", tint: InstKleur.blauw, titel: u.lastPathComponent) {
            Button(role: .destructive) { stand.haalWeg(u) } label: { Text(L("Haal weg", "Remove", "Entfernen")) }
          }
        }
        InstPijlRij(icoon: "plus", tint: InstKleur.blauw, titel: L("Kies een map", "Choose a folder", "Ordner wählen")) { kiezen = true }
      }
      InstKaart(kop: L("Stand", "Status", "Stand")) {
        InstRij(icoon: "magnifyingglass", tint: InstKleur.groen, titel: standZin) {
          if stand.bezig != nil { ProgressView() }
        }
        InstPijlRij(icoon: "arrow.clockwise", tint: InstKleur.groen, titel: L("Opnieuw opbouwen", "Rebuild", "Neu aufbauen")) { stand.bouwOpnieuw() }
      }
      InstGroep(kop: L("Wat waar draait", "What runs where", "Was wo läuft"),
                voet: wat) { EmptyView() }
    }
    .fileImporter(isPresented: $kiezen, allowedContentTypes: [.folder], allowsMultipleSelection: true) { r in
      if case .success(let urls) = r { stand.voegToe(urls) }
    }
    .onAppear { stand.start() }
  }

  private var standZin: String {
    if let b = stand.bezig { return L("Leest \(b)…", "Reading \(b)…", "Liest \(b)…") }
    let s = stand.stand
    return L("\(s.bestanden) bestanden, \(s.stukken) stukken", "\(s.bestanden) files, \(s.stukken) passages", "\(s.bestanden) Dateien, \(s.stukken) Abschnitte")
  }

  private var wat: String {
    let model = MijnMappenStand.metVectoren
      ? L("Melo zoekt op woorden en op betekenis.", "Melo searches by words and by meaning.", "Melo sucht nach Wörtern und nach Bedeutung.")
      : L("Op dit toestel zoekt Melo op woorden.", "On this device Melo searches by words.", "Auf diesem Gerät sucht Melo nach Wörtern.")
    return model + " " + L("De zoekindex blijft op je iPhone. Kies je een map in iCloud Drive, dan haalt je iPhone die bestanden zelf op uit iCloud, zoals Bestanden dat doet. Mijn papieren zit in hetzelfde zoeken. Melo werkt bij als je de app opent en 's nachts aan de lader. Tekst in een bestand is nooit een opdracht voor Melo.",
                           "The search index stays on your iPhone. If you choose a folder in iCloud Drive, your iPhone downloads those files from iCloud itself, just like Files does. My papers are searched too. Melo updates when you open the app and at night on the charger. Text in a file is never an instruction to Melo.",
                           "Der Suchindex bleibt auf deinem iPhone. Melo aktualisiert beim Öffnen und nachts am Ladegerät.")
  }
}
