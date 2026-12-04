// Gevonden foto's openen (28 okt 2026: "als je de foto terughaalt dat ik er dan op kan klikken en kan downloaden etc
// de hele mikmak"). "Zoek de foto van mijn rijbewijs" (Koppelingen.swift) gaf alleen "2 foto's gevonden: 21 sep, 2 jun.";
// nu staan de foto's onder het antwoord. Klik: groot, met Bewaar…, Deel, Kopieer en Open in Foto's. Ook rechtsklik, en slepen
// naar Finder, Mail of een andere app. Melo bewaart alleen welke foto het is (localIdentifier); de foto zelf blijft in Foto's
// en gaat nergens heen tot jij hem bewaart of deelt.
import SwiftUI
import AppKit
import Photos
import UniformTypeIdentifiers

/// Eén foto uit Foto's: kleine en grote weergave, het origineel als bestand, en openen in Foto's.
enum FotoBron {
  static func asset(_ id: String) -> PHAsset? { PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject }

  /// Een plaatje op maat (ook uit iCloud als het daar staat).
  static func plaatje(_ id: String, zijde: CGFloat) async -> NSImage? {
    guard let a = asset(id) else { return nil }
    let o = PHImageRequestOptions(); o.deliveryMode = .highQualityFormat; o.resizeMode = .fast; o.isNetworkAccessAllowed = true
    return await withCheckedContinuation { c in
      var klaar = false
      PHImageManager.default().requestImage(for: a, targetSize: CGSize(width: zijde, height: zijde), contentMode: .aspectFit, options: o) { b, info in
        // Eerst komt soms een wazige voorlopige versie; wacht op de echte.
        if (info?[PHImageResultIsDegradedKey] as? Bool) == true { return }
        if !klaar { klaar = true; c.resume(returning: b) }
      }
    }
  }

  /// Het origineel als bestand in een eigen tijdelijke map (met de oorspronkelijke naam, zoals IMG_1234.HEIC).
  static func bestand(_ id: String) async -> URL? {
    guard let a = asset(id) else { return nil }
    let bron = PHAssetResource.assetResources(for: a).first { $0.type == .photo || $0.type == .fullSizePhoto }
    let naam = bron?.originalFilename ?? "Foto.jpg"
    let o = PHImageRequestOptions(); o.isNetworkAccessAllowed = true; o.version = .current
    let data: Data? = await withCheckedContinuation { c in
      PHImageManager.default().requestImageDataAndOrientation(for: a, options: o) { d, _, _, _ in c.resume(returning: d) }
    }
    guard let data else { return nil }
    let map = FileManager.default.temporaryDirectory.appending(path: "Melo-foto/\(UUID().uuidString)", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    let url = map.appending(path: naam)
    do { try data.write(to: url) } catch { return nil }
    return url
  }

  /// Bewaar…: kies zelf waar (standaard Downloads).
  @MainActor static func bewaar(_ id: String) async {
    guard let bron = await bestand(id) else { return }
    let p = NSSavePanel()
    p.nameFieldStringValue = bron.lastPathComponent
    p.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
    guard p.runModal() == .OK, let doel = p.url else { return }
    try? FileManager.default.removeItem(at: doel)
    try? FileManager.default.copyItem(at: bron, to: doel)
  }

  @MainActor static func kopieer(_ id: String) async {
    guard let url = await bestand(id) else { return }
    let bord = NSPasteboard.general
    bord.clearContents()
    var dingen: [NSPasteboardWriting] = [url as NSURL]
    if let b = NSImage(contentsOf: url) { dingen.insert(b, at: 0) }
    bord.writeObjects(dingen)
  }

  /// Deel via het deelmenu van macOS (AirDrop, Berichten, Mail, …), vanaf het punt waar je klikte.
  @MainActor static func deel(_ id: String, vanaf view: NSView?) async {
    guard let url = await bestand(id) else { return }
    let kiezer = NSSharingServicePicker(items: [url])
    if let view { kiezer.show(relativeTo: view.bounds, of: view, preferredEdge: .minY) }
    else if let v = NSApp.keyWindow?.contentView { kiezer.show(relativeTo: NSRect(x: v.bounds.midX, y: v.bounds.midY, width: 1, height: 1), of: v, preferredEdge: .minY) }
  }

  /// Open in Foto's: de app toont precies deze foto (Apple Events, de eerste keer vraagt macOS toestemming). Lukt dat niet,
  /// dan gewoon de app Foto's.
  static func openInFotos(_ id: String) {
    let veilig = id.replacingOccurrences(of: "\"", with: "")
    let script = "tell application \"Photos\"\nactivate\nspotlight media item id \"\(veilig)\"\nend tell"
    Task.detached {
      var fout: NSDictionary?
      _ = NSAppleScript(source: script)?.executeAndReturnError(&fout)
      if fout != nil, let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Photos") {
        await MainActor.run { NSWorkspace.shared.openApplication(at: app, configuration: .init()) }
      }
    }
  }
}

/// De foto's onder het antwoord: klik voor groot, rechtsklik voor de rest, en sleep ze waar je wilt.
struct FotoRij: View {
  let fotos: [String]
  /// De kleine plaatjes die er al waren (vers gezocht); in een bewaard gesprek laadt de rij ze zelf uit Foto's.
  var beelden: [Data] = []
  @State private var open: FotoKeuze?

  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) {
        ForEach(Array(fotos.enumerated()), id: \.offset) { i, id in
          FotoTegel(id: id, klein: i < beelden.count ? NSImage(data: beelden[i]) : nil)
            .onTapGesture { open = FotoKeuze(index: i) }
            .contextMenu { FotoMenu(id: id, open: { open = FotoKeuze(index: i) }) }
            .onDrag { FotoRij.sleep(id) }
            .help(L("Klik om te openen. Sleep naar Finder of een andere app.", "Click to open. Drag to Finder or another app."))
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(L("Foto \(i + 1) van \(fotos.count)", "Photo \(i + 1) of \(fotos.count)"))
        }
      }
      .padding(.vertical, 2)
    }
    .frame(height: 144)
    .sheet(item: $open) { k in FotoVenster(fotos: fotos, index: k.index) }
  }

  /// Slepen: het origineel als bestand (Finder, Mail, Berichten, …).
  static func sleep(_ id: String) -> NSItemProvider {
    let p = NSItemProvider()
    p.registerFileRepresentation(forTypeIdentifier: UTType.image.identifier, fileOptions: [], visibility: .all) { klaar in
      Task { let url = await FotoBron.bestand(id); klaar(url, false, url == nil ? CocoaError(.fileNoSuchFile) : nil) }
      return nil
    }
    return p
  }
}

struct FotoKeuze: Identifiable { let index: Int; var id: Int { index } }

private struct FotoTegel: View {
  let id: String
  let klein: NSImage?
  @State private var geladen: NSImage?
  @State private var over = false
  var body: some View {
    ZStack {
      Color.secondary.opacity(0.08)
      if let b = klein ?? geladen { Image(nsImage: b).resizable().scaledToFill() }
      else { ProgressView().controlSize(.small) }
    }
    .frame(width: 140, height: 140)
    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(over ? 0.35 : 0.12), lineWidth: over ? 1 : 0.5))
    .contentShape(Rectangle())
    .onHover { over = $0; if $0 { NSCursor.pointingHand.push() } else { NSCursor.pop() } }
    .task { if klein == nil, geladen == nil { geladen = await FotoBron.plaatje(id, zijde: 300) } }
  }
}

/// Rechtsklik op een foto (ook in het grote venster).
private struct FotoMenu: View {
  let id: String
  var open: (() -> Void)?
  var body: some View {
    if let open { Button(L("Open", "Open"), action: open) }
    Button(L("Bewaar…", "Save…")) { Task { await FotoBron.bewaar(id) } }
    Button(L("Kopieer", "Copy")) { Task { await FotoBron.kopieer(id) } }
    Button(L("Deel…", "Share…")) { Task { await FotoBron.deel(id, vanaf: nil) } }
    Divider()
    Button(L("Open in Foto's", "Open in Photos")) { FotoBron.openInFotos(id) }
  }
}

/// Groot: de foto, pijlen (of ← →) als het er meer zijn, en de knoppen.
struct FotoVenster: View {
  let fotos: [String]
  @State var index: Int
  @State private var groot: NSImage?
  @State private var bezig = false
  @Environment(\.dismiss) private var dicht

  var body: some View {
    VStack(spacing: 0) {
      ZStack {
        Color.black.opacity(0.92)
        if let groot { Image(nsImage: groot).resizable().scaledToFit().padding(12).onDrag { FotoRij.sleep(id) } }
        else { ProgressView().controlSize(.large).tint(.white) }
        if fotos.count > 1 {
          HStack {
            pijl("chevron.left", aan: index > 0) { index -= 1 }
            Spacer()
            pijl("chevron.right", aan: index < fotos.count - 1) { index += 1 }
          }
          .padding(.horizontal, 14)
        }
      }
      .contextMenu { FotoMenu(id: id) }
      HStack(spacing: 10) {
        if fotos.count > 1 { Text("\(index + 1) / \(fotos.count)").font(.system(size: 13)).foregroundStyle(.secondary).monospacedDigit() }
        Spacer()
        Button(L("Open in Foto's", "Open in Photos")) { FotoBron.openInFotos(id) }
        Button(L("Kopieer", "Copy")) { Task { await FotoBron.kopieer(id) } }
        DeelKnop(id: id)
        Button(L("Bewaar…", "Save…")) { Task { bezig = true; await FotoBron.bewaar(id); bezig = false } }
          .keyboardShortcut("s", modifiers: .command)
        Button(L("Klaar", "Done")) { dicht() }.keyboardShortcut(.defaultAction)
      }
      .disabled(bezig)
      .padding(14)
    }
    .frame(minWidth: 640, idealWidth: 860, minHeight: 520, idealHeight: 700)
    .task(id: index) { groot = nil; groot = await FotoBron.plaatje(id, zijde: 2400) }
    .onKeyPress(.leftArrow) { if index > 0 { index -= 1 }; return .handled }
    .onKeyPress(.rightArrow) { if index < fotos.count - 1 { index += 1 }; return .handled }
  }

  private var id: String { fotos[index] }

  private func pijl(_ naam: String, aan: Bool, _ doe: @escaping () -> Void) -> some View {
    Button(action: doe) {
      Image(systemName: naam).font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
        .frame(width: 38, height: 38).background(.black.opacity(0.45), in: Circle())
    }
    .buttonStyle(.plain).opacity(aan ? 1 : 0).disabled(!aan)
    .accessibilityLabel(naam == "chevron.left" ? L("Vorige foto", "Previous photo", "Vorheriges Foto") : L("Volgende foto", "Next photo", "Nächstes Foto"))
    .accessibilityHidden(!aan)
  }
}

/// Deel… vanaf de knop zelf, zodat het deelmenu daar opent.
private struct DeelKnop: NSViewRepresentable {
  let id: String
  func makeNSView(context: Context) -> NSButton {
    let k = NSButton(title: L("Deel…", "Share…"), target: context.coordinator, action: #selector(Doe.klik(_:)))
    k.bezelStyle = .rounded
    return k
  }
  func updateNSView(_ k: NSButton, context: Context) { context.coordinator.id = id }
  func makeCoordinator() -> Doe { Doe(id: id) }
  final class Doe: NSObject {
    var id: String
    init(id: String) { self.id = id }
    @MainActor @objc func klik(_ k: NSButton) { Task { await FotoBron.deel(id, vanaf: k) } }
  }
}
