// Een tabel in Melo's antwoord als echte tabel (31 okt 2026): bij "maak een Excel met mijn uitgaven" schrijft Melo een tabel
// in markdown (Schrijfstijl.wilTabel), en die stond in de chat als losse | en ---. Nu zoals in ChatGPT: kolommen, de kopregel
// vet, een dunne rand, opzij te schuiven als hij breder is dan het scherm. De rest van het antwoord blijft gewone tekst.
import SwiftUI

struct TekstMetTabel: View {
  let tekst: String

  /// Er staat een tabel in: regels met | en een regel met --- eronder.
  static func heeft(_ t: String) -> Bool {
    t.contains("|") && t.range(of: #"(?m)^\s*\|?\s*:?-{2,}:?\s*\|"#, options: .regularExpression) != nil
  }

  enum Stuk { case tekst(String), tabel([[String]]) }
  static func stukken(_ t: String) -> [Stuk] {
    var uit: [Stuk] = [], tekst: [String] = [], rijen: [[String]] = []
    func sluitTekst() {
      let s = tekst.joined(separator: "\n").trimmingCharacters(in: .newlines)
      if !s.isEmpty { uit.append(.tekst(s)) }
      tekst = []
    }
    func sluitTabel() {
      guard !rijen.isEmpty else { return }
      let breed = rijen.map(\.count).max() ?? 0
      uit.append(.tabel(rijen.map { $0 + Array(repeating: "", count: breed - $0.count) }))
      rijen = []
    }
    for regel in t.components(separatedBy: "\n") {
      let r = regel.trimmingCharacters(in: .whitespaces)
      if r.hasPrefix("|"), r.dropFirst().contains("|") {
        sluitTekst()
        if !Bestanden.treft(Bestanden.tabelScheiding, r) { rijen.append(Bestanden.cellen(r)) }
      } else {
        sluitTabel()
        tekst.append(regel)
      }
    }
    sluitTabel(); sluitTekst()
    return uit
  }

  static func opgemaakt(_ t: String) -> AttributedString {
    (try? AttributedString(markdown: t, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(t)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      ForEach(Array(Self.stukken(tekst).enumerated()), id: \.offset) { _, stuk in
        switch stuk {
        case .tekst(let t): Text(Self.opgemaakt(t)).font(.system(size: meeschalend(17))).lineSpacing(3)
        case .tabel(let rijen): TabelVak(rijen: rijen)
        }
      }
    }
  }
}

private struct TabelVak: View {
  let rijen: [[String]]
  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
        ForEach(Array(rijen.enumerated()), id: \.offset) { i, rij in
          if i > 0 { Divider() }
          GridRow {
            ForEach(Array(rij.enumerated()), id: \.offset) { _, cel in
              Text(TekstMetTabel.opgemaakt(cel))
                .font(.system(size: meeschalend(15), weight: i == 0 && rijen.count > 1 ? .semibold : .regular))
                .padding(.horizontal, 12).padding(.vertical, 9)
                .frame(minWidth: 64, alignment: .leading)
                .gridColumnAlignment(.leading)
            }
          }
          .background(i == 0 && rijen.count > 1 ? Color.primary.opacity(0.04) : Color.clear)
        }
      }
      .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
      .padding(1)
    }
    .accessibilityIdentifier("tabelInChat")
  }
}
