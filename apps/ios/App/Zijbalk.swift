// De zijbalk op de iPad (29 okt 2026: "op ipad is het nogsteeds niet mooi en clean"). Zoals Melo voor Mac
// (werkmappen/melo-mac-launch28, App.swift: Zijbalk): licht grijs, losse regels zonder kaarten, bovenaan Melo met een nieuwe
// map, zoeken en de knop om hem te verbergen, dan Nieuwe chat; onderaan je profiel en de bel. Alleen groter, voor een vinger.
// De iPhone houdt de lijst achter ☰ (Gesprekken.swift). Opslag en indelen: Bewaard.swift en Mappen.swift.
import SwiftUI

struct Zijbalk<Onder: View>: View {
  @ObservedObject private var bewaard = Bewaard.gedeeld
  @ObservedObject private var stand = MuseStand.gedeeld   // de naam bovenaan (28 nov)
  /// Het gesprek dat open is (licht grijs); nil bij een leeg gesprek, dan is Nieuwe chat gekozen.
  let huidig: UUID?
  let open: (BewaardGesprek) -> Void
  let nieuw: () -> Void
  let dicht: () -> Void
  /// Onderaan: je profiel en de bel (Chat.swift geeft ze mee, met wat ze openen).
  @ViewBuilder let onder: () -> Onder
  @State private var zoek = ""
  @State private var toonZoek = false
  @State private var mapNaam = ""
  @State private var artefacten = false
  /// Groeien (15 nov, App/Groei.swift): Connectors en Artefacten groeien uit hun rij.
  @Namespace private var groei
  @State private var connectors = false
  /// Muse-functies (28 nov): één blad met Agent, Ideeën, Feed, Doelen, Abonnementen.
  @State private var muse = false
  @FocusState private var zoekVeld: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 2) {
        MeloNaamTekst().font(.system(size: meeschalend(20), weight: .semibold)).padding(.leading, 10)
        Spacer()
        ZijKnop(icoon: "folder.badge.plus", naam: L("Nieuwe map", "New folder", "Neuer Ordner")) { withAnimation(Beweging.groei) { bewaard.hernoemMap = bewaard.nieuweMap().id } }
        ZijKnop(icoon: "magnifyingglass", naam: L("Zoek in gesprekken", "Search chats", "Gespräche durchsuchen")) {
          withAnimation(Beweging.snel) { toonZoek.toggle() }
          if toonZoek { zoekVeld = true } else { zoek = "" }
        }
        ZijKnop(icoon: "sidebar.left", naam: L("Verberg zijbalk", "Hide sidebar", "Seitenleiste ausblenden"), doe: dicht)
      }
      .frame(height: 52)

      if toonZoek {
        HStack(spacing: 8) {
          Image(systemName: "magnifyingglass").font(.system(size: meeschalend(14))).foregroundStyle(.tertiary)
          TextField(L("Zoek in gesprekken", "Search chats", "Gespräche durchsuchen"), text: $zoek).font(.system(size: meeschalend(16))).focused($zoekVeld)
            .submitLabel(.search)
          if !zoek.isEmpty {
            Button { zoek = "" } label: { Image(systemName: "xmark.circle.fill").font(.system(size: meeschalend(14))) }.buttonStyle(.plain).foregroundStyle(.tertiary)
              .accessibilityLabel(L("Wis zoekopdracht", "Clear search", "Suche löschen"))
          }
        }
        .padding(.horizontal, 12).frame(height: 40)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .padding(.bottom, 8)
        .transition(Beweging.komt(.opacity.combined(with: .move(edge: .top))))
      }

      ZijRij(titel: L("Nieuwe chat", "New chat", "Neuer Chat"), icoon: "square.and.pencil", gekozen: huidig == nil, doe: nieuw)
      // Connectors (2 nov): diensten buiten de iPad die Melo mag lezen, eerst Outlook (Gedeeld/Connectors.swift).
      ZijRij(titel: L("Koppelingen", "Connections", "Verbindungen"), icoon: "point.3.connected.trianglepath.dotted", gekozen: false) { connectors = true }
        .groeiBron("connectors", in: groei, hoek: 10)
      // Geld (5 nov, GeldScherm.swift): je uitgaven uit je eigen bankafschrift, op deze iPhone.
      ZijRij(titel: L("Geld", "Money", "Geld"), icoon: "eurosign.circle", gekozen: false) { GeldOpslag.gedeeld.toon = true }
        .groeiBron("geld", hoek: 10)
      ZijRij(titel: L("Melo doet", "Melo does", "Melo macht"), icoon: "person.crop.circle.badge.checkmark", gekozen: false) { muse = true }
      let gemaakt = Artefacten.opDezeIPhone.count
      // Altijd, ook leeg: daar staat Maak iets nieuws (6 nov, zoals de Mac).
      ZijRij(titel: L("Artefacten", "Artifacts", "Artefakte"), icoon: "square.on.square", gekozen: false, aantal: gemaakt > 0 ? gemaakt : nil) { artefacten = true }
        .groeiBron("artefacten", in: groei, hoek: 10)

      ScrollView {
        LazyVStack(alignment: .leading, spacing: 1) {
          if zoek.isEmpty {
            let vast = Indeling.vastgezet(bewaard.lijst, bewaard.mappen)
            if !vast.isEmpty {
              ZijKopje(titel: L("Vastgezet", "Pinned", "Angeheftet"))
              ForEach(vast) { g in rij(g) }
            }
            ForEach(Indeling.mappenOpTijd(bewaard.mappen, bewaard.lijst)) { m in
              let erin = Indeling.inDeMap(bewaard.lijst, m.id)
              ZijMap(map: m, aantal: erin.count)
              if m.open { ForEach(erin) { g in rij(g, inspring: 30) } }
            }
          }
          // Zoeken (28 nov, Gedeeld/GesprekZoeken.swift): treffers met het stukje tekst.
          if !zoek.trimmingCharacters(in: .whitespaces).isEmpty {
            ForEach(GesprekZoeken.zoek(zoek, in: bewaard.lijst.map { GesprekZoeken.Bron(id: $0.id, titel: $0.titel, datum: $0.datum, berichten: $0.regels.map { ($0.ik, $0.tekst) }) })) { t in
              Button { if let g = bewaard.lijst.first(where: { $0.id == t.gesprek }) { open(g) } } label: { ZoekTrefferRij(t: t).padding(.horizontal, 10).padding(.vertical, 6) }.buttonStyle(.plain)
            }
          }
          let recent = zoek.trimmingCharacters(in: .whitespaces).isEmpty ? Indeling.recent(bewaard.lijst, bewaard.mappen, zoek: zoek) : []
          if recent.isEmpty && !zoek.isEmpty && GesprekZoeken.zoek(zoek, in: bewaard.lijst.map { GesprekZoeken.Bron(id: $0.id, titel: $0.titel, datum: $0.datum, berichten: $0.regels.map { ($0.ik, $0.tekst) }) }).isEmpty {
            Text(L("Niets gevonden.", "Nothing found.", "Nichts gefunden.")).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
              .padding(.horizontal, 12).padding(.top, 14)
          }
          if !recent.isEmpty {
            // Een gesprek hier laten vallen haalt het uit zijn map.
            ZijKopje(titel: L("Recent", "Recent", "Neueste")).dropDestination(for: String.self) { ids, _ in
              ids.compactMap(UUID.init(uuidString:)).forEach { bewaard.verplaats($0, naar: nil) }; return true
            }
            ForEach(recent) { g in rij(g) }
          }
        }
        .padding(.bottom, 12)
      }
      .scrollIndicators(.never)
      .scrollDismissesKeyboard(.interactively)

      onder()
        .padding(.leading, 4).padding(.top, 6).padding(.bottom, 8)
    }
    .padding(.horizontal, 10)
    .background(Color(.secondarySystemBackground).opacity(0.6).ignoresSafeArea())
    .animation(Beweging.groei, value: bewaard.mappen)
    .mapWissenVraag()
    .alert(L("Naam van de map", "Folder name", "Name des Ordners"), isPresented: Binding(get: { bewaard.hernoemMap != nil }, set: { if !$0 { bewaard.hernoemMap = nil } })) {
      TextField(L("Naam", "Name", "Name"), text: $mapNaam)
      Button(L("Annuleer", "Cancel", "Abbrechen"), role: .cancel) {}
      Button(L("Bewaar", "Save", "Sichern")) { if let id = bewaard.hernoemMap { bewaard.hernoem(map: id, naar: mapNaam) } }
    } message: {
      Text(L("Gesprekken die erbij horen, zet Melo er zelf in.", "Melo puts chats that belong here in it by itself.", "Gespräche, die dazugehören, legt Melo selbst hinein."))
    }
    .onChange(of: bewaard.hernoemMap) { mapNaam = bewaard.mappen.first { $0.id == bewaard.hernoemMap }?.naam ?? "" }
    .sheet(isPresented: $connectors) {
      NavigationStack {
        ConnectorsPagina()
          .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { connectors = false }.fontWeight(.semibold) } }
      }
      .groeitUit("connectors", in: groei)
    }
    .sheet(isPresented: $muse) { MuseBlad { muse = false } }
    .onReceive(NotificationCenter.default.publisher(for: .meloBegin)) { _ in artefacten = false }
    .sheet(isPresented: $artefacten) {
      NavigationStack {
        ArtefactenScherm { id in if let g = bewaard.lijst.first(where: { $0.id == id }) { artefacten = false; open(g) } }
          .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { artefacten = false }.fontWeight(.semibold) } }
      }
      .groeitUit("artefacten", in: groei)
    }
  }

  private func rij(_ g: BewaardGesprek, inspring: CGFloat = 0) -> some View {
    ZijRij(titel: g.titel, gekozen: g.id == huidig, inspring: inspring, teken: g.vast == true ? "pin.fill" : nil) { open(g) }
      .draggable(g.id.uuidString)
      .contextMenu {
        Button { bewaard.zetVast(g.id, g.vast != true) } label: {
          Label(g.vast == true ? L("Maak los", "Unpin", "Lösen") : L("Zet vast", "Pin", "Anheften"), systemImage: g.vast == true ? "pin.slash" : "pin")
        }
        Menu {
          ForEach(bewaard.mappen) { m in
            Button { bewaard.verplaats(g.id, naar: m.id) } label: { Label(m.naam, systemImage: g.map == m.id ? "checkmark" : "folder") }
          }
          Button {
            let m = bewaard.nieuweMap(); bewaard.verplaats(g.id, naar: m.id); bewaard.hernoemMap = m.id
          } label: { Label(L("Nieuwe map…", "New folder…", "Neuer Ordner…"), systemImage: "folder.badge.plus") }
          if Indeling.inMap(g, bewaard.mappen) {
            Button { bewaard.verplaats(g.id, naar: nil) } label: { Label(L("Uit de map", "Remove from folder", "Aus dem Ordner"), systemImage: "folder.badge.minus") }
          }
        } label: { Label(L("Verplaats naar map", "Move to folder", "In Ordner verschieben"), systemImage: "folder") }
        Divider()
        Button(role: .destructive) { bewaard.wis(g.id) } label: { Label(L("Wis gesprek", "Delete chat", "Gespräch löschen"), systemImage: "trash") }
      }
  }
}

/// Een icoon bovenin de zijbalk: grijs, zonder rand, groot genoeg voor een vinger.
private struct ZijKnop: View {
  let icoon: String, naam: String
  let doe: () -> Void
  var body: some View {
    Button(action: doe) {
      Image(systemName: icoon).font(.system(size: meeschalend(17))).foregroundStyle(.secondary).frame(width: 40, height: 40).contentShape(Rectangle())
    }
    .buttonStyle(.plain).accessibilityLabel(naam)
  }
}

/// Een kopje (Vastgezet, Vandaag, Gisteren…), klein en grijs, op één lijn met de tekst van de rijen.
private struct ZijKopje: View {
  let titel: String
  var body: some View {
    Text(titel).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, 12).padding(.top, 18).padding(.bottom, 4)
      .contentShape(Rectangle())
  }
}

/// Eén regel: optioneel een icoon, de tekst, rechts een getal of een speld. Licht grijs als hij gekozen is.
private struct ZijRij: View {
  let titel: String
  var icoon: String? = nil
  let gekozen: Bool
  var aantal: Int? = nil
  var inspring: CGFloat = 0
  var teken: String? = nil
  let doe: () -> Void
  var body: some View {
    Button(action: doe) {
      HStack(spacing: 10) {
        if let icoon { Image(systemName: icoon).font(.system(size: meeschalend(15))).frame(width: 22) }
        Text(titel).font(.system(size: meeschalend(15))).lineLimit(1)
        Spacer(minLength: 0)
        if let teken { Image(systemName: teken).font(.system(size: meeschalend(15))).foregroundStyle(.tertiary) }
        if let aantal, aantal > 0 { Text("\(aantal)").font(.system(size: meeschalend(15))).foregroundStyle(.tertiary).monospacedDigit() }
      }
      .foregroundStyle(.primary)
      .padding(.leading, 12 + inspring).padding(.trailing, 12).frame(height: 40)
      .background(gekozen ? Color.primary.opacity(0.07) : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(gekozen ? .isSelected : [])
  }
}

/// Een map: een tik klapt hem open of dicht, sleep er een gesprek op, lang drukken voor een andere naam of verwijderen.
private struct ZijMap: View {
  let map: GesprekMap
  let aantal: Int
  @ObservedObject private var bewaard = Bewaard.gedeeld
  @State private var doel = false
  var body: some View {
    Button { withAnimation(Beweging.groei) { bewaard.klap(map: map.id) } } label: {
      HStack(spacing: 10) {
        Image(systemName: "folder.fill").font(.system(size: meeschalend(15))).frame(width: 22).foregroundStyle(KameloKleur.map(map).gradient)
        Text(map.naam).font(.system(size: meeschalend(15))).lineLimit(1)
        Spacer(minLength: 0)
        if !map.open, aantal > 0 { Text("\(aantal)").font(.system(size: meeschalend(15))).foregroundStyle(.tertiary).monospacedDigit() }
        Image(systemName: "chevron.right").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.tertiary)
          .rotationEffect(.degrees(map.open ? 90 : 0))
      }
      .foregroundStyle(.primary)
      .padding(.horizontal, 12).frame(height: 40)
      .background(doel ? MeloGezicht.blauw.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .dropDestination(for: String.self) { ids, _ in
      ids.compactMap(UUID.init(uuidString:)).forEach { bewaard.verplaats($0, naar: map.id) }; return true
    } isTargeted: { doel = $0 }
    .mapMenu(map, aantal: aantal)
    .accessibilityValue(map.open ? L("open", "expanded", "geöffnet") : L("dicht", "collapsed", "geschlossen"))
  }
}

/// Een knop in de kop boven de chat (29 okt): een rond glazen knopje zoals in de apps van Apple op iOS 26, glas alleen in
/// de navigatie, nooit in de inhoud. `aan`: zwart gevuld (zonder Over jou). `stip`: er wacht iets op je.
struct KopKnop: View {
  let icoon: String, naam: String
  var aan = false
  var stip = false
  let doe: () -> Void
  var body: some View {
    Button(action: doe) {
      Image(systemName: icoon).font(.system(size: meeschalend(17), weight: .medium))
        .foregroundStyle(aan ? Color(.systemBackground) : .primary)
        .frame(width: 44, height: 44)
        .background(aan ? Circle().fill(Color.primary) : nil)
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .glassEffect(.regular.interactive(), in: .circle)
    .overlay(alignment: .topTrailing) {
      if stip { Circle().fill(MeloGezicht.blauw).frame(width: 10, height: 10).overlay(Circle().strokeBorder(Color(.systemBackground), lineWidth: 2)).offset(x: 1, y: -1) }
    }
    .accessibilityLabel(naam)
    .accessibilityValue(stip ? L("Er wacht iets op je", "Something is waiting", "Etwas wartet auf dich") : "")
  }
}
