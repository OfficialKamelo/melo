// Een afbeelding bij je vraag (22 okt 2026: "als ik een afbeelding heb of screenshot etc, dat ik dat allemaal aan
// melo kan vragen"): kiezen uit Foto's, een foto maken of plakken, met de + naast het invoerveld. De afbeelding blijft op
// de iPhone: de app leest hem met Vision (Gedeeld/Beeld.swift) en geeft alleen wat erin staat aan de AI van Apple.
// Foto's kiezen gaat via de kiezer van iOS: Melo krijgt alleen de foto die jij aantikt, geen toegang tot je bibliotheek.
// Top 5 (22 okt, onderdeel 2): ook een document van meer pagina's. Meer foto's tegelijk, de documentscanner (VisionKit) en een
// PDF uit Bestanden. Lezen: Gedeeld/Documenten.swift en BijlageLezen.swift.
import SwiftUI
import TipKit
import PhotosUI
import UIKit
import VisionKit
import UniformTypeIdentifiers
import PDFKit

/// De afbeelding of het document dat klaarstaat voor het volgende bericht.
@MainActor final class Bijlage: ObservableObject {
  /// Foto's of gescande pagina's, in volgorde.
  @Published private(set) var beelden: [Data] = []
  /// Een PDF uit Bestanden, met zijn bestandsnaam.
  @Published private(set) var pdf: (data: Data, naam: String)?
  /// Een bankafschrift (.csv), al uitgerekend door Gedeeld/Budget.swift.
  @Published private(set) var afschrift: Budget.Overzicht?
  /// Uit de scanner, een PDF of meer foto's: altijd als document lezen.
  @Published private(set) var document = false
  @Published private(set) var miniatuur: UIImage?
  /// De app leest de afbeelding (een halve seconde tot een seconde; een document van meer pagina's langer).
  @Published var leest = false
  /// "Pagina 2 van 4" terwijl de app een document leest of samenvat.
  @Published var voortgang: String?
  /// De kaart "Lees een brief of rekening" op het startscherm: de bestandskiezer openen (BijlageKnop kijkt hiernaar).
  @Published var kiesBestand = false
  /// "Lees een brief" in de eerste start (App/EersteStart.swift): meteen de documentscanner (zonder scanner: de bestandskiezer).
  @Published var scan = false
  /// Een opname uit Bestanden (Gedeeld/Opname.swift), als kopie in de eigen tijdelijke map van de app.
  @Published private(set) var opname: URL?

  var heeftIets: Bool { !beelden.isEmpty || pdf != nil || afschrift != nil || opname != nil }
  /// Eén gewone foto: die leest Beeld.swift, zoals sinds 22 okt (met formules). Veel tekst erop: dan toch als document.
  var data: Data? { beelden.count == 1 && !document ? beelden[0] : nil }
  /// Zoveel pagina's (een PDF: nog onbekend tot hij gelezen is, dan 0).
  var aantal: Int { beelden.count }

  func zet(_ d: Data) { zet([d], document: false) }
  func zet(_ lijst: [Data], document: Bool) {
    let lijst = Array(lijst.prefix(Documenten.maxPaginas))
    guard let eerste = lijst.first, let klein = Beeld.miniatuur(eerste), let m = UIImage(data: klein) else { return }
    beelden = lijst; pdf = nil; self.document = document || lijst.count > 1; miniatuur = m
  }
  func zetPDF(_ d: Data, naam: String) {
    guard let doc = PDFDocument(data: d), let p = doc.page(at: 0), let cg = Documenten.plaatje(p, maat: 640) else { return }
    beelden = []; pdf = (d, naam); document = true; miniatuur = UIImage(cgImage: cg)
  }
  func zetAfschrift(_ o: Budget.Overzicht) {
    beelden = []; pdf = nil; document = true; afschrift = o
    // Een vierkant tegeltje met het symbool in het midden (een los symbool werd opgeblazen tot een wazige vlek).
    let maat = CGSize(width: 160, height: 160)
    miniatuur = UIGraphicsImageRenderer(size: maat).image { _ in
      UIColor.secondarySystemBackground.setFill(); UIBezierPath(rect: CGRect(origin: .zero, size: maat)).fill()
      let teken = UIImage(systemName: "chart.bar.doc.horizontal", withConfiguration: UIImage.SymbolConfiguration(pointSize: 64, weight: .regular))?
        .withTintColor(.systemBlue, renderingMode: .alwaysOriginal)
      if let teken { teken.draw(in: CGRect(x: (maat.width - teken.size.width) / 2, y: (maat.height - teken.size.height) / 2, width: teken.size.width, height: teken.size.height)) }
    }
  }
  /// Een opname: kopiëren (de toegang tot het bestand van Bestanden stopt na het kiezen) en een tegeltje met een golf.
  func zetOpname(_ bron: URL) {
    let map = FileManager.default.temporaryDirectory.appending(path: "Melo-opname/\(UUID().uuidString)", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    let doel = map.appending(path: bron.lastPathComponent)
    guard (try? FileManager.default.copyItem(at: bron, to: doel)) != nil else { return }
    beelden = []; pdf = nil; afschrift = nil; document = true; opname = doel
    let maat = CGSize(width: 160, height: 160)
    miniatuur = UIGraphicsImageRenderer(size: maat).image { _ in
      UIColor.secondarySystemBackground.setFill(); UIBezierPath(rect: CGRect(origin: .zero, size: maat)).fill()
      let teken = UIImage(systemName: "waveform", withConfiguration: UIImage.SymbolConfiguration(pointSize: 64, weight: .regular))?
        .withTintColor(.systemBlue, renderingMode: .alwaysOriginal)
      if let teken { teken.draw(in: CGRect(x: (maat.width - teken.size.width) / 2, y: (maat.height - teken.size.height) / 2, width: teken.size.width, height: teken.size.height)) }
    }
  }
  func weg() {
    if let o = opname { try? FileManager.default.removeItem(at: o.deletingLastPathComponent()) }
    beelden = []; pdf = nil; afschrift = nil; opname = nil; document = false; miniatuur = nil; leest = false; voortgang = nil
  }
}

/// De + links in het invoerveld.
struct BijlageKnop: View {
  @ObservedObject var bijlage: Bijlage
  let kan: Bool
  @State private var fotos = false
  @State private var gekozen: [PhotosPickerItem] = []
  @State private var camera = false
  @State private var scanner = false
  @State private var bestand = false

  var body: some View {
    Menu {
      Button { fotos = true } label: { Label(L("Kies foto's", "Choose photos", "Fotos auswählen"), systemImage: "photo.on.rectangle") }
      if UIImagePickerController.isSourceTypeAvailable(.camera) {
        Button { camera = true } label: { Label(L("Maak een foto", "Take a photo", "Foto aufnehmen"), systemImage: "camera") }
      }
      // De documentscanner van iOS: meer pagina's, recht en scherp. Niet in de simulator (geen camera).
      if VNDocumentCameraViewController.isSupported {
        Button { scanner = true } label: { Label(L("Scan een document", "Scan a document", "Dokument scannen"), systemImage: "doc.viewfinder") }
      }
      Button { bestand = true } label: { Label(L("Kies een bestand (PDF, bankafschrift)", "Choose a file (PDF, bank statement)", "Datei auswählen (PDF, Kontoauszug)"), systemImage: "doc.richtext") }
        .accessibilityIdentifier("kiesPDF")
      // hasImages kijkt alleen óf er een afbeelding is; iOS vraagt pas toestemming als je echt plakt.
      Button { plak() } label: { Label(L("Plak afbeelding", "Paste image", "Bild einfügen"), systemImage: "doc.on.clipboard") }
        .disabled(!UIPasteboard.general.hasImages)
    } label: {
      // 29 nov (canvas v106): een "+" in een ronde knop met een dunne rand.
      Image(systemName: "plus").font(.system(size: meeschalend(17), weight: .medium))
        .frame(width: 34, height: 34)
        .overlay(Circle().strokeBorder(Color.primary.opacity(0.15)))
    }
    .tint(.primary)   // zwart zoals de andere knoppen, niet het blauw van iOS
    .disabled(!kan)
    .accessibilityLabel(L("Afbeelding toevoegen", "Add image", "Bild hinzufügen"))
    .accessibilityIdentifier("bijlage")
    // Een lang bericht geplakt: dat kan ook als foto of pdf (App/Tips.swift). Weg zodra je iets toevoegt.
    .meloTip(BriefTip(), pijl: .bottom)
    .onChange(of: bijlage.heeftIets) { _, er in if er { BriefTip().invalidate(reason: .actionPerformed) } }
    .onChange(of: bijlage.kiesBestand) { _, k in if k { bestand = true; bijlage.kiesBestand = false } }
    .onChange(of: bijlage.scan) { _, k in
      guard k else { return }
      if VNDocumentCameraViewController.isSupported { scanner = true } else { bestand = true }
      bijlage.scan = false
    }
    // Meer foto's tegelijk (hooguit 10): de pagina's van een brief. Eén foto werkt zoals eerst.
    .photosPicker(isPresented: $fotos, selection: $gekozen, maxSelectionCount: Documenten.maxPaginas, selectionBehavior: .ordered, matching: .images)
    .onChange(of: gekozen) { _, items in
      guard !items.isEmpty else { return }
      Task {
        var lijst: [Data] = []
        for item in items { if let d = try? await item.loadTransferable(type: Data.self) { lijst.append(d) } }
        bijlage.zet(lijst, document: lijst.count > 1)
        gekozen = []
      }
    }
    .fullScreenCover(isPresented: $camera) { Camera { bijlage.zet($0) }.ignoresSafeArea() }
#if DEBUG
    // Proef (alleen Debug): `-pdfProef <pad>` zet een PDF klaar, voor screenshots in de simulator (de kiezer van Bestanden
    // laat zich daar slecht bedienen).
    .task { if let pad = Proef.waarde("-pdfProef").map(Proef.inCaches), let d = FileManager.default.contents(atPath: pad) { bijlage.zetPDF(d, naam: (pad as NSString).lastPathComponent) } }
    // `-afschriftProef "<pad>"`: een bankafschrift (.csv) klaarzetten (Gedeeld/Budget.swift).
    .task { if let pad = Proef.waarde("-afschriftProef").map(Proef.inCaches), let d = FileManager.default.contents(atPath: pad), let t = String(data: d, encoding: .utf8), let o = Budget.lees(t) { bijlage.zetAfschrift(o) } }
    // `-opnameProef "<pad>"`: een opname klaarzetten (Gedeeld/Opname.swift).
    .task { if let pad = Proef.waarde("-opnameProef").map(Proef.inCaches) { bijlage.zetOpname(URL(fileURLWithPath: pad)) } }
    // `-beeldProef "<pad>|<pad>"`: foto's klaarzetten (één foto zoals uit Foto's, meer als document). Een pad zonder / is
    // een bestand in Caches van de app: op een echte iPhone komt het daar met `devicectl device copy to` (praktijktoets 29 okt).
    .task {
      // Eén keer per start: met -losseVragen verschijnt deze knop bij elke vraag opnieuw.
      guard let p = Proef.waarde("-beeldProef"), !Proef.beeldGezet else { return }
      Proef.beeldGezet = true
      let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
      let d = p.split(separator: "|").compactMap { FileManager.default.contents(atPath: $0.hasPrefix("/") ? String($0) : caches.appending(path: String($0)).path) }
      if !d.isEmpty { bijlage.zet(d, document: d.count > 1) }
    }
#endif
    .fullScreenCover(isPresented: $scanner) { Scanner { bijlage.zet($0, document: true) }.ignoresSafeArea() }
    // Een PDF, een afbeelding of een bankafschrift (.csv) uit Bestanden. Alleen het bestand dat je kiest; Melo kopieert het niet.
    // Ook een opname (28 okt): een spraakmemo of opname uitschrijven en samenvatten, op de iPhone (Gedeeld/Opname.swift).
    // Ook een geëxporteerd WhatsApp-gesprek (13 nov, .zip of .txt; Gedeeld/WhatsAppExport.swift): dat gaat naar de chat.
    .fileImporter(isPresented: $bestand, allowedContentTypes: [.pdf, .image, .commaSeparatedText, .tabSeparatedText, .plainText, .zip] + Opname.soorten + MailLezen.soorten) { r in
      guard case .success(let url) = r else { return }
      let mag = url.startAccessingSecurityScopedResource()
      defer { if mag { url.stopAccessingSecurityScopedResource() } }
      let soort = UTType(filenameExtension: url.pathExtension)
      if soort?.conforms(to: .audio) == true { bijlage.zetOpname(url); return }
      guard let d = try? Data(contentsOf: url) else { return }
      // Een mail (.eml, 13 nov): naar de chat, die hem leest als een brief (App/MailLezen.swift).
      if MailLezen.isMail(url) || soort?.conforms(to: .text) == true, let m = Eml.lees(d) {
        NotificationCenter.default.post(name: .meloMail, object: m); return
      }
      if soort?.conforms(to: .zip) == true || soort?.conforms(to: .text) == true, let g = WhatsAppExport.lees(bestand: d, naam: url.lastPathComponent) {
        NotificationCenter.default.post(name: .meloWhatsAppGesprek, object: g); return
      }
      if soort?.conforms(to: .zip) == true { return }   // een andere zip: geen plaatje (review 13 nov)
      if soort?.conforms(to: .pdf) == true { bijlage.zetPDF(d, naam: url.lastPathComponent) }
      else if soort?.conforms(to: .text) == true || soort?.conforms(to: .commaSeparatedText) == true {
        if let t = String(data: d, encoding: .utf8) ?? String(data: d, encoding: .windowsCP1252), let o = Budget.lees(t) { bijlage.zetAfschrift(o) }
      }
      else { bijlage.zet(d) }
    }
  }

  private func plak() {
    guard let beeld = UIPasteboard.general.image, let d = beeld.pngData() else { return }
    bijlage.zet(d)
  }
}

/// Het plaatje boven het invoerveld, met ✕ om het weg te halen.
struct BijlageVoorbeeld: View {
  @ObservedObject var bijlage: Bijlage
  var body: some View {
    if let m = bijlage.miniatuur {
      HStack {
        ZStack(alignment: .topTrailing) {
          Image(uiImage: m).resizable().scaledToFill()
            .frame(width: 64, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color(.separator), lineWidth: 0.5))
            .overlay { if bijlage.leest { ProgressView().tint(.white).frame(width: 64, height: 64).background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 12, style: .continuous)) } }
            // Een document: hoeveel pagina's, of PDF.
            .overlay(alignment: .bottomLeading) {
              if bijlage.pdf != nil || bijlage.aantal > 1 {
                Text(bijlage.pdf != nil ? "PDF" : "\(bijlage.aantal)").font(.system(size: meeschalend(15), weight: .bold)).foregroundStyle(.white)
                  .padding(.horizontal, 6).frame(height: 18).background(Capsule().fill(.black.opacity(0.7))).padding(4)
              }
            }
          if !bijlage.leest {
            Button { withAnimation(Beweging.snel) { bijlage.weg() } } label: {
              Image(systemName: "xmark").font(.system(size: meeschalend(15), weight: .bold)).foregroundStyle(.white)
                .frame(width: 20, height: 20).background(Circle().fill(.black.opacity(0.7)))
            }
            .buttonStyle(.plain).offset(x: 6, y: -6)
            .accessibilityLabel(L("Afbeelding weghalen", "Remove image", "Bild entfernen"))
          }
        }
        // Lezen en samenvatten van een document duurt even: zeg waar de app is.
        if let v = bijlage.voortgang {
          Text(v).font(.system(size: meeschalend(15))).foregroundStyle(.secondary).padding(.leading, 6).accessibilityIdentifier("voortgang")
        }
        Spacer()
      }
      .padding(.horizontal, 18).padding(.top, 8)
      .transition(Beweging.komt(.scale(scale: 0.8, anchor: .bottomLeading).combined(with: .opacity)))
    }
  }
}

/// De camera van iOS (UIImagePickerController); alleen op een iPhone met camera, niet in de simulator.
private struct Camera: UIViewControllerRepresentable {
  let klaar: (Data) -> Void
  @Environment(\.dismiss) private var dicht
  func makeUIViewController(context: Context) -> UIImagePickerController {
    let c = UIImagePickerController()
    c.sourceType = .camera
    c.delegate = context.coordinator
    return c
  }
  func updateUIViewController(_ c: UIImagePickerController, context: Context) {}
  func makeCoordinator() -> Coordinator { Coordinator(self) }
  final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    let ouder: Camera
    init(_ ouder: Camera) { self.ouder = ouder }
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
      if let b = info[.originalImage] as? UIImage, let d = b.jpegData(compressionQuality: 0.9) { ouder.klaar(d) }
      ouder.dicht()
    }
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { ouder.dicht() }
  }
}

/// De documentscanner van iOS (VisionKit): pagina's recht en scherp, als JPEG. Alleen op een iPhone met camera.
private struct Scanner: UIViewControllerRepresentable {
  let klaar: ([Data]) -> Void
  @Environment(\.dismiss) private var dicht
  func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
    let c = VNDocumentCameraViewController()
    c.delegate = context.coordinator
    return c
  }
  func updateUIViewController(_ c: VNDocumentCameraViewController, context: Context) {}
  func makeCoordinator() -> Coordinator { Coordinator(self) }
  @MainActor final class Coordinator: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
    let ouder: Scanner
    init(_ ouder: Scanner) { self.ouder = ouder }
    func documentCameraViewController(_ c: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
      let n = min(scan.pageCount, Documenten.maxPaginas)
      ouder.klaar((0..<n).compactMap { scan.imageOfPage(at: $0).jpegData(compressionQuality: 0.85) })
      ouder.dicht()
    }
    func documentCameraViewControllerDidCancel(_ c: VNDocumentCameraViewController) { ouder.dicht() }
    func documentCameraViewController(_ c: VNDocumentCameraViewController, didFailWithError error: Error) { ouder.dicht() }
  }
}
