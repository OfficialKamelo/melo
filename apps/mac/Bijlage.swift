// Een afbeelding bij je vraag in Melo voor Mac (22 okt 2026: "als ik een afbeelding heb of screenshot etc, dat ik
// dat allemaal aan melo kan vragen"): de + naast het invoerveld (kiezen of plakken), ⌘V met een afbeelding op het klembord,
// of slepen naar het venster (ook het voorbeeldje van een schermafbeelding, ⌘⇧4). De afbeelding blijft op de Mac: de app
// leest hem met Vision (Beeld.swift) en geeft alleen wat erin staat aan de AI van Apple. Zelfde werking als App/Bijlage.swift
// op de iPhone. Sinds 22 okt (top 5) ook meerdere afbeeldingen en PDF's tegelijk: een brief van drie pagina's, een uitslag of
// een rekening (Documenten.swift leest ze).
import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum Bijlage {
  /// Staat er een afbeelding op het klembord (en geen tekst)? Dan is ⌘V een afbeelding plakken.
  static var klembordHeeftBeeld: Bool {
    let pb = NSPasteboard.general
    return pb.canReadObject(forClasses: [NSImage.self], options: nil) && pb.string(forType: .string) == nil
  }

  /// Bestanden op het klembord (kopiëren in Finder): afbeeldingen, PDF's en afschriften, in volgorde.
  static func bestandenVanKlembord() -> [Stuk] {
    let urls = NSPasteboard.general.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    return urls.filter { PadInTekst.soorten.contains($0.pathExtension.lowercased()) }.compactMap(Stuk.uit)
  }

  /// De afbeelding van het klembord, als PNG.
  static func vanKlembord() -> Stuk? {
    guard let beeld = NSImage(pasteboard: .general), let d = png(beeld) else { return nil }
    return .beeld(d)
  }

  static func png(_ beeld: NSImage) -> Data? {
    guard let tiff = beeld.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return nil }
    return rep.representation(using: .png, properties: [:])
  }

  /// Wat er naar het venster gesleept is: bestanden (Finder, het voorbeeldje van een schermafbeelding; afbeeldingen en PDF's)
  /// of plaatjes (Safari). Allemaal, in volgorde.
  static func uit(_ dragers: [NSItemProvider]) async -> [Stuk] {
    var uit: [Stuk] = []
    for p in dragers {
      if p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
        let s: Stuk? = await withCheckedContinuation { c in
          _ = p.loadObject(ofClass: URL.self) { u, _ in c.resume(returning: u.flatMap(Stuk.uit)) }
        }
        if let s { uit.append(s); continue }
      }
      if p.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
        let d: Data? = await withCheckedContinuation { c in
          _ = p.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { d, _ in c.resume(returning: d) }
        }
        if let d { uit.append(.beeld(d)) }
      }
    }
    return uit
  }
}

/// De + links in het invoerveld: opent meteen Finder (25 okt: "dit moet gwn je finder openen"). Plakken gaat met ⌘V
/// in het invoerveld (ChatView), slepen kan ook. De kiezer zelf zit op ChatView (kiesBestand): SwiftUI toont maar één
/// .fileImporter per scherm, en een tweede hier deed niets (26 okt: "hz werkt die plus niet").
struct BijlageKnop: View {
  let kan: Bool
  let kies: () -> Void

  var body: some View {
    Button(action: kies) {
      // 29 nov (canvas v106): een "+" in een ronde knop met een dunne rand.
      Image(systemName: "plus").font(.system(size: 13, weight: .medium)).frame(width: 30, height: 30)
        .overlay(Circle().strokeBorder(Color.primary.opacity(0.15))).contentShape(Circle())
    }
    .buttonStyle(.plain)
    .foregroundStyle(.secondary)
    .disabled(!kan)
    .help(L("Afbeelding of PDF toevoegen (of sleep of plak hem hier)", "Add an image or PDF (or drag or paste it here)"))
  }
}

/// De bijlagen in de invoerbalk, boven je vraag (27 okt: "niet clean dit"; zoals ChatGPT en Claude): een afbeelding als
/// vierkante tegel, netjes bijgesneden vanuit het midden; een PDF of afschrift als tegel met icoon, naam en soort. Het ✕
/// staat pas in beeld als je over een tegel beweegt. Tijdens het lezen een draaiertje en wat de app nu doet.
struct BijlageVoorbeeld: View {
  let stukken: [Stuk]
  let leest: Bool
  var voortgang: String? = nil
  let weg: (UUID) -> Void
  var body: some View {
    HStack(spacing: 8) {
      ForEach(stukken) { s in BijlageTegel(stuk: s, leest: leest) { weg(s.id) } }
      if leest, let v = voortgang { Text(v).font(.system(size: 12)).foregroundStyle(.secondary).monospacedDigit().padding(.leading, 4) }
      Spacer(minLength: 0)
    }
    .transition(Beweging.komt(.opacity.combined(with: .scale(scale: 0.96, anchor: .bottomLeading))))
  }
}

struct BijlageTegel: View {
  let stuk: Stuk
  let leest: Bool
  let weg: () -> Void
  @State private var boven = false
  private let maat: CGFloat = 50
  private var vorm: RoundedRectangle { RoundedRectangle(cornerRadius: 12, style: .continuous) }
  private var isBeeld: Bool { !stuk.pdf && stuk.afschrift == nil && stuk.miniatuur != nil }

  var body: some View {
    inhoud
      .clipShape(vorm)
      .overlay(vorm.strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))
      .overlay { if leest { ProgressView().controlSize(.small).frame(maxWidth: .infinity, maxHeight: .infinity).background(.ultraThinMaterial, in: vorm) } }
      .overlay(alignment: .topTrailing) {
        if !leest && boven {
          Button(action: weg) {
            Image(systemName: "xmark").font(.system(size: 7.5, weight: .bold)).foregroundStyle(.white)
              .frame(width: 18, height: 18).background(Circle().fill(.black.opacity(0.75)))
              .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1.5))
          }
          .buttonStyle(.plain).offset(x: 6, y: -6).transition(.opacity)
          .help(L("Weghalen", "Remove"))
        }
      }
      .onHover { h in withAnimation(Beweging.snel) { boven = h } }
      .help(stuk.naam)
  }

  @ViewBuilder var inhoud: some View {
    HStack(spacing: 10) {
      if isBeeld, let m = stuk.miniatuur, let b = NSImage(data: m) {
        // Vast kader eerst, dan het plaatje erin: bijgesneden vanuit het midden, nooit scheef.
        Color.clear.frame(width: 34, height: 34).overlay(Image(nsImage: b).resizable().scaledToFill())
          .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
          .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))
      } else {
        Image(systemName: stuk.afschrift != nil ? "chart.bar.doc.horizontal" : stuk.pdf ? "doc.text.fill" : "photo")
          .font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
          .frame(width: 34, height: 34).background(Color(hex: 0x1A8CFF), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(titel).font(.system(size: 12.5, weight: .medium)).lineLimit(1).truncationMode(.middle)
        Text(soort).font(.system(size: 11)).foregroundStyle(.secondary)
      }
      .frame(maxWidth: 160, alignment: .leading)
    }
    .padding(.leading, 9).padding(.trailing, 12).frame(height: maat)
    .background(Color.primary.opacity(0.04))
  }

  /// De naam zonder extensie; een geplakte afbeelding heeft geen naam.
  private var titel: String {
    let n = (stuk.naam as NSString).deletingPathExtension
    return n.isEmpty ? (stuk.pdf ? "PDF" : L("Afbeelding", "Image")) : n
  }

  private var soort: String {
    if stuk.afschrift != nil { return L("Afschrift", "Statement") }
    if stuk.pdf { return stuk.paginas == 1 ? "PDF" : L("PDF · \(stuk.paginas) pagina's", "PDF · \(stuk.paginas) pages") }
    return L("Afbeelding", "Image")
  }
}
