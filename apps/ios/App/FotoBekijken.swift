// Gevonden foto's openen (28 okt 2026: "als je de foto terughaalt dat ik er dan op kan klikken en kan downloaden etc
// de hele mikmak"; zoals FotoBekijken.swift in melo-mac). Onder het antwoord op "zoek de foto van mijn rijbewijs" staan de
// foto's; tik opent ze groot (vegen naar de volgende, knijpen om in te zoomen) met Deel (daarin ook Bewaar afbeelding en
// Bewaar in Bestanden), Kopieer en Foto's. Lang drukken geeft dezelfde keuzes. Melo bewaart alleen welke foto het is
// (localIdentifier); de foto zelf blijft in Foto's en gaat nergens heen tot jij hem deelt.
import SwiftUI
import UIKit
import Photos

extension Notification.Name {
  static let meloLeesBrief = Notification.Name("meloLeesBrief")
  /// Een geëxporteerd WhatsApp-gesprek gekozen met + (App/Bijlage.swift); object: WhatsAppExport.Gesprek.
  static let meloWhatsAppGesprek = Notification.Name("meloWhatsAppGesprek")
}

enum FotoBron {
  static func asset(_ id: String) -> PHAsset? { PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject }

  /// Een plaatje op maat (ook uit iCloud als het daar staat).
  static func plaatje(_ id: String, zijde: CGFloat) async -> UIImage? {
    guard let a = asset(id) else { return nil }
    let o = PHImageRequestOptions(); o.deliveryMode = .highQualityFormat; o.resizeMode = .fast; o.isNetworkAccessAllowed = true
    return await withCheckedContinuation { c in
      var klaar = false
      PHImageManager.default().requestImage(for: a, targetSize: CGSize(width: zijde, height: zijde), contentMode: .aspectFit, options: o) { b, info in
        if (info?[PHImageResultIsDegradedKey] as? Bool) == true { return }   // eerst soms een wazige voorlopige versie
        if !klaar { klaar = true; c.resume(returning: b) }
      }
    }
  }

  /// Het origineel als bestand in een eigen tijdelijke map, met de oorspronkelijke naam (IMG_1234.HEIC).
  static func bestand(_ id: String) async -> URL? {
    guard let a = asset(id) else { return nil }
    let naam = PHAssetResource.assetResources(for: a).first { $0.type == .photo || $0.type == .fullSizePhoto }?.originalFilename ?? "Foto.jpg"
    let o = PHImageRequestOptions(); o.isNetworkAccessAllowed = true; o.version = .current
    let data: Data? = await withCheckedContinuation { c in
      PHImageManager.default().requestImageDataAndOrientation(for: a, options: o) { d, _, _, _ in c.resume(returning: d) }
    }
    guard let data else { return nil }
    let map = FileManager.default.temporaryDirectory.appending(path: "Melo-foto/\(UUID().uuidString)", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    let url = map.appending(path: naam)
    do { try data.write(to: url, options: .completeFileProtection) } catch { return nil }
    return url
  }

  static func kopieer(_ id: String) async {
    guard let b = await plaatje(id, zijde: 3000) else { return }
    UIPasteboard.general.image = b
  }

  /// Het deelblad van iOS met het origineel: AirDrop, Berichten, Bewaar afbeelding, Bewaar in Bestanden, …
  @MainActor static func deel(_ id: String) async {
    guard let url = await bestand(id),
          let boven = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController else { return }
    var vc = boven; while let p = vc.presentedViewController { vc = p }
    let blad = UIActivityViewController(activityItems: [url], applicationActivities: nil)
    blad.popoverPresentationController?.sourceView = vc.view
    vc.present(blad, animated: true)
  }

  /// Beperkte toegang (13 nov): het venster van iOS om meer foto's voor Melo te kiezen. Alleen als je Melo een deel gaf.
  @MainActor static func kiesMeer() {
    guard PHPhotoLibrary.authorizationStatus(for: .readWrite) == .limited,
          let boven = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController else { return }
    var vc = boven; while let p = vc.presentedViewController { vc = p }
    PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: vc)
  }

  /// Een brief laten lezen (13 nov): de chat zet hem als bijlage in het invoerveld (App/Chat.swift, leesBrief).
  static func leesBrief(_ id: String) { NotificationCenter.default.post(name: .meloLeesBrief, object: id) }

  /// De app Foto's openen (iOS laat een app niet naar één bepaalde foto springen).
  static func openFotos() { if let u = URL(string: "photos-redirect://") { UIApplication.shared.open(u) } }
}

/// De foto's onder het antwoord: tik voor groot, lang drukken voor de rest.
struct FotoRij: View {
  let fotos: [String]
  /// De kleine plaatjes die er al waren (vers gezocht); in een bewaard gesprek laadt de rij ze zelf uit Foto's.
  var beelden: [Data] = []
  /// Het zijn brieven: in het menu en het grote venster ook "Lees deze brief".
  var brief = false
  @State private var open: FotoKeuze?
  /// Groeien (15 nov, App/Groei.swift): wat je aantikt groeit uit tot het scherm dat opengaat.
  @Namespace private var groei

  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) {
        ForEach(Array(fotos.enumerated()), id: \.offset) { i, id in
          FotoTegel(id: id, klein: i < beelden.count ? UIImage(data: beelden[i]) : nil)
            .onTapGesture { open = FotoKeuze(index: i) }
            .contextMenu { FotoMenu(id: id, brief: brief) { open = FotoKeuze(index: i) } }
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(L("Foto \(i + 1) van \(fotos.count)", "Photo \(i + 1) of \(fotos.count)", "Foto \(i + 1) von \(fotos.count)"))
            .accessibilityIdentifier("foto-\(i + 1)")
            .groeiBron(i, in: groei, hoek: 12)
        }
      }
    }
    .fullScreenCover(item: $open) { k in FotoVenster(fotos: fotos, index: k.index, brief: brief).groeitUit(k.index, in: groei) }
  }
}

struct FotoKeuze: Identifiable { let index: Int; var id: Int { index } }

private struct FotoTegel: View {
  let id: String
  let klein: UIImage?
  @State private var geladen: UIImage?
  var body: some View {
    ZStack {
      Color(.secondarySystemBackground)
      if let b = klein ?? geladen { Image(uiImage: b).resizable().scaledToFill() } else { ProgressView() }
    }
    .frame(width: 140, height: 140)
    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
    .contentShape(Rectangle())
    .task { if klein == nil, geladen == nil { geladen = await FotoBron.plaatje(id, zijde: 300) } }
  }
}

private struct FotoMenu: View {
  let id: String
  var brief = false
  var open: (() -> Void)?
  var body: some View {
    if let open { Button(L("Open", "Open", "Öffnen"), systemImage: "arrow.up.left.and.arrow.down.right", action: open) }
    if brief { Button(L("Lees deze brief", "Read this letter", "Diesen Brief lesen"), systemImage: "doc.text.magnifyingglass") { FotoBron.leesBrief(id) } }
    Button(L("Deel of bewaar", "Share or save", "Teilen oder sichern"), systemImage: "square.and.arrow.up") { Task { await FotoBron.deel(id) } }
    Button(L("Kopieer", "Copy", "Kopieren"), systemImage: "doc.on.doc") { Task { await FotoBron.kopieer(id) } }
    Button(L("Open Foto's", "Open Photos", "Fotos öffnen"), systemImage: "photo.on.rectangle") { FotoBron.openFotos() }
  }
}

/// Groot: vegen tussen de foto's, knijpen om in te zoomen, onderin de knoppen.
struct FotoVenster: View {
  let fotos: [String]
  @State var index: Int
  var brief = false
  @Environment(\.dismiss) private var dicht

  var body: some View {
    ZStack {
      Color.black.ignoresSafeArea()
      TabView(selection: $index) {
        ForEach(Array(fotos.enumerated()), id: \.offset) { i, id in GrotFoto(id: id).tag(i) }
      }
      .tabViewStyle(.page(indexDisplayMode: fotos.count > 1 ? .automatic : .never))
      .ignoresSafeArea()
      VStack {
        HStack {
          if fotos.count > 1 { Text("\(index + 1) / \(fotos.count)").font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.white.opacity(0.8)).monospacedDigit() }
          Spacer()
          Button { dicht() } label: {
            Image(systemName: "xmark").font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(.white)
              .frame(width: 40, height: 40).background(.white.opacity(0.18), in: Circle())
          }
          .accessibilityLabel(L("Sluit", "Close", "Schließen"))
        }
        .padding(.horizontal, 16)
        Spacer()
        if brief {
          knop(L("Lees deze brief", "Read this letter", "Diesen Brief lesen"), "doc.text.magnifyingglass") { let id = fotos[index]; dicht(); FotoBron.leesBrief(id) }
            .accessibilityIdentifier("leesBrief")
        }
        HStack(spacing: 12) {
          // Deel: daarin ook Bewaar afbeelding en Bewaar in Bestanden ("Deel of bewaar" brak over twee regels).
          knop(L("Deel", "Share", "Teilen"), "square.and.arrow.up") { Task { await FotoBron.deel(fotos[index]) } }
          knop(L("Kopieer", "Copy", "Kopieren"), "doc.on.doc") { Task { await FotoBron.kopieer(fotos[index]) } }
          knop(L("Foto's", "Photos", "Fotos"), "photo.on.rectangle") { FotoBron.openFotos() }
        }
        .padding(.bottom, 12)
      }
    }
    .statusBarHidden()
  }

  private func knop(_ titel: String, _ icoon: String, _ doe: @escaping () -> Void) -> some View {
    Button(action: doe) {
      Label(titel, systemImage: icoon).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.white).lineLimit(1)
        .padding(.horizontal, 16).frame(height: 44).background(.white.opacity(0.18), in: Capsule())
    }
  }
}

private struct GrotFoto: View {
  let id: String
  @State private var beeld: UIImage?
  @State private var zoom: CGFloat = 1
  @GestureState private var knijp: CGFloat = 1
  var body: some View {
    Group {
      if let beeld {
        Image(uiImage: beeld).resizable().scaledToFit()
          .scaleEffect(max(1, zoom * knijp))
          .gesture(MagnifyGesture().updating($knijp) { w, s, _ in s = w.magnification }.onEnded { zoom = min(4, max(1, zoom * $0.magnification)) })
          .onTapGesture(count: 2) { withAnimation(Beweging.groei) { zoom = zoom > 1 ? 1 : 2.5 } }
      } else {
        ProgressView().tint(.white)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .task { if beeld == nil { beeld = await FotoBron.plaatje(id, zijde: 2400) } }
  }
}
