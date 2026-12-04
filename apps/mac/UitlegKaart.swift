// De kaart bij een leervraag (30 nov 2026, Uitleg.swift): de kern groot, genummerde stappen aan een lijn, een schema met pijlen,
// een uitgewerkt voorbeeld, een tabel en "Probeer zelf" met het antwoord achter een tik. Zelfde bestand op de Mac en de iPhone.
// Kleuren als paren (licht en donker), ruimte uit de schaal (Spacing), overgangen zacht en zonder beweging bij Minder beweging.
import SwiftUI

struct UitlegKaart: View {
  let ding: Uitleg.Ding
  var grootte: CGFloat = 15
  @State private var toon = false
  @Environment(\.accessibilityReduceMotion) private var rustig

  private let blauw = MeloKleur.paar(0x4A90F0, 0x6AA8F5)
  private let vlak = MeloKleur.paar(0xF5F5F7, 0x1C1C1E)
  private let lijn = MeloKleur.paar(0xE5E5EA, 0x38383A)
  private let tekst = MeloKleur.paar(0x1D1D1F, 0xF5F5F7)
  private let grijs = MeloKleur.paar(0x6E6E73, 0xA1A1A6)

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.l24) {
      Text(ding.kern).font(.system(size: grootte + 3, weight: .semibold)).foregroundStyle(tekst).fixedSize(horizontal: false, vertical: true)
      stappen
      if !ding.schema.isEmpty { schema }
      if !ding.voorbeeld.isEmpty { voorbeeld }
      if !ding.tabel.isEmpty { tabel }
      if !ding.zelf.isEmpty { zelf }
    }
    .padding(Spacing.m16)
    .frame(maxWidth: 620, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x111113)))
    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(lijn))
    .accessibilityElement(children: .contain)
  }

  private var stappen: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(ding.stappen.enumerated()), id: \.offset) { i, s in
        HStack(alignment: .top, spacing: Spacing.s8) {
          VStack(spacing: 0) {
            Text("\(i + 1)").font(.system(size: 13, weight: .bold).monospacedDigit()).foregroundStyle(.white)
              .frame(width: 24, height: 24).background(Circle().fill(blauw))
            if i < ding.stappen.count - 1 { Rectangle().fill(lijn).frame(width: 2).frame(maxHeight: .infinity) }
          }
          Text(s).font(.system(size: grootte)).foregroundStyle(tekst).fixedSize(horizontal: false, vertical: true)
            .padding(.top, Spacing.xs4).padding(.bottom, i < ding.stappen.count - 1 ? Spacing.m16 : 0)
          Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L("Stap \(i + 1): \(s)", "Step \(i + 1): \(s)"))
      }
    }
  }

  /// Blokjes met pijlen; past het niet naast elkaar, dan onder elkaar.
  private var schema: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: Spacing.s8) { schemaDelen(pijl: "arrow.right") }
      VStack(alignment: .leading, spacing: Spacing.s8) { schemaDelen(pijl: "arrow.down") }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(ding.schema.joined(separator: ", " + L("dan", "then") + " "))
  }
  @ViewBuilder private func schemaDelen(pijl: String) -> some View {
    ForEach(Array(ding.schema.enumerated()), id: \.offset) { i, d in
      Text(d).font(.system(size: grootte - 1, weight: .medium)).foregroundStyle(tekst).multilineTextAlignment(.center)
        .padding(.horizontal, Spacing.s8).padding(.vertical, Spacing.s8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(blauw.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(blauw.opacity(0.35)))
        .fixedSize(horizontal: false, vertical: true)
      if i < ding.schema.count - 1 { Image(systemName: pijl).font(.system(size: 12, weight: .bold)).foregroundStyle(blauw) }
    }
  }

  private var voorbeeld: some View {
    VStack(alignment: .leading, spacing: Spacing.s8) {
      Text(L("Voorbeeld", "Example")).font(.system(size: 12, weight: .semibold)).foregroundStyle(grijs).textCase(.uppercase)
      VStack(alignment: .leading, spacing: Spacing.xs4) {
        ForEach(Array(ding.voorbeeld.enumerated()), id: \.offset) { _, r in
          Text(r).font(.system(size: grootte, design: .monospaced)).foregroundStyle(tekst).fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(Spacing.m16).frame(maxWidth: .infinity, alignment: .leading)
      .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(vlak))
    }
  }

  private var tabel: some View {
    Grid(alignment: .leading, horizontalSpacing: Spacing.m16, verticalSpacing: Spacing.s8) {
      ForEach(Array(ding.tabel.enumerated()), id: \.offset) { i, rij in
        GridRow {
          ForEach(Array(rij.enumerated()), id: \.offset) { _, c in
            Text(c).font(.system(size: grootte - 1, weight: i == 0 ? .semibold : .regular)).foregroundStyle(i == 0 ? grijs : tekst)
          }
        }
        if i == 0 { Rectangle().fill(lijn).frame(height: 1).gridCellUnsizedAxes(.horizontal) }
      }
    }
    .padding(Spacing.m16).frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(vlak))
  }

  private var zelf: some View {
    VStack(alignment: .leading, spacing: Spacing.s8) {
      Text(L("Probeer zelf", "Try it yourself")).font(.system(size: 12, weight: .semibold)).foregroundStyle(blauw).textCase(.uppercase)
      Text(ding.zelf).font(.system(size: grootte, weight: .medium)).foregroundStyle(tekst).fixedSize(horizontal: false, vertical: true)
      if toon {
        Text(ding.antwoord).font(.system(size: grootte)).foregroundStyle(tekst).fixedSize(horizontal: false, vertical: true)
          .transition(Beweging.komt(.opacity.combined(with: .offset(y: rustig ? 0 : 6))))
      } else {
        Button { withAnimation(Beweging.uit(0.25)) { toon = true } } label: {
          Text(L("Toon het antwoord", "Show the answer")).font(.system(size: 14, weight: .semibold)).foregroundStyle(tekst)
            .padding(.horizontal, Spacing.m16).frame(height: 32).background(Capsule().fill(MeloKleur.paar(0xEDEDF0, 0x2C2C2E)))
        }
        .buttonStyle(.plain)
      }
    }
    .padding(Spacing.m16).frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(blauw.opacity(0.08)))
  }
}
