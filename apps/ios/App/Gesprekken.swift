// De lijst met gesprekken en mappen (26 okt 2026). Op de Mac staat dit in de zijbalk (werkmappen/melo-mac-yourai, App.swift:
// Zijbalk); de iPhone heeft geen zijbalk, dus een lijst achter de knop linksboven, zoals de app Notities: mappen bovenaan
// (een tik klapt in of uit), dan Vastgezet, dan de rest per dag. Lang drukken op een gesprek: vastzetten, verplaatsen naar
// een map of wissen; slepen kan ook, op een map of terug op een dag. Opslag en indelen: Bewaard.swift en Mappen.swift.
import SwiftUI

struct GesprekkenScherm: View {
  @ObservedObject private var bewaard = Bewaard.gedeeld
  /// Groeien (15 nov, App/Groei.swift): wat je aantikt groeit uit tot het scherm dat opengaat.
  @Namespace private var groei
  @ObservedObject private var taken = TakenLijst.gedeeld
  @Environment(\.dismiss) private var dismiss
  @State private var zoek = ""
  @State private var mapNaam = ""
  /// Je profiel, onderaan naast het zoekveld (31 okt, zoals ChatGPT); Chat.swift geeft het mee.
  var profiel: AnyView?
  /// Melo-taken (was de bel): een rij bovenaan, boven Artefacten (31 okt: "notificaties moeten boven artefacten als
  /// automatiseringen"). nil als Melo hier niet kan antwoorden.
  var automatiseringen: (() -> Void)?
  var stip = false
  let open: (BewaardGesprek) -> Void

  var body: some View {
    NavigationStack {
      Group {
        if bewaard.lijst.isEmpty && bewaard.mappen.isEmpty {
          VStack(spacing: 0) {
            ContentUnavailableView(L("Nog geen gesprekken", "No chats yet", "Noch keine Gespräche"), systemImage: "bubble.left.and.bubble.right",
                                 description: Text(L("Je gesprekken komen hier, versleuteld en alleen op deze iPhone.", "Your chats show up here, encrypted and only on this iPhone.", "Deine Gespräche stehen hier, verschlüsselt und nur auf diesem iPhone.")))
          }
        } else {
          lijst
        }
      }
      // Onderaan je profiel en het zoekveld naast elkaar, zoals de zijbalk van ChatGPT; de gesprekken scrollen erboven
      // (31 okt: "deze moeten gwn naast elkaar", zonder "Jij"). Eigen zoekveld: dat van .searchable kan niets naast zich.
      .safeAreaInset(edge: .bottom, spacing: 0) {
        HStack(spacing: Ruimte.groep) {
          if let profiel { profiel }
          HStack(spacing: Ruimte.bij) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(L("Zoek in gesprekken", "Search chats", "Gespräche durchsuchen"), text: $zoek)
              .submitLabel(.search).autocorrectionDisabled()
            if !zoek.isEmpty {
              Button { zoek = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }
                .buttonStyle(.plain).accessibilityLabel(L("Wis", "Clear", "Löschen"))
            }
          }
          .font(.system(size: meeschalend(17)))
          .padding(.horizontal, 16).frame(height: 48)
          .background(Capsule().fill(Color(.systemBackground)).shadow(color: .black.opacity(0.06), radius: 10, y: 2))
        }
        .padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.bij).padding(.bottom, Ruimte.tegen)
        // De lijst loopt zacht weg achter de balk in plaats van onder het rondje door.
        .background {
          LinearGradient(stops: [.init(color: Color(.systemGroupedBackground).opacity(0), location: 0), .init(color: Color(.systemGroupedBackground), location: 0.35)],
                         startPoint: .top, endPoint: .bottom)
            .padding(.top, -24).ignoresSafeArea(edges: .bottom)
        }
      }
      .navigationTitle(L("Gesprekken", "Chats", "Gespräche"))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button { withAnimation(Beweging.groei) { bewaard.hernoemMap = bewaard.nieuweMap().id } } label: { Image(systemName: "folder.badge.plus") }
            .accessibilityLabel(L("Nieuwe map", "New folder", "Neuer Ordner")).accessibilityIdentifier("nieuweMap")
        }
        ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { dismiss() }.fontWeight(.semibold) }
      }
      .mapWissenVraag()
      .alert(L("Naam van de map", "Folder name", "Name des Ordners"), isPresented: Binding(get: { bewaard.hernoemMap != nil }, set: { if !$0 { bewaard.hernoemMap = nil } })) {
        TextField(L("Naam", "Name", "Name"), text: $mapNaam)
        Button(L("Annuleer", "Cancel", "Abbrechen"), role: .cancel) {}
        Button(L("Bewaar", "Save", "Sichern")) { if let id = bewaard.hernoemMap { bewaard.hernoem(map: id, naar: mapNaam) } }
      } message: {
        Text(L("Gesprekken die erbij horen, zet Melo er zelf in.", "Melo puts chats that belong here in it by itself.", "Gespräche, die dazugehören, legt Melo selbst hinein."))
      }
      .onChange(of: bewaard.hernoemMap) { mapNaam = bewaard.mappen.first { $0.id == bewaard.hernoemMap }?.naam ?? "" }
    }
  }

  private var lijst: some View {
    List {
      if zoek.isEmpty {
        if let automatiseringen {
          Section {
            Button { automatiseringen() } label: {
              Label {
                HStack {
                  Text(L("Automatiseringen", "Automations", "Automationen")).font(.system(size: meeschalend(16), weight: .medium))
                  Spacer(minLength: 0)
                  if stip { Circle().fill(MeloGezicht.blauw).frame(width: 8, height: 8) }
                  // Zoals Artefacten: het aantal en een pijltje (31 okt).
                  if !taken.taken.isEmpty {
                    Text("\(taken.taken.count)").font(.system(size: meeschalend(14))).foregroundStyle(Color(.tertiaryLabel)).monospacedDigit()
                  }
                  Image(systemName: "chevron.right").font(.system(size: meeschalend(14), weight: .semibold)).foregroundStyle(Color(.tertiaryLabel))
                }
              } icon: { Image(systemName: "bell").foregroundStyle(Color.primary) }
            }
            .tint(.primary).accessibilityIdentifier("automatiseringen")
          }
        }
        // Muse-functies (28 nov, App/MuseSchermen.swift): Agent, Ideeën, Feed, Doelen, Abonnementen.
        MuseMenuSectie()
        // Artefacten (28 okt): alles wat Melo maakte, bovenaan, zoals in de zijbalk van Claude.
        let gemaakt = Artefacten.opDezeIPhone.count
        if gemaakt > 0 {
          Section {
            NavigationLink { ArtefactenScherm { id in if let g = bewaard.lijst.first(where: { $0.id == id }) { open(g); dismiss() } }.groeitUit("artefacten", in: groei) } label: { ArtefactenRij(aantal: gemaakt) }
              .groeiBron("artefacten", in: groei, hoek: 12)
          }
        }
        let vast = Indeling.vastgezet(bewaard.lijst, bewaard.mappen)
        if !vast.isEmpty {
          Section(L("Vastgezet", "Pinned", "Angeheftet")) { ForEach(vast) { g in rij(g) } }
        }
        if !bewaard.mappen.isEmpty {
          Section(L("Mappen", "Folders", "Ordner")) {
            ForEach(Indeling.mappenOpTijd(bewaard.mappen, bewaard.lijst)) { m in
              let erin = Indeling.inDeMap(bewaard.lijst, m.id)
              MapRij(map: m, aantal: erin.count)
              if m.open { ForEach(erin) { g in rij(g, inMap: true) } }
            }
          }
        }
      }
      // Zoeken (28 nov, Gedeeld/GesprekZoeken.swift): treffers met het stukje tekst, zonder accenten of hoofdletters.
      if !zoek.trimmingCharacters(in: .whitespaces).isEmpty {
        let treffers = GesprekZoeken.zoek(zoek, in: bewaard.lijst.map { GesprekZoeken.Bron(id: $0.id, titel: $0.titel, datum: $0.datum, berichten: $0.regels.map { ($0.ik, $0.tekst) }) })
        if !treffers.isEmpty {
          Section(L("Gevonden", "Found", "Gefunden")) {
            ForEach(treffers) { t in
              Button { if let g = bewaard.lijst.first(where: { $0.id == t.gesprek }) { open(g); dismiss() } } label: { ZoekTrefferRij(t: t) }
            }
          }
        }
      }
      let recent = zoek.trimmingCharacters(in: .whitespaces).isEmpty ? Indeling.recent(bewaard.lijst, bewaard.mappen, zoek: zoek) : []
      if !recent.isEmpty {
        Section {
          ForEach(recent) { g in rij(g) }
        } header: {
          // Een gesprek hier laten vallen haalt het uit zijn map.
          Text(L("Recent", "Recent", "Neueste")).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            .dropDestination(for: String.self) { ids, _ in ids.compactMap(UUID.init(uuidString:)).forEach { bewaard.verplaats($0, naar: nil) }; return true }
        }
      }
      if !zoek.isEmpty && GesprekZoeken.zoek(zoek, in: bewaard.lijst.map { GesprekZoeken.Bron(id: $0.id, titel: $0.titel, datum: $0.datum, berichten: $0.regels.map { ($0.ik, $0.tekst) }) }).isEmpty {
        Text(L("Niets gevonden.", "Nothing found.", "Nichts gefunden.")).foregroundStyle(Color(.secondaryLabel))
      }
      Section {} footer: {
        Label(L("Versleuteld op deze iPhone", "Encrypted on this iPhone", "Verschlüsselt auf diesem iPhone"), systemImage: "lock.fill")
          .font(.system(size: meeschalend(15))).foregroundStyle(Color(.tertiaryLabel)).frame(maxWidth: .infinity)
      }
    }
    .listStyle(.insetGrouped)
    .listSectionSpacing(16)
    .animation(Beweging.groei, value: bewaard.mappen)
    .animation(Beweging.groei, value: bewaard.lijst.map { "\($0.id)\($0.map?.uuidString ?? "")\($0.vast ?? false)" })
  }

  private func rij(_ g: BewaardGesprek, inMap: Bool = false) -> some View {
    Button { open(g); dismiss() } label: {
      // 27 okt ("die gesprekken zijn zwaar onduidelijk"): geen gekleurd ballonnetje meer (de kleur zei niets) en geen
      // "19 uur geleden" onder elke rij (de kop zegt de dag al). Wel: waar het over ging, in Melo's eigen woorden, en rechts de tijd.
      HStack(alignment: .firstTextBaseline, spacing: Ruimte.bij) {
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(g.titel).font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(Color.primary).lineLimit(1)
          if let v = Self.voorproef(g) { Text(v).font(.system(size: meeschalend(14))).foregroundStyle(Color(.secondaryLabel)).lineLimit(1) }
        }
        Spacer(minLength: 0)
        if g.vast == true { Image(systemName: "pin.fill").font(.system(size: meeschalend(15))).foregroundStyle(Color(.tertiaryLabel)).accessibilityLabel(L("Vastgezet", "Pinned", "Angeheftet")) }
        Text(Self.tijd(g.datum)).font(.system(size: meeschalend(15))).foregroundStyle(Color(.tertiaryLabel)).monospacedDigit()
      }
      .padding(.leading, inMap ? 42 : 0).padding(.vertical, Ruimte.tegen)
    }
    .draggable(g.id.uuidString)
    .swipeActions(edge: .leading) {
      Button { bewaard.zetVast(g.id, g.vast != true) } label: {
        Label(g.vast == true ? L("Maak los", "Unpin", "Lösen") : L("Zet vast", "Pin", "Anheften"), systemImage: g.vast == true ? "pin.slash" : "pin")
      }.tint(MeloGezicht.blauw)
    }
    .swipeActions(edge: .trailing) {
      Button(role: .destructive) { bewaard.archiveer(g.id) } label: { Label(L("Verwijder", "Delete", "Löschen"), systemImage: "trash") }
    }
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
      Button(role: .destructive) { bewaard.archiveer(g.id) } label: { Label(L("Verwijder", "Delete", "Löschen"), systemImage: "trash") }
    }
  }
}

extension GesprekkenScherm {
  /// Melo's laatste antwoord, op één regel (of je eigen laatste vraag als Melo nog niets zei).
  static func voorproef(_ g: BewaardGesprek) -> String? {
    let r = g.regels.last(where: { !$0.ik }) ?? g.regels.last
    // Een oefentoets of flitskaarten: de titel en het aantal, niet het opslagformaat (Interactief.swift).
    if let r, !r.ik, let d = Interactief.uitBericht(r.tekst) { return d.titel + " · " + InteractiefKaart.intro(d).components(separatedBy: ".").first! }
    let t = r?.tekst.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "**", with: "").trimmingCharacters(in: .whitespaces) ?? ""
    return t.isEmpty || t == g.titel ? nil : t
  }
  /// Vandaag de klok, deze week de dag, daarna de datum.
  static func tijd(_ d: Date) -> String {
    let kal = Calendar.current, loc = MeloTaal.nu.locale
    if kal.isDateInToday(d) { return d.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: loc)) }
    if let w = kal.dateComponents([.day], from: d, to: .now).day, w < 7 { return d.formatted(Date.FormatStyle(locale: loc).weekday(.abbreviated)) }
    return d.formatted(Date.FormatStyle(locale: loc).day().month(.abbreviated))
  }
}

/// Een map: een tik klapt hem in of uit, sleep er een gesprek op, lang drukken voor een andere naam of verwijderen.
private struct MapRij: View {
  let map: GesprekMap
  let aantal: Int
  @ObservedObject private var bewaard = Bewaard.gedeeld
  @State private var doel = false
  var body: some View {
    Button { withAnimation(Beweging.groei) { bewaard.klap(map: map.id) } } label: {
      HStack(spacing: Ruimte.groep) {
        Image(systemName: "folder.fill").font(.system(size: meeschalend(15))).foregroundStyle(KameloKleur.map(map).gradient)
          .frame(width: 30, height: 30).background(KameloKleur.map(map).opacity(0.13), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        Text(map.naam).foregroundStyle(Color.primary).lineLimit(1)
        Spacer(minLength: 0)
        if aantal > 0 { Text("\(aantal)").font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel)).monospacedDigit() }
        Image(systemName: "chevron.right").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(Color(.tertiaryLabel))
          .rotationEffect(.degrees(map.open ? 90 : 0))
      }
    }
    .listRowBackground(doel ? MeloGezicht.blauw.opacity(0.15) : Color(.secondarySystemGroupedBackground))
    .dropDestination(for: String.self) { ids, _ in
      ids.compactMap(UUID.init(uuidString:)).forEach { bewaard.verplaats($0, naar: map.id) }; return true
    } isTargeted: { doel = $0 }
    .mapMenu(map, aantal: aantal)
    .accessibilityValue(map.open ? L("open", "expanded", "geöffnet") : L("dicht", "collapsed", "geschlossen"))
    .accessibilityHint(L("Gesprekken blijven staan als je de map verwijdert.", "Chats stay when you delete the folder.", "Gespräche bleiben, wenn du den Ordner löschst."))
  }
}

/// Lang drukken op een map (Gesprekken en de zijbalk op de iPad). De map Actieknop (Vraag Melo) blijft: alleen de gesprekken
/// erin kun je wissen. Andere mappen: de map weg (gesprekken blijven), of alle gesprekken erin weg (31 okt). De vraag
/// "Zeker weten?" staat op het scherm (mapWissenVraag), niet op de rij: in een lijst ging die verloren (simulator 31 okt).
private struct MapMenu: ViewModifier {
  let map: GesprekMap
  let aantal: Int
  @ObservedObject private var bewaard = Bewaard.gedeeld
  func body(content: Content) -> some View {
    content.contextMenu {
      Button { bewaard.hernoemMap = map.id } label: { Label(L("Wijzig naam", "Rename", "Umbenennen"), systemImage: "pencil") }
      if map.actieknop != true {
        Button(role: .destructive) { withAnimation(Beweging.groei) { bewaard.verwijder(map: map.id) } } label: {
          Label(L("Verwijder map", "Delete folder", "Ordner löschen"), systemImage: "folder.badge.minus")
        }
      }
      if aantal > 0 {
        Button(role: .destructive) { bewaard.wisVanMap = map.id } label: {
          Label(L("Verwijder alle gesprekken", "Delete all chats", "Alle Gespräche löschen"), systemImage: "trash")
        }
      }
    }
  }
}

/// "Alle gesprekken in deze map verwijderen?" Op het scherm met de mappen.
private struct MapWissenVraag: ViewModifier {
  @ObservedObject private var bewaard = Bewaard.gedeeld
  private var map: GesprekMap? { bewaard.mappen.first { $0.id == bewaard.wisVanMap } }
  private var aantal: Int { bewaard.lijst.filter { $0.map == bewaard.wisVanMap }.count }
  func body(content: Content) -> some View {
    content.alert(L("Alle \(aantal) gesprekken in „\(map?.naam ?? "")” verwijderen?", "Delete all \(aantal) chats in “\(map?.naam ?? "")”?", "Alle \(aantal) Gespräche in „\(map?.naam ?? "")“ löschen?"),
                  isPresented: Binding(get: { bewaard.wisVanMap != nil }, set: { if !$0 { bewaard.wisVanMap = nil } })) {
      Button(L("Annuleer", "Cancel", "Abbrechen"), role: .cancel) {}
      Button(L("Verwijder", "Delete", "Löschen"), role: .destructive) {
        if let id = bewaard.wisVanMap { withAnimation(Beweging.groei) { bewaard.wisGesprekken(in: id) } }
      }
    } message: { Text(L("Dit kun je niet terugdraaien. De map blijft staan.", "You can't undo this. The folder stays.", "Das lässt sich nicht rückgängig machen. Der Ordner bleibt.")) }
  }
}

extension View {
  func mapMenu(_ map: GesprekMap, aantal: Int) -> some View { modifier(MapMenu(map: map, aantal: aantal)) }
  func mapWissenVraag() -> some View { modifier(MapWissenVraag()) }
}
