// iPhone koppelen op de Mac (17 nov 2026, mockup aan de maker: Instellingen › iPhone, "Koppel iPhone", QR die 2 minuten en
// één keer werkt). De Mac luistert alleen op je lokale netwerk (Bonjour, MacLijnNet.swift) en alleen als er een code open
// staat of een iPhone gekoppeld is. Wat over de lijn binnenkomt, voert de Mac alleen uit met jouw getekende tik
// (MacUitvoerder.keur); het echte uitvoeren hangt de takenmotor (stap 3) aan `uitvoerder`.
import SwiftUI
import CoreImage.CIFilterBuiltins
import CryptoKit

@MainActor
final class IPhoneKoppeling: ObservableObject {
  static let gedeeld = IPhoneKoppeling()

  @Published private(set) var toestellen: [GekoppeldToestel] = []
  @Published private(set) var code: KoppelCode?
  @Published private(set) var luistert = false
  @Published var melding: String?

  /// Voert een goedgekeurd voorstel uit en geeft de stand terug (TaakToestand.rawValue, referentie). Nil: nog geen uitvoerder
  /// op deze Mac (de takenmotor sluit hier aan).
  var uitvoerder: ((Actievoorstel) async -> (String, String?))?

  private var server: MacLijnServer?
  private var gebruikt = Set<String>()
  private var lijnen: [String: OpenLijn] = [:]

  private init() {}

  var macNaam: String { Host.current().localizedName ?? "Mac" }

  /// Bij het starten van de app: luisteren als er een iPhone gekoppeld is.
  func start() {
    toestellen = KoppelOpslag.toestellen()
    if !toestellen.isEmpty { luister() }
  }

  private func luister() {
    guard server == nil else { return }
    let k = KoppelMac(id: KoppelOpslag.toestelID(), naam: macNaam, lijnsleutel: KoppelOpslag.lijnsleutel())
    let s = MacLijnServer(koppel: k, vast: P256KeyAgreementPrivaat(sleutel: KoppelOpslag.lijnsleutel()))
    s.gekoppeld = { t in Task { @MainActor in IPhoneKoppeling.gedeeld.nieuw(t) } }
    s.lijnOpen = { l in Task { @MainActor in IPhoneKoppeling.gedeeld.volg(l) } }
    do { _ = try s.start(); server = s; luistert = true }
    catch { melding = KoppelFout.kapot.zin }
  }

  private func stopLuisteren() { server?.stop(); server = nil; luistert = false }

  /// "Koppel iPhone": een nieuwe code van 2 minuten.
  func maakCode() {
    luister()
    guard let s = server else { return }
    code = s.koppel.nieuweCode()
    Task { [vervalt = code?.vervalt] in
      try? await Task.sleep(for: .seconds(max(0, (vervalt ?? .now).timeIntervalSinceNow) + 0.5))
      if self.code?.vervalt == vervalt { self.annuleer() }
    }
  }

  func annuleer() {
    server?.koppel.stop(); code = nil
    if toestellen.isEmpty { stopLuisteren() }
  }

  private func nieuw(_ t: GekoppeldToestel) {
    KoppelOpslag.bewaar(t)
    toestellen = KoppelOpslag.toestellen()
    code = nil
  }

  func ontkoppel(_ t: GekoppeldToestel) {
    Task { try? await lijnen[t.id]?.stuur(.ontkoppel); await lijnen[t.id]?.sluit() }
    lijnen[t.id] = nil
    KoppelOpslag.ontkoppel(t.id)
    toestellen = KoppelOpslag.toestellen()
    if toestellen.isEmpty, code == nil { stopLuisteren() }
  }

  /// Berichten van een iPhone, tot de verbinding dicht gaat.
  private func volg(_ l: OpenLijn) {
    lijnen[l.ander] = l
    Task {
      while let b = try? await l.lees() {
        switch b {
        case .ping: try? await l.stuur(.pong)
        case .ontkoppel:
          KoppelOpslag.ontkoppel(l.ander); toestellen = KoppelOpslag.toestellen(); await l.sluit(); return
        case .voorstel(let v, let a):
          guard let t = toestellen.first(where: { $0.id == l.ander }) else { await l.sluit(); return }
          let mac = KoppelOpslag.toestelID()
          let oordeel = MacUitvoerder.keur(v, a, van: t, mac: mac, gebruikt: gebruikt)
          guard oordeel == .goed else { try? await l.stuur(.stand(taakID: v.taakID, toestand: TaakToestand.mislukt.rawValue, extern: nil)); continue }
          gebruikt.insert(v.nonce)
          try? await l.stuur(.stand(taakID: v.taakID, toestand: TaakToestand.bezig.rawValue, extern: nil))
          let (stand, ref) = await uitvoerder?(v) ?? (TaakToestand.mislukt.rawValue, nil)
          try? await l.stuur(.stand(taakID: v.taakID, toestand: stand, extern: ref))
        case .klaar, .pong, .stand: break
        }
      }
      lijnen[l.ander] = nil
    }
  }

  static func qr(_ tekst: String) -> NSImage? {
    let f = CIFilter.qrCodeGenerator()
    f.message = Data(tekst.utf8); f.correctionLevel = "Q"   // Q: de bol in het midden mag erover
    guard let uit = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
          let cg = CIContext().createCGImage(uit, from: uit.extent) else { return nil }
    return NSImage(cgImage: cg, size: NSSize(width: uit.extent.width, height: uit.extent.height))
  }
}

// MARK: - Instellingen › iPhone (mockup versie 2, 17 nov: "meer melo design")

struct InstIPhone: View {
  @ObservedObject private var k = IPhoneKoppeling.gedeeld
  var body: some View {
    Section {
      if k.toestellen.isEmpty {
        InstRij(titel: "iPhone", uitleg: L("Koppel met één scan", "Pair with one scan", "Mit einem Scan koppeln")) {
          Button(L("Koppel iPhone", "Pair iPhone", "iPhone koppeln")) { k.maakCode() }
            .buttonStyle(PilKnop(vol: true)).disabled(k.code != nil)
        }
      }
      ForEach(k.toestellen, id: \.id) { t in
        InstRij(titel: t.naam, regel: L("Gekoppeld, via wifi", "Paired, over Wi-Fi", "Gekoppelt, über WLAN")) {
          Button(L("Ontkoppel", "Unpair", "Entkoppeln"), role: .destructive) { k.ontkoppel(t) }.buttonStyle(RandKnop())
        }
      }
    } footer: {
      Text(L("Elke taak vraagt nog steeds jouw tik op de iPhone.", "Every task still needs your tap on the iPhone.", "Jede Aufgabe braucht weiter deinen Tipp auf dem iPhone."))
        .font(.system(size: 11)).foregroundStyle(.secondary)
    }
    .sheet(isPresented: Binding(get: { k.code != nil }, set: { if !$0 { k.annuleer() } })) { KoppelBlad() }
  }
}

/// Het blad met de QR-code: de Melo-bol bovenaan en midden in de code.
struct KoppelBlad: View {
  @ObservedObject private var k = IPhoneKoppeling.gedeeld
  var body: some View {
    VStack(spacing: 11) {
      MeloOrb(stand: .rust, grootte: 38)
      Text(L("Scan met Melo op je iPhone", "Scan with Melo on your iPhone", "Mit Melo auf deinem iPhone scannen")).font(.system(size: 17, weight: .semibold))
      Text(L("Melo › Instellingen › Mac koppelen", "Melo › Settings › Pair Mac", "Melo › Einstellungen › Mac koppeln"))
        .font(.system(size: 13)).foregroundStyle(.secondary)
      if let c = k.code, let qr = IPhoneKoppeling.qr(c.tekst) {
        ZStack {
          Image(nsImage: qr).interpolation(.none).resizable().frame(width: 168, height: 168)
          // Code van niveau Q (25 % herstel): de bol in het midden (±2 % van de code) leest hij erdoorheen.
          MeloOrb(stand: .rust, grootte: 26).padding(4).background(Circle().fill(.white))
        }
        .padding(10).background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
          let s = max(0, Int(c.vervalt.timeIntervalSince(ctx.date)))
          Text(L("Werkt nog \(s / 60):\(String(format: "%02d", s % 60)) · één keer", "Valid for \(s / 60):\(String(format: "%02d", s % 60)) · once", "Gültig noch \(s / 60):\(String(format: "%02d", s % 60)) · einmal"))
            .font(.system(size: 12).monospacedDigit()).foregroundStyle(.secondary)
        }
      }
      Button(L("Annuleer", "Cancel", "Abbrechen")) { k.annuleer() }.buttonStyle(RandKnop()).keyboardShortcut(.cancelAction)
    }
    .padding(24).frame(width: 300)
  }
}
