// De tab Media in Artefacten op de iPhone (28 nov 2026, Muse-functies stap 6; Gedeeld/Media.swift, gelijk aan de Mac): de
// plaatjes die Melo maakte, uit je Melo-map (vak Plaatjes). Tik: groot, met Bewaar in Foto's (pas na jouw tik vraagt iOS om
// toestemming om toe te voegen) en Deel.
import SwiftUI
import Photos

struct MediaRaster: View {
  @State private var items: [MediaItem] = []
  @State private var open: MediaItem?
  var body: some View {
    Group {
      if items.isEmpty {
        Text(L("Nog geen plaatjes. Vraag Melo om een plaatje; het komt hier.", "No images yet. Ask Melo for an image; it shows up here.", "Noch keine Bilder."))
          .font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
      } else {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: Ruimte.bij)], spacing: Ruimte.bij) {
          ForEach(items) { i in
            Button { open = i } label: {
              Group { if let b = UIImage(contentsOfFile: i.url.path) { Image(uiImage: b).resizable().scaledToFill() } else { Color(.tertiarySystemFill) } }
                .frame(height: 110).frame(maxWidth: .infinity).clipped()
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain).accessibilityLabel(i.naam)
          }
        }
      }
    }
    .task { items = Media.uit(MeloMap.pad(.plaatjes)) }
    .sheet(item: $open) { i in MediaDetail(item: i) { open = nil } }
  }
}

struct MediaDetail: View {
  let item: MediaItem
  let sluit: () -> Void
  @State private var melding: String?
  var body: some View {
    NavigationStack {
      VStack(spacing: Ruimte.groep) {
        if let b = UIImage(contentsOfFile: item.url.path) { Image(uiImage: b).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)) }
        if let melding { Text(melding).font(.system(size: meeschalend(13))).foregroundStyle(.secondary) }
        Spacer()
      }
      .padding(Ruimte.groep)
      .navigationTitle(item.naam).navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button(L("Klaar", "Done", "Fertig"), action: sluit) }
        ToolbarItem(placement: .primaryAction) { ShareLink(item: item.url) }
        ToolbarItem(placement: .bottomBar) { Button(L("Bewaar in Foto's", "Save to Photos", "In Fotos sichern")) { naarFotos() }.fontWeight(.semibold) }
      }
    }
  }
  func naarFotos() {
    let u = item.url
    PHPhotoLibrary.requestAuthorization(for: .addOnly) { s in
      guard s == .authorized || s == .limited else {
        Task { @MainActor in melding = L("Melo mag niets aan Foto's toevoegen. Zet het aan in Instellingen › Melo › Foto's.", "Melo can't add to Photos.", "Melo darf nichts zu Fotos hinzufügen.") }
        return
      }
      PHPhotoLibrary.shared().performChanges({ PHAssetCreationRequest.creationRequestForAssetFromImage(atFileURL: u) }) { ok, _ in
        Task { @MainActor in melding = ok ? L("Staat in Foto's.", "Saved to Photos.", "In Fotos gesichert.") : L("Dat lukte niet.", "That didn't work.", "Hat nicht geklappt.") }
      }
    }
  }
}
