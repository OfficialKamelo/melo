// Tips op het moment zelf (9 nov 2026, ontwerprapport punt 2), met TipKit van Apple. Sinds 9 nov avond ("nee dit
// is niet een tipkit") ook in plaats van het welkomscherm: de app opent meteen in de chat en de eerste start is een rij tips
// na elkaar: WelkomTip (in de lege chat), VraagTip (op het invoerveld), PlusTip (op de plusknop) en ZoekenTip (op "Gezocht:",
// de eerste keer dat Melo zoekt; er is geen zoekknop op het startscherm). De volgende tip komt pas als de vorige weg is
// (gesloten of gebruikt): MeloTips.eersteStap, bijgehouden uit statusUpdates. Deze vier negeren de grens van één tip per
// dag. Daarna de tips van later: Actieknop (na 3 vragen), Brief (na een lange plak), elk één keer, hooguit
// één per dag (displayFrequency .daily, App.swift), weg zodra je het onderdeel gebruikt. Nooit terwijl Melo een antwoord
// schrijft (Tips.antwoordBezig). Alles blijft op het toestel: geen CloudKit. Geen TipGroup: die vraagt iOS 18, Melo kan op 17.
// Proef (Debug): -tipsReset of -welkom begint de eerste start opnieuw, -tipsAltijd toont alle tips meteen.
import SwiftUI
import TipKit

enum MeloTips {
  /// Melo schrijft nu een antwoord (Chat.swift, gesprek.bezig): dan geen tip.
  @Parameter static var antwoordBezig: Bool = false
  /// Elke verstuurde vraag (Chat.stuur).
  static let vraagGesteld = Tips.Event(id: "vraagGesteld")
  /// Hoeveel tips van de eerste start weg zijn (0 = WelkomTip staat er nog). Tips van later pas vanaf 3.
  @Parameter static var eersteStap: Int = 0
  /// Na de rondleiding komt er die sessie niets meer vanzelf (9 nov: "na de onboarding tipkit gaat ie meteen door met
  /// alle rest"). Alle andere tips pas vanaf een volgende start: bij elke start na de rondleiding een gebeurtenis.
  static let rondleidingKlaarSleutel = "rondleidingKlaar"
  static let latereSessie = Tips.Event(id: "latereSessie")
  /// Instellingen staat open: dan geen tips van de chat eroverheen (alleen die van Instellingen zelf).
  @Parameter static var bladOpen: Bool = false
  /// Het menu (☰) is open: dan geen tips van de chat (29 nov).
  @Parameter static var menuOpen: Bool = false
  /// Het nieuwe startscherm (12 nov, App/StartWidgets.swift): eerst de widgettip; pas als die weg is de avondtip of de
  /// Actieknop-tip. Avond en Actieknop nooit samen: de Actieknop-tip alleen overdag, de avondtip alleen na 18:00.
  @Parameter static var widgetTipKlaar: Bool = false
  @Parameter static var avondScherm: Bool = false
  /// De eerste start op volgorde: tip n mag pas als eersteStap == n.
  static let eersteRij: [any Tip] = [WelkomTip(), VraagTip(), PlusTip(), ZoekenTip()]

  /// Een vraag verstuurd: de welkomtip en de tip op het veld hebben hun werk gedaan.
  static func naVraag() {
    if Droog.aan { return }   // proef (-droog, 14 nov): tips en tellers blijven zoals ze waren
    WelkomTip().invalidate(reason: .actionPerformed)
    VraagTip().invalidate(reason: .actionPerformed)
    Task { await vraagGesteld.donate() }
  }

  /// Bij de start van de app (App.swift).
  static func start() {
    if Droog.aan { return }
#if DEBUG
    if CommandLine.arguments.contains("-tipsReset") || CommandLine.arguments.contains("-welkom") {
      try? Tips.resetDatastore()
      UserDefaults.standard.removeObject(forKey: rondleidingKlaarSleutel)
      EersteStartOpslag.opnieuw()   // de eerste start van 15 nov ook opnieuw (App/EersteStart.swift)
    }
    if CommandLine.arguments.contains("-tipsAltijd") { Tips.showAllTipsForTesting() }
    // Winkel-screenshots (-schermafdruk, 13 nov): geen rondleiding en geen tips in beeld.
    if CommandLine.arguments.contains("-schermafdruk") {
      UserDefaults.standard.set(true, forKey: rondleidingKlaarSleutel)
      Tips.hideAllTipsForTesting()
    }
    // -tipAlleen actieknop|brief|zoeken: alleen die tip (voor screenshots, anders staan ze over elkaar).
    if let i = CommandLine.arguments.firstIndex(of: "-tipAlleen"), i + 1 < CommandLine.arguments.count {
      let soort: any Tip.Type = switch CommandLine.arguments[i + 1] {
        case "brief": BriefTip.self
        case "zoeken": ZoekenTip.self
        case "welkom": WelkomTip.self
        case "vraag": VraagTip.self
        case "plus": PlusTip.self
        default: ActieknopTip.self
      }
      Tips.showTipsForTesting([soort])
    }
#endif
    try? Tips.configure([.displayFrequency(.daily), .datastoreLocation(.applicationDefault)])
    // Parameters van TipKit blijven bewaard: werd de app gesloten met Instellingen open of tijdens een antwoord, dan bleven
    // alle tips van de chat daarna weg (12 nov). Bij elke start schoon.
    bladOpen = false
    antwoordBezig = false
    volgFuncties()   // App/FunctieTips.swift
#if DEBUG
    // Screenshots van Instellingen: de rondleiding als gedaan (-rondleidingKlaar).
    if CommandLine.arguments.contains("-rondleidingKlaar") { for t in eersteRij.prefix(3) { t.invalidate(reason: .actionPerformed) } }
#endif
    // Een start na de rondleiding (of na de oude eerste start: WelkomTip al weg): nu mogen de andere tips.
    if UserDefaults.standard.bool(forKey: rondleidingKlaarSleutel) || WelkomTip().status == .invalidated(.actionPerformed)
        || WelkomTip().status == .invalidated(.tipClosed) {
      UserDefaults.standard.set(true, forKey: rondleidingKlaarSleutel)
      Task { await latereSessie.donate() }
    }
    // De widgettip weg (ook bij een eerdere start): dan mogen de avondtip en de Actieknop-tip.
    Task { @MainActor in
      for await stand in StartWidgetTip().statusUpdates {
        if case .invalidated = stand { widgetTipKlaar = true }
      }
    }
    // De rij: is tip n weg (ook bij een eerdere start), dan mag tip n + 1.
    for (n, tip) in eersteRij.enumerated() {
      Task { @MainActor in
        for await stand in tip.statusUpdates where stand == .invalidated(.actionPerformed) || stand == .invalidated(.tipClosed)
          || stand == .invalidated(.displayCountExceeded) {
          if eersteStap <= n { eersteStap = n + 1 }
          // De eerste start is gedaan (rondleiding of de oude rij): vanaf de volgende start mogen de andere tips.
          if n == 0 { UserDefaults.standard.set(true, forKey: rondleidingKlaarSleutel) }
        }
      }
    }
  }
}

/// Eerste start, bovenaan de lege chat: wie Melo is. "Probeer" zet een vraag in het veld, Melo verstuurt hem niet zelf.
struct WelkomTip: Tip {
  static let probeer = "probeer"
  var title: Text { Text(verbatim: L("Hoi, ik ben Melo", "Hi, I’m Melo", "Hallo, ich bin Melo")) }
  var message: Text? {
    let toestel = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
    return Text(verbatim: L("Jouw eigen AI. Alles blijft op je \(toestel).", "Your own AI. Everything stays on your \(toestel).",
                            "Deine eigene KI. Alles bleibt auf deinem \(toestel)."))
  }
  var image: Image? { Image(systemName: "lock.fill") }
  var actions: [Action] { [Action(id: Self.probeer, title: L("Probeer: plan mijn week", "Try: plan my week", "Probier: plane meine Woche"))] }
  var rules: [Rule] {
    #Rule(MeloTips.$antwoordBezig) { $0 == false }
    #Rule(MeloTips.$eersteStap) { $0 == 0 }
  }
  var options: [TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

/// Eerste start, op het invoerveld.
struct VraagTip: Tip {
  var title: Text { Text(verbatim: L("Vraag wat je wilt", "Ask anything", "Frag, was du willst")) }
  var message: Text? {
    Text(verbatim: L("Melo vraagt eerst voordat er iets verandert.", "Melo asks before anything changes.", "Melo fragt, bevor sich etwas ändert."))
  }
  var image: Image? { Image(systemName: "text.bubble") }
  var rules: [Rule] {
    // Sinds de rondleiding (App/Rondleiding.swift) legt die dit uit; alleen nog voor wie hem niet kreeg, in een latere sessie.
    #Rule(MeloTips.latereSessie) { $0.donations.count >= 1 }
    #Rule(MeloTips.$antwoordBezig) { $0 == false }
    #Rule(MeloTips.$eersteStap) { $0 == 1 }
  }
  var options: [TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

/// Eerste start, op de plusknop. Weg zodra je iets toevoegt (Bijlage.swift).
struct PlusTip: Tip {
  var title: Text { Text(verbatim: L("Een brief?", "A letter?", "Ein Brief?")) }
  var message: Text? {
    Text(verbatim: L("Geef Melo een foto of pdf van een brief.", "Give Melo a photo or PDF of a letter.", "Gib Melo ein Foto oder PDF eines Briefs."))
  }
  var image: Image? { Image(systemName: "doc.viewfinder") }
  var rules: [Rule] {
    // Sinds de rondleiding (App/Rondleiding.swift) legt die dit uit; alleen nog voor wie hem niet kreeg, in een latere sessie.
    #Rule(MeloTips.latereSessie) { $0.donations.count >= 1 }
    #Rule(MeloTips.$antwoordBezig) { $0 == false }
    #Rule(MeloTips.$eersteStap) { $0 == 2 }
  }
  var options: [TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

/// Op het startscherm na drie vragen (alleen iPhone): Melo op de Actieknop of met twee tikken op de achterkant.
struct ActieknopTip: Tip {
  var title: Text {
    Text(verbatim: AchterkantUitleg.actieknop ? L("Actieknop", "Action button", "Aktionstaste")
                                              : L("Twee tikken", "Double tap", "Zweimal tippen"))
  }
  var message: Text? {
    Text(verbatim: L("Vraag Melo zonder de app.", "Ask Melo without the app.", "Frag Melo ohne die App."))
  }
  var image: Image? { Image(systemName: AchterkantUitleg.actieknop ? "button.vertical.right.press" : "hand.tap") }
  var actions: [Action] { [Action(id: "laatZien", title: L("Laat zien", "Show me", "Zeig es mir"))] }
  var rules: [Rule] {
    #Rule(MeloTips.latereSessie) { $0.donations.count >= 1 }
    #Rule(MeloTips.$antwoordBezig) { $0 == false }
    #Rule(MeloTips.$eersteStap) { $0 >= 3 }
    #Rule(MeloTips.vraagGesteld) { $0.donations.count >= 3 }
    // Niet tegelijk met de tips van het startscherm (12 nov): eerst de widgettip, en 's avonds staat de avondtip er.
    #Rule(MeloTips.$widgetTipKlaar) { $0 }
    #Rule(MeloTips.$avondScherm) { $0 == false }
  }
  var options: [TipOption] { [MaxDisplayCount(1)] }
}

/// Startscherm (12 nov, voor testers): wat de widgets zijn. Weg na een tik op een widget of ×. Alleen als er een widget staat.
struct StartWidgetTip: Tip {
  var title: Text { Text(verbatim: L("Je dag in één blik", "Your day at a glance", "Dein Tag auf einen Blick")) }
  var message: Text? {
    Text(verbatim: L("Uit je eigen apps. Tik er een en Melo vertelt meer.", "From your own apps. Tap one and Melo tells you more.",
                     "Aus deinen eigenen Apps. Tipp auf eins, und Melo erzählt mehr."))
  }
  var image: Image? { Image(systemName: "square.grid.2x2") }
  var rules: [Rule] {
    #Rule(MeloTips.latereSessie) { $0.donations.count >= 1 }
    #Rule(MeloTips.$antwoordBezig) { $0 == false }
    #Rule(MeloTips.$bladOpen) { $0 == false }
    #Rule(MeloTips.$eersteStap) { $0 >= 3 }
  }
  var options: [TipOption] { [MaxDisplayCount(1)] }
}

/// Startscherm na 18:00 (12 nov, voor testers): 's avonds kijkt Melo naar morgen. Na de widgettip; weg na ×.
struct AvondTip: Tip {
  var title: Text { Text(verbatim: L("Alvast morgen", "Tomorrow, already", "Schon morgen")) }
  var message: Text? {
    Text(verbatim: L("Na 18:00 zie je hier je afspraken en het weer van morgen.", "After 6 pm you see tomorrow’s appointments and weather here.",
                     "Ab 18 Uhr siehst du hier deine Termine und das Wetter von morgen."))
  }
  var image: Image? { Image(systemName: "moon") }
  var rules: [Rule] {
    #Rule(MeloTips.latereSessie) { $0.donations.count >= 1 }
    #Rule(MeloTips.$antwoordBezig) { $0 == false }
    #Rule(MeloTips.$bladOpen) { $0 == false }
    #Rule(MeloTips.$widgetTipKlaar) { $0 }
    #Rule(MeloTips.$avondScherm) { $0 }
  }
  var options: [TipOption] { [MaxDisplayCount(1)] }
}

/// Op de plusknop als je een lang bericht plakt (meer dan ~600 tekens): een foto of pdf van een brief kan ook.
struct BriefTip: Tip {
  @Parameter static var langGeplakt: Bool = false
  // Niet dezelfde kop als PlusTip (tipreview 12 nov: twee keer "Een brief?").
  var title: Text { Text(verbatim: L("Lange tekst?", "Long text?", "Langer Text?")) }
  var message: Text? {
    Text(verbatim: L("Een foto of pdf van de brief kan ook.", "A photo or PDF of the letter works too.", "Ein Foto oder PDF des Briefs geht auch."))
  }
  var image: Image? { Image(systemName: "doc.viewfinder") }
  var rules: [Rule] {
    #Rule(MeloTips.latereSessie) { $0.donations.count >= 1 }
    #Rule(MeloTips.$antwoordBezig) { $0 == false }
    #Rule(MeloTips.$eersteStap) { $0 >= 3 }
    #Rule(Self.$langGeplakt) { $0 }
  }
  var options: [TipOption] { [MaxDisplayCount(1)] }
}

/// Bij "Gezocht:" onder het eerste antwoord waarvoor Melo zocht: de laatste tip van de eerste start.
struct ZoekenTip: Tip {
  var title: Text { Text(verbatim: L("Zoeken", "Search", "Suche")) }
  var message: Text? {
    Text(verbatim: L("Alleen de zoekterm gaat weg.", "Only the search term leaves.", "Nur der Suchbegriff geht raus."))
  }
  var image: Image? { Image(systemName: "globe") }
  var rules: [Rule] {
    #Rule(MeloTips.latereSessie) { $0.donations.count >= 1 }
    #Rule(MeloTips.$antwoordBezig) { $0 == false }
    #Rule(MeloTips.$eersteStap) { $0 == 3 }
  }
  var options: [TipOption] { [MaxDisplayCount(1), Tips.IgnoresDisplayFrequency(true)] }
}

/// Na "Laat zien" in de Actieknop-tip: de animatie en de stappen uit de oude eerste start, en Open Instellingen.
struct ActieknopBlad: View {
  @Environment(\.dismiss) private var weg
  var body: some View {
    ScrollView {
      VStack(spacing: 20) {
        ActieknopDemo().frame(height: 196).padding(.top, 20)
        Text(verbatim: AchterkantUitleg.actieknop ? L("Actieknop", "Action button", "Aktionstaste")
                                                  : L("Twee tikken", "Double tap", "Zweimal tippen"))
          .font(.system(size: meeschalend(26), weight: .semibold)).tracking(-0.4)
        Text(verbatim: L("Eén keer instellen. Daarna zet je een wekker, plan je iets of vraag je iets, zonder de app te openen.",
                         "Set it up once. Then set an alarm, plan something or ask anything, without opening the app.",
                         "Einmal einrichten. Dann stellst du einen Wecker, planst etwas oder fragst etwas, ohne die App zu öffnen."))
          .font(.system(size: meeschalend(16))).foregroundStyle(.secondary)
        SnelVragenStappen(kort: true)
          .padding(18).frame(maxWidth: .infinity, alignment: .leading)
          .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        // "Open Instellingen" opende de pagina van Melo in Instellingen, niet de Actieknop: daar heeft iOS geen link naar
        // (12 nov). De stappen hierboven zeggen waar het zit; deze knop sluit het blad.
        Button {
          ActieknopTip().invalidate(reason: .actionPerformed)
          weg()
        } label: {
          Text(verbatim: L("Begrepen", "Got it", "Verstanden")).font(.system(size: meeschalend(17), weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(Color(.systemBackground)).background(Capsule().fill(Color.primary)).contentShape(Capsule())
        }
        .buttonStyle(.plain)
      }
      .multilineTextAlignment(.center)
      .padding(.horizontal, 28).padding(.bottom, 20)
    }
    .presentationDragIndicator(.visible)
  }
}

extension View {
  /// In de chat: geen tip terwijl Melo schrijft, de brieftip na een lange plak, en het blad van de Actieknop-tip.
  func tipsInChat(bezig: Bool, veld: VeldTekst, actieknopBlad: Binding<Bool>) -> some View {
    modifier(TipsInChat(bezig: bezig, veld: veld, actieknopBlad: actieknopBlad))
  }
}

private struct TipsInChat: ViewModifier {
  let bezig: Bool
  let veld: VeldTekst
  @Binding var actieknopBlad: Bool
  /// Lengte van het veld vóór de laatste wijziging.
  @State private var voor = 0
  func body(content: Content) -> some View {
    content
      .onChange(of: bezig, initial: true) { _, b in MeloTips.antwoordBezig = b }
      // Een lang bericht geplakt (in één keer meer dan ~600 tekens erbij): de tip op de plusknop over een foto of pdf.
      .onReceive(veld.$tekst) { t in
        if t.count - voor > 600 { BriefTip.langGeplakt = true }
        voor = t.count
      }
      .sheet(isPresented: $actieknopBlad) { ActieknopBlad() }
  }
}

// MARK: één tip tegelijk (12 nov: "fix de tipkit", "ik zie teveel bugs")
//
// Wat er misging: elke plek (startscherm, veld, menu, onder een antwoord, elke kaart) had een eigen popoverTip, en de
// functietips negeerden de grens van één per dag. Zo wilden drie, vier popovers tegelijk op hetzelfde scherm; iOS kan er
// maar één tonen, dus ze flitsten, sprongen naar een andere knop of kwamen terug (MaxDisplayCount 3). Nu vraagt elke tip
// eerst een beurt aan TipBeurt: hooguit één op het scherm, daarna even rust, een paar per keer dat je de app opent, nooit
// terwijl je typt of tijdens het welkomscherm. Een tip die er staat gaat na een tijdje vanzelf weg en komt niet terug.

@MainActor final class TipBeurt: ObservableObject {
  static let gedeeld = TipBeurt()
  /// Na een tip zo lang niets (seconden), zodat de volgende niet meteen in je gezicht springt.
  static let rust: TimeInterval = 25
  /// Zo veel tips per keer dat de app open is (de eerste start telt mee).
  static let perSessie = 3
  /// Een tip staat hooguit zo lang (seconden); daarna telt hij als gezien en komt hij niet terug.
  static let hooguit: TimeInterval = 15

  /// Het anker dat nu een tip toont.
  private(set) var houder: UUID?
  private var laatsteWeg: Date?
  private var getoond = 0
  private var toetsenbord = false
  /// Verandert als er een beurt vrij komt: de wachtende ankers vragen het opnieuw.
  @Published private(set) var versie = 0

  private init() {
    let nc = NotificationCenter.default
    nc.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { _ in
      MainActor.assumeIsolated { TipBeurt.gedeeld.toetsenbord = true }
    }
    nc.addObserver(forName: UIResponder.keyboardDidHideNotification, object: nil, queue: .main) { _ in
      MainActor.assumeIsolated { TipBeurt.gedeeld.toetsenbord = false; TipBeurt.gedeeld.versie += 1 }
    }
  }

  /// Mag dit anker nu zijn tip tonen?
  func vraag(_ id: UUID) -> Bool {
    if houder == id { return true }
    guard houder == nil, !toetsenbord, !RondleidingStand.gedeeld.bezig, getoond < Self.perSessie else { return false }
    if let w = laatsteWeg {
      let over = Self.rust - Date().timeIntervalSince(w)
      if over > 0 {
        // Na de rust nog eens vragen.
        Task { try? await Task.sleep(for: .seconds(over + 0.2)); self.versie += 1 }
        return false
      }
    }
    houder = id
    getoond += 1
    return true
  }

  /// De tip van dit anker is weg (gesloten, gebruikt, of het anker verdween).
  func geefTerug(_ id: UUID) {
    guard houder == id else { return }
    houder = nil
    laatsteWeg = Date()
    versie += 1
  }
}

extension View {
  /// Een popover-tip die op zijn beurt wacht (TipBeurt): nooit twee tegelijk. Gebruik dit in plaats van popoverTip.
  func meloTip<T: Tip>(_ tip: T?, pijl: Edge = .top, toont: ((Bool) -> Void)? = nil) -> some View {
    modifier(EenTip(tip: tip, pijl: pijl, toont: toont))
  }
}

private struct EenTip<T: Tip>: ViewModifier {
  let tip: T?
  let pijl: Edge
  let toont: ((Bool) -> Void)?
  @State private var anker = UUID()
  @State private var mag = false
  @State private var beurt = false
  @ObservedObject private var beurten = TipBeurt.gedeeld

  func body(content: Content) -> some View {
    content
      .popoverTip(beurt ? tip : nil, arrowEdge: pijl)
      .task(id: tip?.id) {
        guard let tip else { mag = false; herzie(); return }
        for await m in tip.shouldDisplayUpdates { mag = m; herzie() }
      }
      .onChange(of: beurten.versie) { _, _ in herzie() }
      .task(id: beurt) {
        // Te lang blijven staan (of weggetikt naast de popover): telt als gezien, en de beurt is weer vrij.
        guard beurt, let tip else { return }
        try? await Task.sleep(for: .seconds(TipBeurt.hooguit))
        guard !Task.isCancelled, beurt else { return }
        tip.invalidate(reason: .tipClosed)
      }
      .onDisappear {
        if beurt { beurt = false; toont?(false) }
        TipBeurt.gedeeld.geefTerug(anker)
      }
  }

  private func herzie() {
    let nu = mag && tip != nil && TipBeurt.gedeeld.vraag(anker)
    guard nu != beurt else { return }
    beurt = nu
    toont?(nu)
    if !nu { TipBeurt.gedeeld.geefTerug(anker) }
  }
}

/// Een tip in de pagina (TipView) die ook op zijn beurt wacht: de Actieknop-tip op het startscherm.
struct BeurtTipView<T: Tip>: View {
  let tip: T
  /// Ruimte boven de tip, alleen als hij er staat (anders neemt de lege plek niets in).
  var boven: CGFloat = 0
  /// Eén smalle regel (tips onder een kaart): testerfeedback 17 nov, de grote tip vulde de onderkant van het scherm.
  var klein = false
  var actie: ((Tips.Action) -> Void)? = nil
  @State private var anker = UUID()
  @State private var mag = false
  @State private var beurt = false
  @ObservedObject private var beurten = TipBeurt.gedeeld

  var body: some View {
    // ZStack, geen Group: een lege Group draagt geen .task, dan vroeg de tip nooit een beurt.
    ZStack {
      if beurt {
        Group {
          if klein { TipView(tip, arrowEdge: nil) { a in actie?(a) }.tipViewStyle(KleineTipStijl()) }
          else { TipView(tip, arrowEdge: nil) { a in actie?(a) } }
        }
          .glasTip(hoek: klein ? 16 : 22)   // App/Rondleiding.swift
          .padding(.top, boven)
          .transition(.opacity)
      }
    }
    .animation(Beweging.groei, value: beurt)
    .task {
      for await m in tip.shouldDisplayUpdates { mag = m; herzie() }
    }
    .onChange(of: beurten.versie) { _, _ in herzie() }
    .task(id: beurt) {
      guard beurt else { return }
      try? await Task.sleep(for: .seconds(TipBeurt.hooguit * 2))
      guard !Task.isCancelled, beurt else { return }
      tip.invalidate(reason: .tipClosed)
    }
    .onDisappear { beurt = false; TipBeurt.gedeeld.geefTerug(anker) }
  }

  private func herzie() {
    let nu = mag && TipBeurt.gedeeld.vraag(anker)
    guard nu != beurt else { return }
    beurt = nu
    if !nu { TipBeurt.gedeeld.geefTerug(anker) }
  }
}
