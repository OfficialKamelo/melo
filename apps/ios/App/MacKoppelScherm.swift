// Mac koppelen op de iPhone (17 nov 2026, mockup aan de maker: camera met kader "Mac koppelen", daarna "Gekoppeld"). Scan
// de QR-code op je Mac (Instellingen › iPhone); de iPhone stuurt via je wifi zijn publieke sleutels (Gedeeld/MacLijnNet.swift).
// De sleutel waarmee de iPhone een taak voor de Mac tekent, zit in de Secure Enclave en werkt alleen na Face ID
// (SecureEnclaveSleutel in Gedeeld/Taakvoorstel.swift); de Mac krijgt alleen de publieke helft.
import SwiftUI
import VisionKit
import CryptoKit

/// De akkoordsleutel van deze iPhone: in de Secure Enclave, bewaard als versleutelde blob (dataRepresentation) via Sleutelkast.
enum IPhoneAkkoord {
  static func sleutel() throws -> SecureEnclaveSleutel {
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: KoppelOpslag.dienst,
                            kSecAttrAccount as String: "akkoordsleutel", kSecReturnData as String: true]
    var uit: CFTypeRef?
    if Sleutelkast.kopieer(q as CFDictionary, &uit) == errSecSuccess, let d = uit as? Data { return try SecureEnclaveSleutel(bewaard: d) }
    let s = try SecureEnclaveSleutel()
    Sleutelkast.voegToe([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: KoppelOpslag.dienst,
                         kSecAttrAccount as String: "akkoordsleutel", kSecValueData as String: s.sleutel.dataRepresentation,
                         kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly] as CFDictionary)
    return s
  }
}

@MainActor
final class MacKoppelStand: ObservableObject {
  enum Stap: Equatable { case begin, scannen, bezig, klaar(String), fout(String) }
  @Published var stap: Stap = .begin
  @Published var macs: [GekoppeldToestel] = KoppelOpslag.toestellen()

  func gescand(_ tekst: String) {
    guard stap == .scannen else { return }
    switch KoppelCode.lees(tekst) {
    case .failure(let f): stap = .fout(f.zin)
    case .success(let c):
      stap = .bezig
      Task {
        do {
          guard SecureEnclave.isAvailable else { throw KoppelFout.kapot }
          let akkoord = try IPhoneAkkoord.sleutel()
          let mac = try await IPhoneLijn.koppel(c, iphone: KoppelOpslag.toestelID(), naam: UIDevice.current.name,
                                                vast: KoppelOpslag.lijnsleutel(), akkoord: akkoord.publiek)
          KoppelOpslag.bewaar(mac)
          macs = KoppelOpslag.toestellen()
          stap = .klaar(mac.naam)
        } catch let f as KoppelFout { stap = .fout(f.zin) } catch {
          stap = .fout(L("Je Mac is niet gevonden. Staan ze op dezelfde wifi?", "Your Mac wasn't found. Are they on the same Wi-Fi?", "Dein Mac wurde nicht gefunden. Sind beide im selben WLAN?"))
        }
      }
    }
  }

  func ontkoppel(_ m: GekoppeldToestel) {
    Task { if let l = try? await IPhoneLijn.open(naar: m, iphone: KoppelOpslag.toestelID(), vast: KoppelOpslag.lijnsleutel()) { try? await l.stuur(.ontkoppel); await l.sluit() } }
    KoppelOpslag.ontkoppel(m.id)
    macs = KoppelOpslag.toestellen()
  }
}

// Mockup versie 2 (17 nov: "meer melo design"): kaarten op grijs met ronde kameleon-iconen, de zwarte knop, de Melo-bol.
struct MacKoppelScherm: View {
  @StateObject private var s = MacKoppelStand()
  var body: some View {
    InstPaginaScherm(titel: L("Mac koppelen", "Pair Mac", "Mac koppeln")) {
      InstKaart(voet: L("Op je Mac: Melo › Instellingen › iPhone › Koppel iPhone.", "On your Mac: Melo › Settings › iPhone › Pair iPhone.", "Auf deinem Mac: Melo › Einstellungen › iPhone › iPhone koppeln.")) {
        if s.macs.isEmpty {
          InstRijInhoud(icoon: "laptopcomputer", tint: InstKleur.teal, titel: L("Nog geen Mac", "No Mac yet", "Noch kein Mac")) { EmptyView() }
        }
        ForEach(s.macs, id: \.id) { m in
          InstRijInhoud(icoon: "laptopcomputer", tint: InstKleur.teal, titel: m.naam, waarde: L("Via wifi", "Over Wi-Fi", "Über WLAN")) {
            Button(L("Ontkoppel", "Unpair", "Entkoppeln"), role: .destructive) { s.ontkoppel(m) }
          }
        }
      }
      Button { s.stap = .scannen } label: {
        Text(s.macs.isEmpty ? L("Scan de code", "Scan the code", "Code scannen") : L("Nog een Mac koppelen", "Pair another Mac", "Weiteren Mac koppeln"))
          .modifier(ZwarteKnop(breed: true))
      }
      .buttonStyle(.plain).padding(.top, Ruimte.sectie)
      .accessibilityIdentifier("macKoppelen")
    }
    .fullScreenCover(isPresented: Binding(get: { s.stap != .begin }, set: { if !$0 { s.stap = .begin } })) { KoppelCamera(s: s) }
  }
}

/// Camera met kader, daarna Gekoppeld (of wat er misging).
private struct KoppelCamera: View {
  @ObservedObject var s: MacKoppelStand
  var body: some View {
    switch s.stap {
    case .klaar(let naam):
      VStack(spacing: 14) {
        Spacer()
        MeloOrb(stand: .klaar, grootte: 84)
        Text(L("Gekoppeld", "Paired", "Gekoppelt")).font(.system(size: meeschalend(22), weight: .semibold)).padding(.top, 6)
        Text(L("\(naam) doet nu taken die jij hier goedkeurt", "\(naam) now does tasks you approve here", "\(naam) erledigt jetzt Aufgaben, die du hier bestätigst"))
          .font(.system(size: meeschalend(15))).multilineTextAlignment(.center).foregroundStyle(.secondary).padding(.horizontal, 28)
        Spacer()
        Button { s.stap = .begin } label: { Text(L("Klaar", "Done", "Fertig")).modifier(ZwarteKnop(breed: true)) }
          .buttonStyle(.plain).padding(.horizontal, Ruimte.groep).padding(.bottom, 24)
      }
      .background(Color(.systemGroupedBackground))
    case .fout(let zin):
      VStack(spacing: 14) {
        Spacer()
        MeloOrb(stand: .wacht, grootte: 64)
        Text(zin).font(.system(size: meeschalend(16))).multilineTextAlignment(.center).padding(.horizontal, 28)
        Spacer()
        Button { s.stap = .scannen } label: { Text(L("Opnieuw scannen", "Scan again", "Erneut scannen")).modifier(ZwarteKnop(breed: true)) }
          .buttonStyle(.plain).padding(.horizontal, Ruimte.groep)
        Button(L("Sluit", "Close", "Schließen")) { s.stap = .begin }.foregroundStyle(.secondary).padding(.bottom, 24)
      }
      .background(Color(.systemGroupedBackground))
    default:
      ZStack(alignment: .bottom) {
        if DataScannerViewController.isSupported, DataScannerViewController.isAvailable {
          QRScanner { s.gescand($0) }.ignoresSafeArea()
        } else {
          Color.black.ignoresSafeArea()
          Text(L("De camera is niet beschikbaar. Geef Melo toegang in Instellingen › Melo › Camera.", "The camera isn't available. Allow access in Settings › Melo › Camera.", "Die Kamera ist nicht verfügbar. Erlaube den Zugriff unter Einstellungen › Melo › Kamera."))
            .foregroundStyle(.white).multilineTextAlignment(.center).padding(28).frame(maxHeight: .infinity)
        }
        RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(.white, lineWidth: 3).frame(width: 230, height: 230).frame(maxHeight: .infinity)
        VStack(spacing: 8) {
          MeloOrb(stand: s.stap == .bezig ? .denkt : .rust, grootte: 30)
          Text(L("Mac koppelen", "Pair Mac", "Mac koppeln")).font(.system(size: meeschalend(17), weight: .semibold))
          Text(L("Richt op de code op je Mac", "Point at the code on your Mac", "Richte die Kamera auf den Code auf deinem Mac")).font(.system(size: meeschalend(14))).opacity(0.8)
        }
        .foregroundStyle(.white).padding(.bottom, 44)
        .frame(maxWidth: .infinity).background(LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
      }
      .overlay(alignment: .topLeading) {
        Button { s.stap = .begin } label: { Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).frame(width: 36, height: 36).glassEffect(.regular.interactive(), in: Circle()) }
          .foregroundStyle(.white).padding(16).accessibilityLabel(L("Sluit", "Close", "Schließen"))
      }
    }
  }
}

/// VisionKit-scanner voor één QR-code.
private struct QRScanner: UIViewControllerRepresentable {
  let gevonden: (String) -> Void
  func makeUIViewController(context: Context) -> DataScannerViewController {
    let v = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])], qualityLevel: .balanced,
                                      isHighlightingEnabled: false)
    v.delegate = context.coordinator
    try? v.startScanning()
    return v
  }
  func updateUIViewController(_ v: DataScannerViewController, context: Context) {}
  func makeCoordinator() -> Coordinator { Coordinator(gevonden) }
  final class Coordinator: NSObject, DataScannerViewControllerDelegate {
    let gevonden: (String) -> Void
    init(_ g: @escaping (String) -> Void) { gevonden = g }
    func dataScanner(_ d: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
      for case .barcode(let b) in items { if let t = b.payloadStringValue { gevonden(t); return } }
    }
  }
}
