// Screenshots voor de Mac App Store (sh winkelfotos.sh): de echte schermen van Melo, met echte antwoorden van de AI van Apple
// (niets verzonnen), in een kader met één korte kop op een pastelverloop. 2880 × 1800 (16:10, wat App Store Connect vraagt).
// Draait in de sandbox, met de handtekening van Melo.app, zodat Instellingen → Privacy de echte plek van de sleutel toont.
// Het profiel is een voorbeeld (Sanne) in een tijdelijke kluis; je eigen Over jou wordt niet gelezen of veranderd. Zit niet in Melo.app.
#if WINKELFOTOS
import SwiftUI
import AppKit
import CryptoKit

@main @MainActor struct Winkelfotos {
  /// Het echte venster (verborgen titelbalk, verkeerslichtjes), als plaatje op 2× (Retina).
  static func venster<V: View>(_ v: V, _ grootte: CGSize) -> NSImage {
    let w = NSWindow(contentRect: CGRect(origin: .zero, size: grootte), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
    w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden
    w.appearance = NSAppearance(named: .aqua)
    w.contentView = NSHostingView(rootView: v.environment(\.controlActiveState, .key))
    w.setContentSize(grootte)
    let frame = w.contentView!.superview!
    frame.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(1.0))
    let rep = frame.bitmapImageRepForCachingDisplay(in: frame.bounds)!
    frame.cacheDisplay(in: frame.bounds, to: rep)
    let beeld = NSImage(size: grootte); beeld.addRepresentation(rep)
    return beeld
  }

  /// Een klein venster (Instellingen → Privacy) groter tonen, zodat het leesbaar is op de winkelpagina.
  static func groter(_ b: NSImage, _ f: CGFloat) -> NSImage { b.size = CGSize(width: b.size.width * f, height: b.size.height * f); return b }

  struct Kader: View {
    let kop: String, kleuren: [Color], beeld: NSImage
    var body: some View {
      ZStack(alignment: .top) {
        LinearGradient(colors: kleuren, startPoint: .topLeading, endPoint: .bottomTrailing)
        VStack(spacing: 44) {
          Text(kop).font(.system(size: 58, weight: .semibold)).tracking(-0.8).foregroundStyle(Color(white: 0.09))
            .multilineTextAlignment(.center)
          Image(nsImage: beeld).resizable().interpolation(.high).frame(width: beeld.size.width, height: beeld.size.height)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.black.opacity(0.08), lineWidth: 1))
            .shadow(color: .black.opacity(0.16), radius: 36, y: 16)
        }
        .padding(.top, 64)
      }
      .frame(width: 1440, height: 900)
    }
  }

  static func bewaar(_ v: some View, _ pad: String) {
    let r = ImageRenderer(content: v); r.scale = 2
    guard let cg = r.cgImage else { print("✗ \(pad)"); return }
    let rep = NSBitmapImageRep(cgImage: cg)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: pad))
    print("\(pad) (\(cg.width)×\(cg.height))")
  }

  /// Een echt antwoord: precies zoals in de app (Chat.send), wachten tot Melo klaar is. De AI van Apple antwoordt elke keer
  /// anders; we nemen het eerste antwoord dat bij Melo past (geen genummerde lijst, niet "ik kan je niet helpen"), hooguit
  /// vijf pogingen. Het antwoord zelf wordt nooit aangepast.
  static func vraag(_ c: Chat, _ t: String) {
    for poging in 1...5 {
      c.reset(); c.send(t)
      let tot = Date().addingTimeInterval(120)
      while (c.busy || c.msgs.last?.text.isEmpty == true) && Date() < tot { RunLoop.main.run(until: Date().addingTimeInterval(0.2)) }
      let a = c.msgs.last?.text ?? ""
      print("  vraag (\(poging)): \(t)\n  Melo: \(a)\n")
      let lijst = a.range(of: #"(?m)^\s*(\d+\.|[-•*]) "#, options: .regularExpression) != nil
      let weigert = a.lowercased().hasPrefix("i can") || a.lowercased().hasPrefix("ik kan")
      if !lijst && !weigert && a.count < 520 { return }
    }
  }

  static func main() {
    let app = NSApplication.shared; app.setActivationPolicy(.prohibited); app.appearance = NSAppearance(named: .aqua)
    let uit = FileManager.default.temporaryDirectory.appendingPathComponent("winkelfotos-\(MeloTaal.nu.rawValue)")
    try? FileManager.default.removeItem(at: uit)
    try! FileManager.default.createDirectory(at: uit, withIntermediateDirectories: true)
    let k = SymmetricKey(size: .bits256)
    Kluis.map = FileManager.default.temporaryDirectory.appendingPathComponent("melo-winkel-\(UUID().uuidString)"); Kluis.sleutel = { k }; Kluis.vergeetSleutel = {}

    let melo = Melo(geheugen: Geheugen(), bewaar: false)
    melo.geheugen.zetNaam("Sanne")
    melo.geheugen.zetOverJou(L("Ik ben 34 en werk als verpleegkundige, vaak in nachtdienst.", "I’m 34 and work as a nurse, often on night shifts."))
    [L("Mijn dochter heet Noor.", "My daughter is called Noor."), L("Ik krijg liever geen lange lijstjes.", "I prefer answers without long lists.")].forEach { melo.geheugen.onthoud($0) }

    // Drie echte gesprekken (het eerste is het grote, de andere staan in de zijbalk).
    let werk = Chat(geheugen: melo.geheugen)
    vraag(werk, L("Hoe vraag ik mijn leidinggevende om minder nachtdiensten?", "How do I ask my manager for fewer night shifts?"))
    let slaap = Chat(geheugen: melo.geheugen)
    vraag(slaap, L("Waarom slaap ik zo slecht na een nachtdienst?", "Why do I sleep so badly after a night shift?"))
    let noor = Chat(geheugen: melo.geheugen)
    vraag(noor, L("Noor slaapt slecht sinds we verhuisd zijn. Wat kan ik doen?", "Noor has been sleeping badly since we moved. What can I do?"))
    melo.gesprekken = [noor, slaap, werk]

    let maat = CGSize(width: 1040, height: 680)
    melo.keuze = .gesprek(noor.id)
    bewaar(Kader(kop: L("Houd het voor jezelf.", "Keep it yours."),
                 kleuren: [Color(red: 0.86, green: 0.92, blue: 1.0), Color(red: 0.95, green: 0.90, blue: 1.0)],
                 beeld: venster(Hoofd().environmentObject(melo), maat)), uit.appendingPathComponent("1-gesprek.png").path)
    melo.keuze = .overJou
    bewaar(Kader(kop: L("Melo leert je kennen. Op je Mac.", "Melo gets to know you. On your Mac."),
                 kleuren: [Color(red: 1.0, green: 0.91, blue: 0.86), Color(red: 1.0, green: 0.95, blue: 0.84)],
                 beeld: venster(Hoofd().environmentObject(melo), maat)), uit.appendingPathComponent("2-over-jou.png").path)
    let leeg = Melo(geheugen: melo.geheugen, bewaar: false)
    leeg.keuze = .gesprek(leeg.gesprekken[0].id)
    bewaar(Kader(kop: L("De AI van Apple, op je eigen Mac.", "Apple’s AI, on your own Mac."),
                 kleuren: [Color(red: 0.87, green: 0.97, blue: 0.91), Color(red: 0.88, green: 0.94, blue: 1.0)],
                 beeld: venster(Hoofd().environmentObject(leeg), maat)), uit.appendingPathComponent("3-start.png").path)
    bewaar(Kader(kop: L("Geen account. Geen server.", "No account. No server."),
                 kleuren: [Color(red: 0.93, green: 0.90, blue: 1.0), Color(red: 1.0, green: 0.90, blue: 0.94)],
                 beeld: groter(venster(InstPrivacy().environmentObject(melo).padding(.top, 28), CGSize(width: 520, height: 430)), 1.45)), uit.appendingPathComponent("4-privacy.png").path)
    try? FileManager.default.removeItem(at: Kluis.map)
    print("Klaar: \(uit.path)")
    exit(0)
  }
}
#endif
