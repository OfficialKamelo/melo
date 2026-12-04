// De geheugenkaart met inzoomen (canvas v185, 1 dec 2026: "ik wil ook gwn makkelijk in kunnen zoomen", "oke zet erop op
// mac en iphone"). Drie lagen: Alles = jij in het midden met zes groepen (foto, naam, aantal); tik een groep = inzoomen, de andere
// groepen gaan weg en de onderwerpen verschijnen (GeheugenOnderwerpen); tik een onderwerp = verder inzoomen, de zes belangrijkste
// dingen als leesbare pillen plus "+N meer · Bekijk in de lijst". Nooit meer dan zo'n 30 dingen tegelijk op het scherm: wat niet
// in deze laag hoort, wordt niet getekend. Knijpen, scrollen, slepen, +/−/passend rechtsonder, dubbeltik of Esc = één laag
// omhoog, kruimelpad linksboven. Beweging: veer 0,55 s; met Minder beweging alleen vervagen. Paneel: Mac rechts, iPhone onderaan.
// Zelfde bestand op de Mac en de iPhone.
import SwiftUI

struct GeheugenZoomKaart: View {
  let feiten: [KaartFeit]
  let naam: String
  var mac = false
  /// Vergeet met Zet terug (GeheugenNieuw doet de toast).
  let vergeet: (KaartFeit) -> Void
  /// "Bekijk in de lijst": de groep in de lijst.
  let naarLijst: (GeheugenGroep) -> Void

  @State private var groep: GeheugenGroep? = Self.proefLaag >= 1 ? .werk : nil
  @State private var onderwerp: Int? = Self.proefLaag >= 2 ? 0 : nil
  /// Proef -kaartLaag 1 of 2 (alleen Debug): meteen in Werk (en het eerste onderwerp), voor schermafdrukken.
  static var proefLaag: Int {
#if DEBUG
    CommandLine.arguments.firstIndex(of: "-kaartLaag").flatMap { CommandLine.arguments.dropFirst($0 + 1).first }.flatMap(Int.init) ?? 0
#else
    0
#endif
  }
  @State private var gekozen: UUID?
  @State private var extra: CGFloat = 1
  @State private var knijp: CGFloat = 1
  @State private var pan: CGSize = .zero
  @State private var sleep: CGSize = .zero
  @FocusState private var focus: Bool
  @Environment(\.accessibilityReduceMotion) private var rustig

  private let inkt = MeloKleur.paar(0x1D1D1F, 0xF5F5F7)
  private let grijs = MeloKleur.paar(0x6E6E73, 0xA1A1A6)
  private let vlak = MeloKleur.paar(0xF5F5F7, 0x1C1C1E)
  private let kaartVlak = MeloKleur.paar(0xFFFFFF, 0x1C1C1E)
  private let lijn = MeloKleur.paar(0xE5E5EA, 0x38383A)

  // De wereld: 920 × 728, jij in het midden, de groepen op een zeshoek (zoals het canvas).
  private static let wereld = CGSize(width: 920, height: 728)
  private static let midden = CGPoint(x: 460, y: 364)
  private static let k1: CGFloat = 2.4, k2: CGFloat = 5.5

  private func kleur(_ g: GeheugenGroep) -> Color { Color(red: Double((g.hex >> 16) & 0xFF) / 255, green: Double((g.hex >> 8) & 0xFF) / 255, blue: Double(g.hex & 0xFF) / 255) }
  private func hoek(_ g: GeheugenGroep) -> Double { Double(GeheugenGroep.opScherm.firstIndex(of: g) ?? 0) * 60 - 90 }
  private func plek(_ g: GeheugenGroep) -> CGPoint {
    let h = hoek(g) * .pi / 180
    return CGPoint(x: Self.midden.x + 247.5 * cos(h), y: Self.midden.y + 247.5 * sin(h))
  }
  private func plek(onderwerp j: Int, van n: Int, in g: GeheugenGroep) -> CGPoint {
    let p = plek(g), h = (hoek(g) + 360 * Double(j) / Double(max(n, 1))) * .pi / 180
    return CGPoint(x: p.x + 72 * cos(h), y: p.y + 72 * sin(h))
  }

  // MARK: gegevens (één keer per beeld)

  private func dingen(_ g: GeheugenGroep) -> [GeheugenOnderwerpen.Ding] {
    feiten.filter { GeheugenIndeling.van($0.tekst) == g }.map { .init(id: $0.id, tekst: $0.tekst, datum: $0.datum, bron: $0.bron) }
  }
  private var telling: [GeheugenGroep: Int] { var t: [GeheugenGroep: Int] = [:]; for f in feiten { t[GeheugenIndeling.van(f.tekst), default: 0] += 1 }; return t }

  var body: some View {
    let t = telling
    let groepen = GeheugenGroep.opScherm.filter { (t[$0] ?? 0) > 0 }
    let alleDingen = groep.map(dingen) ?? []
    let onderwerpen = groep == nil ? [] : GeheugenOnderwerpen.maak(alleDingen)
    HStack(spacing: 0) {
      GeometryReader { geo in
        let maat = geo.size
        let pas = min(maat.width / Self.wereld.width, maat.height / Self.wereld.height) * 0.92
        let (focusPunt, k) = camera(onderwerpen: onderwerpen)
        let schaal = pas * k * extra * knijp
        let naarScherm = { (p: CGPoint) -> CGPoint in
          CGPoint(x: (p.x - focusPunt.x) * schaal + maat.width / 2 + pan.width + sleep.width,
                  y: (p.y - focusPunt.y) * schaal + maat.height / 2 + pan.height + sleep.height)
        }
        ZStack {
          Color.clear.contentShape(.rect)
            .onTapGesture(count: 2) { omhoog() }
          // Lijnen van jij naar de groepen (alleen in Alles), en van de groep naar zijn onderwerpen.
          Path { pad in
            if groep == nil {
              for g in groepen { pad.move(to: naarScherm(Self.midden)); pad.addLine(to: naarScherm(plek(g))) }
            } else if let g = groep, onderwerp == nil {
              for j in onderwerpen.indices { pad.move(to: naarScherm(plek(g))); pad.addLine(to: naarScherm(plek(onderwerp: j, van: onderwerpen.count, in: g))) }
            }
          }
          .stroke(lijn, lineWidth: 1)

          if groep == nil {
            VStack(spacing: Spacing.xs4) {
              StrakFoto(nummer: StrakGezinStand.jouwFoto, maat: 56, eigen: StrakGezinStand.jouwEigen)
              Text(strakJouwNaam.isEmpty ? L("Jij", "You") : strakJouwNaam).font(.system(size: 13, weight: .semibold))
            }
            .position(naarScherm(Self.midden)).transition(.opacity)
          }
          // De groepen: in Alles allemaal, ingezoomd alleen de eigen (en die alleen zolang er geen onderwerp open is).
          ForEach(groepen) { g in
            if groep == nil || (groep == g && onderwerp == nil) {
              groepBol(g, aantal: t[g] ?? 0, klein: groep == g)
                .position(naarScherm(plek(g)))
                .transition(.opacity)
            }
          }
          // De onderwerpen van de open groep.
          if let g = groep {
            ForEach(Array(onderwerpen.enumerated()), id: \.offset) { j, o in
              if onderwerp == nil || onderwerp == j {
                onderwerpBol(o, kleur: kleur(g), open: onderwerp == j) { kies(onderwerp: j) }
                  .position(naarScherm(plek(onderwerp: j, van: onderwerpen.count, in: g)))
                  .transition(.opacity)
              }
            }
            // De dingen van het open onderwerp: de zes belangrijkste, plus "meer".
            if let j = onderwerp, j < onderwerpen.count {
              let o = onderwerpen[j]
              let leden = alleDingen.filter { o.ids.contains($0.id) }
              let top = GeheugenOnderwerpen.top(leden)
              let centrum = naarScherm(plek(onderwerp: j, van: onderwerpen.count, in: g))
              let n = top.count + (leden.count > top.count ? 1 : 0)
              // Mac: links en rechts om het onderwerp, om en om (ellips zonder overlap); iPhone: één kolom eronder.
              let plekPil = { (i: Int) -> CGPoint in
                if mac {
                  let rijen = (n + 1) / 2, rij = i / 2
                  let y = rijen <= 1 ? 0 : (CGFloat(rij) / CGFloat(rijen - 1) - 0.5) * min(maat.height * 0.6, 340)
                  let x = (i % 2 == 0 ? -1 : 1) * min(maat.width * 0.27, 220) * (1 - 0.25 * abs(y) / 170)
                  return CGPoint(x: centrum.x + x, y: centrum.y + y)
                }
                return CGPoint(x: maat.width / 2, y: centrum.y + 64 + CGFloat(i) * min(52, (maat.height / 2 - 80) / CGFloat(max(n, 1))))
              }
              ForEach(Array(top.enumerated()), id: \.element.id) { i, d in
                pil(d.tekst, aan: gekozen == d.id) { withAnimation(beweging) { gekozen = d.id } }
                  .position(plekPil(i))
                  .transition(.opacity)
              }
              if leden.count > top.count {
                pil(L("+\(GeheugenOnderwerpen.tal(leden.count - top.count)) meer · Bekijk in de lijst", "+\(GeheugenOnderwerpen.tal(leden.count - top.count)) more · See in the list"), aan: false, zacht: true) { naarLijst(g) }
                  .position(plekPil(top.count))
                  .transition(.opacity)
              }
            }
          }
        }
        .frame(width: maat.width, height: maat.height)
        .clipped()
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: 4).onChanged { sleep = $0.translation }.onEnded { v in
          pan.width += v.translation.width; pan.height += v.translation.height; sleep = .zero
        })
        .simultaneousGesture(MagnifyGesture().onChanged { knijp = $0.magnification }.onEnded { v in
          extra = min(4, max(0.5, extra * v.magnification)); knijp = 1
          if extra < 0.75, groep != nil { omhoog() }
        })
#if os(macOS)
        .background(ScrollZoom { d in extra = min(4, max(0.5, extra * (1 + d / 300))) })
#endif
      }
      .overlay(alignment: .topLeading) { kruimelpad(onderwerpen: onderwerpen).padding(Spacing.m16) }
      .overlay(alignment: .bottomTrailing) { knoppen.padding(Spacing.m16) }
      .overlay(alignment: .bottom) { if !mac, gekozen != nil { paneel(onderwerpen: onderwerpen, alleDingen: alleDingen, groepen: groepen, telling: t).frame(maxHeight: 280).padding(Spacing.m16) } }
      if mac {
        Rectangle().fill(lijn).frame(width: 1)
        ScrollView { paneel(onderwerpen: onderwerpen, alleDingen: alleDingen, groepen: groepen, telling: t).padding(Spacing.l24) }
          .scrollIndicators(.never).frame(width: 320)
      }
    }
    .focusable().focused($focus).focusEffectDisabled()
    .onKeyPress(.escape) { omhoog(); return .handled }
    .onAppear {
      focus = true
    }
  }

  private var beweging: Animation { rustig ? .easeInOut(duration: 0.25) : .spring(duration: 0.55, bounce: 0.12) }

  /// Waar de camera naar kijkt en hoe ver ingezoomd.
  private func camera(onderwerpen: [GeheugenOnderwerpen.Onderwerp]) -> (CGPoint, CGFloat) {
    guard let g = groep else { return (Self.midden, 1) }
    if let j = onderwerp, j < onderwerpen.count { return (plek(onderwerp: j, van: onderwerpen.count, in: g), Self.k2) }
    return (plek(g), Self.k1)
  }

  private func kies(groep g: GeheugenGroep) { withAnimation(beweging) { groep = g; onderwerp = nil; gekozen = nil; extra = 1; pan = .zero } }
  private func kies(onderwerp j: Int) { withAnimation(beweging) { onderwerp = j; gekozen = nil; extra = 1; pan = .zero } }
  private func omhoog() {
    withAnimation(beweging) {
      extra = 1; pan = .zero
      if gekozen != nil { gekozen = nil } else if onderwerp != nil { onderwerp = nil } else { groep = nil }
    }
  }
  private func alles() { withAnimation(beweging) { groep = nil; onderwerp = nil; gekozen = nil; extra = 1; pan = .zero } }

  // MARK: onderdelen

  private func groepBol(_ g: GeheugenGroep, aantal: Int, klein: Bool) -> some View {
    Button { kies(groep: g) } label: {
      VStack(spacing: Spacing.xs4) {
        kleur(g).overlay { Image(g.foto).resizable().scaledToFill() }
          .frame(width: klein ? 64 : 88, height: klein ? 64 : 88).clipShape(Circle())
          .overlay(Circle().strokeBorder(kaartVlak, lineWidth: 3))
          .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
        Text(g.naam).font(.system(size: 14, weight: .semibold)).foregroundStyle(inkt).lineLimit(1)
        Text(GeheugenOnderwerpen.tal(aantal)).font(.system(size: 12).monospacedDigit()).foregroundStyle(grijs)
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("\(g.naam), \(GK.dingen(aantal)). Zoom in", "\(g.naam), \(GK.dingen(aantal)). Zoom in"))
  }

  private func onderwerpBol(_ o: GeheugenOnderwerpen.Onderwerp, kleur c: Color, open: Bool, actie: @escaping () -> Void) -> some View {
    Button(action: actie) {
      VStack(spacing: Spacing.xs4) {
        Text(GeheugenOnderwerpen.tal(o.ids.count)).font(.system(size: 13, weight: .semibold).monospacedDigit()).foregroundStyle(.white)
          .frame(width: 44, height: 44).background(Circle().fill(o.overig ? Color.gray : c))
        Text(o.naam).font(.system(size: 13, weight: .semibold)).foregroundStyle(inkt).lineLimit(1).frame(maxWidth: 120)
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("\(o.naam), \(GK.dingen(o.ids.count)). Zoom in", "\(o.naam), \(GK.dingen(o.ids.count)). Zoom in"))
  }

  private func pil(_ t: String, aan: Bool, zacht: Bool = false, actie: @escaping () -> Void) -> some View {
    Button(action: actie) {
      Text(t).font(.system(size: 14, weight: zacht ? .regular : .semibold)).foregroundStyle(aan ? MeloKleur.paar(0xFFFFFF, 0x1D1D1F) : (zacht ? grijs : inkt))
        .lineLimit(2).multilineTextAlignment(.center).frame(maxWidth: mac ? 220 : 160)
        .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.s8)
        .background(Capsule().fill(aan ? inkt : kaartVlak).shadow(color: .black.opacity(0.08), radius: 4, y: 1))
        .overlay(Capsule().strokeBorder(lijn, lineWidth: aan ? 0 : 1))
    }
    .buttonStyle(.plain)
  }

  private func kruimelpad(onderwerpen: [GeheugenOnderwerpen.Onderwerp]) -> some View {
    HStack(spacing: Spacing.s8) {
      if groep != nil {
        Button { omhoog() } label: { Image(systemName: "chevron.left").font(.system(size: 14, weight: .semibold)) }.buttonStyle(.plain)
          .accessibilityLabel(L("Terug", "Back"))
      }
      Button { alles() } label: { Text(L("Alles", "All")).font(.system(size: 15, weight: groep == nil ? .semibold : .regular)) }.buttonStyle(.plain)
      if let g = groep {
        Text("·").foregroundStyle(grijs)
        Button { withAnimation(beweging) { onderwerp = nil; gekozen = nil; extra = 1; pan = .zero } } label: {
          Text(g.naam).font(.system(size: 15, weight: onderwerp == nil ? .semibold : .regular))
        }.buttonStyle(.plain)
      }
      if let j = onderwerp, j < onderwerpen.count {
        Text("·").foregroundStyle(grijs)
        Text(onderwerpen[j].naam).font(.system(size: 15, weight: .semibold))
      }
    }
    .foregroundStyle(inkt).padding(.horizontal, Spacing.m16).frame(height: 36)
    .background(Capsule().fill(kaartVlak).shadow(color: .black.opacity(0.06), radius: 4, y: 1))
  }

  private var knoppen: some View {
    VStack(spacing: 0) {
      knop("plus", L("Zoom in", "Zoom in")) { withAnimation(beweging) { extra = min(4, extra * 1.4) } }.keyboardShortcut("+", modifiers: .command)
      Rectangle().fill(lijn).frame(width: 24, height: 1)
      knop("minus", L("Zoom uit", "Zoom out")) {
        if extra > 1.05 { withAnimation(beweging) { extra = max(1, extra / 1.4) } } else { omhoog() }
      }.keyboardShortcut("-", modifiers: .command)
      Rectangle().fill(lijn).frame(width: 24, height: 1)
      knop("arrow.up.left.and.arrow.down.right", L("Passend", "Fit")) { alles() }.keyboardShortcut("0", modifiers: .command)
    }
    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(kaartVlak).shadow(color: .black.opacity(0.08), radius: 6, y: 2))
  }
  private func knop(_ icoon: String, _ label: String, actie: @escaping () -> Void) -> some View {
    Button(action: actie) { Image(systemName: icoon).font(.system(size: 14, weight: .semibold)).foregroundStyle(inkt).frame(width: 40, height: 40).contentShape(.rect) }
      .buttonStyle(.plain).accessibilityLabel(label)
  }

  /// Wat je ziet, in woorden: Alles, de groep, het onderwerp of één ding.
  @ViewBuilder private func paneel(onderwerpen: [GeheugenOnderwerpen.Onderwerp], alleDingen: [GeheugenOnderwerpen.Ding], groepen: [GeheugenGroep], telling: [GeheugenGroep: Int]) -> some View {
    VStack(alignment: .leading, spacing: Spacing.m16) {
      if let id = gekozen, let f = feiten.first(where: { $0.id == id }) {
        Text(f.tekst).font(.system(size: 17, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
        Text(GeheugenIndeling.van(f.tekst).naam + " · " + GeheugenGroep.bronRegel(f.bron, datum: f.datum)).font(.system(size: 13)).foregroundStyle(grijs)
        Button {
          withAnimation(beweging) { gekozen = nil }
          vergeet(f)
        } label: {
          Text(L("Vergeet", "Forget")).font(.system(size: 14, weight: .semibold)).foregroundStyle(inkt)
            .padding(.horizontal, Spacing.m16).frame(height: 32).background(Capsule().fill(vlak))
        }
        .buttonStyle(.plain)
      } else if let g = groep, let j = onderwerp, j < onderwerpen.count {
        let o = onderwerpen[j]
        Text(o.naam).font(.system(size: 20, weight: .semibold))
        Text(GK.dingen(o.ids.count)).font(.system(size: 13)).foregroundStyle(grijs)
        if mac {
          ForEach(GeheugenOnderwerpen.top(alleDingen.filter { o.ids.contains($0.id) }), id: \.id) { d in
            Button { withAnimation(beweging) { gekozen = d.id } } label: {
              Text(d.tekst).font(.system(size: 14)).foregroundStyle(inkt).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            }.buttonStyle(.plain)
          }
        }
        Button { naarLijst(g) } label: {
          Text(L("Bekijk alle \(GeheugenOnderwerpen.tal(o.ids.count))", "See all \(GeheugenOnderwerpen.tal(o.ids.count))")).font(.system(size: 14, weight: .semibold)).foregroundStyle(inkt)
            .padding(.horizontal, Spacing.m16).frame(height: 32).background(Capsule().fill(vlak))
        }.buttonStyle(.plain)
      } else if let g = groep {
        Text(g.naam).font(.system(size: 20, weight: .semibold))
        Text(L("\(GK.dingen(telling[g] ?? 0)) in \(onderwerpen.count) onderwerpen", "\(GK.dingen(telling[g] ?? 0)) in \(onderwerpen.count) topics")).font(.system(size: 13)).foregroundStyle(grijs)
        if mac {
          ForEach(Array(onderwerpen.enumerated()), id: \.offset) { j, o in
            Button { kies(onderwerp: j) } label: {
              HStack { Text(o.naam).font(.system(size: 15)); Spacer(); Text(GeheugenOnderwerpen.tal(o.ids.count)).font(.system(size: 13).monospacedDigit()).foregroundStyle(grijs) }
                .foregroundStyle(inkt).contentShape(.rect)
            }.buttonStyle(.plain)
          }
        }
      } else {
        Text(L("Wat \(naam) weet", "What \(naam) knows")).font(.system(size: 20, weight: .semibold))
        Text(L("\(GeheugenOnderwerpen.tal(feiten.count)) dingen. Tik een groep om in te zoomen.", "\(GeheugenOnderwerpen.tal(feiten.count)) things. Tap a group to zoom in.")).font(.system(size: 13)).foregroundStyle(grijs)
        if mac {
          ForEach(groepen) { g in
            Button { kies(groep: g) } label: {
              HStack { Text(g.naam).font(.system(size: 15)); Spacer(); Text(GeheugenOnderwerpen.tal(telling[g] ?? 0)).font(.system(size: 13).monospacedDigit()).foregroundStyle(grijs) }
                .foregroundStyle(inkt).contentShape(.rect)
            }.buttonStyle(.plain)
          }
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(mac ? 0 : Spacing.m16)
    .background { if !mac { RoundedRectangle(cornerRadius: 20, style: .continuous).fill(kaartVlak).shadow(color: .black.opacity(0.1), radius: 10, y: 2) } }
  }
}

#if os(macOS)
import AppKit
/// Scrollen met de muis of het trackpad = zoomen (Mac).
private struct ScrollZoom: NSViewRepresentable {
  let zoom: (CGFloat) -> Void
  func makeNSView(context: Context) -> NSView { let v = Kijker(); v.zoom = zoom; return v }
  func updateNSView(_ v: NSView, context: Context) { (v as? Kijker)?.zoom = zoom }
  final class Kijker: NSView {
    var zoom: ((CGFloat) -> Void)?
    private var monitor: Any?
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
      guard window != nil else { return }
      monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] e in
        guard let self, let w = self.window, e.window === w else { return e }
        let p = self.convert(e.locationInWindow, from: nil)
        guard self.bounds.contains(p) else { return e }
        self.zoom?(e.scrollingDeltaY * (e.hasPreciseScrollingDeltas ? 1 : 8))
        return nil
      }
    }
    deinit { if let m = monitor { NSEvent.removeMonitor(m) } }
  }
}
#endif
