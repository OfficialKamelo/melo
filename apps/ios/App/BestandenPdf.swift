// Pdf's tekenen voor Bestanden.swift (31 okt 2026): een document op A4 en dia's in 16:9, met CoreText.
// Blok voor blok: past een alinea niet meer, dan gaat hij verder op de volgende pagina; een tabelrij gaat in zijn geheel
// naar de volgende pagina, met de kopregel opnieuw erboven. De letter van het systeem valt vanzelf terug op een letter
// die het schrift heeft (Japans, Arabisch, Chinees). Dia's: de punten worden kleiner tot ze passen (28 → 20 pt).
import Foundation
import CoreText
import CoreGraphics

extension Bestanden {
  static let zwart = CGColor(gray: 0.08, alpha: 1), grijs = CGColor(gray: 0.45, alpha: 1), lijn = CGColor(gray: 0.88, alpha: 1)
  static let vlak = CGColor(gray: 0.96, alpha: 1)
  static let blauw = CGColor(red: 0x0C / 255, green: 0x88 / 255, blue: 0xFE / 255, alpha: 1)

  static func letter(_ grootte: CGFloat, vet: Bool = false) -> CTFont {
    CTFontCreateUIFontForLanguage(vet ? .emphasizedSystem : .system, grootte, nil) ?? CTFontCreateWithName("Helvetica" as CFString, grootte, nil)
  }

  static func stijl(voor: CGFloat = 0, na: CGFloat = 0, regel: CGFloat = 1.25, inspring: CGFloat = 0, eerste: CGFloat = 0) -> CTParagraphStyle {
    var voor = voor, na = na, regel = regel, inspring = inspring, eerste = eerste
    return withUnsafeBytes(of: &voor) { v in withUnsafeBytes(of: &na) { n in withUnsafeBytes(of: &regel) { r in
      withUnsafeBytes(of: &inspring) { i in withUnsafeBytes(of: &eerste) { e in
        let instellingen = [
          CTParagraphStyleSetting(spec: .paragraphSpacingBefore, valueSize: MemoryLayout<CGFloat>.size, value: v.baseAddress!),
          CTParagraphStyleSetting(spec: .paragraphSpacing, valueSize: MemoryLayout<CGFloat>.size, value: n.baseAddress!),
          CTParagraphStyleSetting(spec: .lineHeightMultiple, valueSize: MemoryLayout<CGFloat>.size, value: r.baseAddress!),
          CTParagraphStyleSetting(spec: .headIndent, valueSize: MemoryLayout<CGFloat>.size, value: i.baseAddress!),
          CTParagraphStyleSetting(spec: .firstLineHeadIndent, valueSize: MemoryLayout<CGFloat>.size, value: e.baseAddress!),
        ]
        return CTParagraphStyleCreate(instellingen, instellingen.count)
      } }
    } } }
  }

  /// Tekst met **vet** als echte vette letter.
  static func stuk(_ t: String, _ grootte: CGFloat, vet: Bool = false, kleur: CGColor = zwart, _ s: CTParagraphStyle) -> NSAttributedString {
    let uit = NSMutableAttributedString()
    for d in delen(t) {
      uit.append(NSAttributedString(string: d.tekst, attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): letter(grootte, vet: vet || d.vet),
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): kleur,
        NSAttributedString.Key(kCTParagraphStyleAttributeName as String): s,
      ]))
    }
    return uit
  }

  /// Hoe hoog een tekst wordt in een vak van deze breedte.
  static func hoogte(_ t: NSAttributedString, breedte: CGFloat) -> CGFloat {
    let zetter = CTFramesetterCreateWithAttributedString(t)
    return ceil(CTFramesetterSuggestFrameSizeWithConstraints(zetter, CFRange(), nil, CGSize(width: breedte, height: .greatestFiniteMagnitude), nil).height)
  }

  /// Een pagina vullen van boven naar onder.
  final class Vel {
    let ctx: CGContext
    let vak: CGRect
    let nieuw: () -> Void
    var boven: CGFloat
    init(_ ctx: CGContext, vak: CGRect, nieuw: @escaping () -> Void) { self.ctx = ctx; self.vak = vak; self.nieuw = nieuw; boven = vak.maxY }
    var over: CGFloat { boven - vak.minY }
    func volgende() { nieuw(); boven = vak.maxY }

    /// Tekst over de volle breedte; wat niet past gaat door op de volgende pagina.
    func tekst(_ t: NSAttributedString, inspring: CGFloat = 0) {
      let zetter = CTFramesetterCreateWithAttributedString(t)
      var begin = 0
      let breedte = vak.width - inspring
      while begin < t.length {
        if over < 24 { volgende() }
        var past = CFRange()
        let maat = CTFramesetterSuggestFrameSizeWithConstraints(zetter, CFRange(location: begin, length: 0), nil, CGSize(width: breedte, height: over), &past)
        if past.length == 0 {
          // Zelfs één regel past niet meer: volgende pagina. Op een lege pagina toch tekenen, anders blijft hij hangen.
          if boven < vak.maxY { volgende(); continue }
          past.length = t.length - begin
        }
        let h = min(over, ceil(maat.height) + 1)
        let frame = CTFramesetterCreateFrame(zetter, CFRange(location: begin, length: past.length), CGPath(rect: CGRect(x: vak.minX + inspring, y: boven - h, width: breedte, height: h), transform: nil), nil)
        CTFrameDraw(frame, ctx)
        let getekend = CTFrameGetVisibleStringRange(frame).length
        begin += max(getekend, 1)
        boven -= h
      }
    }

    func ruimte(_ h: CGFloat) { boven -= h }

    /// Een tabel: kolommen naar hoe lang de tekst is, de eerste rij vet op een grijs vlak, een dunne lijn tussen de rijen.
    func tabel(_ rijen: [[String]], grootte: CGFloat = 10) {
      guard let breed = rijen.map(\.count).max(), breed > 0 else { return }
      let marge: CGFloat = 6
      let lengtes = (0..<breed).map { k in max(4, min(40, rijen.map { $0.indices.contains(k) ? kaal($0[k]).count : 0 }.max() ?? 4)) }
      let totaal = CGFloat(lengtes.reduce(0, +))
      let breedtes = lengtes.map { vak.width * CGFloat($0) / totaal }
      func cel(_ t: String, kop: Bool) -> NSAttributedString { stuk(t, grootte, vet: kop, Bestanden.stijl(regel: 1.15)) }
      func rij(_ r: [String], kop: Bool) {
        let teksten = (0..<breed).map { cel(r.indices.contains($0) ? r[$0] : "", kop: kop) }
        let h = (Swift.zip(teksten, breedtes).map { hoogte($0, breedte: $1 - 2 * marge) }.max() ?? 12) + 2 * marge
        if h > over, boven < vak.maxY {
          volgende()
          if !kop, let eerste = rijen.first { rij(eerste, kop: true) }
        }
        if kop { ctx.setFillColor(vlak); ctx.fill(CGRect(x: vak.minX, y: boven - h, width: vak.width, height: h)) }
        var x = vak.minX
        for (t, b) in Swift.zip(teksten, breedtes) {
          let vakje = CGRect(x: x + marge, y: boven - h + marge, width: b - 2 * marge, height: h - 2 * marge)
          CTFrameDraw(CTFramesetterCreateFrame(CTFramesetterCreateWithAttributedString(t), CFRange(), CGPath(rect: vakje, transform: nil), nil), ctx)
          x += b
        }
        boven -= h
        ctx.setFillColor(Bestanden.lijn); ctx.fill(CGRect(x: vak.minX, y: boven - 0.5, width: vak.width, height: 0.75))
      }
      for (i, r) in rijen.enumerated() { rij(r, kop: i == 0 && rijen.count > 1) }
    }
  }

  /// Een document op A4: titel, kopjes, alinea's, punten en tabellen, met paginanummers onderaan.
  static func pdf(titel: String?, tekst: String) -> (Data, Int) {
    let pagina = CGRect(x: 0, y: 0, width: 595, height: 842)
    var paginaNr = 0
    return teken(pagina) { ctx, nieuwePagina in
      let vel = Vel(ctx, vak: pagina.insetBy(dx: 64, dy: 72)) {
        nieuwePagina(); paginaNr += 1
        regel(ctx, "\(paginaNr)", letter(9), grijs, op: CGPoint(x: pagina.width - 64, y: 40), rechts: true)
      }
      vel.volgende()
      if let titel { vel.tekst(stuk(titel, 22, vet: true, stijl(regel: 1.1))); vel.ruimte(14) }
      // Staat de titel al als eerste kopje of als Onderwerp-regel, dan niet twee keer.
      var vorige: Blok?
      for b in zonderTitel(blokken(tekst), titel) {
        switch b {
        case .kop(let k):
          vel.ruimte(vorige == nil ? 0 : 8)
          // Een kopje onderaan een pagina zonder tekst eronder: liever naar de volgende.
          if vel.over < 60 { vel.volgende() }
          vel.tekst(stuk(k, 14, vet: true, stijl(regel: 1.15))); vel.ruimte(5)
        case .alinea(let a):
          vel.tekst(stuk(a.replacingOccurrences(of: "\n", with: "\u{2028}"), 11.5, stijl(regel: 1.3))); vel.ruimte(9)
        case .punt(let p):
          let genummerd = treft(nummer, p)
          vel.tekst(stuk((genummerd ? "" : "•\t") + p, 11.5, stijl(regel: 1.3, inspring: 16)), inspring: 0); vel.ruimte(4)
        case .tabel(let r):
          vel.ruimte(4); vel.tabel(r); vel.ruimte(12)
        }
        vorige = b
      }
    }
  }

  /// Dia's in 16:9 (1280 × 720 punten): een titeldia, dan per dia een kop met punten eronder.
  static func diaPdf(titel: String, dias: [Dia]) -> (Data, Int) {
    let pagina = CGRect(x: 0, y: 0, width: 1280, height: 720)
    return teken(pagina) { ctx, nieuwePagina in
      nieuwePagina()
      let hoog = blok(ctx, kaal(titel), letter(64, vet: true), zwart, in: CGRect(x: 96, y: 300, width: 1088, height: 300), onder: true)
      ctx.setFillColor(blauw); ctx.fill(CGRect(x: 96, y: 300 + hoog + 28, width: 56, height: 6))
      for (i, d) in dias.enumerated() {
        nieuwePagina()
        let kop = d.titel.isEmpty ? titel : d.titel
        // Een lange kop: kleiner, zodat hij boven de lijn blijft.
        let kopGrootte: CGFloat = kaal(kop).count > 60 ? 32 : kaal(kop).count > 40 ? 38 : 44
        blok(ctx, kaal(kop), letter(kopGrootte, vet: true), zwart, in: CGRect(x: 96, y: 520, width: 1088, height: 150), onder: true)
        ctx.setFillColor(lijn); ctx.fill(CGRect(x: 96, y: 500, width: 1088, height: 1.5))
        let vak = CGRect(x: 96, y: 70, width: 1088, height: 400)
        var grootte: CGFloat = 28, punten = NSMutableAttributedString()
        repeat {
          punten = NSMutableAttributedString()
          for (j, p) in d.punten.enumerated() {
            let genummerd = treft(nummer, p)
            punten.append(stuk((genummerd ? "" : "•\t") + p + (j < d.punten.count - 1 ? "\n" : ""), grootte, stijl(na: grootte * 0.6, regel: 1.15, inspring: grootte * 1.2)))
          }
          if hoogte(punten, breedte: vak.width) <= vak.height { break }
          grootte -= 2
        } while grootte >= 20
        CTFrameDraw(CTFramesetterCreateFrame(CTFramesetterCreateWithAttributedString(punten), CFRange(), CGPath(rect: vak, transform: nil), nil), ctx)
        regel(ctx, "\(i + 2)", letter(16), grijs, op: CGPoint(x: 1184, y: 40), rechts: true)
      }
    }
  }

  /// Een pdf tekenen; `inhoud` krijgt de context en een functie die een nieuwe pagina begint. Geeft de pdf en het aantal pagina's.
  static func teken(_ pagina: CGRect, _ inhoud: (CGContext, @escaping () -> Void) -> Void) -> (Data, Int) {
    let data = NSMutableData()
    var vak = pagina
    guard let consument = CGDataConsumer(data: data as CFMutableData), let ctx = CGContext(consumer: consument, mediaBox: &vak, nil) else { return (Data(), 0) }
    var open = false, n = 0
    inhoud(ctx) {
      if open { ctx.endPDFPage() }
      ctx.beginPDFPage(nil); open = true; n += 1
      ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(pagina)
    }
    if open { ctx.endPDFPage() }
    ctx.closePDF()
    return (data as Data, n)
  }

  /// Tekst in een vak; `onder`: tegen de onderkant van het vak (een kop die naar beneden groeit blijft boven de lijn).
  @discardableResult
  static func blok(_ ctx: CGContext, _ t: String, _ font: CTFont, _ kleur: CGColor, in vak: CGRect, onder: Bool = false) -> CGFloat {
    let tekst = NSAttributedString(string: t, attributes: [
      NSAttributedString.Key(kCTFontAttributeName as String): font,
      NSAttributedString.Key(kCTForegroundColorAttributeName as String): kleur,
      NSAttributedString.Key(kCTParagraphStyleAttributeName as String): stijl(regel: 1.05),
    ])
    let zetter = CTFramesetterCreateWithAttributedString(tekst)
    var r = vak
    if onder {
      let maat = CTFramesetterSuggestFrameSizeWithConstraints(zetter, CFRange(), nil, CGSize(width: vak.width, height: vak.height), nil)
      r = CGRect(x: vak.minX, y: vak.minY, width: vak.width, height: min(vak.height, ceil(maat.height) + 2))
    }
    CTFrameDraw(CTFramesetterCreateFrame(zetter, CFRange(), CGPath(rect: r, transform: nil), nil), ctx)
    return r.height
  }

  static func regel(_ ctx: CGContext, _ t: String, _ font: CTFont, _ kleur: CGColor, op p: CGPoint, rechts: Bool = false) {
    let lijn = CTLineCreateWithAttributedString(NSAttributedString(string: t, attributes: [
      NSAttributedString.Key(kCTFontAttributeName as String): font,
      NSAttributedString.Key(kCTForegroundColorAttributeName as String): kleur,
    ]))
    let breedte = CTLineGetTypographicBounds(lijn, nil, nil, nil)
    ctx.textPosition = CGPoint(x: rechts ? p.x - breedte : p.x, y: p.y)
    CTLineDraw(lijn, ctx)
  }
}
