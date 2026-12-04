// De orb, versie 2 (18 nov 2026): zoals github.com/metasidd/Orb, maar in één kleur per stand.
// Eén tint per status (rust, aan het werk, melding, gelukt, fout), met alleen diepte en wit licht. Geen regenboog, geen verloop tussen kleuren.
// Opbouw (van onder naar boven): grond van diep naar licht in dezelfde kleur, een lichte en een donkere gloed die langzaam
// rond draaien, twee golvende lichtbanen (alleen vanaf 40 pt), een witte kern die sneller draait, een glazen rand.
// Zuinig naast het E4B-model: één TimelineView van max. 30 beelden/s, alles plat in één Metal-laag (drawingGroup),
// geen SpriteKit-deeltjes, kleine maten (onder 40 pt) slaan de lichtbanen over. Stilstand (gestopt) = geen nieuwe beelden.
// Minder beweging (Toegankelijkheid): geen draai, geen ademen; alleen de kleurwissel (0,35 s).
// Gedeeld tussen iPhone (Gedeeld/MeloOrb.swift) en Mac (MeloOrb.swift): wijzig je de een, neem het over in de ander.
//
// De halve-maan-gloed (Maan) en de golvende vorm (Golf) volgen metasidd/Orb:
// MIT License, Copyright (c) 2024 Siddhant Mehta. Zie de licentietekst onderaan dit bestand.
import SwiftUI

enum OrbStand: Equatable {
  case rust, luistert, denkt, leest, antwoordt, klaar, wacht, gestopt
  /// Melo werkt met een app of koppeling. Zelfde kleur als 'aan het werk'; alleen de draai verschilt niet.
  case app(OrbApp)
  /// Het model op het toestel laadt (0…1): de kleur trekt van onder naar boven op.
  case laden(Double)

  /// Welke stand hoort bij de statusregel naast de orb ("Kijkt in je agenda…", "Zoekt op internet…").
  static func bij(status: String, schrijft: Bool) -> OrbStand {
    let s = status.lowercased()
    if s.isEmpty { return schrijft ? .antwoordt : .denkt }
    if s.contains("agenda") || s.contains("calendar") || s.contains("herinnering") || s.contains("reminder") { return .app(.agenda) }
    if s.contains("whatsapp") || s.contains("bericht") || s.contains("message") { return .app(.whatsapp) }
    if s.contains("mail") { return .app(.mail) }
    if s.contains("papieren") || s.contains("papers") { return .app(.papieren) }
    if s.contains("zoek") || s.contains("search") || s.contains("internet") || s.contains("web") { return .app(.web) }
    if s.contains("brief") || s.contains("document") || s.contains("pdf") || s.contains("leest") || s.contains("reading") || s.contains("pagina") { return .leest }
    if s.contains("traag") || s.contains("druk") || s.contains("busy") { return .denkt }
    return schrijft ? .antwoordt : .denkt
  }
}

enum OrbApp: Equatable { case agenda, whatsapp, mail, papieren, web }

/// Drie tinten van één kleur: diep (onder), midden en licht (boven).
struct OrbKleuren: Equatable {
  var diep: Color, midden: Color, licht: Color
  init(diep: Color, midden: Color, licht: Color) { self.diep = diep; self.midden = midden; self.licht = licht }
  /// Maakt de drie tinten uit één kleur (hex). Tint blijft gelijk; alleen helderheid en verzadiging schuiven.
  init(_ hex: UInt32) {
    let r = Double((hex >> 16) & 0xFF) / 255, g = Double((hex >> 8) & 0xFF) / 255, b = Double(hex & 0xFF) / 255
    let mx = max(r, g, b), mn = min(r, g, b), d = mx - mn
    var h = 0.0
    if d > 0 {
      if mx == r { h = ((g - b) / d).truncatingRemainder(dividingBy: 6) }
      else if mx == g { h = (b - r) / d + 2 }
      else { h = (r - g) / d + 4 }
      h /= 6; if h < 0 { h += 1 }
    }
    let s = mx == 0 ? 0 : d / mx
    diep = Color(hue: h, saturation: min(1, s * 1.05), brightness: mx * 0.42)
    midden = Color(hue: h, saturation: s, brightness: mx)
    licht = Color(hue: h, saturation: s * 0.45, brightness: min(1, mx * 1.12 + 0.08))
  }
  func meng(_ ander: OrbKleuren, _ p: Double) -> OrbKleuren {
    let p = min(1, max(0, p))
    return .init(diep: diep.mix(with: ander.diep, by: p), midden: midden.mix(with: ander.midden, by: p), licht: licht.mix(with: ander.licht, by: p))
  }
}

extension OrbStand {
  /// Vijf kleuren, per status, niet per app (18 nov): rust, aan het werk, melding, gelukt, fout.
  /// Fout is grijs, nooit rood (merkgids: rood alleen voor verwijderen).
  var kleur: UInt32 {
    switch self {
    case .rust, .luistert:                        return 0x1A8CFF  // rust: Melo-blauw
    case .denkt, .leest, .antwoordt, .app, .laden: return 0x5B5BFF  // aan het werk: indigo
    case .wacht:                                  return 0xFF8A1F  // melding / wacht op jouw ja: oranje
    case .klaar:                                  return 0x14C29A  // gelukt: mint
    case .gestopt:                                return 0x8E95A3  // fout of gestopt: grijs
    }
  }
  var kleuren: OrbKleuren {
    if case .laden = self { return OrbKleuren(0x8E95A3) }  // laden begint grijs; de sluier toont de voortgang
    return OrbKleuren(kleur)
  }
  /// Draaisnelheid in de maat van metasidd/Orb (graden per seconde ≈ snelheid × factor per laag).
  fileprivate var snelheid: Double {
    switch self {
    case .rust: return 22
    case .luistert: return 40
    case .denkt: return 60
    case .app: return 48
    case .leest: return 40
    case .antwoordt: return 72
    case .wacht: return 24
    case .klaar: return 16
    case .laden: return 30
    case .gestopt: return 0
    }
  }
}

/// Houdt de draaihoeken bij. Een wissel van snelheid geeft zo geen sprong: de hoek loopt gewoon verder.
private final class OrbFase {
  var vorige: TimeInterval = 0
  var tempo: Double = 0
  var basis: Double = 0      // graden, telt op met tempo
  var golf: Double = 0       // seconden, voor de golvende vorm
  func stap(_ t: TimeInterval, naar doel: Double, stil: Bool) {
    let dt = vorige == 0 ? 0 : min(0.1, max(0, t - vorige)); vorige = t
    tempo += (doel - tempo) * min(1, dt * 4)
    if stil { return }
    basis += tempo * dt
    golf += dt * tempo / 60
  }
}

struct MeloOrb: View {
  var stand: OrbStand = .denkt
  var grootte: CGFloat = 22
  /// Stemniveau 0…1 (luisteren, voorlezen): de bol zwelt licht mee.
  var niveau: Double = 0
  /// De beweging van `stand` in de kleur van een andere stand (Luisteren, 23 nov: de leest-kleur).
  var kleurAls: OrbStand? = nil
  /// Klein houden voor de batterij: zonder lichtbanen en met minder beelden (de orb in het invoerveld staat er altijd).
  var zuinig = false
  private var tint: OrbKleuren { (kleurAls ?? stand).kleuren }
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  @Environment(\.colorScheme) private var schema
  @State private var van: OrbKleuren? = nil
  @State private var sinds = Date.distantPast
  @State private var klaarOp = Date.distantPast
  @State private var fase = OrbFase()

  private var stil: Bool { minderBeweging || stand == .gestopt }
  private var klein: Bool { grootte < 40 || zuinig }

  var body: some View {
    TimelineView(.animation(minimumInterval: zuinig ? 1 / 12 : 1 / 30, paused: stil && Date().timeIntervalSince(sinds) > 0.4)) { tijd in
      let nu = tijd.date
      let _ = fase.stap(nu.timeIntervalSinceReferenceDate, naar: stand.snelheid, stil: stil)
      let k = van.map { $0.meng(tint, zacht(nu.timeIntervalSince(sinds) / 0.35)) } ?? tint
      let a = fase.basis
      bol(k, a)
        .scaleEffect(minderBeweging ? 1 : schaal(nu))
        .background { schaduw(k, nu) }
    }
    .frame(width: grootte, height: grootte)
    .onChange(of: stand) { oud, nieuw in
      let nu = Date()
      // Midden in een overgang: begin vanaf de kleur van dit moment, nooit een sprong.
      van = van.map { $0.meng(oud.kleuren, zacht(nu.timeIntervalSince(sinds) / 0.35)) } ?? oud.kleuren
      sinds = nu
      if nieuw == .klaar { klaarOp = nu }
    }
    .accessibilityHidden(true)
  }

  // MARK: De bol

  private func bol(_ k: OrbKleuren, _ a: Double) -> some View {
    let g = grootte
    return ZStack {
      // 1. Grond: van diep (onder) naar licht (boven), één kleur.
      LinearGradient(stops: [.init(color: k.diep, location: 0), .init(color: k.midden, location: 0.55), .init(color: k.licht, location: 1)],
                     startPoint: .bottom, endPoint: .top)
      // 2. Diepte: een lichte gloed draait mee, een donkere gloed draait tegen.
      Maan(kleur: k.licht).padding(g * 0.03).blur(radius: g * 0.06).rotationEffect(.degrees(180 - a * 0.75)).opacity(0.55)
      Maan(kleur: k.diep).padding(-g * 0.05).blur(radius: g * 0.08).rotationEffect(.degrees(-a * 0.45)).opacity(0.5)
      // 3. Golvende lichtbanen: alleen als de bol groot genoeg is om ze te zien.
      if !klein {
        Maan(kleur: .white).rotationEffect(.degrees(a * 1.5))
          .mask { Golf(t: fase.golf, duur: 1.75).frame(width: g * 1.16, height: g * 1.16) }
          .opacity(0.4).blur(radius: 1).blendMode(.plusLighter)
        Maan(kleur: .white).rotationEffect(.degrees(-a * 0.75))
          .mask { Golf(t: fase.golf, duur: 2.25).frame(width: g * 0.78, height: g * 0.78).rotationEffect(.degrees(90)) }
          .opacity(0.27).blur(radius: 1).blendMode(.plusLighter)
      }
      // 4. Kern: witte gloed die sneller draait.
      ZStack {
        Maan(kleur: .white).blur(radius: g * 0.08).rotationEffect(.degrees(a * 3)).opacity(0.45)
        if !klein { Maan(kleur: .white).blur(radius: g * 0.06).rotationEffect(.degrees(a * 2.3)).opacity(0.35).blendMode(.plusLighter) }
      }
      .padding(g * 0.08).blendMode(.plusLighter).opacity(stand == .gestopt ? 0.4 : 1)
      // 5. Model laden: grijze waas die van onder naar boven wegtrekt.
      if case .laden(let voortgang) = stand { sluier(voortgang) }
    }
    .overlay { rand }
    .clipShape(Circle())
    .compositingGroup()
    .drawingGroup()   // alles in één Metal-laag: de GPU tekent de bol één keer per beeld
    .frame(width: g, height: g)
  }

  /// Glazen rand: wit licht van onder, drie lagen van zacht naar scherp (zoals metasidd/Orb).
  private var rand: some View {
    let g = grootte
    let wit = LinearGradient(colors: [.white, .clear], startPoint: .bottom, endPoint: .top)
    return ZStack {
      Circle().stroke(wit, lineWidth: max(1, g * 0.04)).blur(radius: g * 0.08).opacity(0.7)
      Circle().stroke(wit, lineWidth: max(0.5, g * 0.02)).blur(radius: g * 0.03).opacity(0.8)
      if !klein { Circle().stroke(wit, lineWidth: 1).blur(radius: g * 0.01).opacity(0.9) }
    }
    .blendMode(.plusLighter)
  }

  /// Schaduw in dezelfde kleur. Donker: zachte gloed. Licht: kleiner (gloed wordt modderig op wit).
  @ViewBuilder private func schaduw(_ k: OrbKleuren, _ nu: Date) -> some View {
    let g = grootte, donker = schema == .dark
    let puls = (stand == .wacht && !minderBeweging) ? 0.6 + 0.4 * (0.5 + 0.5 * sin(nu.timeIntervalSinceReferenceDate * .pi)) : 1
    let sterkte = (stand == .gestopt ? 0.4 : 1) * puls
    if klein {
      Circle().fill(donker ? k.midden.opacity(0.45 * sterkte) : .black.opacity(0.10)).blur(radius: g * (donker ? 0.3 : 0.12)).offset(y: g * 0.05)
    } else {
      ZStack {
        Circle().fill(k.midden).blur(radius: g * 0.08).opacity((donker ? 0.55 : 0.45) * sterkte).offset(y: g * 0.06)
        Circle().fill(k.midden).blur(radius: g * 0.22).opacity((donker ? 0.35 : 0.25) * sterkte).offset(y: g * 0.1)
      }
    }
  }

  private func schaal(_ nu: Date) -> CGFloat {
    // Klaar: één keer opbloeien (600 ms) en dan rust.
    let k = nu.timeIntervalSince(klaarOp)
    if stand == .klaar && k < 0.6 { return 1 + 0.06 * sin(.pi * k / 0.6) }
    // Luisteren en voorlezen: mee met de stem.
    if (stand == .luistert || stand == .antwoordt) && niveau > 0 { return 1 + 0.08 * min(1, max(0, niveau)) }
    let t = nu.timeIntervalSinceReferenceDate
    switch stand {
    case .luistert: return 1 + 0.03 * sin(2 * .pi * t / 1.2)
    case .rust: return 1 + 0.02 * sin(2 * .pi * t / Beweging.ademTijd)   // Beweging: rust, 3 s
    case .gestopt: return 0.96
    default: return 1
    }
  }

  private func zacht(_ x: Double) -> Double { let x = min(1, max(0, x)); return x * x * (3 - 2 * x) }

  private func sluier(_ voortgang: Double) -> some View {
    let v = min(1, max(0, voortgang)), blauw = OrbKleuren(0x1A8CFF)
    return LinearGradient(stops: [
      .init(color: .clear, location: 0),
      .init(color: .clear, location: max(0, 1 - v - 0.2)),
      .init(color: blauw.midden.opacity(0.9), location: max(0.01, 1 - v + 0.05)),
      .init(color: blauw.diep, location: 1),
    ], startPoint: .top, endPoint: .bottom)
    .blendMode(.normal)
  }
}

/// Halve maan van licht: een cirkel min een grotere cirkel eronder, beide zacht (naar RotatingGlowView van metasidd/Orb).
private struct Maan: View {
  var kleur: Color
  var body: some View {
    GeometryReader { geo in
      let s = min(geo.size.width, geo.size.height)
      Circle().fill(kleur)
        .mask {
          ZStack {
            Circle().frame(width: s, height: s).blur(radius: s * 0.16)
            Circle().frame(width: s * 1.31, height: s * 1.31).offset(y: s * 0.31).blur(radius: s * 0.16).blendMode(.destinationOut)
          }
          .compositingGroup()
        }
    }
  }
}

/// Golvende vorm met zes punten die rond hun plek cirkelen (naar WavyBlobView van metasidd/Orb).
/// Krijgt de tijd van buiten, zodat er maar één klok is (de TimelineView van MeloOrb).
private struct Golf: View {
  var t: Double
  var duur: Double
  var body: some View {
    Canvas { ctx, size in
      let hoek = (t.truncatingRemainder(dividingBy: duur) / duur) * 2 * .pi
      let c = CGPoint(x: size.width / 2, y: size.height / 2), r = min(size.width, size.height) * 0.45
      let p: [CGPoint] = (0..<6).map { i in
        let a = Double(i) / 6 * 2 * .pi, f = Double(i) * .pi / 3
        return CGPoint(x: (cos(a) * 0.9 + sin(hoek + f) * 0.15) * r + c.x, y: (sin(a) * 0.9 + cos(hoek + f) * 0.15) * r + c.y)
      }
      var pad = Path(); pad.move(to: p[0])
      for i in 0..<6 {
        let q = p[(i + 1) % 6], h = r * 0.33
        let a1 = atan2(p[i].y - c.y, p[i].x - c.x), a2 = atan2(q.y - c.y, q.x - c.x)
        pad.addCurve(to: q, control1: CGPoint(x: p[i].x + cos(a1 + .pi / 2) * h, y: p[i].y + sin(a1 + .pi / 2) * h),
                     control2: CGPoint(x: q.x + cos(a2 - .pi / 2) * h, y: q.y + sin(a2 - .pi / 2) * h))
      }
      ctx.fill(pad, with: .color(.white))
    }
  }
}

#Preview {
  let standen: [OrbStand] = [.rust, .luistert, .denkt, .app(.mail), .app(.agenda), .app(.whatsapp), .leest, .app(.web),
                             .antwoordt, .wacht, .klaar, .gestopt, .laden(0.62)]
  VStack(spacing: 32) {
    MeloOrb(stand: .denkt, grootte: 140)
    LazyVGrid(columns: Array(repeating: GridItem(.fixed(56)), count: 5), spacing: 16) {
      ForEach(Array(standen.enumerated()), id: \.offset) { MeloOrb(stand: $0.element, grootte: 44) }
    }
    HStack(spacing: 8) { MeloOrb(stand: .app(.agenda), grootte: 22); Text("Kijkt in je agenda…").foregroundStyle(.secondary) }
  }.padding(32)
}

/*
 Delen van dit bestand (Maan, Golf, de opbouw van de lagen) volgen metasidd/Orb.

 MIT License

 Copyright (c) 2024 Siddhant Mehta

 Permission is hereby granted, free of charge, to any person obtaining a copy
 of this software and associated documentation files (the "Software"), to deal
 in the Software without restriction, including without limitation the rights
 to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
 copies of the Software, and to permit persons to whom the Software is
 furnished to do so, subject to the following conditions:

 The above copyright notice and this permission notice shall be included in all
 copies or substantial portions of the Software.

 THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
 AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
 SOFTWARE.
*/
