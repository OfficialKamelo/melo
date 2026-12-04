// Goedkeuring vóór versturen of verwijderen (12 nov 2026, goedgekeurd door de maker), gelijk met Goedkeuring.swift in melo-mac.
// Melo mag maken zonder vraag; versturen, verwijderen, overschrijven en wijzigen pas na jouw Ja. Dit is de bestaande
// "Doe het"-haak van de Melo-map (MeloMap.vraagToestemming, App/MeloMap.swift: tot nu toe altijd nee op de iPhone), nu als
// kaart onderin (23 nov, bord "Kaart wacht op jouw ja") met "Nee" en een Ja die zegt wat hij doet. Is er geen kaart in beeld (de app op de achtergrond, het
// toetsenbord, Deel met Melo), dan is het antwoord nee. Niemand antwoordt binnen twee minuten: Nee.
// Op de iPhone verstuurt of verwijdert Melo nu zelf nog niets: een mail is een concept dat jij verstuurt (App/Mailen.swift),
// plannen gaat via de plankaart (Zet erin). Een nieuwe actie die iets verstuurt of verwijdert vraagt het via Goedkeuring.gedeeld.
// De regels (welke actie een kaart vraagt) zijn gelijk aan de Mac, getoetst in Toets/toets-stappen.swift.
import SwiftUI

// De regels (GoedkeuringSoort, GoedkeuringRegels) staan in Gedeeld/GoedkeuringRegels.swift.

/// De vraag zelf: één tegelijk, als kaart boven het invoerveld (GoedkeuringKaart).
@MainActor final class Goedkeuring: ObservableObject {
  static let gedeeld = Goedkeuring()
  struct Verzoek: Identifiable, Equatable {
    let id = UUID()
    let soort: GoedkeuringSoort
    /// Waar: de dienst of "Alleen in je Melo-map".
    let waar: String
    /// Wat er gebeurt, in één zin.
    let wat: String
    var detail: String = ""
    /// Een eigen kop ("3 mails naar Ongewenst", MailActies.swift); anders die van de soort.
    var titel: String? = nil
    /// Een lijst om af te vinken (15 nov, mail ordenen): alleen wat aan staat gebeurt.
    var items: [Item] = []
    /// De kop bij zoveel aangevinkte rijen (15 nov): `kopPerAantal[n]`, zodat "17 mails" "16 mails" wordt na één vinkje weg.
    var kopPerAantal: [String] = []
    /// De Ja-knop bij zoveel aangevinkte rijen (23 nov): `jaPerAantal[0]` = "Kies eerst een mail", `[4]` = "Ja, zet 4 mails weg".
    var jaPerAantal: [String] = []
    /// De taal van de vraag toen de kaart gemaakt werd (15 nov): de knoppen in dezelfde taal als de rest van de kaart.
    /// Nil: die van de app.
    var taal: MeloTaal? = MeloTaal.vraag
    /// Wat er precies gebeurt, voor de poort (15 nov, Gedeeld/Poort.swift): bij Doe het maakt de kaart hier een Toestemming
    /// voor, alleen voor de rijen die aan stonden. Zonder handeling: alleen een ja (de oude weg).
    var handeling: Handeling? = nil
    /// Wat op de Ja-knop staat als de soort het niet precies zegt (een concept: "Ja, zet klaar", niet "Ja, verstuur").
    var jaTekst: String? = nil
    /// Een eigen woord op de Nee-knop ("Niet doen", 28 nov); nil: die van de soort.
    var neeTekst: String? = nil
    /// Het voorstel komt uit een besmet gesprek (28 nov, gelijk aan de Mac): de kaart zegt dat, toont alles, en Doe het staat even uit.
    var vanBuiten = false
    var kop: String { titel ?? GoedkeuringRegels.kop(soort) }
    /// De Ja-knop bij zoveel rijen aan: telt mee; 0 = "Kies eerst …". Zonder lijst: wat Ja doet ("Ja, verstuur").
    func ja(aan n: Int) -> String {
      let k = GoedkeuringRegels.knoppen(taal: taal, soort: soort)
      return GoedkeuringRegels.kop(perAantal: jaPerAantal, aan: n, vast: !items.isEmpty && n == 0 ? k.kiesEerst : (jaTekst ?? k.ja))
    }
    func kop(aan n: Int) -> String { GoedkeuringRegels.kop(perAantal: kopPerAantal, aan: n, vast: kop) }
    /// Voor de geschiedenis (28 nov, Gedeeld/Geschiedenis.swift): kop, waar, wat en de rijen die aan stonden.
    func beslissing(_ u: Beslissing.Uitkomst, aan: Set<String>, op: Date = Date()) -> Beslissing {
      let rijen = items.isEmpty ? detail : items.filter { aan.contains($0.id) }.map { "• " + $0.titel }.joined(separator: "\n")
      return Beslissing(op: op, kop: kop(aan: aan.count), waar: waar, wat: wat, detail: rijen, uitkomst: u)
    }
  }
  /// `groep`: de afzender (15 nov): de kaart zet rijen van dezelfde afzender samen ("LinkedIn · 5"), open te klappen.
  struct Item: Identifiable, Equatable { var id: String; var titel: String; var regel: String; var aan = true; var groep = "" }
  @Published private(set) var verzoek: Verzoek?
  /// Welke rijen aan staan (bij een verzoek met items).
  @Published var aan: Set<String> = []
  private var gekozen: Set<String> = []
  /// De toestemming van de laatste Doe het (alleen bij een verzoek met handeling).
  private var toestemming: Toestemming?
  private var wacht: CheckedContinuation<Bool, Never>?
  /// Hoeveel kaarten nu in beeld zijn. Geen kaart: nee.
  var kijkers = 0

  private static var opAchtergrond: Bool {
#if os(iOS)
    UIApplication.shared.applicationState == .background
#else
    false
#endif
  }

  /// Is het gesprek nu besmet (tekst van buiten)? Uitgang.laatste (Chat.verder zet hem).
  static var besmet: () -> Bool = { Uitgang.laatste?.besmet == true }
  /// Hooguit GoedkeuringRegels.maxPerBeurt kaarten per beurt; de chat zet hem terug bij elke beurt.
  private var teller = GoedkeuringRegels.Teller()
  func nieuweBeurt() { teller.nieuweBeurt() }

  /// Buiten de app (Siri, Opdrachten, de Actieknop; App/MeloIngang.swift, 2 dec): geen kaart in beeld, dus beslist deze haak
  /// met de regels van BuitenDeApp: agenda en herinneringen meteen, de rest na je ja in Siri. Ja maakt dezelfde toestemming
  /// als een tik op de kaart (Poort.naTik), voor precies wat de kaart zou tonen.
  @TaskLocal static var buiten: (@MainActor @Sendable (Verzoek) async -> Bool)?

  func vraag(_ v: Verzoek) async -> Bool {
    guard teller.neem() else { return false }
    var v = v
    if Self.besmet() { v.vanBuiten = true }
    let vast = v
    if let buiten = Self.buiten {
      let ja = await buiten(vast)
      let rijen = Set(vast.items.filter(\.aan).map(\.id))
      GoedkeuringLog.gedeeld.voeg(vast.beslissing(ja ? .toegestaan : .geweigerd, aan: rijen))
      gekozen = ja ? rijen : []
      toestemming = ja ? vast.handeling.map { Poort.naTik(vast.items.isEmpty ? $0 : $0.alleen(rijen)) } : nil
      return ja
    }
    // Op de achtergrond (Siri, een opdracht, een melding) blijft de kaart "in beeld" (onDisappear komt dan niet), maar niemand
    // ziet hem: dan meteen nee, zoals de kop van dit bestand zegt, in plaats van twee minuten wachten (bugjacht 15 nov).
    guard kijkers > 0, !Self.opAchtergrond else { return false }
    return await withTaskCancellationHandler {
      await withCheckedContinuation { c in
        wacht?.resume(returning: false)
        if Task.isCancelled { c.resume(returning: false); return }
        wacht = c
        aan = Set(vast.items.filter(\.aan).map(\.id))
        withAnimation(Beweging.groei) { verzoek = vast }
        // De kaart staat er: boven de kaart geen draaiende stap meer (App/Bezig.swift).
        if Bezig.gedeeld.aan, Bezig.gedeeld.vondst == nil { Bezig.gedeeld.kaart(Bezig.kijkMee) }
        Task { @MainActor in
          try? await Task.sleep(for: .seconds(120))
          self.antwoord(false, voor: vast.id, verlopen: true)
        }
      }
    } onCancel: {
      Task { @MainActor in self.antwoord(false, voor: vast.id) }
    }
  }

  func antwoord(_ ja: Bool, voor id: UUID? = nil, verlopen: Bool = false) {
    if let id, verzoek?.id != id { return }
    // Geschiedenis (28 nov): wat je zei, met de kop van de kaart.
    if let v = verzoek { GoedkeuringLog.gedeeld.voeg(v.beslissing(ja ? .toegestaan : verlopen ? .verlopen : .geweigerd, aan: aan)) }
    let c = wacht
    wacht = nil
    gekozen = ja ? aan : []
    // Jouw tik: alleen hier ontstaat een toestemming, voor precies wat op de kaart stond (en aan stond).
    toestemming = nil
    if ja, let v = verzoek, let h = v.handeling {
      toestemming = Poort.naTik(v.items.isEmpty ? h : h.alleen(aan))
    }
    withAnimation(Beweging.groei) { verzoek = nil }
    if Bezig.gedeeld.aan { Bezig.gedeeld.naKaart(ja) }
    c?.resume(returning: ja)
  }

  /// Een verzoek met een lijst: de id's die aan stonden bij Doe het, of nil bij Annuleer (of geen kaart in beeld).
  func vraagLijst(_ v: Verzoek) async -> Set<String>? {
    guard await vraag(v) else { return nil }
    return gekozen
  }

  /// Botst het verzoek met een regel of met wat Melo nooit doet? Dan de zin, en geen kaart (Poort.vooraf).
  static func weigering(_ v: Verzoek) -> String? {
    guard let h = v.handeling, case .nee(let z) = Poort.vooraf(h) else { return nil }
    return z
  }

  /// Vraag met de poort: de toestemming na Doe het, of nil (Annuleer, geen kaart, of de regel botst; zie `weigering`).
  func vraagMetTik(_ v: Verzoek) async -> Toestemming? {
    guard v.handeling != nil, Self.weigering(v) == nil, await vraag(v) else { return nil }
    return toestemming
  }

  /// Een lijst met de poort: de aangevinkte id's en de toestemming, of nil.
  func vraagLijstMetTik(_ v: Verzoek) async -> (Set<String>, Toestemming)? {
    guard v.handeling != nil, Self.weigering(v) == nil, await vraag(v), let t = toestemming else { return nil }
    return (gekozen, t)
  }

#if !TOETS   // toets-borden.sh bouwt zonder de Melo-map
  /// De haak van de Melo-map (App/MeloMap.swift) naar deze kaart. Eén keer bij het starten (App.swift).
  static func zetMeloMap() {
    MeloMap.vraagToestemming = { zin, h in
      await Goedkeuring.gedeeld.vraagMetTik(.init(
        soort: GoedkeuringRegels.soort(meloMap: zin),
        waar: L("Alleen in je Melo-map. Verwijderen gaat naar de Prullenbak.", "Only in your Melo folder. Deleting moves it to the Trash."),
        wat: zin, handeling: h))
    }
  }
#endif
}

/// De kaart onderin (23 nov 2026, bord "Kaart wacht op jouw ja"): de vraag met "Wacht op jou", bij een lijst Alles en een vinkje
/// per rij, en Nee naast een Ja die zegt wat er gebeurt en meetelt. Groeit op met Beweging.groei; een vinkje is snel, met een klik.
/// Ruimte alleen 4/8/16/32/48.
struct GoedkeuringKaart: View {
  @ObservedObject private var g = Goedkeuring.gedeeld
  /// Welke afzendergroepen open staan op de lijstkaart.
  @State private var open: Set<String> = []
  /// Voor welke kaart Doe het al aan mag (een voorstel uit tekst van buiten: na GoedkeuringRegels.wachtVanBuiten).
  @State private var vrijVoor: UUID?
  /// Canvas v133: na 4 afzenders "N andere afzenders"; een tik klapt de rest open.
  @State private var meer = false
  var body: some View {
    VStack(spacing: 0) {
      Color.clear.frame(height: 0)
      if let v = g.verzoek { kaart(v).id(v.id) }
    }
    .onAppear { g.kijkers += 1 }
    .onDisappear { g.kijkers -= 1 }
  }

  @ViewBuilder private func kaart(_ v: Goedkeuring.Verzoek) -> some View {
    let k = GoedkeuringRegels.knoppen(taal: v.taal, soort: v.soort)
    VStack(alignment: .leading, spacing: 16) {
      // Canvas v133: bovenaan klein en grijs de dienst ("Outlook"), dan de vraag, dan of het terug kan. Geen gele pil meer.
      let delen = v.waar.components(separatedBy: " · ")
      let terug = L("terug te zetten", "can be undone", "rückgängig zu machen")
      VStack(alignment: .leading, spacing: 4) {
        if let dienst = delen.first, !dienst.isEmpty { Text(dienst).font(.system(size: meeschalend(13), weight: .medium)).foregroundStyle(MeloKleur.grijs) }
        kop(v).fixedSize(horizontal: false, vertical: true)
        if delen.contains(terug) {
          Text(L("Je kunt ze altijd terugzetten.", "You can always put them back.", "Du kannst sie jederzeit zurücklegen.")).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs)
        } else if delen.count > 1 {
          Text(delen.dropFirst().joined(separator: " · ")).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs).fixedSize(horizontal: false, vertical: true)
        }
        if v.vanBuiten {
          Text(GoedkeuringRegels.vanBuitenRegel).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(MeloKleur.rood)
            .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("goedkeuringVanBuiten")
        }
        if let a = GoedkeuringRegels.aanRegel(v.handeling?.aan ?? []) {
          Text(a).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }
      }
      if !v.wat.isEmpty, v.items.isEmpty { Text(v.wat).font(.system(size: meeschalend(v.items.isEmpty ? 17 : 15))).foregroundStyle(v.items.isEmpty ? MeloKleur.tekst : MeloKleur.grijs).fixedSize(horizontal: false, vertical: true) }
      if !v.detail.isEmpty {
        // Uit tekst van buiten: de hele tekst, niet afgekapt.
        Text(v.detail).font(.system(size: meeschalend(15), design: .monospaced)).foregroundStyle(MeloKleur.grijs).lineLimit(v.vanBuiten ? nil : 8)
      }
      if !v.items.isEmpty { lijst(v, alles: k.alles) }
      knoppen(v, nee: v.neeTekst ?? k.nee)
    }
    .padding(16)
    .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(MeloKleur.kaart).shadow(color: .black.opacity(0.08), radius: 16, y: 8))
    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(MeloKleur.lijn, lineWidth: 1).allowsHitTesting(false))
    .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 8)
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
    Text(v.kop(aan: g.aan.count)).font(.system(size: meeschalend(20), weight: .bold)).foregroundStyle(MeloKleur.tekst)
      .contentTransition(.numericText()).accessibilityAddTraits(.isHeader)
  }
  private func wacht(_ t: String) -> some View {
    Text(t).font(.system(size: meeschalend(13), weight: .semibold)).foregroundStyle(MeloKleur.wachtTekst)
      .lineLimit(1).fixedSize()
      .padding(.horizontal, 8).padding(.vertical, 4)
      .background(MeloKleur.wachtVlak, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
  }

  @ViewBuilder private func knoppen(_ v: Goedkeuring.Verzoek, nee: String) -> some View {
    let kan = (v.items.isEmpty || !g.aan.isEmpty) && (!v.vanBuiten || vrijVoor == v.id)
    let neeKnop = Button { g.antwoord(false, voor: v.id) } label: {
      Text(nee).fontWeight(.semibold).foregroundStyle(MeloKleur.tekst).lineLimit(1).fixedSize()
        .padding(.horizontal, 24).frame(minHeight: 52).background(Capsule().fill(MeloKleur.paar(0xF0F0F2, 0x2C2C2E)))
    }
    .accessibilityIdentifier("goedkeuringAnnuleer")
    let jaKnop = Button { Beweging.klik(); g.antwoord(true, voor: v.id) } label: {
      Text(v.ja(aan: g.aan.count)).fontWeight(.semibold)
        .foregroundStyle(kan ? (v.soort == .verwijder ? Color.white : MeloKleur.paar(0xFFFFFF, 0x000000)) : MeloKleur.grijs)
        .multilineTextAlignment(.center).contentTransition(.numericText())
        .padding(.horizontal, 16).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 52)
        .background(Capsule().fill(kan ? (v.soort == .verwijder ? MeloKleur.rood : MeloKleur.tekst) : MeloKleur.uitKnop))
    }
    .disabled(!kan)
    .accessibilityIdentifier("goedkeuringDoeHet")
    HStack(spacing: 8) { neeKnop; jaKnop }
      .buttonStyle(KaalKnop()).font(.system(size: meeschalend(17)))
  }

  // MARK: de lijst

  @ViewBuilder private func lijst(_ v: Goedkeuring.Verzoek, alles: String) -> some View {
    let groepen = GoedkeuringRegels.groeperen(v.items.map(\.groep)) ? GoedkeuringRegels.groepen(v.items.map(\.groep)) : v.items.indices.map { GoedkeuringRegels.Groep(naam: "", rijen: [$0]) }
    let zichtbaar = groepen.reduce(0) { $0 + ($1.naam.isEmpty || $1.rijen.count == 1 ? 1 : 1 + (open.contains($1.naam) ? $1.rijen.count : 0)) }
    // Canvas v133: 4 afzenders, dan "N andere afzenders" met het aantal mails; een tik klapt de rest open.
    let toon = meer || groepen.count <= 5 ? groepen : Array(groepen.prefix(4))
    let rest = groepen.count - toon.count, restMails = groepen.dropFirst(toon.count).reduce(0) { $0 + $1.rijen.count }
    let rijen = VStack(alignment: .leading, spacing: 0) {
      ForEach(toon, id: \.self) { gr in
        if gr.naam.isEmpty || gr.rijen.count == 1 {
          rij(v.items[gr.rijen[0]])
        } else {
          groepRij(gr.naam, gr.rijen.map { v.items[$0] })
          if open.contains(gr.naam) {
            ForEach(gr.rijen, id: \.self) { i in rij(v.items[i]).padding(.leading, 32) }
          }
        }
      }
      if rest > 0 {
        Button { withAnimation(Beweging.groei) { meer = true } } label: {
          HStack(spacing: 16) {
            Text(L("\(rest) andere afzenders", "\(rest) other senders", "\(rest) weitere Absender")).font(.system(size: meeschalend(17))).foregroundStyle(MeloKleur.tekst)
            Spacer(minLength: 0)
            Text("\(restMails)").font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs)
            Image(systemName: "chevron.right").font(.system(size: meeschalend(13), weight: .semibold)).foregroundStyle(MeloKleur.grijs)
          }
          .padding(.leading, 40).frame(minHeight: 52).contentShape(Rectangle())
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
      // Een vaste hoogte (alles tot 320 punten, daarna scrollen): met alleen maxHeight bleef er één rij van de 17 over.
      if GoedkeuringRegels.past(rijen: zichtbaar) { rijen }
      else { ScrollView { rijen }.frame(height: GoedkeuringRegels.lijstHoogte(rijen: zichtbaar)).scrollBounceBehavior(.basedOnSize) }
    }
    .padding(.horizontal, 12).padding(.vertical, 4)
    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)))
    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(MeloKleur.lijn))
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
      Circle().strokeBorder(stand == false ? MeloKleur.vinkRand : MeloKleur.tekst, lineWidth: 2)
      if stand != false { Image(systemName: stand == nil ? "minus" : "checkmark").font(.system(size: 12, weight: .heavy)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x000000)) }
    }
    .frame(width: 24, height: 24)
  }

  private func allesRij(_ ids: [String], _ naam: String) -> some View {
    let alle = Set(ids), n = alle.intersection(g.aan).count
    return Button { zet(alle, aan: n < alle.count) } label: {
      HStack(spacing: 16) {
        vink(n == alle.count ? true : n == 0 ? false : nil)
        Text(naam).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
        Spacer(minLength: 0)
      }
      .frame(minHeight: 44).padding(.bottom, 8).contentShape(Rectangle())
    }
    .buttonStyle(KaalKnop())
    .accessibilityAddTraits(n == alle.count ? .isSelected : [])
    .accessibilityIdentifier("goedkeuringAlles")
  }

  /// Eén rij om af te vinken.
  @ViewBuilder private func rij(_ i: Goedkeuring.Item) -> some View {
    Button { zet([i.id], aan: !g.aan.contains(i.id)) } label: {
      HStack(spacing: 16) {
        vink(g.aan.contains(i.id))
        VStack(alignment: .leading, spacing: 4) {
          Text(i.titel).font(.system(size: meeschalend(17))).foregroundStyle(MeloKleur.tekst).lineLimit(1)
          if !i.regel.isEmpty { Text(i.regel).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs).lineLimit(1) }
        }
        Spacer(minLength: 0)
      }
      .padding(.vertical, 8).frame(minHeight: 56).contentShape(Rectangle())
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
        HStack(spacing: 16) {
          vink(aantalAan == ids.count ? true : aantalAan == 0 ? false : nil)
          Text(GoedkeuringRegels.groepKop(naam, items.count)).font(.system(size: meeschalend(17))).foregroundStyle(MeloKleur.tekst).lineLimit(1)
          Spacer(minLength: 0)
        }
        .frame(minHeight: 56).contentShape(Rectangle())
      }
      .buttonStyle(KaalKnop())
      .accessibilityAddTraits(aantalAan == ids.count ? .isSelected : [])
      .accessibilityIdentifier("goedkeuringGroep.\(naam)")
      Button {
        withAnimation(Beweging.groei) { if open.contains(naam) { open.remove(naam) } else { open.insert(naam) } }
      } label: {
        Image(systemName: "chevron.down").font(.system(size: meeschalend(14), weight: .semibold)).foregroundStyle(MeloKleur.grijs)
          .rotationEffect(.degrees(open.contains(naam) ? 180 : 0)).frame(width: 44, height: 44).contentShape(Rectangle())
      }
      .buttonStyle(KaalKnop())
      .accessibilityLabel(GoedkeuringRegels.groepKop(naam, items.count))
      .accessibilityIdentifier("goedkeuringGroepOpen.\(naam)")
    }
  }
}

/// Het invoerveld maakt plaats zolang de kaart wacht (bord "Kaart wacht op jouw ja": de kaart staat onderin). Blijft bestaan,
/// zodat een half getypte zin niet verdwijnt.
private struct WijktVoorKaart: ViewModifier {
  /// Tijdens het spraakgesprek blijft de balk met Stop staan.
  let niet: Bool
  @ObservedObject private var g = Goedkeuring.gedeeld
  func body(content: Content) -> some View {
    let weg = g.verzoek != nil && !niet
    content.frame(maxHeight: weg ? 0 : nil).opacity(weg ? 0 : 1).clipped().allowsHitTesting(!weg).accessibilityHidden(weg)
  }
}
extension View {
  func wijktVoorKaart(niet: Bool = false) -> some View { modifier(WijktVoorKaart(niet: niet)) }
}
