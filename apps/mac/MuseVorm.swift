// De bouwstenen van de Muse-schermen (28 nov 2026), volgens de Grok-regels van de maker: letters 34/22/17/15/13, gewicht 400 of
// 600, tekst #1D1D1F en grijs #6E6E73 (MeloKleur), rijen met een haarlijn, geen kaart in een kaart, geen gekleurde labels,
// geen verlopen, weinig tekst. Ruimte alleen 4/8/16/32/48 (SPACING.md).
import SwiftUI

/// Een pagina: grote kop, eventueel tabs, dan de inhoud. Breedte hooguit 760, 48 van de rand.
struct MusePagina<Inhoud: View>: View {
  let titel: String
  var regel: String? = nil
  @ViewBuilder var inhoud: () -> Inhoud
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Text(titel).font(.system(size: 34, weight: .semibold)).foregroundStyle(MeloKleur.tekst)
        if let regel { Text(regel).font(.system(size: 15)).foregroundStyle(MeloKleur.grijs).padding(.top, Ruimte.bij).fixedSize(horizontal: false, vertical: true) }
        inhoud().padding(.top, 32)
      }
      .frame(maxWidth: 760, alignment: .leading)
      .padding(Ruimte.los)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

/// Een kopje boven een groep rijen (22, of 17 als `klein`).
struct MuseKop: View {
  let titel: String
  var klein = false
  var body: some View {
    Text(titel).font(.system(size: klein ? 17 : 22, weight: .semibold)).foregroundStyle(MeloKleur.tekst)
      .padding(.bottom, Ruimte.bij).frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// Eén rij: titel (15), een grijze regel (13) en rechts iets (een knop, een tijd, een vinkje). Haarlijn eronder.
struct MuseRij<Rechts: View>: View {
  let titel: String
  var regel: String? = nil
  var vet = false
  var tik: (() -> Void)? = nil
  @ViewBuilder var rechts: () -> Rechts
  var body: some View {
    VStack(spacing: 0) {
      HStack(alignment: .center, spacing: Ruimte.groep) {
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(titel).font(.system(size: 15, weight: vet ? .semibold : .regular)).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
          if let regel, !regel.isEmpty { Text(regel).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).lineLimit(3).fixedSize(horizontal: false, vertical: true) }
        }
        Spacer(minLength: Ruimte.groep)
        rechts()
      }
      .padding(.vertical, 12)
      .contentShape(Rectangle())
      .onTapGesture { tik?() }
      Rectangle().fill(MeloKleur.lijn).frame(height: 0.5)
    }
    .accessibilityElement(children: .combine)
  }
}
extension MuseRij where Rechts == EmptyView {
  init(titel: String, regel: String? = nil, vet: Bool = false, tik: (() -> Void)? = nil) {
    self.init(titel: titel, regel: regel, vet: vet, tik: tik) { EmptyView() }
  }
}

/// Een grijze zin als er niets is.
struct MuseLeeg: View {
  let tekst: String
  var body: some View { Text(tekst).font(.system(size: 15)).foregroundStyle(MeloKleur.grijs).padding(.vertical, Ruimte.groep).fixedSize(horizontal: false, vertical: true) }
}

/// Tabs als tekst: de gekozen in 600 met een lijn eronder, de rest grijs. Geen pillen.
struct MuseTabs<T: Hashable>: View {
  let tabs: [(T, String)]
  @Binding var gekozen: T
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 32) {
        ForEach(tabs, id: \.0) { t in
          Button { withAnimation(Beweging.snel) { gekozen = t.0 } } label: {
            VStack(spacing: Ruimte.bij) {
              Text(t.1).font(.system(size: 15, weight: gekozen == t.0 ? .semibold : .regular))
                .foregroundStyle(gekozen == t.0 ? MeloKleur.tekst : MeloKleur.grijs)
              Rectangle().fill(gekozen == t.0 ? MeloKleur.tekst : .clear).frame(height: 2)
            }
            .fixedSize()
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityAddTraits(gekozen == t.0 ? .isSelected : [])
        }
      }
      Rectangle().fill(MeloKleur.lijn).frame(height: 0.5)
    }
  }
}

/// Een gewone knop in de stijl: zwart met wit (de hoofdknop) of omlijnd.
struct MuseKnop: View {
  let titel: String
  var hoofd = false
  let doe: () -> Void
  var body: some View {
    Button(action: doe) {
      Text(titel).font(.system(size: 13, weight: .semibold))
        .foregroundStyle(hoofd ? MeloKleur.opHoofd : MeloKleur.tekst)
        .padding(.horizontal, Ruimte.groep).padding(.vertical, 6)
        .background(hoofd ? MeloKleur.hoofd : .clear, in: Capsule())
        .overlay(Capsule().strokeBorder(hoofd ? .clear : MeloKleur.lijn, lineWidth: 1))
        .contentShape(Capsule())
    }
    .buttonStyle(.plain)
  }
}

/// Een blad (sheet) met kop, inhoud en Sluit.
struct MuseBlad<Inhoud: View>: View {
  let titel: String
  let sluit: () -> Void
  @ViewBuilder var inhoud: () -> Inhoud
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text(titel).font(.system(size: 22, weight: .semibold)).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
        Spacer()
        MuseKnop(titel: L("Sluit", "Close"), doe: sluit).keyboardShortcut(.cancelAction)
      }
      .padding(.bottom, Ruimte.groep)
      ScrollView { VStack(alignment: .leading, spacing: 0) { inhoud() }.frame(maxWidth: .infinity, alignment: .leading) }
    }
    .padding(32)
    .frame(minWidth: 460, idealWidth: 520, minHeight: 320, idealHeight: 440)
    .background(MeloKleur.kaart)
  }
}
