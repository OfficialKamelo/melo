// Eerste start (17 okt 2026): Melo stelt zich voor, zegt dat alles op de iPhone blijft, is eerlijk als de AI van Apple
// ontbreekt (sinds de koers van 17 okt: geen chat, alleen het toetsenbord dat waarschuwt; Melo's eigen AI voor die iPhones is
// eruit, bewaard in geparkeerd/lokale-ai-17okt) en laat het toetsenbord aanzetten. Eén gezicht bovenaan dat per stap van uitdrukking wisselt (geen gloed erachter,
// 17 okt); per stap een kop en hooguit één grijze regel.
// Opnieuw zien: start met `-welkom` (simctl launch … -welkom), of verwijder de app. `-stap n` begint bij stap n;
// `-geenAI toestel|uit|laden` doet alsof de AI van Apple om die reden ontbreekt; `-toetsenbordAan` doet alsof Melo al aan staat.
import SwiftUI
import FoundationModels

/// Of de AI van Apple klaar is, en zo niet: waarom. Ook gebruikt door het proefscherm.
enum AIStand: Equatable {
  case klaar, toestel, uit, laden

  /// Waar Melo kan chatten (1 nov): alleen met Apple Intelligence, of met 8 GB voor Gemma 4 E4B. Op een ouder toestel
  /// zeggen we dat eerlijk, met de reden ("kwaliteit waarborgen"). Het toetsenbord dat waarschuwt werkt overal.
  static var nodigToestel: String {
    UIDevice.current.userInterfaceIdiom == .pad
      ? L("Chatten met Melo kan op een iPad met M1 of nieuwer. Zo blijven de antwoorden goed. Het toetsenbord let wel op wat je deelt.",
          "Chatting with Melo works on an iPad with M1 or newer. That keeps the answers good. The keyboard still watches what you share.",
          "Chatten mit Melo geht auf einem iPad mit M1 oder neuer. So bleiben die Antworten gut. Die Tastatur achtet trotzdem darauf, was du teilst.")
      : L("Chatten met Melo kan op een iPhone 15 Pro of nieuwer. Zo blijven de antwoorden goed. Het toetsenbord let wel op wat je deelt.",
          "Chatting with Melo works on an iPhone 15 Pro or newer. That keeps the answers good. The keyboard still watches what you share.",
          "Chatten mit Melo geht auf einem iPhone 15 Pro oder neuer. So bleiben die Antworten gut. Die Tastatur achtet trotzdem darauf, was du teilst.")
  }

  /// Het scherm zonder chat (Chat.protect, 17 nov): titel en één eerlijke reden. Nooit "klein model" (marketing 17 nov).
  static var geenChatTitel: String {
    UIDevice.current.userInterfaceIdiom == .pad
      ? L("Chatten kan niet op deze iPad", "Chat isn’t available on this iPad", "Chatten geht auf diesem iPad nicht")
      : L("Chatten kan niet op deze iPhone", "Chat isn’t available on this iPhone", "Chatten geht auf diesem iPhone nicht")
  }
  static var geenChatReden: String {
    UIDevice.current.userInterfaceIdiom == .pad
      ? L("Melo denkt op je iPad zelf. Daarvoor is een iPad met M1 of nieuwer nodig.",
          "Melo thinks on your iPad itself. That needs an iPad with M1 or newer.",
          "Melo denkt direkt auf deinem iPad. Dafür braucht es ein iPad mit M1 oder neuer.")
      : L("Melo denkt op je iPhone zelf. Daarvoor is een iPhone 15 Pro of nieuwer nodig.",
          "Melo thinks on your iPhone itself. That needs an iPhone 15 Pro or newer.",
          "Melo denkt direkt auf deinem iPhone. Dafür braucht es ein iPhone 15 Pro oder neuer.")
  }

  static var nu: AIStand {
#if DEBUG
    let a = CommandLine.arguments
    if let i = a.firstIndex(of: "-geenAI"), i + 1 < a.count {
      switch a[i + 1] { case "uit": return .uit; case "laden": return .laden; default: return .toestel }
    }
#endif
    switch SystemLanguageModel.default.availability {
    case .available: return .klaar
    case .unavailable(.deviceNotEligible): return .toestel
    case .unavailable(.appleIntelligenceNotEnabled): return .uit
    case .unavailable(.modelNotReady): return .laden
    case .unavailable: return .toestel
    }
  }

}

/// Staat het Melo-toetsenbord aan in Instellingen? iOS geeft dit niet officieel door; de lijst AppleKeyboards klopt in de
/// praktijk (iPhone 12, 17 okt: bevat "eu.kamelo.proef.melo.toetsenbord"). Vroeger ook UITextInputMode via
/// value(forKey: "identifier"): dat is geen openbare API (App Review 2.5.1), en sinds de app zelf geen andere toetsenborden
/// toelaat (App.swift) staat Melo daar toch niet meer in.
func meloToetsenbordAan() -> Bool {
#if DEBUG
  if CommandLine.arguments.contains("-toetsenbordAan") { return true }
#endif
  let id = (Bundle.main.bundleIdentifier ?? "eu.kamelo.melo") + ".toetsenbord"
  return (UserDefaults.standard.object(forKey: "AppleKeyboards") as? [String])?.contains(id) ?? false
}

struct Welkom: View {
  /// Klaar met de eerste start; `probeer` = meteen het veld openen om Melo te proberen.
  var klaar: (_ probeer: Bool) -> Void

  enum Stap: Int { case hallo, privé, toegang, ai, toetsenbord, snel }

  @State private var ai = AIStand.nu
  @State private var stap = Stap.hallo
  @State private var toetsenbordAan = meloToetsenbordAan()
  @Environment(\.openURL) private var open
  @Environment(\.scenePhase) private var fase
  @Environment(\.accessibilityReduceMotion) private var minderBeweging

  /// Eén scherm (9 nov, ontwerprapport punt 1): hallo, en alleen als de AI nog niet klaar is de stap AI. Privé, toegang en
  /// Actieknop zijn eruit: toegang vraagt Melo pas als een klus erom vraagt (Voorvraag, Toegang.swift), de Actieknop komt
  /// als tip (App/Tips.swift). De schermen blijven in de code: de tip hergebruikt ActieknopDemo en SnelVragenStappen.
  private var stappen: [Stap] { [.hallo] + (ai == .klaar ? [] : [.ai]) }
  /// iPhone of iPad, in de zinnen van de eerste start (29 okt: Melo is ook een iPad-app).
  private var toestel: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }
  /// Op de stap Actieknop naar Instellingen gegaan: terug in Melo de volgende stap.
  @State private var naarInstellingen = false
  private var plek: Int { stappen.firstIndex(of: stap) ?? 0 }

  var body: some View {
    VStack(spacing: 0) {
      voortgang.padding(.top, 10).opacity(stappen.count > 1 ? 1 : 0)
      Spacer(minLength: 24)
      // Het nieuwe logo (30 okt, het gezicht: "lelijk dit. maak er het nieuwe logo van"): zoals het app-icoon.
      // Bij de stap Actieknop: de animatie van wat hij doet (ActieknopDemo.swift) in plaats van het logo.
      Group {
        if stap == .snel { ActieknopDemo().transition(.opacity) } else { MeloLogo(grootte: 132).transition(.opacity) }
      }
        .frame(height: 196)

      inhoud
        .id(stap)
        .transition(minderBeweging ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                            removal: .move(edge: .leading).combined(with: .opacity)))
        .frame(maxWidth: .infinity, minHeight: 200, alignment: .top)
        .padding(.top, 12)

      Spacer(minLength: 16)
      knoppen
    }
    .padding(.horizontal, 28).padding(.bottom, 12)
    .frame(maxWidth: 460)
    .frame(maxWidth: .infinity)
    .background(Color(.systemBackground))
    .clipped()
    .sensoryFeedback(.success, trigger: toetsenbordAan) { _, aan in aan }
    .onAppear {
      Proef.start()
#if DEBUG
      if Proef.args.contains("-chat") { klaar(false); return }   // proef: eerste start overslaan
      if let w = Proef.waarde("-stap"), let n = Int(w), stappen.indices.contains(n) { stap = stappen[n] }
#endif
    }
    // Terug uit Instellingen: opnieuw kijken of Melo aan staat en of de AI er nu wel is.
    .onChange(of: fase) { _, f in
      guard f == .active else { return }
      kijk()
      if stap == .snel && naarInstellingen { naarInstellingen = false; verder() }
    }
    .task(id: stap) {
      guard stap == .toetsenbord || stap == .ai else { return }
      while !Task.isCancelled { try? await Task.sleep(for: .seconds(1)); kijk() }
    }
  }

  private func kijk() {
    let aan = meloToetsenbordAan()
    if aan != toetsenbordAan { withAnimation(Beweging.groei) { toetsenbordAan = aan } }
    let nieuw = AIStand.nu
    if nieuw != ai, stap == .ai || nieuw != .klaar { withAnimation(Beweging.groei) { ai = nieuw } }
  }

  // MARK: per stap

  @ViewBuilder private var inhoud: some View {
    switch stap {
    case .hallo:
      // Koers 22 okt: "Your Artificial Intelligence" (brand/1-merk.md); 9 nov: privé zit nu in deze ene regel.
#if MELO_ZOEKEN
      tekst(L("Hoi, ik ben Melo", "Hi, I’m Melo", "Hallo, ich bin Melo"),
            L("Jouw eigen AI. Alles blijft op je \(toestel). Zoek ik iets op, dan gaat alleen een korte zoekterm weg.",
              "Your own AI. Everything stays on your \(toestel). When I look something up, only a short search query leaves.",
              "Deine eigene KI. Alles bleibt auf deinem \(toestel). Suche ich etwas, geht nur ein kurzer Suchbegriff raus."))
#else
      tekst(L("Hoi, ik ben Melo", "Hi, I’m Melo", "Hallo, ich bin Melo"),
            L("Jouw eigen AI. Alles blijft op je \(toestel).", "Your own AI. Everything stays on your \(toestel).", "Deine eigene KI. Alles bleibt auf deinem \(toestel)."))
#endif
    case .privé:
#if MELO_ZOEKEN
      // 31 okt: Melo zoekt zelf, zonder tik; alleen een korte zoekterm gaat weg (Zoeken.swift).
      tekst(L("Alles blijft op je \(toestel)", "Everything stays on your \(toestel)", "Alles bleibt auf deinem \(toestel)"),
            L("Wij kunnen niet lezen wat je vraagt. Zoekt Melo iets op, dan gaat alleen een korte zoekterm naar de zoekmachine.", "We can’t read what you ask. When Melo looks something up, only a short search query goes to the search engine.", "Wir können nicht lesen, was du fragst. Sucht Melo etwas, geht nur ein kurzer Suchbegriff an die Suchmaschine."))
#else
      tekst(L("Alles blijft op je \(toestel)", "Everything stays on your \(toestel)", "Alles bleibt auf deinem \(toestel)"),
            L("Melo praat met geen enkele server.", "Melo talks to no server at all.", "Melo spricht mit keinem Server."))
#endif
    case .toegang:
      tekst(L("Laat Melo alles regelen", "Let Melo handle things", "Lass Melo alles erledigen"),
            L("Agenda, herinneringen, contacten, meldingen en je locatie. Het blijft op je \(toestel), en Melo vraagt eerst voordat er iets verandert.",
              "Calendar, reminders, contacts, notifications and your location. It stays on your \(toestel), and Melo asks before anything changes.",
              "Kalender, Erinnerungen, Kontakte, Mitteilungen und dein Standort. Es bleibt auf deinem \(toestel), und Melo fragt, bevor sich etwas ändert."))
    case .snel:
      VStack(spacing: 24) {
        tekst(AchterkantUitleg.actieknop ? L("Melo op je Actieknop", "Melo on your Action button", "Melo auf deiner Aktionstaste")
                                         : L("Melo met twee tikken", "Melo with a double tap", "Melo mit zweimal Tippen"),
              L("Eén keer instellen. Daarna zet je een wekker, plan je iets of vraag je iets, zonder de app te openen.",
                "Set it up once. Then set an alarm, plan something or ask anything, without opening the app.",
                "Einmal einrichten. Dann stellst du einen Wecker, planst etwas oder fragst etwas, ohne die App zu öffnen."))
        SnelVragenStappen(kort: true)
          .padding(18).frame(maxWidth: .infinity, alignment: .leading)
          .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
      }
    case .ai:
      switch ai {
      case .toestel where KleinModel.past:
        // 28 okt: zonder Apple Intelligence een eigen model op het toestel zelf (KleinModel.swift), na één tik in de chat.
        // Sinds 1 nov alleen nog Gemma 4 E4B, op toestellen met 8 GB of meer.
        tekst(L("Melo krijgt een eigen AI", "Melo gets its own AI", "Melo bekommt eine eigene KI"),
              L("Zonder Apple Intelligence haal je in de chat met één tik \(KleinModel.naam) van Google op (\(KleinModel.grootte)).",
                "Without Apple Intelligence, one tap in the chat gets \(KleinModel.naam) by Google (\(KleinModel.grootte)).",
                "Ohne Apple Intelligence holst du im Chat mit einem Tippen \(KleinModel.naam) von Google (\(KleinModel.grootte))."))
      case .toestel:
        // 1 nov ("alle telefoons onder iphone pro geen melo", "kwaliteit waarborgen"): geen chat, alleen het toetsenbord.
        // 15 nov (hele markt): eerst wat hier wél werkt. Zonder model is dat alleen het toetsenbord (Chat.alleenProtect);
        // Mijn papieren en de chat staan dan uit, dus die noemen we niet.
        tekst(L("Het toetsenbord let op", "The keyboard keeps watch", "Die Tastatur passt auf"),
              L("Melo waarschuwt voor wat je deelt. Chatten kan vanaf een \(UIDevice.current.userInterfaceIdiom == .pad ? "iPad met M1" : "iPhone 15 Pro").",
                "Melo warns about what you share. Chatting needs an \(UIDevice.current.userInterfaceIdiom == .pad ? "iPad with M1" : "iPhone 15 Pro") or newer.",
                "Melo warnt, was du teilst. Chatten geht ab \(UIDevice.current.userInterfaceIdiom == .pad ? "iPad mit M1" : "iPhone 15 Pro")."))
      case .uit:
        // 15 nov: met een knop naar Instellingen, en zonder Apple Intelligence de andere weg (Gemma, als het toestel hem draagt).
        tekst(L("Zet Apple Intelligence aan", "Turn on Apple Intelligence", "Schalte Apple Intelligence ein"),
              L("Instellingen › Apple Intelligence en Siri.", "Settings › Apple Intelligence & Siri.", "Einstellungen › Apple Intelligence & Siri.")
              + (KleinModel.past ? " " + L("Of haal in de chat \(KleinModel.naam) op.", "Or get \(KleinModel.naam) in the chat.", "Oder hol \(KleinModel.naam) im Chat.") : ""))
      case .laden: tekst(L("Bijna klaar", "Almost ready", "Fast fertig"),
                         L("Je iPhone haalt de AI van Apple binnen.", "Your iPhone is downloading Apple’s AI.", "Dein iPhone lädt die KI von Apple herunter."))
      case .klaar: tekst(L("Apple Intelligence staat aan", "Apple Intelligence is on", "Apple Intelligence ist an"),
                         L("Melo kan nu meedenken.", "Melo can think along now.", "Melo kann jetzt mitdenken."))
      }
    case .toetsenbord:
      VStack(spacing: 26) {
        // De regel staat er ook als Melo nog uit staat (onzichtbaar), zodat de kaart niet verspringt.
        tekst(toetsenbordAan ? L("Melo staat aan", "Melo is on", "Melo ist an") : L("Zet Melo aan", "Turn on Melo", "Schalte Melo ein"),
              wisselRegel, regelZichtbaar: toetsenbordAan)
        InstellingenVoorbeeld(aan: toetsenbordAan)
      }
    }
  }

  private func tekst(_ kop: String, _ regel: String) -> some View { tekst(kop, Text(verbatim: regel)) }

  /// "Wissel met 🌐 naar Melo", met het wereldbolletje van iOS in de zin.
  private var wisselRegel: Text {
    let bol = Image(systemName: "globe")
    switch MeloTaal.nu {
    case .nl: return Text("Wissel met \(bol) naar Melo")
    case .en: return Text("Switch to Melo with \(bol)")
    case .de: return Text("Wechsle mit \(bol) zu Melo")
    default:
      let delen = L("", "Switch to Melo with %@", "").components(separatedBy: "%@")
      return Text(verbatim: delen.first ?? "") + Text(bol) + Text(verbatim: delen.dropFirst().joined())
    }
  }
  private func tekst(_ kop: String, _ regel: Text, regelZichtbaar: Bool = true) -> some View {
    VStack(spacing: 12) {
      Text(verbatim: kop).font(.system(size: meeschalend(30), weight: .semibold)).tracking(-0.4)
      regel.font(.system(size: meeschalend(17))).foregroundStyle(.secondary).opacity(regelZichtbaar ? 1 : 0)
    }
    .multilineTextAlignment(.center)
    .fixedSize(horizontal: false, vertical: true)
    .contentTransition(.opacity)
  }

  /// Kleine voortgangsbalk bovenaan: vult zich per stap.
  private var voortgang: some View {
    Capsule().fill(Color.primary.opacity(0.1))
      .overlay(alignment: .leading) {
        GeometryReader { g in
          Capsule().fill(Color.primary).frame(width: g.size.width * CGFloat(plek + 1) / CGFloat(stappen.count))
        }
      }
      .frame(width: 120, height: 4)
      .animation(Beweging.groei, value: plek)
      .accessibilityElement().accessibilityLabel(L("Stap \(plek + 1) van \(stappen.count)", "Step \(plek + 1) of \(stappen.count)", "Schritt \(plek + 1) von \(stappen.count)"))
  }

  @ViewBuilder private var knoppen: some View {
    VStack(spacing: 6) {
      switch stap {
      case .hallo: Pil(L("Begin", "Start", "Los geht’s")) { verder() }
      case .privé: Pil(L("Verder", "Continue", "Weiter")) { verder() }
      case .toegang: Pil(L("Verder", "Continue", "Weiter")) { verder() }   // niet meer in `stappen` (9 nov)
      // Apple Intelligence uit: meteen naar Instellingen. Apple heeft geen openbare link naar de pagina Apple Intelligence en
      // Siri; dit opent Instellingen (de regel erboven zegt waar het staat). Terug in Melo ziet kijk() dat het aan staat.
      case .ai where ai == .uit:
        Pil(L("Open Instellingen", "Open Settings", "Einstellungen öffnen")) { if let u = URL(string: UIApplication.openSettingsURLString) { open(u) } }
      case .ai: Pil(L("Verder", "Continue", "Weiter")) { verder() }
      // Open Instellingen (31 okt: "er moet niet staan gedaan, maar een knop met open instellingen"). Een app mag de
      // Actieknop niet zelf instellen en alleen zijn eigen pagina in Instellingen openen; terug in Melo gaat het verder.
      case .snel:
        Pil(L("Open Instellingen", "Open Settings", "Einstellungen öffnen")) {
          naarInstellingen = true
          if let u = URL(string: UIApplication.openSettingsURLString) { open(u) }
        }
      case .toetsenbord:
        if toetsenbordAan { Pil(L("Probeer het", "Try it", "Ausprobieren")) { klaar(true) } }
        else { Pil(L("Naar Instellingen", "Open Settings", "Zu den Einstellungen")) { if let u = URL(string: UIApplication.openSettingsURLString) { open(u) } } }
      }
      // Tweede knop: zelfde hoogte op elke stap, zodat de hoofdknop nooit verspringt.
      let later = (stap == .toetsenbord && !toetsenbordAan) || stap == .toegang || stap == .snel || (stap == .ai && ai == .uit)
      Button(later ? L("Later", "Later", "Später") : " ") { if stap == .toegang || stap == .snel || stap == .ai { verder() } else { klaar(false) } }
        .font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(.secondary)
        .frame(height: 44)
        .disabled(!later)
    }
  }

  private func verder() {
    // Na de laatste stap meteen de chat, met een eerste vraag in het veld (niet verstuurd; App.swift).
    guard plek + 1 < stappen.count else { klaar(true); return }
    withAnimation(Beweging.groei) { stap = stappen[plek + 1] }
  }
}

/// Hoofdknop: zwarte pil (wit in donkere modus), over de volle breedte.
private struct Pil: View {
  let titel: String, actie: () -> Void
  init(_ titel: String, actie: @escaping () -> Void) { self.titel = titel; self.actie = actie }
  var body: some View {
    Button(action: actie) {
      Text(verbatim: titel).font(.system(size: meeschalend(17), weight: .semibold))
        .frame(maxWidth: .infinity, minHeight: 54)
        .foregroundStyle(Color(.systemBackground))
        .background(Capsule().fill(Color.primary))
        .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .contentTransition(.opacity)
  }
}

/// Zo ziet het eruit in Instellingen: Toetsenborden › Melo aan. Zolang Melo nog uit staat, zet de schakelaar zichzelf rustig
/// aan en uit als voorbeeld (niet bij Minder beweging); staat Melo echt aan, dan blijft hij aan.
private struct InstellingenVoorbeeld: View {
  var aan: Bool
  @State private var voorbeeld = false
  @Environment(\.accessibilityReduceMotion) private var minderBeweging

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 14) {
        Image(systemName: "keyboard").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.white)
          .frame(width: 30, height: 30).background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color(.systemGray)))
        Text(verbatim: L("Toetsenborden", "Keyboards", "Tastaturen")).font(.system(size: meeschalend(17)))
        Spacer()
        Image(systemName: "chevron.right").font(.system(size: meeschalend(14), weight: .semibold)).foregroundStyle(.tertiary)
      }
      .padding(.horizontal, 16).frame(height: 52)
      Divider().padding(.leading, 60)
      HStack(spacing: 14) {
        MeloGezicht(stemming: aan ? .lachend : .neutraal, grootte: 30, levend: false)
        Text("Melo").font(.system(size: meeschalend(17)))
        Spacer()
        Toggle("", isOn: .constant(aan || voorbeeld)).labelsHidden().tint(Color(hex: 0x34C759)).allowsHitTesting(false)
      }
      .padding(.horizontal, 16).frame(height: 52)

    }
    .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(.secondarySystemBackground)))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(aan ? L("Melo staat aan", "Melo is on", "Melo ist an")
                            : L("In Instellingen: Toetsenborden, dan Melo aanzetten", "In Settings: Keyboards, then turn on Melo", "In den Einstellungen: Tastaturen, dann Melo einschalten"))
    .task(id: aan || minderBeweging) {
      guard !aan && !minderBeweging else { voorbeeld = false; return }
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(1.4)); withAnimation(Beweging.groei) { voorbeeld = true }
        try? await Task.sleep(for: .seconds(1.8)); withAnimation(Beweging.groei) { voorbeeld = false }
      }
    }
  }
}

/// Het logo van Melo, zoals het app-icoon (App/Melo.icon): de witte kameleon op effen merkblauw #1A8CFF (18 nov, geen verloop meer).
struct MeloLogo: View {
  var grootte: CGFloat = 120
  private static let blauw = Color(red: 0.102, green: 0.549, blue: 1.0)
  var body: some View {
    RoundedRectangle(cornerRadius: grootte * 0.225, style: .continuous)
      .fill(Self.blauw)
      .overlay(Image("MeloLogoWit").resizable().scaledToFit())
      .frame(width: grootte, height: grootte)
      .shadow(color: Self.blauw.opacity(0.25), radius: grootte * 0.12, y: grootte * 0.06)
      .accessibilityHidden(true)
  }
}
