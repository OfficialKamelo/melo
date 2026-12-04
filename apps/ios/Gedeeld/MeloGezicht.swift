// Melo's gezicht (kopie van werkmappen/melo-mac/MeloGezicht.swift, 17 okt): de felblauwe kameleonkop van 16 okt, precies zoals chat/melo-face.js in de extensie (zelfde vormen, kleuren,
// getallen en lagen; ter controle de losse SVG's in brand/mascotte/melo-2026). Melo kijkt mee en beoordeelt nooit wat je vraagt:
//   je typt → luisterend · wachten op het eerste woord → nadenkend (de ogen draaien rond) · antwoord komt binnen → pratend
//   nieuw gesprek → even lachend · iets onthouden → even een knipoog · fout → bezorgd · AI van Apple niet beschikbaar → slapend
//   verder neutraal: ademt en knippert om de 3 à 6 seconden.
// Elke uitdrukking is een set getallen; bij een wissel mengen alle getallen in 280 ms (geen sprongen), met een korte reactie bij
// lachend, enthousiast, verrast, opgelucht en dankbaar. Minder beweging (Toegankelijkheid) of levend: false: wel de juiste
// uitdrukking, geen beweging. Wijzigt het gezicht in melo-face.js, neem het dan hier over (vormen, EMOTIONS/STATES, paint, REACT).
import SwiftUI

enum Stemming: String, CaseIterable {
  case neutraal, tevreden, lachend, knipoog, verrast, verdrietig, bezorgd, sceptisch, nadenkend, luisterend, meelevend, trots,
       verlegen, slaperig, verward, nieuwsgierig, enthousiast, opgelucht, vastberaden, dankbaar
  case pratend, slapend   // toestanden voor de chat, geen emotie
  case blij               // oude naam (1.6.0): tekent als lachend
  var vorm: Stemming { self == .blij ? .lachend : self }
}

struct MeloGezicht: View {
  var stemming: Stemming = .neutraal
  var grootte: CGFloat = 28
  /// Ademen, knipperen, overgangen en een pratende mond. Uit voor de kleine kopjes bij oude antwoorden.
  var levend = true
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  @State private var van: Gezicht? = nil          // waar de lopende overgang begon
  @State private var vorige = Stemming.neutraal
  @State private var sinds = Date.distantPast     // begin van de overgang
  @State private var knipperOp = Date.distantPast
  @State private var reactie: (naam: String, op: Date)? = nil
  private var beweegt: Bool { levend && !minderBeweging }

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 60, paused: !beweegt)) { tijd in
      Canvas { ctx, maat in
        // Het vlak van melo-face.js (VIEW = -15 -18 270 225): ruimte rondom, zodat kantelen en stuiteren nooit afgesneden worden.
        let s = min(maat.width / 270, maat.height / 225)
        ctx.translateBy(x: (maat.width - 270 * s) / 2, y: (maat.height - 225 * s) / 2)
        ctx.scaleBy(x: s, y: s); ctx.translateBy(x: 15, y: 18)
        if beweegt { moment(ctx, tijd.date) } else { Self.teken(ctx, Self.gezicht(stemming)) }
      }
    }
    .frame(width: grootte, height: grootte * 225 / 270)
    .onChange(of: stemming) { oud, nieuw in wissel(oud, nieuw) }
    .task(id: beweegt) {
      // Knipperen: om de 3 à 6 seconden, soms twee keer achter elkaar.
      guard beweegt else { return }
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(Double.random(in: 2.8...6.2)))
        knipperOp = Date()
        if Double.random(in: 0..<1) < 0.2 { try? await Task.sleep(for: .milliseconds(320)); knipperOp = Date() }
      }
    }
    .accessibilityHidden(true)
  }

  /// Het gezicht op moment `nu` (met `doel` als eindpunt) en hoe ver de overgang is (0…1).
  private func stand(_ nu: Date, _ doel: Gezicht) -> (Gezicht, Double) {
    let p = min(1, max(0, nu.timeIntervalSince(sinds) / 0.28))
    guard let van, p < 1 else { return (doel, 1) }
    return (Self.meng(van, doel, zacht(p)), p)
  }
  private func wissel(_ oud: Stemming, _ nieuw: Stemming) {
    guard beweegt else { van = nil; return }
    let nu = Date(), huidig = stand(nu, Self.gezicht(oud)).0, doel = Self.gezicht(nieuw)
    van = huidig; sinds = nu; vorige = oud
    if let r = Self.reactieBij[nieuw.vorm], oud.vorm != nieuw.vorm { reactie = (r, nu) }
    // Bij een wissel tussen twee open-oog-gezichten soms even knipperen: dat maakt de overgang levendig.
    else if huidig.L.arc + huidig.R.arc + doel.L.arc + doel.R.arc == 0 && Double.random(in: 0..<1) < 0.35 { knipperOp = nu }
  }
  private func moment(_ ctx: GraphicsContext, _ nu: Date) {
    let t = nu.timeIntervalSinceReferenceDate, (f, p) = stand(nu, Self.gezicht(stemming)), al = nu.timeIntervalSince(sinds)
    // Praten: de mond gaat open en dicht in een onregelmatig ritme, zoals lettergrepen (zacht aan en uit).
    let praatAan = stemming == .pratend ? min(1, al / 0.15) : vorige == .pratend ? max(0, 1 - al / 0.15) : 0
    let praat = praatAan * max(0, 0.5 + 0.5 * sin(t * 15) * sin(t * 4.3 + 1))
    // Nadenken: de ogen draaien langzaam rond (komt op en gaat weg met de overgang).
    let denk = min(1, (stemming == .nadenkend ? p : 0) + (vorige == .nadenkend ? 1 - p : 0))
    // Knipperen: snel dicht (90 ms), iets rustiger open (140 ms). Niet bij dichte ogen (boogjes).
    let k = nu.timeIntervalSince(knipperOp) * 1000
    let knipper = f.L.arc > 0.01 || f.R.arc > 0.01 ? 0 : k < 90 ? zacht(k / 90) : k < 230 ? 1 - zacht((k - 90) / 140) : 0
    var re = Beweging()
    if let r = reactie, let duur = Self.reactieDuur[r.naam], nu.timeIntervalSince(r.op) < duur { re = Self.reageer(r.naam, nu.timeIntervalSince(r.op) / duur) }
    Self.teken(ctx, f, knipper: knipper, praat: praat, kijk: [cos(t * 2.1) * 6 * denk, sin(t * 2.1) * 4 * denk], re: re,
               adem: 0.5 - 0.5 * cos(t * 2 * .pi / 4.4))   // ademen: 1 → 1.008/1.016 → 1 in 4,4 s, vanaf de onderkant
  }

  // MARK: vorm (tekening in 0 0 240 200), uit melo-face.js

  /// Melo-blauw voor knoppen en accenten (de kleur van de kop).
  static var blauw: Color { huid }
  static let huid = Color(hex: 0x0C88FE), ringKleur = Color(hex: 0x78C8FC), snuitKleur = Color(hex: 0xA6DEFC), inkt = Color(hex: 0x03225A),
             tong = Color(hex: 0xFD8177), blos = Color(hex: 0xFF9F91), rand = Color(hex: 0x2F9BFF)
  static let lijf = pad("M57 57C75 42 95 24 112 13C124 5 146 0 156 11C164 22 172 38 188 55L214 130 210 140C210 175 175 196 118 196C62 196 31 178 31 140L28 120Z")
  // Snuit: breed en plat, rechte bovenkant op 147, onderkant precies langs de kaak.
  static let snuit = pad("M44.15 174.66C45.68 158.41 58.45 147 80 147H153C176 147 189 160 189 178V178.76C173.1 189.89 148.75 196 118 196C83.2 196 58.05 189.05 44 174.66Z")
  static let bol: [[Double]] = [[43, 98, 37, 45], [197, 98, 38, 45.5]], ring: [[Double]] = [[45, 100.5, 34, 36.5], [193, 99, 35.5, 38]]
  static let wit: [[Double]] = [[43, 102.5, 29, 30.5], [195, 101.5, 30, 32]], blosje: [[Double]] = [[66, 168, 10, 5], [167, 168, 10, 5]]
  static let bovenSnuit = 147.0

  // MARK: uitdrukkingen

  /// Eén oog: h = bovenooglid (-1.3 open … 0 half … .2 dicht), tilt = binnenkant hoger (+) of lager (-), bow = doorzakken,
  /// lo = onderooglid (1.3 weg … .5 knijpen), arc = dicht oog als boogje (1), bend = 1 lachend ∩ / 0 rustig ∪,
  /// x/y = pupil extra, ps = pupilgrootte.
  struct Oog { var h = -1.3, tilt = 0.0, bow = 2.0, lo = 1.3, lb = 3.0, arc = 0.0, bend = 1.0, x = 0.0, y = 0.0, ps = 1.0 }
  /// look = waar beide ogen heen kijken, conv = naar binnen (naar jou toe), m = mond (12 getallen: begin, boven 2 handvatten,
  /// eind, onder 2 handvatten), lip = 1: boven de mondlijn is het blauw; 0 bij een "o". Zonder R kijkt het rechteroog als L.
  struct Gezicht {
    var look: [Double], conv: Double, L: Oog, R: Oog, m: [Double], tongue, lip, blush, tilt, lift: Double
    init(look: [Double] = [0, 1], conv: Double = 3, L: Oog = Oog(), R: Oog? = nil, m: [Double], tongue: Double = 0, lip: Double = 1,
         blush: Double = 0, tilt: Double = 0, lift: Double = 0) {
      self.look = look; self.conv = conv; self.L = L; self.R = R ?? L; self.m = m
      self.tongue = tongue; self.lip = lip; self.blush = blush; self.tilt = tilt; self.lift = lift
    }
  }
  // Mondjes: een mond met open onderkant (top/bottom = hoe ver het midden zakt; negatief = frons), een lijn, een golfje, een "o".
  static func mond(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ top: Double, _ bottom: Double? = nil) -> [Double] {
    let c = { (t: Double, d: Double) in [lerp(x1, x2, t), lerp(y1, y2, t) + d * 4 / 3] }
    return [x1, y1] + c(1 / 3, top) + c(2 / 3, top) + [x2, y2] + c(2 / 3, bottom ?? top) + c(1 / 3, bottom ?? top)
  }
  static func lijn(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ zak: Double) -> [Double] { mond(x1, y1, x2, y2, zak) }
  static func golf(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ a: Double, _ b: Double) -> [Double] {
    [x1, y1, lerp(x1, x2, 1 / 3), y1 + a, lerp(x1, x2, 2 / 3), y2 + b, x2, y2, lerp(x1, x2, 2 / 3), y2 + b, lerp(x1, x2, 1 / 3), y1 + a]
  }
  static func ovaal(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double) -> [Double] {
    [cx - rx, cy, cx - rx, cy - ry * 4 / 3, cx + rx, cy - ry * 4 / 3, cx + rx, cy, cx + rx, cy + ry * 4 / 3, cx - rx, cy + ry * 4 / 3]
  }
  typealias G = Gezicht
  static let gezichten: [Stemming: Gezicht] = [
    .neutraal: G(m: lijn(98, 146, 136, 146, 5)),
    .tevreden: G(look: [7, 2], conv: 0, m: lijn(72, 145, 158, 144, 13)),
    .lachend: G(L: Oog(arc: 1), m: mond(81, 144.5, 159, 143.5, 7, 32), tongue: 1),
    .knipoog: G(look: [5, 0], L: Oog(), R: Oog(arc: 1), m: lijn(78, 144.5, 154, 141, 14)),
    .verrast: G(conv: 2, L: Oog(h: -1.45, ps: 0.88), m: ovaal(120.5, 160.5, 9.5, 14.5), lip: 0),
    .verdrietig: G(look: [0, 7], conv: 6, L: Oog(h: -0.57, tilt: 0.3), m: lijn(99, 148, 146, 148, -5.5)),
    .bezorgd: G(look: [0, -5], conv: 1, L: Oog(h: -0.95, tilt: 0.5, bow: 0, ps: 0.86), m: golf(100, 147.5, 140, 147.5, -5, 4)),
    .sceptisch: G(look: [0, 0], conv: 0, L: Oog(h: -0.45, tilt: 0.32, bow: 1, x: 4, y: -2), R: Oog(x: 9, y: -12), m: lijn(118, 156, 155, 142.5, 3.8)),
    .nadenkend: G(look: [-9, -12], conv: 0, m: golf(108, 148, 134, 145, -3, 2), tilt: -3),
    .luisterend: G(conv: 5, L: Oog(ps: 1.06), m: lijn(100, 147, 138, 147, 6), tilt: 3),
    .meelevend: G(look: [0, 3], conv: 5, L: Oog(h: -1.0, tilt: 0.16), m: lijn(98, 147.5, 140, 147.5, 6), tilt: 5),
    .trots: G(look: [0, 2], L: Oog(h: -0.4, tilt: -0.05, bow: 0), m: lijn(74, 143, 158, 142, 15), tilt: -4, lift: -2),
    .verlegen: G(look: [-8, 8], conv: 2, m: lijn(98, 147.5, 124, 147.5, 4), blush: 1, tilt: -5),
    .slaperig: G(look: [0, 5], L: Oog(h: -0.08, tilt: -0.12), m: ovaal(119, 156, 4.5, 3.5), lip: 0),
    .verward: G(conv: 0, L: Oog(x: -6, y: -7, ps: 0.85), R: Oog(x: 5, y: 6, ps: 1.12), m: golf(96, 148, 140, 146, -8, 8), tilt: 6),
    .nieuwsgierig: G(look: [6, -3], L: Oog(h: -1.45, ps: 1.1), m: ovaal(121, 157, 5, 6.5), lip: 0, tilt: 6),
    .enthousiast: G(conv: 3, L: Oog(h: -1.45, ps: 1.14), m: mond(76, 142, 160, 142, 6, 34), tongue: 1),
    .opgelucht: G(L: Oog(arc: 1, bend: 0), m: lijn(88, 145, 150, 145, 12)),
    .vastberaden: G(conv: 5, L: Oog(h: -0.62, tilt: -0.2, bow: 0, ps: 0.94), m: lijn(100, 148, 138, 145, 3), lift: -3),
    .dankbaar: G(L: Oog(arc: 1), m: lijn(88, 145, 150, 145, 13), blush: 0.7, tilt: 4),
    .pratend: G(m: lijn(96, 147, 142, 147, 7)),
    .slapend: G(L: Oog(arc: 1, bend: 0), m: lijn(108, 147.5, 130, 147.5, 3), lift: 2),
  ]
  static func gezicht(_ s: Stemming) -> Gezicht { gezichten[s.vorm] ?? gezichten[.neutraal]! }

  // Mengen: alle getallen tegelijk, zodat elke wissel vloeiend is.
  static let oogGetallen: [WritableKeyPath<Oog, Double>] = [\.h, \.tilt, \.bow, \.lo, \.lb, \.arc, \.bend, \.x, \.y, \.ps]
  static let getallen: [WritableKeyPath<Gezicht, Double>] = [\.conv, \.tongue, \.lip, \.blush, \.tilt, \.lift]
  static func meng(_ a: Gezicht, _ b: Gezicht, _ t: Double) -> Gezicht {
    var o = b
    for k in getallen { o[keyPath: k] = lerp(a[keyPath: k], b[keyPath: k], t) }
    for k in oogGetallen { o.L[keyPath: k] = lerp(a.L[keyPath: k], b.L[keyPath: k], t); o.R[keyPath: k] = lerp(a.R[keyPath: k], b.R[keyPath: k], t) }
    o.look = zip(a.look, b.look).map { lerp($0, $1, t) }; o.m = zip(a.m, b.m).map { lerp($0, $1, t) }
    return o
  }

  // Korte reacties (één keer): x/y verschuiven, r draaien, s = [breder, hoger]. t loopt van 0 tot 1.
  struct Beweging { var x = 0.0, y = 0.0, r = 0.0, s = [0.0, 0.0] }
  static let reactieBij: [Stemming: String] = [.lachend: "bounce", .enthousiast: "bounce", .verrast: "pop", .opgelucht: "sigh", .dankbaar: "nod"]
  static let reactieDuur: [String: Double] = ["bounce": 0.72, "nod": 0.76, "shake": 0.64, "pop": 0.42, "sigh": 1.3, "tilt": 0.9]
  static func reageer(_ naam: String, _ t: Double) -> Beweging {
    let w = { (n: Double, d: Double) in sin(t * .pi * n) * exp(-t * d) }, b = sin(t * .pi)
    switch naam {
    case "bounce": return Beweging(y: -abs(w(3, 3.2)) * 7, s: [w(6, 4) * 0.025, -w(6, 4) * 0.025])
    case "nod": return Beweging(y: abs(w(2, 2.4)) * 4, r: w(2, 2.4) * -1.2)
    case "shake": return Beweging(r: w(4, 3) * 4)
    case "pop": return Beweging(y: -b * 2, s: [b * 0.035, b * 0.04])
    case "sigh": return Beweging(y: b * 2, s: [b * 0.02, -b * 0.035])
    case "tilt": return Beweging(r: b * 6)
    default: return Beweging()
    }
  }

  // MARK: van getallen naar tekening (paint in melo-face.js)

  static func teken(_ ctx: GraphicsContext, _ f: Gezicht, knipper: Double = 0, praat: Double = 0, kijk: [Double] = [0, 0],
                    re: Beweging = Beweging(), adem: Double = 0) {
    var g = ctx
    // Kantelen om het midden van de kop (120, 112); schalen (reactie en ademen) vanaf de onderkant van de kaak (120, 196).
    g.translateBy(x: re.x, y: f.lift + re.y)
    g.translateBy(x: 120, y: 112); g.rotate(by: .degrees(f.tilt + re.r)); g.translateBy(x: -120, y: -112)
    g.translateBy(x: 120, y: 196); g.scaleBy(x: (1 + re.s[0]) * (1 + 0.008 * adem), y: (1 + re.s[1]) * (1 + 0.016 * adem)); g.translateBy(x: -120, y: -196)
    func vul(_ c: GraphicsContext, _ p: Path, _ k: Color, _ o: Double = 1) { if o > 0 { var c = c; c.opacity = o; c.fill(p, with: .color(k)) } }
    func trek(_ c: GraphicsContext, _ p: Path, _ k: Color, _ w: Double, _ o: Double = 1) {
      if o > 0 { var c = c; c.opacity = o; c.stroke(p, with: .color(k), style: StrokeStyle(lineWidth: w, lineCap: .round)) }
    }
    // Kop (oogbollen + lijf) en snuit.
    vul(g, ell(bol[0]), huid); vul(g, ell(bol[1]), huid); vul(g, lijf, huid); vul(g, snuit, snuitKleur)
    // Mond. Praten: de onderkant zakt mee met de tekst.
    var m = f.m
    if praat > 0 { m[9] += praat * 9; m[11] += praat * 9; m[1] -= praat; m[7] -= praat }
    var mondPad = Path()
    mondPad.move(to: pt(m[0], m[1])); mondPad.addCurve(to: pt(m[6], m[7]), control1: pt(m[2], m[3]), control2: pt(m[4], m[5]))
    mondPad.addCurve(to: pt(m[0], m[1]), control1: pt(m[8], m[9]), control2: pt(m[10], m[11])); mondPad.closeSubpath()
    // Lip: boven de mondlijn is het blauw, de snuit begint pas onder de mond. Ligt een mondhoek lager dan de bovenkant van de
    // snuit, dan loopt de rand er in een lange zachte S naartoe.
    let lt = min(140, m[1] - 2, m[7] - 2), T = bovenSnuit, kl = max(0, m[1] - T) * 5, kr = max(0, m[7] - T) * 5
    var lip = Path()
    lip.move(to: pt(m[0] - kl, lt)); lip.addLine(to: pt(m[0] - kl, T))
    lip.addCurve(to: pt(m[0], m[1]), control1: pt(m[0] - kl * 0.45, T), control2: pt(m[0] - kl * 0.4, m[1]))
    lip.addCurve(to: pt(m[6], m[7]), control1: pt(m[2], m[3]), control2: pt(m[4], m[5]))
    lip.addCurve(to: pt(m[6] + kr, T), control1: pt(m[6] + kr * 0.4, m[7]), control2: pt(m[6] + kr * 0.45, T))
    lip.addLine(to: pt(m[6] + kr, lt)); lip.closeSubpath()
    vul(g, lip, huid, f.lip)
    for b in blosje { vul(g, ell(b), blos, min(1, f.blush * 1.4)) }
    // Ogen: ring, oogwit, pupil met lichtpuntje (binnen het oogwit), oogleden in ringkleur (binnen de ring), dicht-oog-boogje.
    for i in 0..<2 {
      let e = i == 0 ? f.L : f.R, kant = i == 0 ? 1.0 : -1.0, wx = wit[i][0], wy = wit[i][1], wrx = wit[i][2], wry = wit[i][3]
      vul(g, ell(ring[i]), ringKleur); vul(g, ell(wit[i]), .white)
      let prx = wrx * 0.53 * e.ps, pry = wry * 0.56 * e.ps * max(0.02, 1 - e.arc * 1.15)
      var dx = f.look[0] + kijk[0] + f.conv * kant + e.x, dy = f.look[1] + kijk[1] + e.y
      let mx = wrx - prx - 1.5, my = wry - pry - 1.5, n = hypot(dx / mx, dy / my)
      if n > 1 { dx /= n; dy /= n }
      var binnen = g; binnen.clip(to: ell(wit[i]))
      if e.arc < 0.75 { vul(binnen, ell([wx + dx, wy + dy + e.arc * 6, prx, pry]), inkt) }
      if e.arc < 0.3 { vul(binnen, ell([wx + dx - 4.5 * e.ps, wy + dy - 7 * e.ps, 3.4 * e.ps, 3.4 * e.ps]), .white) }
      // Knipperen: beide leden naar elkaar toe.
      let h = lerp(e.h, 0.12, knipper), lo = lerp(e.lo, 0.2, knipper), yl = wy + lo * wry
      let Y = { (x: Double) in wy + h * wry - e.tilt * (x - wx) * kant }
      var boven = Path(), onder = Path()
      boven.move(to: pt(wx - 42, Y(wx - 42))); boven.addQuadCurve(to: pt(wx + 42, Y(wx + 42)), control: pt(wx, wy + h * wry + e.bow * 2))
      onder.move(to: pt(wx - 42, yl)); onder.addQuadCurve(to: pt(wx + 42, yl), control: pt(wx, yl - e.lb * 2))
      var bovenLid = boven, onderLid = onder
      bovenLid.addLine(to: pt(wx + 42, wy - 60)); bovenLid.addLine(to: pt(wx - 42, wy - 60)); bovenLid.closeSubpath()
      onderLid.addLine(to: pt(wx + 42, wy + 60)); onderLid.addLine(to: pt(wx - 42, wy + 60)); onderLid.closeSubpath()
      var lid = g; lid.clip(to: ell(ring[i]))
      vul(lid, bovenLid, ringKleur); trek(lid, boven, rand, 2.4, klem((h + 1.05) * 4))
      vul(lid, onderLid, ringKleur); trek(lid, onder, rand, 2, klem((1.05 - lo) * 4))
      // Dicht oog als boogje: ∩ (lachen) of ∪ (rustig, slapen).
      let ey = lerp(2, 11, e.bend) + wy, cy = lerp(15, -9, e.bend) + wy
      var boog = Path()
      boog.move(to: pt(wx - 20, ey)); boog.addCurve(to: pt(wx + 20, ey), control1: pt(wx - 13, cy), control2: pt(wx + 13, cy))
      trek(g, boog, inkt, 4.6, klem((e.arc - 0.35) / 0.45))
    }
    g.fill(mondPad, with: .color(inkt))
    g.stroke(mondPad, with: .color(inkt), style: StrokeStyle(lineWidth: 3.8, lineCap: .round, lineJoin: .round))
    // Tong: een koepel binnen de mond, pas als de mond echt open is.
    let onderkant = (m[1] + 3 * m[11] + 3 * m[9] + m[7]) / 8, bovenkant = (m[1] + 3 * m[3] + 3 * m[5] + m[7]) / 8, gat = onderkant - bovenkant
    var mondBinnen = g; mondBinnen.clip(to: mondPad)
    vul(mondBinnen, ell([(m[0] + m[6]) / 2, onderkant + 2, abs(m[6] - m[0]) * 0.3, max(1, gat * 0.75)]), tong,
        max(f.tongue, praat > 0 ? 0.9 : 0) * klem((gat - 5) / 6))
  }

  static func ell(_ a: [Double]) -> Path { Path(ellipseIn: CGRect(x: a[0] - a[2], y: a[1] - a[3], width: a[2] * 2, height: a[3] * 2)) }
  static func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

  /// Genoeg SVG-pad voor deze vormen: M, L, H, V, C, Q, Z (absoluut).
  static func pad(_ d: String) -> Path {
    var p = Path()
    let tokens = d.matches(of: try! Regex("[MLHVCQZ]|-?[0-9]*\\.?[0-9]+")).map { String(d[$0.range]) }
    var i = 0, cmd = "", cur = CGPoint.zero
    func n() -> CGFloat { defer { i += 1 }; return CGFloat(Double(tokens[i]) ?? 0) }
    func pt() -> CGPoint { CGPoint(x: n(), y: n()) }
    while i < tokens.count {
      if tokens[i].first!.isLetter { cmd = tokens[i]; i += 1; if cmd == "Z" { p.closeSubpath(); continue } }
      switch cmd {
      case "M": cur = pt(); p.move(to: cur); cmd = "L"
      case "L": cur = pt(); p.addLine(to: cur)
      case "H": cur.x = n(); p.addLine(to: cur)
      case "V": cur.y = n(); p.addLine(to: cur)
      case "C": let a = pt(), b = pt(); cur = pt(); p.addCurve(to: cur, control1: a, control2: b)
      case "Q": let a = pt(); cur = pt(); p.addQuadCurve(to: cur, control: a)
      default: i += 1
      }
    }
    return p
  }
}

private func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
private func klem(_ x: Double) -> Double { max(0, min(1, x)) }
/// Zacht beginnen en zacht landen (easeInOutCubic).
private func zacht(_ t: Double) -> Double { t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2 }

extension Color {
  init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) }
}
