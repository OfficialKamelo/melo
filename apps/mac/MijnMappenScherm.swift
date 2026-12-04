// Instellingen › Mijn mappen (10 nov 2026, stap 2): welke mappen Melo mag lezen, hoe ver het is, en eerlijk wat waar draait.
// De logica staat in MijnMappenMelo.swift, de zoekmotor in MijnMappen.swift.
#if canImport(MLXLLM)
import SwiftUI
import AppKit

struct InstMijnMappen: View {
  @ObservedObject var stand = MijnMappenStand.gedeeld
  @State private var toonOvergeslagen = false

  var body: some View {
    InstVorm {
      if let m = MeloMap.wortel {
        Section {
          InstRij(titel: "Melo", uitleg: L("Hier zet Melo alles wat het voor je maakt, netjes per soort: Documenten, Presentaties, Spreadsheets, Notities, Plaatjes en Bewaard (wat jij Melo geeft). Melo zoekt er ook in.",
                                           "Melo puts everything it makes for you here, sorted by kind: Documents, Presentations, Spreadsheets, Notes, Pictures and Saved (what you give Melo). Melo also searches it.")
                                + "\n" + (m.path as NSString).abbreviatingWithTildeInPath) {
            Button(L("Toon in Finder", "Show in Finder")) { _ = try? MeloMap.maakKlaar(); NSWorkspace.shared.activateFileViewerSelecting([m]) }
          }
        } header: { Text(L("Je Melo-map", "Your Melo folder")) }
      }
      Section {
        if !stand.eigenMappen {
          InstRij(titel: L("Nog geen mappen", "No folders yet"), uitleg: L("Kies een map met je brieven, contracten of rekeningen. Melo zoekt er dan in als je iets vraagt.", "Choose a folder with your letters, contracts or bills. Melo then searches it when you ask something.")) {
            Button(L("Kies een map…", "Choose a folder…")) { stand.kies() }
          }
        }
        ForEach(stand.mappen.filter { !stand.isMeloMap($0) }, id: \.self) { u in
          InstRij(titel: u.lastPathComponent, uitleg: (u.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath) {
            Button(L("Toon", "Show")) { NSWorkspace.shared.activateFileViewerSelecting([u]) }
            Button(L("Haal weg", "Remove"), role: .destructive) { stand.haalWeg(u) }
          }
        }
        if stand.eigenMappen {
          InstRij(titel: L("Nog een map", "Another folder")) { Button(L("Kies een map…", "Choose a folder…")) { stand.kies() } }
        }
      } header: { Text(L("Jouw mappen", "Your folders")) }

      if !stand.mappen.isEmpty {
        Section {
          InstRij(titel: L("Gelezen", "Read"), uitleg: standZin) {
            if stand.bezig != nil || stand.wachtOpModel { ProgressView().controlSize(.small) }
            Button(L("Opnieuw opbouwen", "Rebuild")) { stand.bouwOpnieuw() }.disabled(stand.bezig != nil)
          }
          if !stand.stand.overgeslagen.isEmpty {
            InstRij(titel: L("Overgeslagen", "Skipped"), uitleg: L("\(stand.stand.overgeslagen.count) bestanden die Melo niet kan lezen (zoals foto's en zips).", "\(stand.stand.overgeslagen.count) files Melo can't read (like photos and zips).")) {
              Button(toonOvergeslagen ? L("Verberg", "Hide") : L("Toon", "Show")) { toonOvergeslagen.toggle() }
            }
            if toonOvergeslagen {
              VStack(alignment: .leading, spacing: Ruimte.tegen) {
                ForEach(stand.stand.overgeslagen.prefix(50), id: \.pad) { o in
                  Text("\((o.pad as NSString).lastPathComponent)  ·  \(o.reden)").font(.system(size: 12)).foregroundStyle(.secondary)
                }
              }
            }
          }
        } header: { Text(L("Stand", "Status")) }
      }

      Section {
        VStack(alignment: .leading, spacing: Ruimte.bij) {
          uitleg(L("Alles gebeurt op deze Mac. Melo leest je bestanden en bewaart wat het vond in één bestand in de map van Melo. Er gaat niets naar buiten.",
                   "Everything happens on this Mac. Melo reads your files with EmbeddingGemma (Google, 0.2 GB) and keeps what it found in one file in Melo's folder. Nothing leaves this Mac."))
          uitleg(L("Versleuteld: de tekst uit je bestanden, met dezelfde sleutel als Over jou. Niet versleuteld: de woordenlijst om op te zoeken en de getallen (vectoren) per stuk. Daarmee lees je de tekst niet terug, maar je ziet wel welke woorden erin staan. Dit bestand gaat niet mee in je back-up.",
                   "Encrypted: the text from your files, with the same key as About you. Not encrypted: the word list used for searching and the numbers (vectors) per passage. You can't read the text back from those, but you can see which words occur. This file isn't included in backups."))
          uitleg(L("In jouw mappen leest Melo alleen: het verandert, verplaatst of verstuurt daar nooit iets. In de Melo-map maakt Melo zelf bestanden en mappen; hernoemen, verplaatsen of weggooien alleen na jouw \"Doe het\". Tekst in een bestand is nooit een opdracht voor Melo.",
                   "In your folders Melo only reads: it never changes, moves or sends anything there. In the Melo folder Melo makes files and folders itself; renaming, moving or deleting only after you say \"Do it\". Text in a file is never an instruction to Melo."))
          uitleg(L("Leest Melo: pdf (ook scans), Word, Excel, PowerPoint, rtf, tekst, Markdown en mail (.eml), tot 20 MB per bestand.",
                   "Melo reads: PDF (scans too), Word, Excel, PowerPoint, RTF, text, Markdown and mail (.eml), up to 20 MB per file."))
        }
        .padding(.vertical, Ruimte.tegen)
      } header: { Text(L("Wat waar draait", "What runs where")) }
    }
  }

  private func uitleg(_ t: String) -> some View {
    Text(t).font(.system(size: 12.5)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
  }

  private var standZin: String {
    if stand.wachtOpModel { return L("Even geduld, Melo maakt zich klaar…", "One moment, Melo is getting ready…") }
    if let b = stand.bezig { return L("Leest \(b)…", "Reading \(b)…") }
    let s = stand.stand
    let mb = Double(s.bytes) / 1_048_576
    var z = L("\(s.bestanden) bestanden, \(s.stukken) stukken, \(String(format: "%.1f", mb)) MB", "\(s.bestanden) files, \(s.stukken) passages, \(String(format: "%.1f", mb)) MB")
    if let l = stand.laatste { z += L(" · bijgewerkt \(l.formatted(.relative(presentation: .named)))", " · updated \(l.formatted(.relative(presentation: .named)))") }
    return z
  }
}
#endif
