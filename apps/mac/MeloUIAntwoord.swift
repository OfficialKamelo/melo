// Een chatantwoord met OpenUI Lang erin (2 dec 2026): de tekst eromheen als rustige alinea's, het block als kaarten
// (MeloUICatalogus). Het bericht bewaart de bron (de tekst met het block); bij openen leest deze code hem opnieuw. Kopiëren en
// delen krijgen `platteTekst`: zonder fence, zonder code, zonder markdown. Kapot block: geen kaarten, wel nette tekst, nooit
// de code. Zelfde bestand op de iPhone (App/) en de Mac. Toets: sh toets-openui.sh.
import Foundation

struct MeloUIAntwoord: Equatable, Sendable {
  enum Deel: Equatable, Sendable { case tekst(String), kaarten(MeloUI.Kaarten) }
  let delen: [Deel]
  let fouten: [OpenUILang.Fout]
  var heeftKaarten: Bool { delen.contains { if case .kaarten = $0 { return true }; return false } }

  /// Hooguit zoveel tekens lezen we van een antwoord (de parser heeft zijn eigen grens voor het block).
  static let maxAntwoord = 40_000

  /// nil: er zit geen OpenUI-programma in; dan tekent de chat het antwoord zoals altijd.
  static func lees(_ antwoord: String) -> MeloUIAntwoord? {
    let antwoord = String(antwoord.prefix(maxAntwoord))
    guard let code = OpenUILang.programmaUit(antwoord) else { return nil }
    let f = OpenUILang.fences(antwoord)
    let eerste = f.blokken.first?.regel ?? Int.max
    let voor = alineas(f.buiten.filter { $0.regel < eerste }.map(\.tekst))
    let na = alineas(f.buiten.filter { $0.regel > eerste }.map(\.tekst))
    let p = OpenUILang.lees(code)
    let (k, fouten) = MeloUICatalogus.bouw(p)
    var delen: [Deel] = voor.map(Deel.tekst)
    if let k {
      if !k.items.isEmpty || !k.keuzes.isEmpty { delen.append(.kaarten(k)) }
      delen += k.losseTekst.map(Deel.tekst)
    } else if voor.isEmpty && na.isEmpty {
      // Niets te tekenen en geen tekst eromheen: de teksten uit het programma, als gewone alinea.
      let t = teksten(p).joined(separator: " ")
      let s = MeloUICatalogus.schoon(t, max: 1_200)
      if !s.isEmpty { delen.append(.tekst(s)) }
    }
    delen += na.map(Deel.tekst)
    return MeloUIAntwoord(delen: delen, fouten: fouten)
  }

  /// Voor kopiëren en delen: altijd platte tekst.
  static func platteTekst(_ antwoord: String) -> String { lees(antwoord)?.platteTekst ?? antwoord }

  var platteTekst: String {
    delen.map { d -> String in
      switch d {
      case .tekst(let t): return t
      case .kaarten(let k): return Self.plat(k)
      }
    }.filter { !$0.isEmpty }.joined(separator: "\n\n")
  }

  private static func plat(_ k: MeloUI.Kaarten) -> String {
    var stukken: [String] = []
    for i in k.items {
      switch i {
      case .kaart(let c):
        var r = [c.titel]
        if let o = c.ondertitel { r.append(o) }
        for b in c.inhoud {
          switch b {
          case .tekst(let t): r.append(t)
          case .lijst(let l): r += l.map { "- " + $0 }
          case .stappen(let s): r += s.enumerated().map { "\($0.offset + 1). \($0.element)" }
          case .tabel(let kol, let rijen):
            r += rijen.map { rij in zip(kol, rij).filter { !$0.1.isEmpty }.map { "\($0.0): \($0.1)" }.joined(separator: ", ") }
          case .feiten(let f): r += f.map { "\($0.label): \($0.waarde)" }
          case .grafiek(let g): r += zip(g.labels, g.waarden).map { "\($0.0): \(MeloUICatalogus.getal($0.1))\(g.eenheid.map { " " + $0 } ?? "")" }
          case .vergelijking(let o):
            for x in o { r.append(x.naam + (x.kern.map { ": " + $0 } ?? "")); r += x.punten.map { "- " + $0 } }
          }
        }
        stukken.append(r.joined(separator: "\n"))
      case .voorstel(let v):
        stukken.append(([v.titel, v.wanneer, v.aan].compactMap { $0 }.joined(separator: ", ")) + (v.tekst.map { "\n" + $0 } ?? ""))
      }
    }
    return stukken.joined(separator: "\n\n")
  }

  /// Proza in alinea's (een lege regel scheidt ze), zonder markdown-tekens.
  private static func alineas(_ regels: [String]) -> [String] {
    var uit: [String] = [], huidig: [String] = []
    func sluit() {
      let t = MeloUICatalogus.schoon(huidig.joined(separator: " "), max: 2_000)
      if !t.isEmpty { uit.append(t) }
      huidig = []
    }
    for r in regels { if r.trimmingCharacters(in: .whitespaces).isEmpty { sluit() } else { huidig.append(r) } }
    sluit()
    return uit
  }

  /// Alle strings in de statements (een kapot programma): nooit links.
  private static func teksten(_ p: OpenUILang.Programma) -> [String] {
    var uit: [String] = []
    func loop(_ w: OpenUILang.Waarde) {
      guard uit.count < 40 else { return }
      switch w {
      case .tekst(let s): if !MeloUIActies.heeftLink(s), !s.trimmingCharacters(in: .whitespaces).isEmpty { uit.append(s) }
      case .lijst(let l): l.forEach(loop)
      case .onderdeel(_, let a): a.forEach(loop)
      case .object(let o): o.keys.sorted().forEach { loop(o[$0]!) }
      default: break
      }
    }
    for s in p.statements where !s.naam.hasPrefix("$") { loop(s.waarde) }
    return uit
  }
}
