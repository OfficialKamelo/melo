// Goedkeuring vóór versturen of verwijderen (12 nov 2026, goedgekeurd door de maker). Dit is de bestaande "Doe het"-kaart van
// MCP (MCPToestemming, 5 nov), algemeen gemaakt: één kaart boven het invoerveld met wat er gaat gebeuren en de knoppen
// eronder (23 nov, bord "Kaart wacht op jouw ja": "Nee" en een Ja die zegt wat hij doet). Melo mag maken zonder vraag;
// versturen, verwijderen, overschrijven en wijzigen pas na jouw Ja.
// Gebruikt door: MCP-tools die iets veranderen (MCP.swift) en hernoemen, verplaatsen, weggooien of overschrijven in de
// Melo-map (MeloMap.swift, eerst een los venster). Is er geen kaart in beeld (geen venster open), dan een venster van macOS
// met Nee als standaard. Niemand antwoordt binnen twee minuten: Nee.
// De regels (welke actie een kaart vraagt) staan zonder scherm in GoedkeuringRegels, getoetst in toets-stappen.swift.
import SwiftUI
import AppKit

// De regels (GoedkeuringSoort, GoedkeuringRegels) staan in GoedkeuringRegels.swift.

/// De vraag zelf: één tegelijk, als kaart (GoedkeuringKaart) of als venster.
/// Toetsen en proefprogramma's tonen nooit een venster, melding of paneel en halen Melo niet naar voren (15 nov 2026: er
/// verscheen een Melo-venster met een toetsvraag op Robin's scherm). Een los toetsprogramma (swiftc, de Gemma-toetsen) heeft
/// geen bundel-id; de app wel. Ook aan met MELO_ZONDER_VENSTER=1. Elke plek die een venster opent, kijkt hier eerst.
enum ZonderVenster {
#if DEBUG || TOETS
  nonisolated static let aan: Bool = Bundle.main.bundleIdentifier == nil || ProcessInfo.processInfo.environment["MELO_ZONDER_VENSTER"] != nil
#else
  // Release leest geen omgevingsvlag (App Store 2.5.19); een toetsprogramma heeft geen bundel-id.
  nonisolated static let aan: Bool = Bundle.main.bundleIdentifier == nil
#endif
}

@MainActor final class Goedkeuring: ObservableObject {
  static let gedeeld = Goedkeuring()
  struct Verzoek: Identifiable, Equatable {
    let id = UUID()
    let soort: GoedkeuringSoort
    /// Waar: de dienst ("Notion") of "Je Melo-map".
    let waar: String
    /// Wat er gebeurt, in één zin of de naam van de tool.
    let wat: String
    /// Meer: de argumenten van een MCP-tool. Mag leeg.
    var detail: String = ""
    /// Een eigen kop ("3 mails naar Ongewenst", MailActies.swift); anders die van de soort.
    var titel: String? = nil
    /// Een lijst om af te vinken (15 nov, mail ordenen, gelijk met de iPhone): alleen wat aan staat gebeurt.
    var items: [Item] = []
    /// De kop en de Ja-knop bij zoveel aangevinkte rijen (23 nov): `jaPerAantal[0]` = "Kies eerst een mail", `[4]` = "Ja, zet 4 mails weg".
    var kopPerAantal: [String] = []
    var jaPerAantal: [String] = []
    /// Wat op de Ja-knop staat als de soort het niet precies zegt (een concept: "Ja, zet klaar", niet "Ja, verstuur").
    var jaTekst: String? = nil
    /// De taal van de vraag toen de kaart gemaakt werd: de knoppen in dezelfde taal als de rest. Nil: die van de app.
    var taal: MeloTaal? = MeloTaal.vraag
    /// Wat er precies gebeurt, voor de poort (15 nov, Poort.swift): bij Doe het (kaart of venster) maakt Goedkeuring hier een
    /// Toestemming voor, alleen voor de rijen die aan stonden. Zonder handeling: alleen een ja (de oude weg, MCP).
    var handeling: Handeling? = nil
    /// Het voorstel komt uit een besmet gesprek (28 nov): de kaart zegt dat, toont alles, en Doe het staat even uit.
    var vanBuiten = false
    var kop: String { titel ?? GoedkeuringRegels.kop(soort) }
    /// De Ja-knop bij zoveel rijen aan: telt mee; 0 = "Kies eerst …". Zonder lijst: wat Ja doet ("Ja, verstuur").
    func ja(aan n: Int) -> String {
      let k = GoedkeuringRegels.knoppen(taal: taal, soort: soort)
      return GoedkeuringRegels.kop(perAantal: jaPerAantal, aan: n, vast: !items.isEmpty && n == 0 ? k.kiesEerst : (jaTekst ?? k.ja))
    }
    func kop(aan n: Int) -> String { GoedkeuringRegels.kop(perAantal: kopPerAantal, aan: n, vast: kop) }
    /// Voor de geschiedenis: de kop, waar, wat en de rijen die aan stonden.
    func beslissing(_ u: Beslissing.Uitkomst, aan n: Int, op: Date = Date()) -> Beslissing {
      let rijen = items.isEmpty ? detail : items.filter(\.aan).map { "• " + $0.titel }.joined(separator: "\n")
      return Beslissing(op: op, kop: kop(aan: n), waar: waar, wat: wat, detail: rijen, uitkomst: u)
    }
  }
  /// `groep`: de afzender: de kaart zet rijen van dezelfde afzender samen ("LinkedIn · 5"), open te klappen.
  struct Item: Identifiable, Equatable { var id: String; var titel: String; var regel: String; var aan = true; var groep = "" }
  /// Welke rijen aan staan (bij een verzoek met items).
  @Published var aan: Set<String> = []
  private var gekozen: Set<String> = []

  /// Een verzoek met een lijst: de id's die aan stonden bij Doe het, of nil bij Annuleer. Zonder kaart in beeld: het venster,
  /// en dan gelden alle rijen.
  func vraagLijst(_ v: Verzoek) async -> Set<String>? {
    if meteenBuiten(merk(v)) { gekozen = Set(v.items.filter(\.aan).map(\.id)); return gekozen }
    guard kijkers > 0 else {
      guard teller.neem() else { return nil }
      guard venster(merk(v)) else { return nil }
      let alle = Set(v.items.filter(\.aan).map(\.id))
      geefTik(v, alle)
      return alle
    }
    guard await vraag(v) else { return nil }
    return gekozen
  }

  /// De toestemming van de laatste Doe het (alleen bij een verzoek met handeling).
  private var toestemming: Toestemming?
  /// Jouw tik (kaart of venster): alleen hier ontstaat een toestemming, voor precies wat op de kaart stond en aan stond.
  private func geefTik(_ v: Verzoek, _ aan: Set<String>) {
    toestemming = v.handeling.map { Poort.naTik(v.items.isEmpty ? $0 : $0.alleen(aan)) }
  }

  /// Botst het verzoek met een regel of met wat Melo nooit doet? Dan de zin, en geen kaart (Poort.vooraf).
  static func weigering(_ v: Verzoek) -> String? {
    guard let h = v.handeling, case .nee(let z) = Poort.vooraf(h) else { return nil }
    return z
  }

  /// Vraag met de poort: de toestemming na Doe het, of nil (Annuleer, geen antwoord, of de regel botst; zie `weigering`).
  func vraagMetTik(_ v: Verzoek) async -> Toestemming? {
    guard v.handeling != nil, Self.weigering(v) == nil else { return nil }
    toestemming = nil
    guard await vraag(v) else { return nil }
    return toestemming
  }

  /// Een lijst met de poort: de aangevinkte id's en de toestemming, of nil.
  func vraagLijstMetTik(_ v: Verzoek) async -> (Set<String>, Toestemming)? {
    guard v.handeling != nil, Self.weigering(v) == nil else { return nil }
    toestemming = nil
    guard let aan = await vraagLijst(v), let t = toestemming else { return nil }
    return (aan, t)
  }
  @Published private(set) var verzoek: Verzoek?
  private var wacht: CheckedContinuation<Bool, Never>?
  /// Hoeveel kaarten nu in beeld zijn.
  var kijkers = 0

  /// Is het gesprek nu besmet (tekst van buiten)? App.swift zet dit (Uitgang.laatste); zonder app: nee.
  static var besmet: () -> Bool = { false }
  /// Hoeveel kaarten in deze beurt (hooguit GoedkeuringRegels.maxPerBeurt). De chat zet hem terug bij elke beurt.
  private var teller = GoedkeuringRegels.Teller()
  func nieuweBeurt() { teller.nieuweBeurt() }
  private func merk(_ v: Verzoek) -> Verzoek { var v = v; if Self.besmet() { v.vanBuiten = true }; return v }

  /// Buiten de app (het vraagvenster, Diensten, Fn-dicteren, Opdrachten en Siri; MeloIngang.swift, 2 dec): iets nieuws in
  /// Agenda of Herinneringen op jouw eigen woorden gaat meteen, met Terugdraaien (BuitenDeApp.regel). Al het andere blijft de
  /// kaart of het venster met je ja. Gezet met Goedkeuring.$buiten.withValue rond de vraag.
  @TaskLocal static var buiten = false
  /// Mag dit verzoek buiten de app zonder kaart? Alleen maken (plannen, jezelf), zonder tekst van buiten.
  func meteenBuiten(_ v: Verzoek) -> Bool {
    guard Self.buiten, !v.vanBuiten, let h = v.handeling, BuitenDeApp.regel(h.soort) == .meteen,
          Startpoort.beurt.map({ !$0.heeftBuiten }) ?? true else { return false }
    GoedkeuringLog.gedeeld.voeg(v.beslissing(.toegestaan, aan: v.items.filter(\.aan).count))
    geefTik(v, Set(v.items.filter(\.aan).map(\.id)))
    return true
  }

  func vraag(_ v: Verzoek) async -> Bool {
    guard teller.neem() else { return false }
    let v = merk(v)
    if meteenBuiten(v) { return true }
    guard kijkers > 0 else {
      guard venster(v) else { return false }
      geefTik(v, Set(v.items.filter(\.aan).map(\.id)))
      return true
    }
    return await withTaskCancellationHandler {
      await withCheckedContinuation { c in
        wacht?.resume(returning: false)
        if Task.isCancelled { c.resume(returning: false); return }
        wacht = c
        aan = Set(v.items.filter(\.aan).map(\.id))
        verzoek = v
        // De kaart staat er: boven de kaart geen draaiende stap meer (Bezig.swift).
        if Bezig.gedeeld.aan, Bezig.gedeeld.vondst == nil { Bezig.gedeeld.kaart(Bezig.kijkMee) }
        // Niemand antwoordt (venster op de achtergrond): na twee minuten Annuleer, anders wacht Gemma (en elke volgende vraag) eeuwig.
        Task { @MainActor in
          try? await Task.sleep(for: .seconds(120))
          self.antwoord(false, voor: v.id, verlopen: true)
        }
      }
    } onCancel: {
      Task { @MainActor in self.antwoord(false, voor: v.id) }
    }
  }

  func antwoord(_ ja: Bool, voor id: UUID? = nil, verlopen: Bool = false) {
    if let id, verzoek?.id != id { return }
    // Geschiedenis (Geschiedenis.swift, 28 nov): wat je zei, met de kop van de kaart.
    if let v = verzoek { GoedkeuringLog.gedeeld.voeg(v.beslissing(ja ? .toegestaan : verlopen ? .verlopen : .geweigerd, aan: aan.count)) }
    let c = wacht
    gekozen = ja ? aan : []
    toestemming = nil
    if ja, let v = verzoek { geefTik(v, aan) }
    wacht = nil; verzoek = nil
    if Bezig.gedeeld.aan { Bezig.gedeeld.naKaart(ja) }
    c?.resume(returning: ja)
  }

  /// Zonder kaart in beeld: een venster. Nee is de standaard (Return en Esc); Ja alleen met een echte klik.
  private func venster(_ v: Verzoek) -> Bool {
    // In een toets: nooit een melding op het scherm, en dus Annuleer.
    if ZonderVenster.aan { return false }
    let a = NSAlert()
    let n = v.items.filter(\.aan).count
    a.messageText = v.kop(aan: n)
    a.informativeText = [v.vanBuiten ? GoedkeuringRegels.vanBuitenRegel : "", v.waar, GoedkeuringRegels.aanRegel(v.handeling?.aan ?? []) ?? "", v.wat, v.detail,
                         v.items.map { "• " + $0.titel }.joined(separator: "\n")].filter { !$0.isEmpty }.joined(separator: "\n\n")
    a.alertStyle = v.soort == .verwijder ? .warning : .informational
    a.addButton(withTitle: GoedkeuringRegels.knoppen(taal: v.taal, soort: v.soort).nee)
    let knop = a.addButton(withTitle: v.ja(aan: n))
    knop.keyEquivalent = ""
    if v.soort == .verwijder { knop.hasDestructiveAction = true }
    // Uit tekst van buiten: Ja pas na een seconde (ook in het modale venster, dus een timer in .modalPanel).
    if v.vanBuiten {
      knop.isEnabled = false
      let t = Timer(timeInterval: GoedkeuringRegels.wachtVanBuiten, repeats: false) { _ in MainActor.assumeIsolated { knop.isEnabled = true } }
      RunLoop.main.add(t, forMode: .modalPanel)
    }
    NSApp.activate()
    let ja = a.runModal() == .alertSecondButtonReturn
    GoedkeuringLog.gedeeld.voeg(v.beslissing(ja ? .toegestaan : .geweigerd, aan: n))
    return ja
  }
}

/// De kaart onderin (23 nov 2026, bord "Kaart wacht op jouw ja"): de vraag met "Wacht op jou", bij een lijst Alles en een vinkje
/// per rij, en Nee naast een Ja die zegt wat er gebeurt en meetelt. Groeit op met Beweging.groei; een vinkje is snel, met een klik.
/// Ruimte alleen 4/8/16/32/48. Gelijk met de iPhone, kleiner; Esc is Nee.
struct GoedkeuringKaart: View {
  @ObservedObject private var g = Goedkeuring.gedeeld
  /// Welke afzendergroepen open staan op de lijstkaart.
  @State private var open: Set<String> = []
  /// Voor welke kaart Doe het al aan mag (een voorstel uit tekst van buiten: na GoedkeuringRegels.wachtVanBuiten).
  @State private var vrijVoor: UUID?
  /// Canvas v133: na 4 afzenders "N andere afzenders"; een klik klapt de rest open.
  @State private var meer = false
  /// De hoogte van een rij (titel en regel).
  private static let rij: Double = 40
  var body: some View {
    VStack(spacing: 0) {
      Color.clear.frame(height: 0)
      if let v = g.verzoek { kaart(v).id(v.id) }
    }
    .animation(Beweging.groei, value: g.verzoek)
    .onAppear { g.kijkers += 1 }
    .onDisappear { g.kijkers -= 1 }
  }

  @ViewBuilder private func kaart(_ v: Goedkeuring.Verzoek) -> some View {
    let k = GoedkeuringRegels.knoppen(taal: v.taal, soort: v.soort)
    VStack(alignment: .leading, spacing: 16) {
      // Canvas v133: bovenaan klein en grijs de dienst, dan de vraag, dan of het terug kan. Geen gele pil meer.
      let delen = v.waar.components(separatedBy: " · ")
      let terug = L("terug te zetten", "can be undone", "rückgängig zu machen")
      VStack(alignment: .leading, spacing: 4) {
        if let dienst = delen.first, !dienst.isEmpty { Text(dienst).font(.system(size: 11.5, weight: .medium)).foregroundStyle(MeloKleur.grijs) }
        kop(v).fixedSize(horizontal: false, vertical: true)
        if delen.contains(terug) {
          Text(L("Je kunt ze altijd terugzetten.", "You can always put them back.", "Du kannst sie jederzeit zurücklegen.")).font(.system(size: 12.5)).foregroundStyle(MeloKleur.grijs)
        } else if delen.count > 1 {
          Text(delen.dropFirst().joined(separator: " · ")).font(.system(size: 12.5)).foregroundStyle(MeloKleur.grijs).fixedSize(horizontal: false, vertical: true)
        }
        if v.vanBuiten {
          Text(GoedkeuringRegels.vanBuitenRegel).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(MeloKleur.rood)
            .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("goedkeuringVanBuiten")
        }
        if let a = GoedkeuringRegels.aanRegel(v.handeling?.aan ?? []) {
          Text(a).font(.system(size: 12.5)).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }
      }
      if !v.wat.isEmpty, v.items.isEmpty { Text(v.wat).font(.system(size: v.items.isEmpty ? 13.5 : 12.5)).foregroundStyle(v.items.isEmpty ? MeloKleur.tekst : MeloKleur.grijs).fixedSize(horizontal: false, vertical: true) }
      if !v.detail.isEmpty {
        // Uit tekst van buiten: de hele tekst, niet afgekapt.
        Text(v.detail).font(.system(size: 12.5, design: .monospaced)).foregroundStyle(MeloKleur.grijs).lineLimit(v.vanBuiten ? nil : 14).textSelection(.enabled)
      }
      if !v.items.isEmpty { lijst(v, alles: k.alles) }
      knoppen(v, nee: k.nee)
    }
    .padding(16)
    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(MeloKleur.kaart).shadow(color: .black.opacity(0.08), radius: 16, y: 8))
    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(MeloKleur.lijn, lineWidth: 1).allowsHitTesting(false))
    .frame(maxWidth: 720).padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 8)
    .transition(Beweging.kaart)
    .task(id: v.id) {
      guard v.vanBuiten else { vrijVoor = v.id; return }
      try? await Task.sleep(for: .seconds(GoedkeuringRegels.wachtVanBuiten))
      vrijVoor = v.id
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("goedkeuringKaart")
  }

  private func kop(_ v: Goedkeuring.Verzoek) -> some View {
    // De kop telt mee met de vinkjes (15 nov: bleef "17 emails" na één vinkje weg).
    Text(v.kop(aan: g.aan.count)).font(.system(size: 15, weight: .bold)).foregroundStyle(MeloKleur.tekst)
      .contentTransition(.numericText()).accessibilityAddTraits(.isHeader)
  }
  private func wacht(_ t: String) -> some View {
    Text(t).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(MeloKleur.wachtTekst)
      .lineLimit(1).fixedSize()
      .padding(.horizontal, 8).padding(.vertical, 4)
      .background(MeloKleur.wachtVlak, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
  }

  @ViewBuilder private func knoppen(_ v: Goedkeuring.Verzoek, nee: String) -> some View {
    let kan = (v.items.isEmpty || !g.aan.isEmpty) && (!v.vanBuiten || vrijVoor == v.id)
    let neeKnop = Button { g.antwoord(false, voor: v.id) } label: {
      Text(nee).fontWeight(.semibold).foregroundStyle(MeloKleur.tekst).lineLimit(1).fixedSize()
        .padding(.horizontal, 16).frame(minHeight: 32).background(Capsule().fill(MeloKleur.paar(0xF5F5F7, 0x2C2C2E)))
    }
    .accessibilityIdentifier("goedkeuringAnnuleer")
    let jaKnop = Button { Beweging.klik(); g.antwoord(true, voor: v.id) } label: {
      Text(v.ja(aan: g.aan.count)).fontWeight(.semibold)
        .foregroundStyle(kan ? (v.soort == .verwijder ? Color.white : MeloKleur.paar(0xFFFFFF, 0x000000)) : MeloKleur.grijs)
        .multilineTextAlignment(.center).contentTransition(.numericText())
        .padding(.horizontal, 16).padding(.vertical, 4).frame(minHeight: 32)
        .background(Capsule().fill(kan ? (v.soort == .verwijder ? MeloKleur.rood : MeloKleur.tekst) : MeloKleur.uitKnop))
    }
    .disabled(!kan)
    .accessibilityIdentifier("goedkeuringDoeHet")
    HStack(spacing: 8) { Spacer(minLength: 0); neeKnop.keyboardShortcut(.cancelAction); jaKnop }
      .buttonStyle(KaalKnop()).font(.system(size: 13.5))
  }

  // MARK: de lijst

  @ViewBuilder private func lijst(_ v: Goedkeuring.Verzoek, alles: String) -> some View {
    let groepen = GoedkeuringRegels.groeperen(v.items.map(\.groep)) ? GoedkeuringRegels.groepen(v.items.map(\.groep)) : v.items.indices.map { GoedkeuringRegels.Groep(naam: "", rijen: [$0]) }
    let zichtbaar = groepen.reduce(0) { $0 + ($1.naam.isEmpty || $1.rijen.count == 1 ? 1 : 1 + (open.contains($1.naam) ? $1.rijen.count : 0)) }
    let toon = meer || groepen.count <= 5 ? groepen : Array(groepen.prefix(4))
    let rest = groepen.count - toon.count, restMails = groepen.dropFirst(toon.count).reduce(0) { $0 + $1.rijen.count }
    let rijen = VStack(alignment: .leading, spacing: 0) {
      ForEach(toon, id: \.self) { gr in
        if gr.naam.isEmpty || gr.rijen.count == 1 {
          rij(v.items[gr.rijen[0]])
        } else {
          groepRij(gr.naam, gr.rijen.map { v.items[$0] })
          if open.contains(gr.naam) {
            ForEach(gr.rijen, id: \.self) { i in rij(v.items[i]).padding(.leading, 16) }
          }
        }
      }
      if rest > 0 {
        Button { withAnimation(Beweging.groei) { meer = true } } label: {
          HStack(spacing: 8) {
            Text(L("\(rest) andere afzenders", "\(rest) other senders", "\(rest) weitere Absender")).font(.system(size: 13.5)).foregroundStyle(MeloKleur.tekst)
            Spacer(minLength: 0)
            Text("\(restMails)").font(.system(size: 12.5)).foregroundStyle(MeloKleur.grijs)
            Image(systemName: "chevron.right").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(MeloKleur.grijs)
          }
          .padding(.leading, 24).frame(minHeight: 32).contentShape(Rectangle())
        }
        .buttonStyle(KaalKnop())
        .accessibilityIdentifier("goedkeuringMeer")
      }
    }
    VStack(alignment: .leading, spacing: 0) {
      if v.items.count > 1 {
        allesRij(v.items.map(\.id), alles)
        MeloKleur.lijn.frame(height: 1)
      }
      // Een vaste hoogte (alles tot 280 punten, daarna scrollen): met alleen maxHeight bleef er één rij van de 17 over.
      if Double(zichtbaar) * Self.rij <= 280 { rijen }
      else { ScrollView { rijen }.frame(height: 280).scrollBounceBehavior(.basedOnSize) }
    }
    .padding(.horizontal, 10).padding(.vertical, 4)
    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)))
    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(MeloKleur.lijn))
  }

  private func zet(_ ids: Set<String>, aan: Bool) {
    Beweging.klik()
    withAnimation(Beweging.snel) { if aan { g.aan.formUnion(ids) } else { g.aan.subtract(ids) } }
  }

  /// Het vinkje: zwart met wit als het aan staat, een grijze rand als het uit staat, een streepje bij een deel.
  private func vink(_ stand: Bool?) -> some View {
    // Canvas v133: een rond zwart vinkje.
    ZStack {
      Circle().fill(stand == false ? MeloKleur.kaart : MeloKleur.tekst)
      Circle().strokeBorder(stand == false ? MeloKleur.vinkRand : MeloKleur.tekst, lineWidth: 1.5)
      if stand != false { Image(systemName: stand == nil ? "minus" : "checkmark").font(.system(size: 9, weight: .heavy)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x000000)) }
    }
    .frame(width: 16, height: 16)
  }

  private func allesRij(_ ids: [String], _ naam: String) -> some View {
    let alle = Set(ids), n = alle.intersection(g.aan).count
    return Button { zet(alle, aan: n < alle.count) } label: {
      HStack(spacing: 8) {
        vink(n == alle.count ? true : n == 0 ? false : nil)
        Text(naam).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(MeloKleur.tekst)
        Spacer(minLength: 0)
      }
      .frame(minHeight: 32).padding(.bottom, 4).contentShape(Rectangle())
    }
    .buttonStyle(KaalKnop())
    .accessibilityAddTraits(n == alle.count ? .isSelected : [])
    .accessibilityIdentifier("goedkeuringAlles")
  }

  /// Eén rij om af te vinken.
  @ViewBuilder private func rij(_ i: Goedkeuring.Item) -> some View {
    Button { zet([i.id], aan: !g.aan.contains(i.id)) } label: {
      HStack(spacing: 8) {
        vink(g.aan.contains(i.id))
        VStack(alignment: .leading, spacing: 4) {
          Text(i.titel).font(.system(size: 13.5)).foregroundStyle(MeloKleur.tekst).lineLimit(1)
          if !i.regel.isEmpty { Text(i.regel).font(.system(size: 12.5)).foregroundStyle(MeloKleur.grijs).lineLimit(1) }
        }
        Spacer(minLength: 0)
      }
      .padding(.vertical, 4).frame(minHeight: Self.rij).contentShape(Rectangle())
    }
    .buttonStyle(KaalKnop())
    .accessibilityAddTraits(g.aan.contains(i.id) ? .isSelected : [])
    .accessibilityIdentifier("goedkeuringItem.\(i.id)")
  }

  /// Een afzender met meer mails: "LinkedIn · 5". Het vinkje zet ze allemaal aan of uit; het pijltje klapt ze open.
  @ViewBuilder private func groepRij(_ naam: String, _ items: [Goedkeuring.Item]) -> some View {
    let ids = Set(items.map(\.id)), aantalAan = ids.intersection(g.aan).count
    HStack(spacing: 8) {
      Button { zet(ids, aan: aantalAan < ids.count) } label: {
        HStack(spacing: 8) {
          vink(aantalAan == ids.count ? true : aantalAan == 0 ? false : nil)
          Text(GoedkeuringRegels.groepKop(naam, items.count)).font(.system(size: 13.5)).foregroundStyle(MeloKleur.tekst).lineLimit(1)
          Spacer(minLength: 0)
        }
        .frame(minHeight: Self.rij).contentShape(Rectangle())
      }
      .buttonStyle(KaalKnop())
      .accessibilityAddTraits(aantalAan == ids.count ? .isSelected : [])
      .accessibilityIdentifier("goedkeuringGroep.\(naam)")
      Button {
        withAnimation(Beweging.groei) { if open.contains(naam) { open.remove(naam) } else { open.insert(naam) } }
      } label: {
        Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold)).foregroundStyle(MeloKleur.grijs)
          .rotationEffect(.degrees(open.contains(naam) ? 180 : 0)).frame(width: 32, height: 32).contentShape(Rectangle())
      }
      .buttonStyle(KaalKnop())
      .accessibilityLabel(GoedkeuringRegels.groepKop(naam, items.count))
      .accessibilityIdentifier("goedkeuringGroepOpen.\(naam)")
    }
  }
}
