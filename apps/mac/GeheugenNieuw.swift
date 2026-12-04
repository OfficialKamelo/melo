// Het nieuwe Geheugen (canvas v181, boards GeheugenNieuw en MacGeheugenNieuw, 1 dec 2026: "ja dit is top.").
// Overzicht "Wat {Naam} weet" met fototegels per groep, zoeken over alles, "Net geleerd"; een groep is een lijst met per feit
// waar het vandaan komt en Vergeet (met Zet terug). Mac: groepen links (280 pt), inhoud rechts, Zoeken/Importeer/Exporteer
// bovenaan, alles binnen de eigen kolom. iPhone: overzicht en groep als push binnen het scherm. Importeren en exporteren via
// de bestaande bladen (GeheugenKaart.swift: GeheugenImport leest het bestand op het toestel, jij kiest wat erbij komt).
// De kaart blijft onder "Bekijk als kaart". De regels (groepen, bronregel, zoeken) staan in GeheugenGroepen.swift.
// Zelfde bestand op de Mac en de iPhone.
import SwiftUI

struct GeheugenNieuw: View {
  let feiten: [KaartFeit]
  let naam: String
  var mac = false
  /// Vergeet dit feit; geeft false als het niet lukte (iPhone: Face ID geweigerd), dan komt het terug in de lijst.
  let vergeet: (UUID) async -> Bool
  let onthoud: (String, Bron) -> Void
  /// "Klopt dit nog?" (GeheugenRegels.vragen): wat Melo verving, met wat ervoor in de plaats kwam.
  var vragen: [(oud: KaartFeit, nieuw: String)] = []
  var klopt: (UUID) -> Void = { _ in }
  var zetTerugVervangen: (UUID) -> Void = { _ in }
  var neemOver: ((String?, [String]) -> Void)? = nil
  /// "Vertel {Naam} iets nieuws": naar de chat.
  var vertel: () -> Void = {}
  /// Mac: terug naar Instellingen.
  var terug: (() -> Void)? = nil

  enum Scherm: Hashable { case alles, groep(GeheugenGroep), voorbij, zoek, kaart }
  @State private var scherm: Scherm = {
#if DEBUG
    CommandLine.arguments.contains("-kaartLaag") ? .kaart : .alles
#else
    .alles
#endif
  }()
  @State private var zoek = ""
  @State private var toast: String?
  @State private var laatst: (tekst: String, bron: Bron)?
  @State private var weg: Set<UUID> = []
  @State private var importeer = false
  @State private var exporteer = false
  @FocusState private var zoekVeld: Bool
  @Environment(\.accessibilityReduceMotion) private var rustig

  private let inkt = MeloKleur.paar(0x1D1D1F, 0xF5F5F7)
  private let grijs = MeloKleur.paar(0x6E6E73, 0xA1A1A6)
  private let vlak = MeloKleur.paar(0xF5F5F7, 0x1C1C1E)
  private let lijn = MeloKleur.paar(0xEDEDF0, 0x2C2C2E)
  private let achter = MeloKleur.paar(0xFFFFFF, 0x000000)

  @State private var beantwoord: Set<UUID> = []
  /// Wat nu geldt. Tijdgebonden dingen die voorbij zijn (GeheugenRegels.isVoorbij) staan apart onder Voorbij.
  private var alleZichtbaar: [KaartFeit] { feiten.filter { !weg.contains($0.id) } }
  private var zichtbaar: [KaartFeit] { alleZichtbaar.filter { !GeheugenRegels.isVoorbij($0.tekst, geleerd: $0.datum) } }
  private var voorbij: [KaartFeit] { alleZichtbaar.filter { GeheugenRegels.isVoorbij($0.tekst, geleerd: $0.datum) } }
  private var openVragen: [(oud: KaartFeit, nieuw: String)] { vragen.filter { !beantwoord.contains($0.oud.id) } }
  // Snel (1 dec: "het is heel laggy met laden"): elk feit één keer indelen en onthouden (GeheugenIndeling), niet bij elke
  // rij opnieuw; bij de start van de app gebeurt dat al op de achtergrond (warmOp), zodat het eerste beeld niet hoeft te wachten.
  private func groep(_ f: KaartFeit) -> GeheugenGroep { GeheugenIndeling.van(f.tekst) }
  private var telling: [GeheugenGroep: Int] { var t: [GeheugenGroep: Int] = [:]; for f in zichtbaar { t[groep(f), default: 0] += 1 }; return t }
  private var groepen: [GeheugenGroep] { GeheugenGroep.opScherm.filter { (telling[$0] ?? 0) > 0 } }

  var body: some View {
    Group {
      if mac { macBody } else { telefoonBody }
    }
    .background(achter)
    .overlay(alignment: .bottom) { toastBalk }
    .sheet(isPresented: $importeer) {
      GeheugenImport(naam: naam, mac: mac, zetErbij: { n, f in
        neemOver?(n, f)
        importeer = false
        toon(L("\(GK.dingen(f.count)) erbij gezet.", "\(GK.dingen(f.count)) added."), terug: nil)
      }, sluit: { importeer = false })
    }
    .sheet(isPresented: $exporteer) { GeheugenExport(feiten: zichtbaar, naam: naam, mac: mac) { exporteer = false } }
  }

  private func naar(_ s: Scherm) {
    withAnimation(rustig ? Beweging.inUit(0.25) : (mac ? Beweging.uit(0.25) : Beweging.veer(0.42, 0.1))) { scherm = s }
  }

  // MARK: Mac

  private var macBody: some View {
    VStack(spacing: 0) {
      HStack(spacing: Spacing.m16) {
        if let terug {
          Button(action: terug) {
            Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold)).foregroundStyle(inkt)
              .frame(width: 36, height: 36).background(Circle().fill(vlak))
          }
          .buttonStyle(.plain).accessibilityLabel(L("Terug naar Instellingen", "Back to Settings"))
        }
        Text(L("Geheugen", "Memory")).font(.system(size: 17, weight: .semibold))
        // Lijst of kaart (canvas v185).
        HStack(spacing: 0) {
          ForEach([false, true], id: \.self) { kaart in
            let aan = (scherm == .kaart) == kaart
            Button { naar(kaart ? .kaart : .alles) } label: {
              Label(kaart ? L("Kaart", "Map") : L("Lijst", "List"), systemImage: kaart ? "circle.hexagongrid" : "list.bullet").font(.system(size: 14, weight: aan ? .semibold : .regular))
                .foregroundStyle(inkt).padding(.horizontal, Spacing.m16).frame(height: 32)
                .background(Capsule().fill(aan ? MeloKleur.paar(0xFFFFFF, 0x3A3A3C) : .clear).shadow(color: .black.opacity(aan ? 0.08 : 0), radius: 2, y: 1))
            }
            .buttonStyle(.plain)
          }
        }
        .padding(Spacing.xs4).background(Capsule().fill(vlak))
        Spacer()
        zoekBalk.frame(width: 280)
        knop(L("Importeer", "Import"), "square.and.arrow.down") { importeer = true }
        knop(L("Exporteer", "Export"), "square.and.arrow.up") { exporteer = true }
      }
      .padding(.horizontal, Spacing.l24).frame(height: 72)
      Rectangle().fill(lijn).frame(height: 1)
      HStack(spacing: 0) {
        if scherm != .kaart {
        VStack(alignment: .leading, spacing: Spacing.xs4) {
          zijRij(nil, aan: scherm == .alles, titel: L("Alles", "All"), aantal: zichtbaar.count) { naar(.alles) }
          ForEach(groepen) { g in zijRij(g, aan: scherm == .groep(g), titel: g.naam, aantal: telling[g] ?? 0) { naar(.groep(g)) } }
          if !voorbij.isEmpty { zijRij(nil, aan: scherm == .voorbij, titel: L("Voorbij", "Past"), aantal: voorbij.count, icoon: "clock.arrow.circlepath") { naar(.voorbij) } }
          Spacer()
          Button { naar(.kaart) } label: {
            Label(L("Bekijk als kaart", "View as map"), systemImage: "point.3.connected.trianglepath.dotted").font(.system(size: 15))
              .foregroundStyle(inkt).padding(.horizontal, Spacing.s8).frame(height: 40).frame(maxWidth: .infinity, alignment: .leading)
              .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(scherm == .kaart ? vlak : .clear)).contentShape(.rect)
          }
          .buttonStyle(.plain)
        }
        .padding(Spacing.m16).frame(width: 280)
        Rectangle().fill(lijn).frame(width: 1)
        }
        rechts.frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
      }
    }
  }

  @ViewBuilder private var rechts: some View {
    switch scherm {
    case .kaart:
      GeheugenZoomKaart(feiten: zichtbaar, naam: naam, mac: true, vergeet: { vergeetMetTerug($0) }, naarLijst: { naar(.groep($0)) })
        .transition(.opacity)
    default:
      ScrollView {
        Group {
          switch scherm {
          case .groep(let g): groepPagina(g)
          case .voorbij: voorbijPagina
          case .zoek: zoekPagina
          default: overzicht
          }
        }
        .frame(maxWidth: 720).frame(maxWidth: .infinity).padding(.vertical, Spacing.l24).padding(.horizontal, Spacing.m16)
      }
      .scrollIndicators(.never)
      .id(scherm)
      .transition(.opacity)
    }
  }

  private func zijRij(_ g: GeheugenGroep?, aan: Bool, titel: String, aantal: Int, icoon: String = "square.grid.2x2", actie: @escaping () -> Void) -> some View {
    Button(action: actie) {
      HStack(spacing: Spacing.m16) {
        if let g { foto(g, maat: 40, hoek: 8) }
        else {
          Image(systemName: icoon).font(.system(size: 16)).foregroundStyle(inkt)
            .frame(width: 40, height: 40).background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(MeloKleur.paar(0xF2F2F4, 0x2C2C2E)))
        }
        Text(titel).font(.system(size: 15, weight: aan ? .semibold : .regular)).foregroundStyle(inkt)
        Spacer(minLength: 0)
        Text("\(aantal)").font(.system(size: 13).monospacedDigit()).foregroundStyle(grijs)
      }
      .padding(.horizontal, Spacing.s8).frame(height: 56)
      .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(aan ? vlak : .clear)).contentShape(.rect)
    }
    .buttonStyle(.plain)
  }

  private func knop(_ t: String, _ icoon: String, actie: @escaping () -> Void) -> some View {
    Button(action: actie) {
      Label(t, systemImage: icoon).font(.system(size: 15)).foregroundStyle(inkt).padding(.horizontal, Spacing.m16).frame(height: 36)
        .background(Capsule().fill(vlak))
    }
    .buttonStyle(.plain)
  }

  // MARK: iPhone

  private var telefoonBody: some View {
    ZStack {
      switch scherm {
      case .alles:
        ScrollView {
          VStack(alignment: .leading, spacing: Spacing.l24) {
            overzicht
            VStack(spacing: 0) {
              rij(L("Haal op uit een andere AI", "Bring over from another AI"), "square.and.arrow.down") { importeer = true }
              Rectangle().fill(lijn).frame(height: 1).padding(.leading, 52)
              rij(L("Exporteer", "Export"), "square.and.arrow.up") { exporteer = true }
              Rectangle().fill(lijn).frame(height: 1).padding(.leading, 52)
              rij(L("Bekijk als kaart", "View as map"), "point.3.connected.trianglepath.dotted") { naar(.kaart) }
            }
          }
          .padding(Spacing.m16)
        }
        .scrollIndicators(.never)
        .transition(rustig ? .opacity : .asymmetric(insertion: .opacity, removal: .opacity))
      case .groep(let g):
        ScrollView { VStack(alignment: .leading, spacing: Spacing.m16) { terugKnop; groepPagina(g) }.padding(Spacing.m16) }
          .scrollIndicators(.never)
          .transition(rustig ? .opacity : .move(edge: .trailing))
      case .voorbij:
        ScrollView { VStack(alignment: .leading, spacing: Spacing.m16) { terugKnop; voorbijPagina }.padding(Spacing.m16) }
          .scrollIndicators(.never)
          .transition(rustig ? .opacity : .move(edge: .trailing))
      case .zoek:
        ScrollView { VStack(alignment: .leading, spacing: Spacing.m16) { terugKnop; zoekBalk; zoekPagina }.padding(Spacing.m16) }
          .scrollIndicators(.never)
          .transition(rustig ? .opacity : .move(edge: .trailing))
      case .kaart:
        VStack(alignment: .leading, spacing: 0) {
          terugKnop.padding(Spacing.m16)
          GeheugenZoomKaart(feiten: zichtbaar, naam: naam, vergeet: { vergeetMetTerug($0) }, naarLijst: { naar(.groep($0)) })
        }
        .transition(rustig ? .opacity : .move(edge: .trailing))
      }
    }
    .clipped()
  }

  private var terugKnop: some View {
    Button { naar(.alles); zoek = "" } label: {
      HStack(spacing: Spacing.xs4) { Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold)); Text(L("Geheugen", "Memory")) }
        .font(.system(size: 17, weight: .semibold)).foregroundStyle(inkt).contentShape(.rect)
    }
    .buttonStyle(.plain)
  }

  private func rij(_ t: String, _ icoon: String, actie: @escaping () -> Void) -> some View {
    Button(action: actie) {
      HStack(spacing: Spacing.m16) {
        Image(systemName: icoon).font(.system(size: 17)).foregroundStyle(inkt).frame(width: 24)
        Text(t).font(.system(size: 17)).foregroundStyle(inkt)
        Spacer()
        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xC7C7CC, 0x636366))
      }
      .frame(minHeight: 52).contentShape(.rect)
    }
    .buttonStyle(.plain)
  }

  // MARK: delen

  private var zoekBalk: some View {
    HStack(spacing: Spacing.s8) {
      Image(systemName: "magnifyingglass").font(.system(size: 14)).foregroundStyle(MeloKleur.paar(0x8E8E93, 0x8E8E93))
      TextField(L("Zoek in je geheugen", "Search your memory"), text: $zoek).textFieldStyle(.plain).font(.system(size: 15)).focused($zoekVeld)
        .onChange(of: zoek) { _, q in
          let leeg = q.trimmingCharacters(in: .whitespaces).isEmpty
          if !leeg, scherm != .zoek { naar(.zoek) } else if leeg, scherm == .zoek { naar(.alles) }
        }
      if !zoek.isEmpty {
        Button { zoek = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(grijs) }.buttonStyle(.plain)
          .accessibilityLabel(L("Wis", "Clear"))
      }
    }
    .padding(.horizontal, Spacing.m16).frame(height: mac ? 36 : 44)
    .background(Capsule().fill(vlak))
  }

  private var overzicht: some View {
    VStack(alignment: .leading, spacing: Spacing.l24) {
      VStack(alignment: .leading, spacing: Spacing.xs4) {
        Text(L("Wat \(naam) weet", "What \(naam) knows")).font(.system(size: mac ? 28 : 32, weight: .semibold)).tracking(-0.6)
        Text(L("\(GK.dingen(zichtbaar.count)). Alleen jij kunt dit zien.", "\(GK.dingen(zichtbaar.count)). Only you can see this.")).font(.system(size: 15)).foregroundStyle(grijs)
      }
      if !mac { zoekBalk }
      if zichtbaar.isEmpty {
        leeg
      } else {
        if !openVragen.isEmpty { vragenKaart }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.s8), count: mac ? 3 : 2), spacing: Spacing.s8) {
          ForEach(groepen) { g in
            Button { naar(.groep(g)) } label: { tegel(g) }.buttonStyle(.plain).accessibilityLabel(g.naam)
          }
        }
        if !mac, !voorbij.isEmpty {
          rij(L("Voorbij · \(GK.dingen(voorbij.count))", "Past · \(GK.dingen(voorbij.count))"), "clock.arrow.circlepath") { naar(.voorbij) }
        }
        let nieuw = GeheugenGroep.netGeleerd(zichtbaar.map { (id: $0.id, datum: $0.datum) })
        if !nieuw.isEmpty {
          VStack(alignment: .leading, spacing: Spacing.s8) {
            Text(L("Net geleerd", "Just learned")).font(.system(size: 13, weight: .semibold)).foregroundStyle(grijs).textCase(.uppercase)
            VStack(spacing: 0) {
              ForEach(nieuw, id: \.self) { id in if let f = zichtbaar.first(where: { $0.id == id }) { feitRij(f, groepErbij: true, vergeetKnop: false) } }
            }
          }
        }
      }
    }
  }

  private var leeg: some View {
    VStack(alignment: .leading, spacing: Spacing.m16) {
      Text(L("\(naam) weet nog niets over je. Vertel iets, of haal op wat een andere AI al weet.", "\(naam) doesn't know anything about you yet. Tell something, or bring over what another AI already knows."))
        .font(.system(size: 15)).foregroundStyle(grijs).fixedSize(horizontal: false, vertical: true)
      HStack(spacing: Spacing.s8) {
        Button(action: vertel) {
          Text(L("Vertel \(naam) iets", "Tell \(naam) something")).font(.system(size: 15, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
            .padding(.horizontal, Spacing.m16).frame(height: 44).background(Capsule().fill(inkt))
        }
        .buttonStyle(.plain)
        Button { importeer = true } label: {
          Text(L("Haal op uit een andere AI", "Bring over from another AI")).font(.system(size: 15, weight: .semibold)).foregroundStyle(inkt)
            .padding(.horizontal, Spacing.m16).frame(height: 44).background(Capsule().fill(vlak))
        }
        .buttonStyle(.plain)
      }
    }
  }

  private func foto(_ g: GeheugenGroep, maat: CGFloat, hoek: CGFloat) -> some View {
    Color(red: Double((g.hex >> 16) & 0xFF) / 255, green: Double((g.hex >> 8) & 0xFF) / 255, blue: Double(g.hex & 0xFF) / 255)
      .overlay { Image(g.foto).resizable().scaledToFill() }
      .frame(width: maat, height: maat).clipShape(RoundedRectangle(cornerRadius: hoek, style: .continuous))
  }

  private func tegel(_ g: GeheugenGroep) -> some View {
    Color(red: Double((g.hex >> 16) & 0xFF) / 255, green: Double((g.hex >> 8) & 0xFF) / 255, blue: Double(g.hex & 0xFF) / 255)
      .overlay { Image(g.foto).resizable().scaledToFill() }
      .overlay { LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: .center, endPoint: .bottom) }
      .overlay(alignment: .bottomLeading) {
        VStack(alignment: .leading, spacing: 0) {
          Text(g.naam).font(.system(size: 17, weight: .semibold))
          Text(GK.dingen(telling[g] ?? 0)).font(.system(size: 13)).opacity(0.85)
        }
        .foregroundStyle(.white).padding(Spacing.m16)
      }
      .frame(height: 136).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous)).contentShape(.rect)
  }

  /// "Klopt dit nog?" (1 dec): Melo overschrijft niets stil. Wat vervangen werd, staat hier tot je Klopt of Zet terug tikt.
  private var vragenKaart: some View {
    VStack(alignment: .leading, spacing: Spacing.m16) {
      Text(L("Klopt dit nog?", "Is this still right?")).font(.system(size: 17, weight: .semibold))
      ForEach(openVragen.prefix(3), id: \.oud.id) { v in
        VStack(alignment: .leading, spacing: Spacing.s8) {
          Text(v.nieuw).font(.system(size: 15, weight: .semibold)).foregroundStyle(inkt).fixedSize(horizontal: false, vertical: true)
          Text(L("Eerst: \(v.oud.tekst)", "Before: \(v.oud.tekst)")).font(.system(size: 13)).foregroundStyle(grijs).strikethrough().fixedSize(horizontal: false, vertical: true)
          HStack(spacing: Spacing.s8) {
            Button { withAnimation(Beweging.uit(0.25)) { _ = beantwoord.insert(v.oud.id) }; klopt(v.oud.id) } label: {
              Text(L("Klopt", "That's right")).font(.system(size: 14, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
                .padding(.horizontal, Spacing.m16).frame(height: 32).background(Capsule().fill(inkt))
            }
            .buttonStyle(.plain)
            Button { withAnimation(Beweging.uit(0.25)) { _ = beantwoord.insert(v.oud.id) }; zetTerugVervangen(v.oud.id) } label: {
              Text(L("Zet terug", "Undo")).font(.system(size: 14, weight: .semibold)).foregroundStyle(inkt)
                .padding(.horizontal, Spacing.m16).frame(height: 32).background(Capsule().fill(MeloKleur.paar(0xEDEDF0, 0x2C2C2E)))
            }
            .buttonStyle(.plain)
          }
        }
      }
    }
    .padding(Spacing.m16).frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(vlak))
    .transition(.opacity)
  }

  private var voorbijPagina: some View {
    VStack(alignment: .leading, spacing: Spacing.l24) {
      VStack(alignment: .leading, spacing: Spacing.xs4) {
        Text(L("Voorbij", "Past")).font(.system(size: 28, weight: .semibold)).tracking(-0.6)
        Text(L("Afspraken en plannen waarvan de dag voorbij is. \(naam) gebruikt ze niet meer.", "Plans whose day has passed. \(naam) no longer uses them."))
          .font(.system(size: 15)).foregroundStyle(grijs).fixedSize(horizontal: false, vertical: true)
      }
      LazyVStack(spacing: 0) { ForEach(voorbij.sorted { $0.datum > $1.datum }) { feitRij($0, groepErbij: false, vergeetKnop: true) } }
    }
  }

  private func groepPagina(_ g: GeheugenGroep) -> some View {
    let lijst = zichtbaar.filter { groep($0) == g }.sorted { $0.datum > $1.datum }
    return VStack(alignment: .leading, spacing: Spacing.l24) {
      HStack(spacing: Spacing.m16) {
        foto(g, maat: 64, hoek: 16)
        VStack(alignment: .leading, spacing: Spacing.xs4) {
          Text(g.naam).font(.system(size: 28, weight: .semibold)).tracking(-0.6)
          Text(GK.dingen(lijst.count)).font(.system(size: 15)).foregroundStyle(grijs)
        }
      }
      LazyVStack(spacing: 0) { ForEach(lijst) { feitRij($0, groepErbij: false, vergeetKnop: true) } }
      Button(action: vertel) {
        Label(L("Vertel \(naam) iets nieuws", "Tell \(naam) something new"), systemImage: "plus").font(.system(size: 15, weight: .semibold))
          .foregroundStyle(inkt).padding(.horizontal, Spacing.m16).frame(height: 44).background(Capsule().fill(vlak))
      }
      .buttonStyle(.plain)
    }
  }

  private var zoekPagina: some View {
    let ids = GeheugenGroep.zoek(zoek, in: zichtbaar.map { (id: $0.id, tekst: $0.tekst) })
    return VStack(alignment: .leading, spacing: Spacing.m16) {
      Text(ids.isEmpty ? L("Niets gevonden voor \"\(zoek)\"", "Nothing found for \"\(zoek)\"") : L("\(ids.count) gevonden voor \"\(zoek)\"", "\(ids.count) found for \"\(zoek)\""))
        .font(.system(size: 15)).foregroundStyle(grijs)
      VStack(spacing: 0) {
        ForEach(ids, id: \.self) { id in
          if let f = zichtbaar.first(where: { $0.id == id }) {
            Button { zoek = ""; naar(.groep(groep(f))) } label: { feitRij(f, groepErbij: true, vergeetKnop: false, markeer: zoek) }.buttonStyle(.plain)
          }
        }
      }
    }
  }

  private func feitRij(_ f: KaartFeit, groepErbij: Bool, vergeetKnop: Bool, markeer: String = "") -> some View {
    HStack(alignment: .center, spacing: Spacing.m16) {
      if groepErbij { foto(groep(f), maat: 32, hoek: 8) }
      VStack(alignment: .leading, spacing: Spacing.xs4) {
        Text(gemarkeerd(f.tekst, markeer)).font(.system(size: 15, weight: .semibold)).foregroundStyle(inkt).fixedSize(horizontal: false, vertical: true)
        Text((groepErbij ? groep(f).naam + " · " : "") + GeheugenGroep.bronRegel(f.bron, datum: f.datum)).font(.system(size: 13)).foregroundStyle(grijs)
      }
      Spacer(minLength: 0)
      if vergeetKnop {
        Button { vergeetMetTerug(f) } label: {
          Text(L("Vergeet", "Forget")).font(.system(size: 14, weight: .semibold)).foregroundStyle(inkt)
            .padding(.horizontal, Spacing.m16).frame(height: 32).background(Capsule().fill(vlak))
        }
        .buttonStyle(.plain).accessibilityLabel(L("Vergeet: \(f.tekst)", "Forget: \(f.tekst)"))
      }
    }
    .padding(.vertical, Spacing.m16).contentShape(.rect)
    .overlay(alignment: .bottom) { Rectangle().fill(lijn).frame(height: 1) }
    .transition(.opacity)
  }

  private func gemarkeerd(_ t: String, _ q: String) -> AttributedString {
    var a = AttributedString(t)
    let v = q.trimmingCharacters(in: .whitespaces)
    guard !v.isEmpty, let r = t.range(of: v, options: [.caseInsensitive, .diacriticInsensitive]), let ar = Range(r, in: a) else { return a }
    a[ar].backgroundColor = MeloKleur.paar(0xFFE58A, 0x6B5A1E)
    return a
  }

  // MARK: vergeten met Zet terug

  private func vergeetMetTerug(_ f: KaartFeit) {
    withAnimation(Beweging.uit(0.25)) { _ = weg.insert(f.id) }
    Task {
      if await vergeet(f.id) {
        toon(L("1 ding vergeten.", "1 thing forgotten."), terug: (f.tekst, f.bron))
      } else {
        // Niet gelukt (bijvoorbeeld Face ID geweigerd): dan staat het er gewoon weer.
        withAnimation(Beweging.uit(0.25)) { _ = weg.remove(f.id) }
      }
    }
  }

  private func toon(_ t: String, terug: (String, Bron)?) {
    laatst = terug.map { (tekst: $0.0, bron: $0.1) }
    withAnimation(Beweging.uit(0.25)) { toast = t }
    Task { try? await Task.sleep(for: .seconds(5)); withAnimation(Beweging.uit(0.25)) { if toast == t { toast = nil } } }
  }

  @ViewBuilder private var toastBalk: some View {
    if let toast {
      HStack(spacing: Spacing.m16) {
        Text(toast).font(.system(size: 15, weight: .semibold))
        if laatst != nil {
          Button {
            if let l = laatst { onthoud(l.tekst, l.bron) }
            laatst = nil
            withAnimation(Beweging.uit(0.25)) { self.toast = nil }
          } label: { Text(L("Zet terug", "Undo")).font(.system(size: 15, weight: .semibold)).underline() }
          .buttonStyle(.plain)
        }
      }
      .foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F)).padding(.horizontal, Spacing.l24).frame(height: 48)
      .background(Capsule().fill(inkt)).padding(.bottom, Spacing.l24)
      .transition(Beweging.komt(.opacity.combined(with: .offset(y: rustig ? 0 : 8))))
      .accessibilityElement(children: .combine)
    }
  }
}

/// De indeling van elk feit, één keer berekend en bewaard (ook vanaf een achtergrondtaak).
final class GeheugenIndeling: @unchecked Sendable {
  private static let slot = NSLock()
  nonisolated(unsafe) private static var bekend: [String: GeheugenGroep] = [:]
  static func van(_ t: String) -> GeheugenGroep {
    slot.lock(); if let g = bekend[t] { slot.unlock(); return g }; slot.unlock()
    let g = GeheugenGroep.van(t)
    slot.lock(); if bekend.count > 20000 { bekend.removeAll() }; bekend[t] = g; slot.unlock()
    return g
  }
  /// Alles alvast indelen, op de achtergrond.
  static func warmOp(_ teksten: [String]) {
    Task.detached(priority: .utility) { for t in teksten { _ = van(t) } }
  }
}

/// Proef -geheugenVoorbeeld (alleen Debug): de voorbeeldfeiten van het canvas in plaats van je eigen geheugen.
enum GeheugenVoorbeeld {
  static var feiten: [KaartFeit]? {
#if DEBUG
    guard CommandLine.arguments.contains("-geheugenVoorbeeld") else { return nil }
    let d = { (dagen: Double) in Date().addingTimeInterval(-dagen * 86400) }
    return [("Je werkt het liefst in de ochtend.", Bron.zelf, 6.0), ("De lancering is op 12 januari.", .gesprek, 5), ("Je gebruikt Figma en Xcode.", .gesprek, 9),
            ("Sanne is een vriendin.", .gesprek, 3), ("Mama is jarig op 3 mei.", .gesprek, 12), ("Noor is je nichtje. Ze is 9.", .gesprek, 1),
            ("Etentje met Sanne, zaterdag 19:00.", .gesprek, 2), ("Reis naar Lissabon in maart.", .gesprek, 4), ("Korte antwoorden, zonder moeilijke woorden.", .zelf, 20),
            ("Vraag eerst voordat je een mail stuurt.", .zelf, 18), ("Je huur is €1.250 per maand.", .gesprek, 30), ("Je houdt van Italiaans eten.", .overnemen, 0.5)]
      .map { KaartFeit(id: UUID(), tekst: $0.0, datum: d($0.2), bron: $0.1) }
      .flatMap { f -> [KaartFeit] in
        // -geheugenVoorbeeld 1000: zoveel dingen, om de snelheid te meten.
        let n = (CommandLine.arguments.firstIndex(of: "-geheugenVoorbeeld").flatMap { i in CommandLine.arguments.dropFirst(i + 1).first }).flatMap(Int.init) ?? 12
        return (0..<max(1, n / 12)).map { k in KaartFeit(id: UUID(), tekst: k == 0 ? f.tekst : f.tekst + " (\(k))", datum: f.datum.addingTimeInterval(-Double(k) * 3600), bron: f.bron) }
      }
#else
    return nil
#endif
  }
}

extension GeheugenBevestigd {
  /// De vragen voor het scherm, uit Eerder.
  static func vragen(eerder: [(id: UUID, tekst: String, door: String?, op: Date?, bron: Bron)]) -> [(oud: KaartFeit, nieuw: String)] {
    let ids = GeheugenRegels.vragen(eerder: eerder.map { (id: $0.id, op: $0.op) }, bevestigd: alle)
    return ids.compactMap { id in
      eerder.first { $0.id == id }.flatMap { e in e.door.map { (oud: KaartFeit(id: e.id, tekst: e.tekst, datum: e.op ?? Date(), bron: e.bron), nieuw: $0) } }
    }
  }
}
