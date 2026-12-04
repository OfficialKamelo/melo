// De tab Media in Artefacten (28 nov 2026, Muse-functies stap 6): de plaatjes die Melo maakte, in een raster. Klik: groot,
// met Bewaar in Foto's (pas na jouw tik vraagt macOS om toestemming om toe te voegen), Bewaar als… (standaard Afbeeldingen)
// en Toon in Finder.
import SwiftUI
import AppKit
import Photos

struct MediaRaster: View {
  @State private var items: [MediaItem] = []
  @State private var open: MediaItem?
  var body: some View {
    Group {
      if items.isEmpty {
        Text(L("Nog geen plaatjes. Vraag Melo om een plaatje; het komt hier.", "No images yet. Ask Melo for an image; it shows up here."))
          .font(.system(size: 13)).foregroundStyle(MeloKleur.grijs)
      } else {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: Ruimte.groep)], spacing: Ruimte.groep) {
          ForEach(items) { i in
            Button { open = i } label: {
              VStack(alignment: .leading, spacing: Ruimte.bij) {
                MediaBeeld(url: i.url).frame(height: 160).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                Text(i.naam).font(.system(size: 13)).foregroundStyle(MeloKleur.tekst).lineLimit(1)
              }
            }
            .buttonStyle(.plain).accessibilityLabel(i.naam)
          }
        }
      }
    }
    .task { items = Media.uit(MeloMap.pad(.plaatjes)) }
    .sheet(item: $open) { i in MediaBlad(item: i) { open = nil } }
  }
}

struct MediaBeeld: View {
  let url: URL
  var body: some View {
    if let b = NSImage(contentsOf: url) { Image(nsImage: b).resizable().scaledToFill().frame(maxWidth: .infinity).clipped() }
    else { Rectangle().fill(MeloKleur.vlak) }
  }
}

struct MediaBlad: View {
  let item: MediaItem
  let sluit: () -> Void
  @State private var melding: String?
  var body: some View {
    MuseBlad(titel: item.naam, sluit: sluit) {
      if let b = NSImage(contentsOf: item.url) {
        Image(nsImage: b).resizable().scaledToFit().frame(maxHeight: 420).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
      }
      HStack(spacing: Ruimte.bij) {
        MuseKnop(titel: L("Bewaar in Foto's", "Save to Photos"), hoofd: true) { naarFotos() }
        MuseKnop(titel: L("Bewaar als…", "Save as…")) { bewaarAls() }
        MuseKnop(titel: L("Toon in Finder", "Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
      }
      .padding(.top, Ruimte.groep)
      if let melding { Text(melding).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).padding(.top, Ruimte.bij) }
    }
    .frame(minWidth: 560, minHeight: 560)
  }

  /// Alleen na jouw tik: toestemming om toe te voegen, dan het plaatje in Foto's.
  func naarFotos() {
    let u = item.url
    PHPhotoLibrary.requestAuthorization(for: .addOnly) { s in
      guard s == .authorized || s == .limited else {
        Task { @MainActor in melding = L("Melo mag niets aan Foto's toevoegen. Zet het aan in Systeeminstellingen › Privacy › Foto's.", "Melo can't add to Photos. Turn it on in System Settings › Privacy › Photos.") }
        return
      }
      PHPhotoLibrary.shared().performChanges({ PHAssetCreationRequest.creationRequestForAssetFromImage(atFileURL: u) }) { ok, _ in
        Task { @MainActor in melding = ok ? L("Staat in Foto's.", "Saved to Photos.") : L("Dat lukte niet.", "That didn't work.") }
      }
    }
  }

  func bewaarAls() {
    let p = NSSavePanel()
    p.nameFieldStringValue = item.url.lastPathComponent
    p.directoryURL = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
    guard p.runModal() == .OK, let doel = p.url else { return }
    do {
      if FileManager.default.fileExists(atPath: doel.path) { try FileManager.default.removeItem(at: doel) }
      try FileManager.default.copyItem(at: item.url, to: doel)
      melding = L("Bewaard.", "Saved.")
    } catch { melding = L("Dat lukte niet.", "That didn't work.") }
  }
}
