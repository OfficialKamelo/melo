// De kaarten uit Gedeeld/Kaarten.swift in de chat (5 nov: "doe dit", na OpenIntelligentUI). Zelfde vorm als de
// actiekaarten (ActieKaarten.swift): wit vlak, r18, haarlijn, zwarte hoofdknop en grijze knoppen.
// - VerdeelKaart: bedrag, aantal mensen en fooi om aan te passen; per persoon tot op de cent; Kopieer en Deel.
// - GrafiekVak: dezelfde tabel als staafgrafiek (Swift Charts), met een schakelaar Tabel/Grafiek.
// - PuntenKaart: de plekken die Melo vond, genummerd op één kaart; tik op een punt opent de plekkaart in Kaarten.
import SwiftUI
import Charts
import MapKit

struct VerdeelKaart: View {
  @State var v: VerdeelGegevens
  @State private var gekopieerd = false
  private static let fooien = [0, 5, 10, 15]

  private var delen: [Int] { Kaarten.delen(v) }
  private func euro(_ centen: Int) -> String { Vormen.euro(Double(centen) / 100) }
  /// Groot: wat de meesten betalen. Bij een rest een kleine regel: "4 × € 12,09 en 3 × € 12,08", samen weer het totaal.
  private var groot: String { euro(delen.max() ?? 0) }
  private var rest: String? {
    let d = delen, hoog = d.max() ?? 0, laag = d.min() ?? 0
    guard hoog != laag else { return nil }
    let n = d.filter { $0 == hoog }.count
    return "\(n) × \(euro(hoog)) " + L("en", "and", "und") + " \(d.count - n) × \(euro(laag))"
  }
  private var deelTekst: String {
    let totaal = euro(Kaarten.totaalCenten(v)), per = rest ?? groot
    return L("Per persoon: \(per) (samen \(totaal), met \(v.personen) personen).",
             "Each: \(per) (total \(totaal), split \(v.personen) ways).",
             "Pro Person: \(per) (zusammen \(totaal), durch \(v.personen)).")
  }

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 2) {
        Text(L("Per persoon", "Each", "Pro Person")).font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.secondary)
        Text(groot).font(.system(size: meeschalend(30), weight: .semibold)).monospacedDigit()
          .contentTransition(.numericText()).animation(Beweging.groei, value: delen)
          .accessibilityIdentifier("verdeelPerPersoon")
        if let rest { Text(rest).font(.system(size: meeschalend(14), weight: .medium)).monospacedDigit().accessibilityIdentifier("verdeelRest") }
        Text(L("Totaal \(euro(Kaarten.totaalCenten(v)))", "Total \(euro(Kaarten.totaalCenten(v)))", "Gesamt \(euro(Kaarten.totaalCenten(v)))")
             + (v.fooi > 0 ? L(" met \(v.fooi)% fooi", " with \(v.fooi)% tip", " mit \(v.fooi)% Trinkgeld") : ""))
          .font(.system(size: meeschalend(14))).foregroundStyle(.secondary).monospacedDigit()
      }
      Divider()
      HStack {
        Label(L("Personen", "People", "Personen"), systemImage: "person.2").font(.system(size: meeschalend(15)))
        Spacer()
        Stepper(value: $v.personen, in: 2...50) { Text("\(v.personen)").monospacedDigit().font(.system(size: meeschalend(17), weight: .semibold)) }
          .fixedSize().accessibilityIdentifier("verdeelPersonen")
      }
      HStack {
        Label(L("Fooi", "Tip", "Trinkgeld"), systemImage: "percent").font(.system(size: meeschalend(15)))
        Spacer()
        Picker("", selection: $v.fooi) {
          ForEach(Self.fooien + (Self.fooien.contains(v.fooi) ? [] : [v.fooi]), id: \.self) { Text($0 == 0 ? L("Geen", "None", "Keins") : "\($0)%").tag($0) }
        }
        .pickerStyle(.segmented).frame(maxWidth: 220).accessibilityIdentifier("verdeelFooi")
      }
      HStack(spacing: 8) {
        Button {
          UIPasteboard.general.string = deelTekst
          gekopieerd = true
          Task { try? await Task.sleep(for: .seconds(1.5)); gekopieerd = false }
        } label: { KaartKnop.hoofd(gekopieerd ? L("Gekopieerd", "Copied", "Kopiert") : L("Kopieer", "Copy", "Kopieren"), gekopieerd ? "checkmark" : "doc.on.doc") }
        // Delen: een bericht met het bedrag, bijvoorbeeld in de groepsapp. Een Tikkie maak je in de Tikkie-app; Melo vult
        // geen betaalgegevens in (memory melo-tikkie-idee).
        ShareLink(item: deelTekst) { KaartKnop.grijs(L("Deel", "Share", "Teilen"), "square.and.arrow.up") }
      }
    }
    .kaartVlak(breedte: nil)
    .sensoryFeedback(.selection, trigger: v)
    .accessibilityIdentifier("verdeelKaart")
  }
}

/// Onder een antwoord met een tabel vol getallen: Toon als grafiek. De tabel zelf tekent de formule-weergave (Formules.swift).
struct GrafiekSchakelaar: View {
  let g: Kaarten.Grafiek
  @State private var open = false
  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    VStack(alignment: .leading, spacing: 10) {
      Button { withAnimation(Beweging.groei) { open.toggle() } } label: {
        KaartKnop.grijs(open ? L("Verberg grafiek", "Hide chart", "Diagramm ausblenden") : L("Toon als grafiek", "Show as chart", "Als Diagramm"), "chart.bar.xaxis")
      }
      .accessibilityIdentifier("toonGrafiek")
      if open { GrafiekVak(g: g).transition(Beweging.komt(.opacity.combined(with: .move(edge: .top)))) }
    }
  }
}

/// De tabel als staafgrafiek (Kaarten.Grafiek).
struct GrafiekVak: View {
  let g: Kaarten.Grafiek
  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    let hoog = g.labels.count * 34 + 30
    Chart {
      ForEach(Array(zip(g.labels, g.waarden).enumerated()), id: \.offset) { _, p in
        BarMark(x: .value(g.kop, p.1), y: .value("", p.0))
          .foregroundStyle(Color(red: 12 / 255, green: 136 / 255, blue: 254 / 255))
          .cornerRadius(5)
          .annotation(position: .trailing, alignment: .leading) {
            Text(g.geld ? p.1.formatted(.currency(code: "EUR").locale(Locale(identifier: L("nl_NL", "en_IE", "de_DE")))) : Rekenen.getal(p.1)).font(.system(size: meeschalend(15))).foregroundStyle(.secondary).monospacedDigit()
          }
      }
    }
    .chartXAxis(.hidden)
    .chartYAxis { AxisMarks { _ in AxisValueLabel().font(.system(size: meeschalend(15))) } }
    .frame(height: CGFloat(hoog))
    .padding(.trailing, 56)
    .padding(12)
    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.background))
    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
    .accessibilityIdentifier("grafiekInChat")
  }
}

/// De plekken als genummerde punten op één kaart, boven de plekkaarten.
struct PuntenKaart: View {
  let plekken: [Plek]
  @State private var gekozen: MKMapItem?
  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    Map(initialPosition: .automatic) {
      ForEach(Array(plekken.enumerated()), id: \.offset) { i, p in
        Annotation(p.naam, coordinate: CLLocationCoordinate2D(latitude: p.breedte, longitude: p.lengte)) {
          Button { Task { gekozen = await Plekken.item(p) } } label: {
            Text("\(i + 1)").font(.system(size: meeschalend(13, tot: 1.3), weight: .bold)).foregroundStyle(.white)
              .frame(width: 26, height: 26)
              .background(Circle().fill(Color(red: 12 / 255, green: 136 / 255, blue: 254 / 255)))
              .overlay(Circle().strokeBorder(.white, lineWidth: 2))
              .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
          }
          .accessibilityLabel("\(i + 1). \(p.naam)")
        }
      }
    }
    .mapStyle(.standard(pointsOfInterest: .excludingAll))
    .frame(height: 220)
    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
    .mapItemDetailSheet(item: $gekozen)
    .accessibilityIdentifier("puntenKaart")
  }
}
