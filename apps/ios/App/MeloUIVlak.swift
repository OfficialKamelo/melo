// De kaarten van een OpenUI-antwoord, native in SwiftUI (2 dec 2026: "Het moet clean zijn: clean kaarten genereren en
// geen cluttered text"). Rustig: één zacht vlak per kaart (geen rand, geen schaduw), veel ruimte (Ruimte: 4, 8, 16), één
// accentkleur (MeloKleur.link voor tekst, MeloKleur.blauw voor de grafiek), geen emoji, geen markdown-tekens (MeloUICatalogus
// haalt ze weg). Licht en donker via MeloKleur, Dynamic Type via ScaledMetric (de Mac geeft zijn eigen tekstgrootte mee),
// VoiceOver: kop als kop, een rij als één zin. Elke tik is minstens 44 punten.
// Een Keuze stuurt alleen de vraag (opKeuze). Een Actie geeft alleen het voorstel door (opVoorstel): de chat zet het daarna
// langs de gewone kaart met Zet erin en de Poort. Dit bestand opent niets en voert niets uit.
// Zelfde bestand op de iPhone (App/) en de Mac. Toets: sh toets-openui-beeld.sh (momentopnames met ImageRenderer).
import SwiftUI
import Charts

struct MeloUIVlak: View {
  let antwoord: MeloUIAntwoord
  var grootte: CGFloat? = nil
  var opKeuze: (String) -> Void = { _ in }
  var opVoorstel: (MeloUI.Voorstel) -> Void = { _ in }
  @ScaledMetric(relativeTo: .body) private var geschaald: CGFloat = 17

  init(antwoord: MeloUIAntwoord, grootte: CGFloat? = nil, opKeuze: @escaping (String) -> Void = { _ in },
       opVoorstel: @escaping (MeloUI.Voorstel) -> Void = { _ in }) {
    self.antwoord = antwoord; self.grootte = grootte; self.opKeuze = opKeuze; self.opVoorstel = opVoorstel
  }

  var body: some View {
    let maat = MeloUIMaat(basis: grootte ?? geschaald)
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      ForEach(Array(antwoord.delen.enumerated()), id: \.offset) { _, d in
        switch d {
        case .tekst(let t):
          Text(verbatim: t).font(maat.tekst).lineSpacing(maat.basis * 0.2).foregroundStyle(MeloKleur.tekst)
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        case .kaarten(let k):
          MeloUIKaartenVlak(kaarten: k, maat: maat, opKeuze: opKeuze, opVoorstel: opVoorstel)
        }
      }
    }
    .frame(maxWidth: 600, alignment: .leading)
    .accessibilityIdentifier("meloUIAntwoord")
  }
}

/// De maten van één antwoord, afgeleid van de tekstgrootte (17 op de iPhone, meeschalend).
struct MeloUIMaat {
  let basis: CGFloat
  func s(_ x: CGFloat) -> CGFloat { (basis * x / 17).rounded() }
  var tekst: Font { .system(size: s(16)) }
  var titel: Font { .system(size: s(17), weight: .semibold) }
  var klein: Font { .system(size: s(13)) }
  var kleinVet: Font { .system(size: s(13), weight: .semibold) }
  var rij: Font { .system(size: s(15)) }
}

struct MeloUIKaartenVlak: View {
  let kaarten: MeloUI.Kaarten
  let maat: MeloUIMaat
  let opKeuze: (String) -> Void
  let opVoorstel: (MeloUI.Voorstel) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      ForEach(Array(kaarten.items.enumerated()), id: \.offset) { _, i in
        switch i {
        case .kaart(let k): MeloUIKaartVlak(kaart: k, maat: maat)
        case .voorstel(let v): MeloUIVoorstelVlak(voorstel: v, maat: maat, opVoorstel: opVoorstel)
        }
      }
      if !kaarten.keuzes.isEmpty {
        VStack(alignment: .leading, spacing: Ruimte.bij) {
          ForEach(Array(kaarten.keuzes.enumerated()), id: \.offset) { n, k in
            Button { opKeuze(k.vraag) } label: {
              Text(verbatim: k.vraag).font(maat.rij).foregroundStyle(MeloKleur.link).multilineTextAlignment(.leading)
                .padding(.horizontal, Ruimte.groep).padding(.vertical, 10).frame(minHeight: 44)
                .background(Capsule().fill(MeloKleur.vlak))
                .contentShape(Capsule())
            }
            .buttonStyle(KaalKnop())
            .accessibilityHint(L("Stuurt deze vraag naar Melo", "Sends this question to Melo"))
            .accessibilityIdentifier("meloUIKeuze\(n)")
          }
        }
      }
    }
  }
}

/// Het zachte vlak van een kaart: geen rand, geen schaduw, hoek 18.
private struct MeloUIVlakStijl: ViewModifier {
  func body(content: Content) -> some View {
    content.padding(Ruimte.groep).frame(maxWidth: .infinity, alignment: .leading)
      .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(MeloKleur.vlak))
  }
}

struct MeloUIKaartVlak: View {
  let kaart: MeloUI.Kaart
  let maat: MeloUIMaat

  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(verbatim: kaart.titel).font(maat.titel).foregroundStyle(MeloKleur.tekst)
          .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
        if let o = kaart.ondertitel { Text(verbatim: o).font(maat.rij).foregroundStyle(MeloKleur.grijs).fixedSize(horizontal: false, vertical: true) }
      }
      ForEach(Array(kaart.inhoud.enumerated()), id: \.offset) { _, b in blok(b) }
    }
    .modifier(MeloUIVlakStijl())
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("meloUIKaart")
  }

  @ViewBuilder private func blok(_ b: MeloUI.Blok) -> some View {
    switch b {
    case .tekst(let t):
      Text(verbatim: t).font(maat.tekst).lineSpacing(maat.basis * 0.15).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
    case .lijst(let l):
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        ForEach(Array(l.enumerated()), id: \.offset) { _, x in
          HStack(alignment: .firstTextBaseline, spacing: Ruimte.bij + Ruimte.tegen) {
            Circle().fill(MeloKleur.grijs).frame(width: 5, height: 5).alignmentGuide(.firstTextBaseline) { $0[.bottom] + maat.s(4) }
              .accessibilityHidden(true)
            Text(verbatim: x).font(maat.tekst).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
          }
        }
      }
    case .stappen(let s):
      VStack(alignment: .leading, spacing: Ruimte.groep - Ruimte.tegen) {
        ForEach(Array(s.enumerated()), id: \.offset) { n, x in
          HStack(alignment: .firstTextBaseline, spacing: Ruimte.bij + Ruimte.tegen) {
            Text(verbatim: "\(n + 1)").font(maat.kleinVet).monospacedDigit().foregroundStyle(MeloKleur.link).frame(minWidth: maat.s(14), alignment: .leading)
            Text(verbatim: x).font(maat.tekst).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
          }
          .accessibilityElement(children: .combine)
          .accessibilityLabel(L("Stap \(n + 1): \(x)", "Step \(n + 1): \(x)"))
        }
      }
    case .tabel(let kolommen, let rijen):
      MeloUITabelVlak(kolommen: kolommen, rijen: rijen, maat: maat)
    case .feiten(let f):
      VStack(spacing: 0) {
        ForEach(Array(f.enumerated()), id: \.offset) { n, x in
          HStack(alignment: .firstTextBaseline, spacing: Ruimte.groep) {
            Text(verbatim: x.label).font(maat.rij).foregroundStyle(MeloKleur.grijs)
            Spacer(minLength: Ruimte.bij)
            Text(verbatim: x.waarde).font(maat.rij.weight(.medium)).monospacedDigit().foregroundStyle(MeloKleur.tekst).multilineTextAlignment(.trailing)
          }
          .padding(.vertical, Ruimte.bij + Ruimte.tegen)
          .accessibilityElement(children: .combine)
          if n < f.count - 1 { Rectangle().fill(MeloKleur.lijn).frame(height: 1).accessibilityHidden(true) }
        }
      }
    case .grafiek(let g):
      MeloUIGrafiekVlak(g: g, maat: maat)
    case .vergelijking(let o):
      MeloUIVergelijkingVlak(opties: o, maat: maat)
    }
  }
}

struct MeloUITabelVlak: View {
  let kolommen: [String]
  let rijen: [[String]]
  let maat: MeloUIMaat

  var body: some View {
    Grid(alignment: .leading, horizontalSpacing: Ruimte.bij + Ruimte.tegen, verticalSpacing: 0) {
      GridRow {
        ForEach(Array(kolommen.enumerated()), id: \.offset) { _, k in
          Text(verbatim: k).font(maat.kleinVet).foregroundStyle(MeloKleur.grijs).lineLimit(2).padding(.bottom, Ruimte.bij)
        }
      }
      .accessibilityHidden(true)
      ForEach(Array(rijen.enumerated()), id: \.offset) { _, rij in
        Rectangle().fill(MeloKleur.lijn).frame(height: 1).gridCellUnsizedAxes(.horizontal).accessibilityHidden(true)
        GridRow {
          ForEach(Array(rij.enumerated()), id: \.offset) { i, c in
            Text(verbatim: c).font(kolommen.count > 4 ? maat.klein : maat.rij).monospacedDigit()
              .foregroundStyle(i == 0 ? MeloKleur.tekst : MeloKleur.tekst.opacity(0.85))
              .fixedSize(horizontal: false, vertical: true).padding(.vertical, Ruimte.bij)
          }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(zip(kolommen, rij).filter { !$0.1.isEmpty }.map { "\($0.0): \($0.1)" }.joined(separator: ", "))
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct MeloUIGrafiekVlak: View {
  let g: MeloUI.Grafiek
  let maat: MeloUIMaat

  private var hoogste: Int { g.waarden.indices.max(by: { g.waarden[$0] < g.waarden[$1] }) ?? 0 }
  /// Een munt ervoor (€ 1.150), een andere eenheid erachter (12 km).
  private func waarde(_ x: Double) -> String {
    guard let e = g.eenheid else { return MeloUICatalogus.getal(x) }
    return ["€", "$", "£", "¥", "CHF", "EUR", "USD"].contains(e) ? e + " " + MeloUICatalogus.getal(x) : MeloUICatalogus.getal(x) + " " + e
  }

  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      Text(verbatim: waarde(g.waarden[hoogste])).font(.system(size: maat.s(24), weight: .semibold)).monospacedDigit().foregroundStyle(MeloKleur.tekst)
        .accessibilityHidden(true)
      Text(verbatim: L("hoogste: \(g.labels[hoogste])", "highest: \(g.labels[hoogste])")).font(maat.klein).foregroundStyle(MeloKleur.grijs)
        .accessibilityHidden(true)
      Chart {
        ForEach(Array(zip(g.labels, g.waarden).enumerated()), id: \.offset) { i, p in
          switch g.soort {
          case .staaf:
            BarMark(x: .value("label", "\(i)"), y: .value("waarde", p.1))
              .foregroundStyle(i == hoogste ? MeloKleur.blauw : MeloKleur.blauw.opacity(0.3))
              .cornerRadius(4)
              .accessibilityLabel(p.0).accessibilityValue(waarde(p.1))
          case .lijn:
            LineMark(x: .value("label", "\(i)"), y: .value("waarde", p.1))
              .foregroundStyle(MeloKleur.blauw).interpolationMethod(.monotone)
              .accessibilityLabel(p.0).accessibilityValue(waarde(p.1))
            PointMark(x: .value("label", "\(i)"), y: .value("waarde", p.1))
              .foregroundStyle(i == hoogste ? MeloKleur.blauw : MeloKleur.blauw.opacity(0.5)).symbolSize(i == hoogste ? 40 : 16)
          }
        }
      }
      .chartXAxis {
        AxisMarks { v in
          AxisValueLabel {
            if let s = v.as(String.self), let i = Int(s), g.labels.indices.contains(i) {
              Text(verbatim: g.labels[i]).font(.system(size: maat.s(11))).foregroundStyle(MeloKleur.grijs)
                .lineLimit(1).minimumScaleFactor(0.7)
            }
          }
        }
      }
      .chartYAxis(.hidden)
      .frame(height: maat.s(150))
    }
    .accessibilityElement(children: .contain)
  }
}

struct MeloUIVergelijkingVlak: View {
  let opties: [MeloUI.Optie]
  let maat: MeloUIMaat

  /// Twee opties staan altijd naast elkaar (ook op de iPhone); drie alleen als het past, anders onder elkaar.
  var body: some View {
    if opties.count == 2 { naast } else { ViewThatFits(in: .horizontal) { naast.frame(minWidth: maat.s(330)); onder } }
  }

  private var naast: some View {
    HStack(alignment: .top, spacing: Ruimte.groep) {
      ForEach(Array(opties.enumerated()), id: \.offset) { n, o in
        if n > 0 { Rectangle().fill(MeloKleur.lijn).frame(width: 1).accessibilityHidden(true) }
        kolom(o).frame(maxWidth: .infinity, alignment: .topLeading)
      }
    }
    .fixedSize(horizontal: false, vertical: true)
  }

  private var onder: some View {
      VStack(alignment: .leading, spacing: Ruimte.groep) {
        ForEach(Array(opties.enumerated()), id: \.offset) { n, o in
          if n > 0 { Rectangle().fill(MeloKleur.lijn).frame(height: 1).accessibilityHidden(true) }
          kolom(o)
        }
      }
  }

  private func kolom(_ o: MeloUI.Optie) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(verbatim: o.naam).font(maat.rij.weight(.semibold)).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
        if let k = o.kern { Text(verbatim: k).font(maat.rij.weight(.medium)).monospacedDigit().foregroundStyle(MeloKleur.link).fixedSize(horizontal: false, vertical: true) }
      }
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        ForEach(Array(o.punten.enumerated()), id: \.offset) { _, p in
          Text(verbatim: p).font(.system(size: maat.s(14))).foregroundStyle(MeloKleur.grijs).fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .accessibilityElement(children: .combine)
  }
}

/// Een voorstel uit het antwoord. De knop geeft het alleen door; de chat laat het daarna lopen zoals wanneer jij het typt
/// (de kaart met Zet erin, langs de Poort). Na de tik staat de knop uit, zodat het niet twee keer gaat.
struct MeloUIVoorstelVlak: View {
  let voorstel: MeloUI.Voorstel
  let maat: MeloUIMaat
  let opVoorstel: (MeloUI.Voorstel) -> Void
  @State private var doorgegeven = false

  private var soort: (naam: String, icoon: String, knop: String) {
    switch voorstel.soort {
    case .agenda: (L("Voorstel voor je agenda", "Suggested for your calendar"), "calendar", L("Zet erin", "Add it"))
    case .herinnering: (L("Voorstel voor een herinnering", "Suggested reminder"), "bell", L("Zet erin", "Add it"))
    case .mail: (L("Voorstel voor een mail", "Suggested email"), "envelope", L("Maak een concept", "Draft it"))
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Label { Text(verbatim: soort.naam) } icon: { Image(systemName: soort.icoon) }
          .font(maat.klein).foregroundStyle(MeloKleur.grijs)
        Text(verbatim: voorstel.titel).font(maat.titel).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
          .accessibilityAddTraits(.isHeader)
        let regel = [voorstel.wanneer, voorstel.aan].compactMap { $0 }.joined(separator: " · ")
        if !regel.isEmpty { Text(verbatim: regel).font(maat.rij).foregroundStyle(MeloKleur.grijs) }
      }
      if let t = voorstel.tekst { Text(verbatim: t).font(maat.rij).foregroundStyle(MeloKleur.tekst).lineLimit(6).fixedSize(horizontal: false, vertical: true) }
      Button {
        guard !doorgegeven else { return }
        doorgegeven = true
        opVoorstel(voorstel)
      } label: {
        Text(verbatim: soort.knop).font(maat.rij.weight(.semibold)).foregroundStyle(MeloKleur.opHoofd)
          .padding(.horizontal, Ruimte.groep + Ruimte.tegen).frame(minHeight: 44)
          .background(Capsule().fill(MeloKleur.hoofd))
          .contentShape(Capsule())
      }
      .buttonStyle(KaalKnop())
      .disabled(doorgegeven).opacity(doorgegeven ? 0.4 : 1)
      .accessibilityHint(L("Je ziet het eerst, niets gebeurt zonder jouw tik", "You see it first, nothing happens without your tap"))
      .accessibilityIdentifier("meloUIVoorstel")
    }
    .modifier(MeloUIVlakStijl())
    .accessibilityElement(children: .contain)
  }
}
