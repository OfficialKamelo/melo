// De pagina Agent (28 nov 2026, Muse-functies stap 1, later stap 9): wat Melo voor je doet en wat op jou wacht.
// Stap 1: Goedkeuringen = "Wacht op jou" (de kaart die nu om je ja vraagt, met Bekijk) en "Geschiedenis" (toegestaan,
// geweigerd, verlopen, teruggezet; tik voor alles). Plus MeloStatusRegel: de regel naast Melo boven het gesprek.
import SwiftUI

struct AgentPagina: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject private var g = Goedkeuring.gedeeld
  @ObservedObject private var log = GoedkeuringLog.gedeeld
  @State private var open: Beslissing?
  @ObservedObject private var taken = TakenLijst.gedeeld
  /// Stap 9 (28 nov): vier tabs. Goedkeuringen eerst als er iets wacht.
  enum Tab: Hashable { case activiteit, goedkeuringen, gepland, sleutels }
  @State private var tab: Tab = .goedkeuringen
  @State private var activiteit: [ActiviteitRij] = []
  @State private var sleutels: [SleutelRij] = []

  var body: some View {
    // 29 nov (canvas v133/v147: het oude systeem eruit): alleen Goedkeuren, zonder tabs, zonder "Melo · Verbonden".
    // Geplande taken staan onder Gepland; sleutels komen in de nieuwe Instellingen.
    MusePagina(titel: L("Goedkeuren", "Approve", "Freigeben")) {
      VStack(alignment: .leading, spacing: 0) { goedkeuringen }
    }
    .sheet(item: $open) { b in BeslissingBlad(b: b) { open = nil } }
    .task(id: tab) { laad() }
    .onAppear { if g.verzoek != nil { tab = .goedkeuringen } }
  }

  func laad() {
    let journaal = (try? Taakjournaal().recent()) ?? []
    let logs = taken.taken.flatMap { t in t.log.map { (id: $0.id.uuidString, titel: t.titel, tijd: $0.tijd, tekst: $0.tekst) } }
    let besluiten = log.items.prefix(50).map { (id: $0.id.uuidString, titel: $0.kop, tijd: $0.op, tekst: $0.uitkomstTekst) }
    activiteit = AgentRegels.activiteit(journaal: journaal, taken: logs + besluiten)
    let logins = Webklusjes.aan ? Inlogkluis.gedeeld.logins.map { (naam: $0.naam, site: $0.site) } : []
#if MELO_DIRECT
    let mcp = (MCPOpslagKluis.lees()?.servers ?? []).filter(\.aan).map(\.naam)
#else
    let mcp: [String] = []   // MCP alleen in de bouw voor kamelo.eu (MCP.swift)
#endif
    let eigen = DenkplekSleutels.lees(DenkplekSleutels.tinfoil) != nil ? L("Eigen Tinfoil-sleutel", "Your own Tinfoil key") : nil
    sleutels = AgentRegels.sleutels(koppelingen: ConnectorDienst.allCases.filter(\.aan).map(\.naam), logins: logins, mcp: mcp, denkplek: eigen)
  }

  @ViewBuilder var activiteitTab: some View {
    if activiteit.isEmpty { MuseLeeg(tekst: L("Melo deed nog niets voor je.", "Melo hasn't done anything for you yet.")) }
    LazyVStack(alignment: .leading, spacing: 0) {
      ForEach(activiteit) { r in
        MuseRij(titel: r.titel, regel: r.regel) {
          Text(MuseTijd.regel(r.tijd, taal: MeloTaal.toestel == .nl ? "nl" : "en")).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).monospacedDigit()
        }
      }
    }
  }

  @ViewBuilder var geplandTab: some View {
    let lijst = taken.taken.filter { $0.volgende != nil }.sorted { ($0.volgende ?? .distantFuture) < ($1.volgende ?? .distantFuture) }
    if lijst.isEmpty { MuseLeeg(tekst: L("Niets gepland. Kijk bij Ideeën.", "Nothing scheduled. Have a look at Ideas.")) }
    ForEach(lijst) { t in
      MuseRij(titel: t.titel, regel: Taken.wanneer(t), tik: { taken.toon = t.id; melo.keuze = .taken }) {
        if let v = t.volgende { Text(MuseTijd.regel(v, taal: MeloTaal.toestel == .nl ? "nl" : "en")).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs) }
      }
    }
  }

  @ViewBuilder var sleutelsTab: some View {
    Text(L("Wat Melo mag gebruiken. Alleen de namen; de sleutels zelf staan in de Sleutelhanger van deze Mac.", "What Melo may use. Names only; the keys themselves are in this Mac's Keychain."))
      .font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).padding(.bottom, Ruimte.groep).fixedSize(horizontal: false, vertical: true)
    if sleutels.isEmpty { MuseLeeg(tekst: L("Melo heeft geen logins of koppelingen.", "Melo has no logins or connections.")) }
    ForEach([SleutelRij.Soort.koppeling, .website, .mcp, .denkplek], id: \.self) { soort in
      let hier = sleutels.filter { $0.soort == soort }
      if !hier.isEmpty {
        MuseKop(titel: AgentRegels.soortKop(soort), klein: true).padding(.top, Ruimte.groep)
        ForEach(hier) { r in
          MuseRij(titel: r.naam, regel: r.regel, tik: soort == .koppeling ? { melo.keuze = .connectors } : nil)
        }
      }
    }
  }

  @ViewBuilder var goedkeuringen: some View {
    MuseKop(titel: L("Wacht op jou", "Waiting for you"))
    if let v = g.verzoek {
      MuseRij(titel: v.kop(aan: g.aan.count), regel: [v.waar, v.wat].filter { !$0.isEmpty }.joined(separator: " · "), vet: true) {
        MuseKnop(titel: L("Bekijk", "Review"), hoofd: true) { melo.toonKaart() }
      }
    } else {
      MuseLeeg(tekst: L("Niets. Melo vraagt het hier als iets je ja nodig heeft.", "Nothing. Melo asks here when something needs your yes."))
    }
    MuseKop(titel: L("Geschiedenis", "History")).padding(.top, Ruimte.sectie)
    if log.items.isEmpty {
      MuseLeeg(tekst: L("Nog niets gevraagd.", "Nothing asked yet."))
    } else {
      LazyVStack(alignment: .leading, spacing: 0) {
        ForEach(log.items) { b in
          MuseRij(titel: b.kop, regel: [b.uitkomstTekst, b.waar].filter { !$0.isEmpty }.joined(separator: " · "), tik: { open = b }) {
            Text(MuseTijd.regel(b.op, taal: MeloTaal.toestel == .nl ? "nl" : "en")).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).monospacedDigit()
          }
        }
      }
    }
  }
}

struct BeslissingBlad: View {
  let b: Beslissing
  let sluit: () -> Void
  var body: some View {
    MuseBlad(titel: b.kop, sluit: sluit) {
      MuseRij(titel: b.uitkomstTekst, regel: MuseTijd.regel(b.op, taal: MeloTaal.toestel == .nl ? "nl" : "en"))
      if !b.waar.isEmpty { MuseRij(titel: L("Waar", "Where"), regel: b.waar) }
      if !b.wat.isEmpty { MuseRij(titel: L("Wat", "What"), regel: b.wat) }
      if !b.detail.isEmpty {
        Text(b.detail).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).textSelection(.enabled).padding(.top, Ruimte.groep)
      }
    }
  }
}

extension Melo {
  /// Bekijk: naar het gesprek waar de kaart bij hoort (de stappen van Bezig staan bij dat antwoord), anders het laatste.
  func toonKaart() {
    if let b = Bezig.gedeeld.bij, let c = gesprekken.first(where: { $0.msgs.contains { $0.id == b } }) { keuze = .gesprek(c.id); return }
    if let c = gesprekken.first(where: \.busy) ?? gesprekken.filter({ !$0.msgs.isEmpty }).max(by: { $0.bijgewerkt < $1.bijgewerkt }) { keuze = .gesprek(c.id) }
    else { nieuw() }
  }
}

/// De regel naast Melo boven het gesprek: Verbonden, Is bezig, Wacht op jou.
struct MeloStatusRegel: View {
  @ObservedObject var chat: Chat
  @ObservedObject private var g = Goedkeuring.gedeeld
  @ObservedObject private var stand = MuseStand.gedeeld
  var body: some View {
    let s = MeloStatus.bepaal(wacht: g.verzoek != nil, bezig: chat.busy, verbonden: chat.available)
    // De naam die je Melo gaf (stap 8, Kennismaken.swift), dan de status.
    Text(AssistentNaam.weergave(stand.w.naam) + " · " + s.tekst).font(.system(size: 13)).foregroundStyle(s == .wachtOpJou ? MeloKleur.tekst : MeloKleur.grijs)
      .lineLimit(1).accessibilityLabel(L("Status: ", "Status: ") + s.tekst)
  }
}

/// De rij Agent in de zijbalk, met 1 als er een kaart op je wacht.
struct AgentZijRij: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject private var g = Goedkeuring.gedeeld
  var body: some View {
    ZijRij(titel: L("Agent", "Agent"), icoon: "person.crop.circle.badge.checkmark", gekozen: melo.keuze == .agent, aantal: g.verzoek == nil ? 0 : 1) { melo.keuze = .agent }
  }
}
