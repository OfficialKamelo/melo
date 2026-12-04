// Formules in Melo's antwoorden (22 okt 2026: "huiswerk met formules, dan moet Melo je goed kunnen helpen").
// Dezelfde parser als de extensie en de iPhone: chat/rich.js (project.yml neemt ../../chat/rich.js mee) maakt van Markdown
// met LaTeX ($a^2$, \(…\), $$…$$, \[…\]) een boom. Op de iPhone tekent WebKit die boom als MathML. Op de Mac niet: WebKit
// start in de sandbox alleen met netwerkrecht, en Melo voor Mac heeft bewust geen netwerkrecht (Melo.entitlements; de maker
// 22 okt: "zelf tekenen"). Daarom hier: rich.js draait in JavaScriptCore (in de app zelf, geen hulpproces, geen netwerk) en
// Swift tekent de formules met STIX Two, het wiskundelettertype van macOS, als plaatje in de lopende tekst.
// Alleen een antwoord met een formule gaat hierdoor; de rest blijft gewone tekst (App.swift, Bubble).
import SwiftUI
import AppKit
import CoreText
import JavaScriptCore

enum Formule {
  /// Moet rich.js dit tekenen? Een formule, of opmaak die gewone tekst niet toont: kopjes, lijsten, vet (schrijfstijl zoals
  /// June, 22 okt: vette kopjes, genummerde punten, een huisartsblok) of een tabel.
  static func opmaak(in t: String) -> Bool {
    zit(in: t) || t.contains("**") || t.firstMatch(of: #/(?m)^\s{0,3}(#{1,6}\s|[-*•]\s|\d{1,2}[.)]\s|\|.*\|)/#) != nil
  }

  /// Staat er een formule in? $…$ met rekentekens of een letter met een cijfer (niet "€5 of $10"), \(…\), \[…\] of $$.
  /// Zelfde regel als `mathy` in rich.js.
  static func zit(in t: String) -> Bool {
    guard t.contains("$") || t.contains("\\(") || t.contains("\\[") else { return false }
    if t.contains("$$") || t.contains("\\(") || t.contains("\\[") { return true }
    return t.matches(of: #/\$(?!\s)([^$\n]*?[^\s$\\])\$(?!\d)/#).contains { m in
      let s = String(m.1)
      return s.firstMatch(of: #/[\\^_=+\-*\/<>]|^[a-zA-Z]$|\d[a-zA-Z]|[a-zA-Z]\d/#) != nil && s.firstMatch(of: #/^\d+([.,]\d+)?$/#) == nil
    }
  }

  /// rich.js in JavaScriptCore. meloBlokken(tekst, taal) geeft de boom als JSON: {t: tag, a: attrs, k: kinderen} of {s: tekst},
  /// en bij een formule ook alt (de formule als leesbare tekst, voor VoiceOver).
  private static let js: JSContext? = {
    guard let url = Bundle.main.url(forResource: "rich", withExtension: "js"),
          let rich = try? String(contentsOf: url, encoding: .utf8), let c = JSContext() else { return nil }
    c.evaluateScript(rich)
    c.evaluateScript("""
      globalThis.meloBlokken = (t, lang) => {
        const R = KameloRich;
        const norm = n => typeof n === 'string' || typeof n === 'number' ? { s: String(n) } : {
          t: n.tag, k: (n.kids || []).map(norm), alt: n.tag === 'math' ? R.treeText(n) : undefined,
          a: Object.fromEntries(Object.entries(n.attrs || {}).filter(([, v]) => v != null && v !== false).map(([k, v]) => [k, String(v)])) };
        return JSON.stringify(R.parse(t, { lang }).map(norm));
      };
      """)
    return c.objectForKeyedSubscript("meloBlokken").isUndefined ? nil : c
  }()

  private static var bewaard: [String: [Knoop]] = [:]
  /// De blokken van een antwoord (alinea's, lijsten, formules op een eigen regel). nil als rich.js er niet is.
  static func blokken(_ t: String, taal: String) -> [Knoop]? {
    if let b = bewaard[taal + "\u{1}" + t] { return b }
    guard let f = js?.objectForKeyedSubscript("meloBlokken"), let s = f.call(withArguments: [t, taal])?.toString(),
          let b = try? JSONDecoder().decode([Knoop].self, from: Data(s.utf8)) else { return nil }
    if bewaard.count > 200 { bewaard.removeAll() }
    bewaard[taal + "\u{1}" + t] = b
    return b
  }
}

/// Eén knoop uit rich.js: een element (t, a, k) of tekst (s).
struct Knoop: Decodable {
  let t: String?, s: String?, a: [String: String]?, k: [Knoop]?, alt: String?
  var kids: [Knoop] { k ?? [] }
  var tekst: String { s ?? kids.map(\.tekst).joined() }
  func attr(_ n: String) -> String? { a?[n] }
}

/// Een antwoord met formules: tekst zoals de rest van de chat (lettertype, kleur en selecteren komen van Bubble), formules
/// getekend. Lukt rich.js niet, dan gewoon de tekst.
struct FormuleTekst: View {
  let tekst: String
  var grootte: CGFloat = 15
  var regel: CGFloat = 21
  var taal = "nl"
  @Environment(\.colorScheme) private var schema

  var body: some View {
    if let blokken = Formule.blokken(tekst, taal: taal) {
      VStack(alignment: .leading, spacing: regel * 0.45) {
        ForEach(blokken.indices, id: \.self) { i in blok(blokken[i]) }
      }
    } else if let a = try? AttributedString(markdown: tekst, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
      // rich.js niet geladen: dan nog vet en cursief, niet de sterretjes.
      Text(a)
    } else {
      Text(tekst)
    }
  }

  private var kleur: CGColor { (schema == .dark ? NSColor.white : NSColor.black).withAlphaComponent(0.85).cgColor }

  @ViewBuilder private func blok(_ n: Knoop) -> some View {
    switch n.t ?? "" {
    // fixedSize: anders kortte SwiftUI een alinea met een formule-plaatje erin af met "…".
    case "p": regelTekst(n.kids).fixedSize(horizontal: false, vertical: true)
    case "h1", "h2", "h3", "h4", "h5", "h6": regelTekst(n.kids).bold().fixedSize(horizontal: false, vertical: true)
    case "div" where n.attr("class") == "mathblock":
      if let m = n.kids.first(where: { $0.t == "math" }) {
        let f = Wiskunde(grootte: grootte * 1.2, kleur: kleur).plaatje(m, blok: true)
        Image(nsImage: f.beeld).resizable().aspectRatio(contentMode: .fit)
          .frame(maxWidth: f.beeld.size.width).frame(maxWidth: .infinity)
          .accessibilityLabel(m.alt ?? "")
      }
    case "ul", "ol": lijst(n)
    case "pre":
      Text(n.tekst).font(.system(size: grootte * 0.87, design: .monospaced))
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    case "div" where n.attr("class") == "tablewrap": tabel(n)
    case "hr": Divider()
    default: regelTekst(n.kids.isEmpty ? [n] : n.kids).fixedSize(horizontal: false, vertical: true)
    }
  }

  private func lijst(_ n: Knoop) -> AnyView {
    let genummerd = n.t == "ol", begin = Int(n.attr("start") ?? "") ?? 1
    let items = n.kids.filter { $0.t == "li" }
    return AnyView(VStack(alignment: .leading, spacing: 3) {
      ForEach(items.indices, id: \.self) { i in
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Text(genummerd ? "\(begin + i)." : "•").monospacedDigit()
          VStack(alignment: .leading, spacing: 3) {
            let binnen = items[i].kids.filter { $0.t != "ul" && $0.t != "ol" }
            let onder = items[i].kids.filter { $0.t == "ul" || $0.t == "ol" }
            if !binnen.isEmpty { regelTekst(binnen).fixedSize(horizontal: false, vertical: true) }
            ForEach(onder.indices, id: \.self) { j in lijst(onder[j]) }
          }
        }
      }
    })
  }

  private func tabel(_ n: Knoop) -> some View {
    func rijen(_ k: Knoop) -> [Knoop] { k.t == "tr" ? [k] : k.kids.flatMap(rijen) }
    let alle = rijen(n)
    return Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 5) {
      ForEach(alle.indices, id: \.self) { r in
        GridRow {
          ForEach(alle[r].kids.indices, id: \.self) { c in
            let cel = alle[r].kids[c]
            regelTekst(cel.kids).fontWeight(cel.t == "th" ? .semibold : nil)
              .gridColumnAlignment(cel.attr("class") == "r" ? .trailing : .leading)
          }
        }
        if r == 0 && alle.count > 1 { Divider() }
      }
    }
  }

  /// Lopende tekst: vet, schuin, code en formules (als plaatje op de grondlijn van de tekst).
  private func regelTekst(_ kids: [Knoop], vet: Bool = false, schuin: Bool = false) -> Text {
    kids.reduce(Text("")) { $0 + stuk($1, vet: vet, schuin: schuin) }
  }
  private func stuk(_ n: Knoop, vet: Bool, schuin: Bool) -> Text {
    if let s = n.s { return Text(s).bold(vet).italic(schuin) }
    switch n.t ?? "" {
    case "b", "strong": return regelTekst(n.kids, vet: true, schuin: schuin)
    case "i", "em": return regelTekst(n.kids, vet: vet, schuin: true)
    case "code": return Text(n.tekst).font(.system(size: grootte * 0.87, design: .monospaced))
    case "br": return Text("\n")
    case "math":
      let f = Wiskunde(grootte: grootte * 1.08, kleur: kleur).plaatje(n, blok: false)
      return Text(Image(nsImage: f.beeld)).baselineOffset(-f.onder)
    default: return regelTekst(n.kids, vet: vet, schuin: schuin)
    }
  }
}

// MARK: - Formules tekenen

/// Een getekend stuk formule: breedte, hoogte boven en diepte onder de grondlijn, en hoe je het tekent (x, y = grondlijn).
struct Doos {
  var w: CGFloat, a: CGFloat, d: CGFloat
  var teken: (CGContext, CGFloat, CGFloat) -> Void = { _, _, _ in }
}

/// Tekent een MathML-boom van rich.js zoals TeX het ongeveer zou doen: machten en indices kleiner, breuken rond de as van
/// de formule, haakjes die met de inhoud meegroeien als het \left( … \right) is (anders niet, zoals in rich.js).
struct Wiskunde {
  let grootte: CGFloat
  let kleur: CGColor

  /// Stijl: lettergrootte en of het een formule op een eigen regel is (grotere sommen, limieten erboven en eronder).
  private struct Stijl { var maat: CGFloat; var blok: Bool; var diep = 0
    var klein: Stijl { Stijl(maat: diep >= 1 ? maat * 0.8 : maat * 0.7, blok: false, diep: diep + 1) }
    var tekst: Stijl { Stijl(maat: maat, blok: false, diep: diep) }
  }

  func plaatje(_ m: Knoop, blok: Bool) -> (beeld: NSImage, onder: CGFloat) {
    let b = rij(m.kids, Stijl(maat: grootte, blok: blok || m.attr("display") == "block"))
    // Boven en onder 1 pt rand (anders valt de onderkant van een g of de streep van een wortel eraf), opzij niets extra:
    // anders stond er een gat tussen "x = 5" en de punt erna.
    let rand: CGFloat = 1, h = ceil(b.a + b.d + 2 * rand), w = ceil(b.w + 0.5)
    let kleur = self.kleur
    let beeld = NSImage(size: CGSize(width: w, height: h), flipped: false) { _ in
      guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
      ctx.setFillColor(kleur); ctx.setStrokeColor(kleur); ctx.textMatrix = .identity
      b.teken(ctx, 0, rand + b.d)
      return true
    }
    beeld.accessibilityDescription = m.alt
    return (beeld, b.d + rand)
  }

  // MARK: letters

  private func font(_ naam: String, _ maat: CGFloat) -> CTFont { CTFontCreateWithName(naam as CFString, maat, nil) }
  private func tekst(_ s: String, _ f: CTFont) -> Doos {
    let attr = NSAttributedString(string: s, attributes: [.font: f, NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true])
    let lijn = CTLineCreateWithAttributedString(attr)
    let w = CGFloat(CTLineGetTypographicBounds(lijn, nil, nil, nil))
    let inkt = CTLineGetBoundsWithOptions(lijn, .useGlyphPathBounds), maat = CTFontGetSize(f)
    return Doos(w: w, a: max(inkt.maxY, maat * 0.46), d: max(-inkt.minY, 0)) { ctx, x, y in
      ctx.textPosition = CGPoint(x: x, y: y); CTLineDraw(lijn, ctx)
    }
  }
  private static let dubbel: [Character: String] = ["R": "ℝ", "N": "ℕ", "Z": "ℤ", "Q": "ℚ", "C": "ℂ", "P": "ℙ", "H": "ℍ"]
  private func letter(_ n: Knoop, _ st: Stijl) -> Doos {
    let s = n.tekst
    switch n.attr("mathvariant") {
    case "bold": return tekst(s, font("STIXTwoText-Bold", st.maat))
    case "double-struck": return tekst(String(s.map { Self.dubbel[$0].map(Character.init) ?? $0 }), font("STIXTwoMath-Regular", st.maat))
    case "normal": return tekst(s, font("STIXTwoText", st.maat))
    default:
      // Eén letter schuin (x, α); hoofdletters uit het Grieks en namen als "sin" rechtop, zoals in TeX.
      let schuin = s.count == 1 && s.unicodeScalars.allSatisfy { CharacterSet.letters.contains($0) } && !("Α"..."Ω").contains(s)
      return tekst(s, font(schuin ? "STIXTwoText-Italic" : "STIXTwoText", st.maat))
    }
  }

  // MARK: tekens

  private enum Soort { case gewoon, binair, relatie, leesteken, open, dicht, groot }
  private static let relaties = Set("=<>≤≥≠≈∼≡∝→←⇒⇐↔⇔↦∈∉⊂⊆∋≅≃≪≫∥⊥:")
  private static let binair = Set("+−±∓×÷·∘∪∩∧∨∖⋆∗")
  private func soort(_ n: Knoop) -> Soort {
    guard n.t == "mo" else { return .gewoon }
    if n.attr("largeop") == "true" { return .groot }
    guard n.tekst.count == 1, let c = n.tekst.first else { return .gewoon }
    if "∑∏∫∬∮".contains(c) { return .groot }
    if Self.relaties.contains(c) { return .relatie }
    if Self.binair.contains(c) { return .binair }
    if ",;".contains(c) { return .leesteken }
    if "([{⟨⌊⌈".contains(c) { return .open }
    if ")]}⟩⌋⌉".contains(c) { return .dicht }
    return .gewoon
  }

  private func teken(_ n: Knoop, _ st: Stijl) -> Doos {
    let s = n.tekst
    if soort(n) == .groot {
      // ∑ en ∫: op een eigen regel groter dan de tekst, in de zin iets groter.
      let f = font("STIXTwoMath-Regular", st.maat * (st.blok ? (s == "∫" || s == "∮" || s == "∬" ? 2.0 : 1.6) : 1.25))
      var b = tekst(s, f)
      // Zo verschuiven dat het teken rond de as van de formule staat.
      let midden = (b.a - b.d) / 2, as_ = st.maat * 0.26
      let schuif = as_ - midden, t = b.teken
      b.teken = { ctx, x, y in t(ctx, x, y + schuif) }
      b.a += schuif; b.d -= schuif
      return b
    }
    let f = s.unicodeScalars.allSatisfy({ $0.isASCII && CharacterSet.alphanumerics.contains($0) }) ? font("STIXTwoText", st.maat) : font("STIXTwoMath-Regular", st.maat)
    return tekst(s, f)
  }

  /// Een haakje zo hoog als a + d: ( ) [ ] | als lijntjes getekend, de rest uitgerekt.
  private func haakje(_ c: String, a: CGFloat, d: CGFloat, _ st: Stijl) -> Doos {
    let gewoon = tekst(c, font("STIXTwoMath-Regular", st.maat))
    let h = a + d
    if h <= (gewoon.a + gewoon.d) * 1.15 || c.isEmpty { return gewoon }
    let m = st.maat, lw = max(m * 0.06, 0.9), w = min(max(m * 0.34, h * 0.11), m * 0.6), zij = m * 0.08
    switch c {
    case "(", ")":
      let links = c == "("
      return Doos(w: w + 2 * zij, a: a, d: d) { ctx, x0, y in
        let x = x0 + zij, boven = y + a, onder = y - d, eind = links ? x + w * 0.95 : x + w * 0.05
        let buiten = links ? x + w * 0.02 : x + w * 0.98, binnen = links ? buiten + lw * 1.7 : buiten - lw * 1.7
        let p = CGMutablePath()
        p.move(to: CGPoint(x: eind, y: boven))
        p.addCurve(to: CGPoint(x: eind, y: onder), control1: CGPoint(x: buiten, y: boven - h * 0.18), control2: CGPoint(x: buiten, y: onder + h * 0.18))
        p.addCurve(to: CGPoint(x: eind, y: boven), control1: CGPoint(x: binnen, y: onder + h * 0.2), control2: CGPoint(x: binnen, y: boven - h * 0.2))
        ctx.addPath(p); ctx.fillPath()
      }
    case "[", "]", "|", "‖", "⌊", "⌋", "⌈", "⌉":
      let smal = c == "|" || c == "‖"
      let breed = smal ? m * (c == "‖" ? 0.3 : 0.18) : w * 0.8
      return Doos(w: breed + 2 * zij, a: a, d: d) { ctx, x0, y in
        let x = x0 + zij, boven = y + a, onder = y - d
        ctx.setLineWidth(lw); ctx.setLineCap(.butt); ctx.setLineJoin(.miter)
        switch c {
        case "|": ctx.move(to: CGPoint(x: x + breed / 2, y: boven)); ctx.addLine(to: CGPoint(x: x + breed / 2, y: onder))
        case "‖": for dx in [breed * 0.25, breed * 0.75] { ctx.move(to: CGPoint(x: x + dx, y: boven)); ctx.addLine(to: CGPoint(x: x + dx, y: onder)) }
        default:
          let links = "[⌊⌈".contains(c), staaf = links ? x + lw : x + breed - lw, punt = links ? x + breed : x
          let boven2 = c == "⌊" || c == "⌋", onder2 = c == "⌈" || c == "⌉"
          ctx.move(to: CGPoint(x: boven2 ? staaf : punt, y: boven - (boven2 ? 0 : lw / 2)))
          if !boven2 { ctx.addLine(to: CGPoint(x: staaf, y: boven - lw / 2)) }
          ctx.addLine(to: CGPoint(x: staaf, y: onder + (onder2 ? 0 : lw / 2)))
          if !onder2 { ctx.addLine(to: CGPoint(x: punt, y: onder + lw / 2)) }
        }
        ctx.strokePath()
      }
    default:
      // { } ⟨ ⟩: het teken in de hoogte uitrekken.
      let schaal = h / max(gewoon.a + gewoon.d, 1)
      return Doos(w: gewoon.w, a: a, d: d) { ctx, x, y in
        ctx.saveGState()
        ctx.translateBy(x: x, y: y - d); ctx.scaleBy(x: 1, y: schaal)
        gewoon.teken(ctx, 0, gewoon.d)
        ctx.restoreGState()
      }
    }
  }

  // MARK: bouwen

  private func doos(_ n: Knoop, _ st: Stijl) -> Doos {
    if let s = n.s { return tekst(s, font("STIXTwoText", st.maat)) }
    let k = n.kids
    switch n.t ?? "" {
    case "mi": return letter(n, st)
    case "mn": return tekst(n.tekst, font("STIXTwoText", st.maat))
    case "mo": return teken(n, st)
    case "mtext": return tekst(n.tekst, font("STIXTwoText", st.maat))
    case "mspace":
      let em = Double((n.attr("width") ?? "0").replacingOccurrences(of: "em", with: "")) ?? 0
      return Doos(w: CGFloat(em) * st.maat, a: 0, d: 0)
    case "msup", "msub", "msubsup": return scripts(n, st)
    case "munder", "mover", "munderover": return erbovenEronder(n, st)
    case "mfrac": return breuk(n, st)
    case "msqrt": return wortel(rij(k, st), nil, st)
    case "mroot": return wortel(doos(k.first ?? n, st), k.count > 1 ? doos(k[1], st.klein.klein) : nil, st)
    case "mtable": return tabel(n, st)
    case "mrow" where n.attr("class") == "boxed":
      let b = rij(k, st), p = st.maat * 0.18
      return Doos(w: b.w + 2 * p, a: b.a + p, d: b.d + p) { ctx, x, y in
        b.teken(ctx, x + p, y)
        ctx.setLineWidth(max(st.maat * 0.06, 1))
        ctx.addPath(CGPath(roundedRect: CGRect(x: x + 0.5, y: y - b.d - p + 0.5, width: b.w + 2 * p - 1, height: b.a + b.d + 2 * p - 1), cornerWidth: 3, cornerHeight: 3, transform: nil))
        ctx.strokePath()
      }
    default: return rij(k, st)
    }
  }

  /// Naast elkaar, met ruimte rond = en + zoals in TeX, en meegroeiende haakjes (stretchy="true").
  private func rij(_ kids: [Knoop], _ st: Stijl) -> Doos {
    let gewone = kids.enumerated().filter { $0.element.attr("stretchy") != "true" }.map { ($0.offset, doos($0.element, st)) }
    var dozen = Dictionary(uniqueKeysWithValues: gewone)
    let a = gewone.map { $0.1.a }.max() ?? st.maat * 0.46, d = gewone.map { $0.1.d }.max() ?? 0
    for (i, n) in kids.enumerated() where n.attr("stretchy") == "true" {
      dozen[i] = haakje(n.tekst, a: max(a, st.maat * 0.7) + st.maat * 0.06, d: max(d, st.maat * 0.2) + st.maat * 0.06, st)
    }
    // Ruimte: thick (relatie) 5/18 em, medium (binair) 4/18 em, na een komma 3/18 em; niet in machten en indices.
    var stukken: [(CGFloat, Doos)] = [], x: CGFloat = 0, vorige: Soort? = nil
    for (i, n) in kids.enumerated() {
      guard let b = dozen[i] else { continue }
      var s = soort(n)
      if s == .binair && (vorige == nil || vorige == .binair || vorige == .relatie || vorige == .open || vorige == .leesteken) { s = .gewoon }
      let ruim: CGFloat = st.diep > 0 ? 0 : (s == .relatie ? 5 : s == .binair ? 4 : 0) / 18 * st.maat
      if vorige == .leesteken && st.diep == 0 { x += 3 / 18 * st.maat }
      x += ruim
      stukken.append((x, b))
      x += b.w + ruim
      vorige = s
    }
    let aa = stukken.map { $0.1.a }.max() ?? 0, dd = stukken.map { $0.1.d }.max() ?? 0
    return Doos(w: x, a: aa, d: dd) { ctx, x0, y in for (dx, b) in stukken { b.teken(ctx, x0 + dx, y) } }
  }

  private func scripts(_ n: Knoop, _ st: Stijl) -> Doos {
    let k = n.kids
    guard let basisKnoop = k.first else { return Doos(w: 0, a: 0, d: 0) }
    let basis = doos(basisKnoop, st), klein = st.klein
    let onder = n.t == "msub" || n.t == "msubsup" ? (k.count > 1 ? doos(k[1], klein) : nil) : nil
    let boven = n.t == "msup" ? (k.count > 1 ? doos(k[1], klein) : nil) : n.t == "msubsup" ? (k.count > 2 ? doos(k[2], klein) : nil) : nil
    // Een kleine letter als basis: macht iets lager; een breuk of haakje als basis: tegen de bovenkant aan.
    var op = max(st.maat * 0.42, basis.a - (boven?.a ?? 0) * 0.45)
    var neer = max(st.maat * 0.2, basis.d + (onder?.a ?? 0) * 0.15 - st.maat * 0.05)
    if let b = boven, let o = onder {
      let gat = (op - b.d) - (o.a - neer)
      if gat < st.maat * 0.12 { let extra = (st.maat * 0.12 - gat) / 2; op += extra; neer += extra }
    }
    let sx = basis.w + st.maat * 0.04, w = sx + max(boven?.w ?? 0, onder?.w ?? 0) + st.maat * 0.04
    let a = max(basis.a, boven.map { op + $0.a } ?? 0), d = max(basis.d, onder.map { neer + $0.d } ?? 0)
    return Doos(w: w, a: a, d: d) { ctx, x, y in
      basis.teken(ctx, x, y)
      boven?.teken(ctx, x + sx, y + op)
      onder?.teken(ctx, x + sx, y - neer)
    }
  }

  private func erbovenEronder(_ n: Knoop, _ st: Stijl) -> Doos {
    let k = n.kids
    guard let basisKnoop = k.first else { return Doos(w: 0, a: 0, d: 0) }
    let basis = doos(basisKnoop, st)
    // \vec, \hat, \bar boven een letter (accent="true").
    if n.t == "mover", n.attr("accent") == "true", k.count > 1 {
      let c = k[1].tekst, m = st.maat
      if c == "¯" || c == "→" {
        let top = basis.a + m * 0.12
        return Doos(w: basis.w, a: top + m * (c == "→" ? 0.18 : 0.06), d: basis.d) { ctx, x, y in
          basis.teken(ctx, x, y)
          ctx.setLineWidth(max(m * 0.05, 0.8))
          ctx.move(to: CGPoint(x: x + m * 0.05, y: y + top)); ctx.addLine(to: CGPoint(x: x + basis.w - m * 0.02, y: y + top))
          if c == "→" {
            ctx.move(to: CGPoint(x: x + basis.w - m * 0.15, y: y + top + m * 0.1)); ctx.addLine(to: CGPoint(x: x + basis.w - m * 0.02, y: y + top))
            ctx.addLine(to: CGPoint(x: x + basis.w - m * 0.15, y: y + top - m * 0.1))
          }
          ctx.strokePath()
        }
      }
      let acc = tekst(c == "^" ? "ˆ" : c, font("STIXTwoMath-Regular", m))
      let op = basis.a - acc.d + m * 0.02 - m * 0.3
      return Doos(w: max(basis.w, acc.w), a: max(basis.a, op + acc.a), d: basis.d) { ctx, x, y in
        basis.teken(ctx, x + max(0, acc.w - basis.w) / 2, y)
        acc.teken(ctx, x + max(0, basis.w - acc.w) / 2 + m * 0.06, y + op)
      }
    }
    if n.t == "munder", k.count > 1, k[1].tekst == "_" {
      return Doos(w: basis.w, a: basis.a, d: basis.d + st.maat * 0.15) { ctx, x, y in
        basis.teken(ctx, x, y)
        ctx.setLineWidth(max(st.maat * 0.05, 0.8))
        ctx.move(to: CGPoint(x: x, y: y - basis.d - st.maat * 0.1)); ctx.addLine(to: CGPoint(x: x + basis.w, y: y - basis.d - st.maat * 0.1)); ctx.strokePath()
      }
    }
    let klein = st.klein, gat = st.maat * 0.1
    let onder = n.t != "mover" && k.count > 1 ? doos(k[1], klein) : nil
    let boven = n.t == "mover" ? (k.count > 1 ? doos(k[1], klein) : nil) : n.t == "munderover" ? (k.count > 2 ? doos(k[2], klein) : nil) : nil
    let w = max(basis.w, onder?.w ?? 0, boven?.w ?? 0)
    let a = basis.a + (boven.map { gat + $0.d + $0.a } ?? 0), d = basis.d + (onder.map { gat + $0.a + $0.d } ?? 0)
    return Doos(w: w, a: a, d: d) { ctx, x, y in
      basis.teken(ctx, x + (w - basis.w) / 2, y)
      if let b = boven { b.teken(ctx, x + (w - b.w) / 2, y + basis.a + gat + b.d) }
      if let o = onder { o.teken(ctx, x + (w - o.w) / 2, y - basis.d - gat - o.a) }
    }
  }

  private func breuk(_ n: Knoop, _ st: Stijl) -> Doos {
    let k = n.kids
    // Op een eigen regel even groot als de tekst, in een zin kleiner (zoals \frac in TeX).
    let binnen = st.blok ? st.tekst : st.klein
    let teller = doos(k.first ?? Knoop(t: nil, s: "", a: nil, k: nil, alt: nil), binnen)
    let noemer = doos(k.count > 1 ? k[1] : Knoop(t: nil, s: "", a: nil, k: nil, alt: nil), binnen)
    let m = st.maat, as_ = m * 0.26, dik = n.attr("linethickness") == "0" ? 0 : max(m * 0.055, 0.9), gat = m * (st.blok ? 0.14 : 0.1)
    let rand = m * 0.1, w = max(teller.w, noemer.w) + 2 * rand
    let tellerY = as_ + dik / 2 + gat + teller.d, noemerY = as_ - dik / 2 - gat - noemer.a
    return Doos(w: w, a: tellerY + teller.a, d: -noemerY + noemer.d) { ctx, x, y in
      teller.teken(ctx, x + (w - teller.w) / 2, y + tellerY)
      noemer.teken(ctx, x + (w - noemer.w) / 2, y + noemerY)
      if dik > 0 { ctx.fill(CGRect(x: x + rand * 0.5, y: y + as_ - dik / 2, width: w - rand, height: dik)) }
    }
  }

  private func wortel(_ inhoud: Doos, _ index: Doos?, _ st: Stijl) -> Doos {
    let m = st.maat, lw = max(m * 0.055, 0.9), gat = m * 0.12
    let top = inhoud.a + gat + lw, bodem = inhoud.d + m * 0.06, teken = m * 0.6
    let extra = index.map { max(0, $0.w - teken * 0.45) } ?? 0
    let w = extra + teken + inhoud.w + m * 0.12
    return Doos(w: w, a: max(top, index.map { (top + bodem) * 0.62 - bodem + $0.a + $0.d } ?? 0), d: bodem) { ctx, x0, y in
      let x = x0 + extra, yb = y - bodem, yt = y + top - lw / 2, h = yt - yb
      ctx.setLineJoin(.miter); ctx.setLineCap(.butt)
      ctx.setLineWidth(lw * 0.7)
      ctx.move(to: CGPoint(x: x + teken * 0.02, y: yb + h * 0.42)); ctx.addLine(to: CGPoint(x: x + teken * 0.2, y: yb + h * 0.5)); ctx.strokePath()
      ctx.setLineWidth(lw * 1.5)
      ctx.move(to: CGPoint(x: x + teken * 0.2, y: yb + h * 0.5)); ctx.addLine(to: CGPoint(x: x + teken * 0.48, y: yb)); ctx.strokePath()
      ctx.setLineWidth(lw)
      ctx.move(to: CGPoint(x: x + teken * 0.48, y: yb)); ctx.addLine(to: CGPoint(x: x + teken, y: yt))
      ctx.addLine(to: CGPoint(x: x + teken + inhoud.w + m * 0.1, y: yt)); ctx.strokePath()
      inhoud.teken(ctx, x + teken + m * 0.04, y)
      index?.teken(ctx, x0 + max(0, teken * 0.45 - (index?.w ?? 0)) , yb + h * 0.62 + (index?.d ?? 0))
    }
  }

  private func tabel(_ n: Knoop, _ st: Stijl) -> Doos {
    // displaystyle="true" (aligned in rich.js): breuken op ware grootte; anders zoals in MathML in tekstgrootte.
    let cellen = n.kids.filter { $0.t == "mtr" }.map { $0.kids.filter { $0.t == "mtd" } }
    let rijen = cellen.map { $0.map { rij($0.kids, $0.attr("displaystyle") == "true" ? Stijl(maat: st.maat, blok: true, diep: st.diep) : st.tekst) } }
    guard !rijen.isEmpty else { return Doos(w: 0, a: 0, d: 0) }
    // Bij aligned staan de kolommen tegen elkaar aan (de = hoort bij de rechterkant); bij een matrix 0,9 em ertussen.
    let lijn = cellen.first?.first?.attr("columnalign") != nil
    let kolommen = rijen.map(\.count).max() ?? 0, kgat = lijn ? 0 : st.maat * 0.9, rgat = st.maat * (lijn ? 0.45 : 0.3)
    let breed = (0..<kolommen).map { c in rijen.compactMap { c < $0.count ? $0[c].w : nil }.max() ?? 0 }
    let boven = rijen.map { $0.map(\.a).max() ?? st.maat * 0.7 }, onder = rijen.map { $0.map(\.d).max() ?? st.maat * 0.2 }
    let hoog = zip(boven, onder).map(+).reduce(0, +) + rgat * CGFloat(rijen.count - 1)
    let w = breed.reduce(0, +) + kgat * CGFloat(max(kolommen - 1, 0)), as_ = st.maat * 0.26
    let a = hoog / 2 + as_, d = hoog / 2 - as_
    return Doos(w: w, a: a, d: d) { ctx, x0, y in
      var yr = y + a
      for (r, rij) in rijen.enumerated() {
        yr -= boven[r]
        var x = x0
        for (c, cel) in rij.enumerated() {
          let uitlijn = cellen[r][c].attr("columnalign"), dx = uitlijn == "right" ? breed[c] - cel.w : uitlijn == "left" ? 0 : (breed[c] - cel.w) / 2
          cel.teken(ctx, x + dx, yr); x += breed[c] + kgat
        }
        yr -= onder[r] + rgat
      }
    }
  }
}

#if DEBUG
/// Vaste antwoorden om het tekenen te zien zonder de AI van Apple (startargument -formuleProef, alleen in Debug).
enum FormuleProef {
  static let gesprek: [(ik: Bool, tekst: String)] = [
    // Echte antwoorden van het model van Apple (22 okt, met de formule-instructie): \[ … \], \( … \), aligned, \text.
    (true, "Los op: 3x + 7 = 22"),
    (false, "Ik zie dat je een vergelijking hebt met een onbekende, die je wilt oplossen. Je kunt de vergelijking oplossen door de onbekende te isoleren. Dat doe je door alle termen met de onbekende aan één kant van de vergelijking te brengen en de constante termen aan de andere kant. Om de onbekende te isoleren, trek je 7 af van beide kanten van de vergelijking. Dat geeft:\n\n\\[\n\\begin{aligned}\n3x + 7 - 7 &= 22 - 7 \\\\\n3x &= 15\n\\end{aligned}\n\\]\n\nVervolgens deel je beide kanten van de vergelijking door 3. Dat geeft:\n\n\\[\n\\begin{aligned}\n\\frac{3x}{3} &= \\frac{15}{3} \\\\\nx &= 5\n\\end{aligned}\n\\]\n\nDus de oplossing van de vergelijking is \\( x = 5 \\)."),
    (true, "Wat is de abc-formule?"),
    (false, "De abc-formule is een manier om de wortels van een kwadratische vergelijking te vinden. Een kwadratische vergelijking is een vergelijking die de vorm heeft:\n\n\\[ ax^2 + bx + c = 0 \\]\n\nwaarbij \\( a \\), \\( b \\) en \\( c \\) getallen zijn, en \\( a \\neq 0 \\). De abc-formule is:\n\n\\[ x = \\frac{-b \\pm \\sqrt{b^2 - 4ac}}{2a} \\]\n\nHierbij is de term onder de wortel, \\( b^2 - 4ac \\), de discriminant. De discriminant vertelt je of er twee reële wortels zijn, één reële wortel of geen wortels."),
    (true, "Laat de formules van Einstein en Schrödinger zien"),
    (false, "De veldvergelijkingen van Einstein:\n\n$$R_{\\mu\\nu} - \\tfrac{1}{2}R\\,g_{\\mu\\nu} + \\Lambda g_{\\mu\\nu} = \\frac{8\\pi G}{c^4}T_{\\mu\\nu}$$\n\nDe vergelijking van Schrödinger:\n\n$$i\\hbar\\frac{\\partial}{\\partial t}\\Psi(\\mathbf{r},t) = \\left[-\\frac{\\hbar^2}{2m}\\nabla^2 + V(\\mathbf{r},t)\\right]\\Psi(\\mathbf{r},t)$$\n\nEn de zètafunctie: $\\zeta(s) = \\sum_{n=1}^{\\infty} \\frac{1}{n^s}$."),
    (true, "Hoe gaat het met je?"),
    (false, "Goed, dank je. Waar zit je vandaag mee? Ik denk graag mee, ook over je huiswerk."),
  ]
}
#endif
