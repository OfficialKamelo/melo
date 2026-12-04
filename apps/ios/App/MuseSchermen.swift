// De Muse-functies op de iPhone en iPad (28 nov 2026, gelijk aan melo-mac muse-functies). Eén ingang: in het menu (☰ op de
// iPhone, de zijbalk op de iPad) een rij per pagina. Gewone iOS-lijsten met haarlijnen, letters 17/15/13, geen gekleurde
// labels, geen verlopen. De regels zelf staan in Gedeeld/ (dezelfde bestanden als de Mac).
import SwiftUI

/// Welke pagina's er zijn.
enum MusePagina: String, CaseIterable, Identifiable {
  case agent, ideeen, feed, doelen, abonnementen
  var id: String { rawValue }
  var naam: String {
    switch self {
    case .agent: L("Agent", "Agent", "Agent")
    case .ideeen: L("Ideeën", "Ideas", "Ideen")
    case .feed: L("Feed", "Feed", "Feed")
    case .doelen: L("Doelen", "Goals", "Ziele")
    case .abonnementen: L("Abonnementen", "Subscriptions", "Abos")
    }
  }
  var icoon: String {
    switch self {
    case .agent: "person.crop.circle.badge.checkmark"
    case .ideeen: "lightbulb"
    case .feed: "newspaper"
    case .doelen: "target"
    case .abonnementen: "creditcard"
    }
  }
  /// Welke er in deze bouw al zijn (de rest volgt per stap).
  static var klaar: [MusePagina] { [.agent, .ideeen, .feed, .doelen] }
  @MainActor @ViewBuilder var scherm: some View {
    switch self {
    case .agent: AgentScherm()
    case .ideeen: IdeeenScherm()
    case .feed: FeedScherm()
    case .doelen: DoelenScherm()
    default: EmptyView()
    }
  }
}

/// De rijen in het menu van de iPhone (Gesprekken.swift): elke pagina als NavigationLink.
struct MuseMenuSectie: View {
  @ObservedObject private var g = Goedkeuring.gedeeld
  var body: some View {
    Section {
      ForEach(MusePagina.klaar) { p in
        NavigationLink { p.scherm.navigationTitle(p.naam).museWacht() } label: {
          HStack(spacing: 12) {
            Image(systemName: p.icoon).font(.system(size: meeschalend(17))).frame(width: 28)
            Text(p.naam).font(.system(size: meeschalend(16), weight: .medium))
            Spacer(minLength: 0)
            if p == .agent, g.verzoek != nil { Text("1").font(.system(size: meeschalend(14))).foregroundStyle(Color(.tertiaryLabel)) }
          }
        }
      }
    }
  }
}

/// Op de iPad (zijbalk): één blad met dezelfde rijen.
struct MuseBlad: View {
  let sluit: () -> Void
  var body: some View {
    NavigationStack {
      List { MuseMenuSectie() }
        .navigationTitle(L("Melo doet", "Melo does", "Melo macht"))
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig"), action: sluit).fontWeight(.semibold) } }
    }
  }
}

// MARK: Agent (stap 1, later stap 9)

struct AgentScherm: View {
  @ObservedObject private var g = Goedkeuring.gedeeld
  @ObservedObject private var log = GoedkeuringLog.gedeeld
  @ObservedObject private var taken = TakenLijst.gedeeld
  @State private var open: Beslissing?
  /// Stap 9 (28 nov): vier tabs, als gesegmenteerde keuze (geen gekleurde labels).
  enum Tab: Hashable { case activiteit, goedkeuringen, gepland, sleutels }
  @State private var tab: Tab = .activiteit
  @State private var activiteit: [ActiviteitRij] = []
  @State private var sleutels: [SleutelRij] = []
  private var taal: String { MeloTaal.toestel == .nl ? "nl" : "en" }

  var body: some View {
    List {
      Section {
        Picker("", selection: $tab) {
          Text(L("Activiteit", "Activity", "Aktivität")).tag(Tab.activiteit)
          Text(L("Goedkeuren", "Approvals", "Freigaben")).tag(Tab.goedkeuringen)
          Text(L("Gepland", "Scheduled", "Geplant")).tag(Tab.gepland)
          Text(L("Sleutels", "Keys", "Schlüssel")).tag(Tab.sleutels)
        }
        .pickerStyle(.segmented).labelsHidden()
        .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
      }
      switch tab {
      case .activiteit:
        Section {
          if activiteit.isEmpty { Text(L("Melo deed nog niets voor je.", "Melo hasn't done anything for you yet.", "Noch nichts.")).foregroundStyle(MeloKleur.grijs) }
          ForEach(activiteit) { r in rij(r.titel, r.regel, MuseTijd.regel(r.tijd, taal: taal)) }
        }
      case .goedkeuringen: goedkeuringen
      case .gepland:
        Section {
          let lijst = taken.taken.filter { $0.volgende != nil }.sorted { ($0.volgende ?? .distantFuture) < ($1.volgende ?? .distantFuture) }
          if lijst.isEmpty { Text(L("Niets gepland. Kijk bij Ideeën.", "Nothing scheduled. Have a look at Ideas.", "Nichts geplant.")).foregroundStyle(MeloKleur.grijs) }
          ForEach(lijst) { t in
            Button { taken.toon = t.id } label: { rij(t.titel, Taken.wanneer(t), t.volgende.map { MuseTijd.regel($0, taal: taal) } ?? "") }
          }
        }
      case .sleutels:
        Section {
          if sleutels.isEmpty { Text(L("Melo heeft geen logins of koppelingen.", "Melo has no logins or connections.", "Keine Logins.")).foregroundStyle(MeloKleur.grijs) }
          ForEach(sleutels) { r in rij(r.naam, r.regel, "") }
        } footer: { Text(L("Alleen de namen; de sleutels zelf staan in de Sleutelhanger van deze iPhone.", "Names only; the keys are in this iPhone's Keychain.", "Nur die Namen.")) }
      }
    }
    .listStyle(.insetGrouped)
    .task(id: tab) { laad() }
    .onAppear { if g.verzoek != nil { tab = .goedkeuringen } }
    .sheet(item: $open) { b in
      NavigationStack {
        List {
          Section { Text(b.uitkomstTekst); Text(MuseTijd.regel(b.op, taal: taal)).foregroundStyle(MeloKleur.grijs) }
          if !b.waar.isEmpty { Section(L("Waar", "Where", "Wo")) { Text(b.waar) } }
          if !b.wat.isEmpty { Section(L("Wat", "What", "Was")) { Text(b.wat) } }
          if !b.detail.isEmpty { Section { Text(b.detail).font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs).textSelection(.enabled) } }
        }
        .navigationTitle(b.kop).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { open = nil } } }
      }
    }
  }

  func laad() {
    let journaal = (try? Taakjournaal().recent()) ?? []
    let logs = taken.taken.flatMap { t in t.log.map { (id: $0.id.uuidString, titel: t.titel, tijd: $0.tijd, tekst: $0.tekst) } }
    let besluiten = log.items.prefix(50).map { (id: $0.id.uuidString, titel: $0.kop, tijd: $0.op, tekst: $0.uitkomstTekst) }
    activiteit = AgentRegels.activiteit(journaal: journaal, taken: logs + besluiten)
    sleutels = AgentRegels.sleutels(koppelingen: ConnectorDienst.allCases.filter(\.aan).map(\.naam), logins: [], mcp: [], denkplek: nil)
  }

  private func rij(_ titel: String, _ regel: String, _ rechts: String) -> some View {
    HStack {
      VStack(alignment: .leading, spacing: 4) {
        Text(titel).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.tekst)
        if !regel.isEmpty { Text(regel).font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs) }
      }
      Spacer()
      if !rechts.isEmpty { Text(rechts).font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs) }
    }
  }

  @ViewBuilder var goedkeuringen: some View {
    Section(L("Wacht op jou", "Waiting for you", "Wartet auf dich")) {
      if let v = g.verzoek {
        VStack(alignment: .leading, spacing: 4) {
          Text(v.kop(aan: g.aan.count)).font(.system(size: meeschalend(15), weight: .semibold))
          Text([v.waar, v.wat].filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs)
          Text(L("De kaart staat in het gesprek.", "The card is in the chat.", "Die Karte steht im Gespräch.")).font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs)
        }
      } else {
        Text(L("Niets. Melo vraagt het hier als iets je ja nodig heeft.", "Nothing. Melo asks here when something needs your yes.", "Nichts.")).foregroundStyle(MeloKleur.grijs)
      }
    }
    Section(L("Geschiedenis", "History", "Verlauf")) {
      if log.items.isEmpty { Text(L("Nog niets gevraagd.", "Nothing asked yet.", "Noch nichts gefragt.")).foregroundStyle(MeloKleur.grijs) }
      ForEach(log.items) { b in
        Button { open = b } label: { rij(b.kop, [b.uitkomstTekst, b.waar].filter { !$0.isEmpty }.joined(separator: " · "), MuseTijd.regel(b.op, taal: taal)) }
      }
    }
  }
}

/// De regel naast het menu boven het gesprek: Verbonden, Is bezig, Wacht op jou (Gedeeld/Geschiedenis.swift).
struct MeloStatusRegel: View {
  @ObservedObject var gesprek: Gesprek
  let kan: Bool
  @ObservedObject private var g = Goedkeuring.gedeeld
  @ObservedObject private var stand = MuseStand.gedeeld
  var body: some View {
    let s = MeloStatus.bepaal(wacht: g.verzoek != nil, bezig: gesprek.bezig, verbonden: kan)
    // De naam die je Melo gaf (stap 8, Gedeeld/Kennismaken.swift), dan de status.
    Text(AssistentNaam.weergave(stand.w.naam) + " · " + s.tekst).font(.system(size: meeschalend(13))).foregroundStyle(s == .wachtOpJou ? MeloKleur.tekst : MeloKleur.grijs)
      .lineLimit(1).accessibilityLabel(L("Status: ", "Status: ", "Status: ") + s.tekst)
  }
}

// MARK: Zoeken (stap 2)

/// Eén treffer: titel, het stukje met de vondst vet, de datum.
struct ZoekTrefferRij: View {
  let t: ZoekTreffer
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack {
        Text(t.titel).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(MeloKleur.tekst).lineLimit(1)
        Spacer(minLength: 0)
        Text(t.datum.formatted(.dateTime.day().month(.abbreviated))).font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs)
      }
      stukje.font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs).lineLimit(3)
    }
    .accessibilityElement(children: .combine)
  }
  var stukje: Text {
    let s = Array(t.stukje)
    guard let v = t.vondst, v.lowerBound >= 0, v.upperBound <= s.count else { return Text(t.stukje) }
    return Text(String(s[..<v.lowerBound])) + Text(String(s[v])).fontWeight(.semibold).foregroundColor(MeloKleur.tekst) + Text(String(s[v.upperBound...]))
  }
}

// MARK: Melo wacht op jou (stap 11)

/// Op elke Muse-pagina: bovenaan "Melo wacht op jou" als een kaart op je ja wacht, en de kaart zelf onderaan, zodat je hem ziet
/// ook als het gesprek achter dit blad zit. (De onzichtbare browser met live meekijken, Stop taak en Neem over is er alleen op
/// de Mac; de iPhone heeft geen webklusjes.)
struct MuseWacht: ViewModifier {
  @ObservedObject private var g = Goedkeuring.gedeeld
  func body(content: Content) -> some View {
    content
      // Canvas v133: geen zwarte balk "Melo wacht op jou" meer; de kaart zelf zegt het.
      .safeAreaInset(edge: .bottom) { GoedkeuringKaart().padding(.horizontal, 16) }
  }
}
extension View { func museWacht() -> some View { modifier(MuseWacht()) } }
