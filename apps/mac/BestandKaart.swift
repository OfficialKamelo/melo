// De kaart onder een antwoord als Melo er een bestand van maakte (Bestanden.swift, gelijk aan melo-ios App/Bestanden.swift).
// Zoals op de iPhone (App/BestandKaart.swift): wit met een dunne rand, het icoon, de naam en wat erin zit. Op de Mac (8 nov,
// af-mac): klik = Quick Look, Bewaar als… (ook Archief › Bewaar bestand als…, ⌘S: het laatste bestand), Toon in Finder, Deel, en slepen naar
// Finder, Mail of een andere app. Het bestand zelf staat in de tijdelijke map; bij het gesprek bewaart Melo een versleutelde
// kopie (Bijlagen.swift), zodat de kaart na heropenen terug is.
import SwiftUI
import Quartz
import AppKit
import QuickLook
import UniformTypeIdentifiers

struct BestandKaart: View {
  let bestand: Bestanden.Gemaakt
  @State private var bekijk: URL?
  @State private var bewaard: URL?

  var body: some View {
    HStack(spacing: Ruimte.groep) {
      Button { bekijk = bestand.url } label: {
        HStack(spacing: Ruimte.groep) {
          Image(nsImage: NSWorkspace.shared.icon(forFile: bestand.url.path)).resizable().scaledToFit().frame(width: 36, height: 36)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(bestand.url.lastPathComponent).font(.system(size: 14, weight: .medium)).lineLimit(1).truncationMode(.middle)
            Text(bewaard.map { L("Bewaard in \($0.deletingLastPathComponent().lastPathComponent)", "Saved to \($0.deletingLastPathComponent().lastPathComponent)", "Gespeichert in \($0.deletingLastPathComponent().lastPathComponent)") } ?? Bestanden.onder(bestand))
              .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
          }
          Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .help(L("Bekijk", "Quick Look", "Ansehen"))
      .accessibilityIdentifier("bestandBekijk")
      Button(L("Bewaar als…", "Save As…", "Sichern unter…")) { Self.bewaarAls(bestand.url) { bewaard = $0 } }
        .buttonStyle(.borderedProminent).controlSize(.regular)
        .accessibilityIdentifier("bestandBewaar")
      Menu {
        // 29 nov: een voorbeeld binnen Melo (Quick Look), niet in een andere app.
        Button(L("Open", "Open", "Öffnen")) {
          let ql = QLPreviewView(frame: NSRect(x: 0, y: 0, width: 700, height: 820), style: .normal)!
          ql.previewItem = bestand.url as NSURL
          let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 820), styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
          w.title = bestand.url.lastPathComponent; w.contentView = ql; w.isReleasedWhenClosed = false; w.center(); w.makeKeyAndOrderFront(nil)
        }
        Button(L("Toon in Finder", "Show in Finder", "Im Finder zeigen")) { NSWorkspace.shared.activateFileViewerSelecting([bewaard ?? bestand.url]) }
        ShareLink(item: bestand.url) { Text(L("Deel…", "Share…", "Teilen…")) }
      } label: {
        Image(systemName: "ellipsis").font(.system(size: 13, weight: .medium)).frame(width: 28, height: 28).contentShape(Rectangle())
      }
      .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().foregroundStyle(.secondary)
      .help(L("Meer", "More", "Mehr"))
      .accessibilityIdentifier("bestandMeer")
    }
    .padding(Ruimte.groep)
    .frame(maxWidth: 440, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.background))
    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
    // Slepen: het bestand zelf, naar Finder, Mail, Berichten of een map.
    .onDrag { NSItemProvider(contentsOf: bestand.url) ?? NSItemProvider() }
    .frame(maxWidth: .infinity, alignment: .leading)
    .transition(Beweging.komt(.opacity.combined(with: .scale(scale: 0.97, anchor: .topLeading))))
    .quickLookPreview($bekijk)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("bestandKaart")
  }

  /// Het venster Bewaar als van de Mac, met de naam van het bestand en standaard in Documenten.
  static func bewaarAls(_ bron: URL, klaar: @escaping (URL) -> Void = { _ in }) {
    let p = NSSavePanel()
    p.nameFieldStringValue = bron.lastPathComponent
    if let t = UTType(filenameExtension: bron.pathExtension) { p.allowedContentTypes = [t] }
    p.directoryURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    p.canCreateDirectories = true
    p.begin { r in
      guard r == .OK, let doel = p.url else { return }
      try? FileManager.default.removeItem(at: doel)
      if (try? FileManager.default.copyItem(at: bron, to: doel)) != nil { klaar(doel) }
    }
  }
}
