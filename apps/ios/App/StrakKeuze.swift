// Strakker (29 nov 2026, canvas "Melo strakker" v107): twee schermen van de eerste start, gelijk op Mac en iPhone.
//   Jouw AI: "Waar denkt <naam> na?" met Melo privé-cloud (dan Abonnement) of je eigen lokale AI (dan meteen naar Start).
//     De maker: "dus eerst een scherm met use your own local ai", "en dan werkt ie in het melo harnas": de eigen AI draait in
//     hetzelfde harnas (Poort, Uitgang, Vraagt eerst, Zet terug); alleen het model erachter is anders.
//   Abonnement zoals Notion: Pro | Ultra | Family, een zwevende kaart met drie vinkjes, per jaar of per maand, één knop.
//     De jaarprijzen van Ultra en Family zijn nog een voorstel: alleen in deze testversie.
// Dit bestand staat in melo-ios (App/) en melo-mac (hoofdmap) en is daar gelijk.
import SwiftUI
import PhotosUI
import LocalAuthentication
import AuthenticationServices
import UserNotifications

private enum K {
  static let inkt = MeloKleur.paar(0x1D1D1F, 0xF5F5F7)
  static let grijs = MeloKleur.paar(0x6E6E73, 0xA1A1A6)
  static let zacht = MeloKleur.paar(0x8E8E93, 0x8E8E93)
  static let lijn = MeloKleur.paar(0xE5E5EA, 0x38383A)
  static let vlak = MeloKleur.paar(0xF0F0F2, 0x2C2C2E)
  static let licht = MeloKleur.paar(0xF5F5F7, 0x1C1C1E)
  /// Tekst op een lichte foto (de plantegels): altijd donker, ook in het donkere thema.
  static let opFoto = Color(red: 0x1D / 255, green: 0x1D / 255, blue: 0x1F / 255)
  static let opFotoGrijs = Color(red: 0x6E / 255, green: 0x6E / 255, blue: 0x73 / 255)
}

// MARK: - Jouw AI

/// De keuze bewaard (in de proef niet): de app kan er later naar kijken. Een eigen AI zet je aan in Instellingen.
enum StrakAIKeus {
  static let sleutel = "strakker.eigenAI"
}

/// Een grote tegel zoals op het startscherm: kop, een of twee regels en een vette slotregel. Met een foto bovenin (canvas v109):
/// op kleur met witte letters, of licht grijs (#ECECEF) met zwarte letters.
private struct GroteTegel: View {
  let kop: String
  let zin: String
  let slot: String
  let kleur: Color
  var foto: String? = nil
  /// Foto over de hele tegel in plaats van bovenin.
  var fotoHeel = false
  var licht = false
  var hoog: CGFloat
  var mac = false
  /// Kleinere kop (canvas v132: de tegel voor een eigen AI is klein).
  var kopMaat: CGFloat? = nil
  let actie: () -> Void
  @State private var boven = false
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  var body: some View {
    Button(action: actie) {
      ZStack(alignment: .bottomLeading) {
        kleur
        if let foto {
          GeometryReader { g in
            if fotoHeel {
              // Canvas v177 ("hier worden die images gecut"): de hele foto, zo hoog als de tegel, rechts; nooit afgesneden.
              StrakFotoVoorraad.beeld(foto).resizable().scaledToFit()
                .frame(width: g.size.width, height: g.size.height, alignment: .trailing)
                .scaleEffect(boven && !minderBeweging ? 1.03 : 1, anchor: .trailing)
            } else {
              StrakFotoVoorraad.beeld(foto).resizable().scaledToFill()
                .frame(width: g.size.width, height: g.size.height * 0.64, alignment: .trailing).clipped()
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.7), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                .scaleEffect(boven && !minderBeweging ? 1.05 : 1)
            }
          }
          .accessibilityHidden(true)
        }
        VStack(alignment: .leading, spacing: Spacing.xs4) {
          Text(kop).font(.system(size: kopMaat ?? (mac ? 32 : 26), weight: .semibold)).tracking(-0.4).foregroundStyle(licht ? K.opFoto : .white)
          Text(zin).font(.system(size: mac ? 17 : 15)).foregroundStyle(licht ? K.opFotoGrijs : .white.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
          if !slot.isEmpty { Text(slot).font(.system(size: mac ? 17 : 15, weight: .semibold)).foregroundStyle(licht ? K.opFotoGrijs : .white.opacity(0.9)) }
        }
        .padding(.horizontal, mac ? Spacing.xl32 : Spacing.l24).padding(.bottom, mac ? Spacing.l24 : Spacing.m16)
      }
      .frame(height: hoog).frame(maxWidth: .infinity)
      .clipShape(.rect(cornerRadius: 20, style: .continuous))
      .scaleEffect(boven && !minderBeweging ? 1.02 : 1)
      .contentShape(.rect(cornerRadius: 20))
    }
    .buttonStyle(StrakIndrukKnop())
#if os(macOS)
    .onHover { h in withAnimation(Beweging.uit(0.2)) { boven = h } }
#endif
  }
}

private struct StrakIndrukKnop: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.scaleEffect(configuration.isPressed && !minderBeweging ? 0.97 : 1).animation(Beweging.uit(0.15), value: configuration.isPressed)
  }
}

/// Kop en regel bovenaan Jouw AI en Kies je plan.
private struct KeuzeKop: View {
  let kop: String
  let onder: String
  var mac = false
  var body: some View {
    VStack(alignment: .leading, spacing: mac ? Spacing.m16 : Spacing.s8) {
      Text(kop).font(.system(size: mac ? 48 : 30, weight: .semibold)).tracking(mac ? -1.2 : -0.6)
        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
      Text(onder).font(.system(size: mac ? 20 : 17)).foregroundStyle(K.grijs)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct StrakAIKeuze: View {
  let naam: String
  var mac = false
  var proef = false
  /// true = eigen lokale AI (geen abonnement), false = Melo privé-cloud (door naar Kies je plan).
  let verder: (Bool) -> Void
  @State private var restWeg = false
  @State private var wolkWeg = false
  @Environment(\.accessibilityReduceMotion) private var minderBeweging

  // 29 nov (canvas v108): twee grote tegels zoals op het startscherm, geen knop Verder: een tik kiest en gaat door.
  var body: some View {
    VStack(alignment: .leading, spacing: mac ? Spacing.xxl48 : Spacing.xl32) {
      KeuzeKop(kop: L("Waar denkt \(naam) na?", "Where does \(naam) think?"), onder: L("Je kunt dit later veranderen.", "You can change this later."), mac: mac)
        .opacity(restWeg ? 0 : 1)
      // Canvas v132 ("het is niet duidelijk dat als je dat niet hebt dat je dan melo prive cloud moet kiezen"): de cloud
      // is groot en duidelijk de standaard, een eigen AI klein.
      let wolk = GroteTegel(kop: L("\(naam) privé-cloud", "\(naam) private cloud"), zin: L("Werkt meteen. Versleuteld, wij kunnen niet lezen wat je vraagt.", "Works right away. Encrypted, we can’t read what you ask."),
                            slot: L("Kies dit als je twijfelt · 7 dagen gratis", "Pick this if you’re not sure · 7 days free"), kleur: Color(hex: 0x4C92DA), foto: "AIWolk", hoog: mac ? 400 : 330, mac: mac) { kies(false) }
        // De echte plek van de wolktegel (canvas v180): daar beginnen de stukken.
        .background(GeometryReader { g in Color.clear.onAppear { StrakScherven.gedeeld.tegel = g.frame(in: .named(StrakScherven.ruimte)) }
          .onChange(of: g.frame(in: .named(StrakScherven.ruimte))) { _, f in StrakScherven.gedeeld.tegel = f } })
        .opacity(wolkWeg ? 0 : 1)
      let eigen = GroteTegel(kop: L("Ik heb al een eigen AI", "I already run my own AI"), zin: L("Alleen als er al een AI op je computer draait, zoals Ollama.", "Only if an AI already runs on your computer, like Ollama."),
                             slot: "", kleur: Color(hex: 0xEAB130), foto: mac ? "AILokaal" : nil, hoog: mac ? 400 : 150, mac: mac, kopMaat: mac ? 22 : 20) { kies(true) }
        .opacity(restWeg ? 0 : 1)
      if mac {
        GeometryReader { g in
          HStack(spacing: Spacing.m16) { wolk.frame(width: (g.size.width - 16) * 2 / 3); eigen }
        }
        .frame(height: 400)
      } else { VStack(spacing: Spacing.s8) { wolk; eigen } }
      Spacer(minLength: 0)
    }
    .foregroundStyle(K.inkt)
    .frame(maxWidth: mac ? 880 : .infinity, maxHeight: .infinity, alignment: .topLeading)
    .padding(.horizontal, Spacing.m16).padding(.top, mac ? 128 : 96).padding(.bottom, mac ? Spacing.xxl48 : Spacing.xl32)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .onAppear { StrakFotoVoorraad.vooraf() }
#if DEBUG
    .task { if ProcessInfo.processInfo.arguments.contains("-scherfProef") { try? await Task.sleep(for: .seconds(2)); kies(false) } }
#endif
  }

  private func kies(_ lokaal: Bool) {
    if !proef { UserDefaults.standard.set(lokaal, forKey: StrakAIKeus.sleutel) }
    // De wolk (canvas v180): de tegel breekt in stukken die naar de collage van Kies je plan vliegen. Met minder beweging of
    // zonder gemeten tegel: gewoon verder (de houder vervaagt dan 0,25 s).
    guard !lokaal, !minderBeweging, StrakScherven.gedeeld.tegel != nil else { verder(lokaal); return }
    StrakScherven.gedeeld.start(mac: mac)
    wolkWeg = true
    withAnimation(Beweging.uit(0.3 * StrakScherven.traag)) { restWeg = true }
    Task { try? await Task.sleep(for: .milliseconds(Int(300 * StrakScherven.traag))); verder(false) }
  }
}

/// Kies je plan (canvas v108): drie tegels, een tik opent Abonnement met dat plan al gekozen.
struct StrakPlanTegels: View {
  var mac = false
  let kies: (Int) -> Void
  var body: some View {
    VStack(alignment: .leading, spacing: mac ? Spacing.xxl48 : Spacing.xl32) {
      KeuzeKop(kop: L("Kies je plan", "Choose your plan"), onder: L("De eerste 7 dagen zijn gratis.", "The first 7 days are free."), mac: mac)
      let tegels = Group {
        GroteTegel(kop: "Pro", zin: L("Voor 1 persoon", "For 1 person"), slot: L("€9,99 per maand", "€9.99 a month"), kleur: Color(hex: 0xECECEF), foto: "PlanPro", fotoHeel: !mac, licht: true, hoog: mac ? 300 : 168, mac: mac) { kies(0) }
        GroteTegel(kop: "Ultra", zin: L("Meer taken en de slimste AI", "More tasks and the smartest AI"), slot: L("€24,99 per maand", "€24.99 a month"), kleur: Color(hex: 0xECECEF), foto: "PlanUltra", fotoHeel: !mac, licht: true, hoog: mac ? 300 : 168, mac: mac) { kies(1) }
        GroteTegel(kop: "Family", zin: L("Voor het hele gezin", "For the whole family"), slot: L("€49,99 per maand", "€49.99 a month"), kleur: Color(hex: 0xECECEF), foto: "PlanFamily", fotoHeel: !mac, licht: true, hoog: mac ? 300 : 168, mac: mac) { kies(2) }
      }
      if mac { HStack(spacing: Spacing.m16) { tegels } } else { VStack(spacing: Spacing.s8) { tegels } }
      Spacer(minLength: 0)
    }
    .foregroundStyle(K.inkt)
    .frame(maxWidth: mac ? 880 : .infinity, maxHeight: .infinity, alignment: .topLeading)
    .padding(.horizontal, Spacing.m16).padding(.top, mac ? 128 : 96).padding(.bottom, mac ? Spacing.xxl48 : Spacing.xl32)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

// MARK: - Koppel je eigen AI (canvas v109)

/// Waar je eigen AI draait. Melo kijkt echt of hij daar antwoordt (een gewone vraag naar /api/tags of /v1/models, 3 seconden).
/// In de testversie bewaart Melo alleen het adres; Melo denkt er nog niet mee na. Het harnas (Poort, Uitgang, Vraagt eerst,
/// Zet terug) blijft gelijk: alleen het model erachter wordt anders.
enum StrakEigenAI {
  static let adresSleutel = "strakker.eigenAIAdres"
  static func bereikbaar(_ adres: String) async -> Bool {
    var schoon = adres.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    if !schoon.isEmpty, !schoon.contains("://") { schoon = "http://" + schoon }   // "192.168.1.20:11434" mag (2 dec)
    for pad in ["/api/tags", "/v1/models"] {
      guard let u = URL(string: schoon + pad), let s = u.scheme, ["http", "https"].contains(s) else { continue }
      var r = URLRequest(url: u); r.timeoutInterval = 3
      if let (_, a) = try? await URLSession.shared.data(for: r), let h = a as? HTTPURLResponse, (200..<300).contains(h.statusCode) { return true }
    }
    return false
  }

  /// 2 dec ("als je je eigen ai en eigen server kiest moet melo verbinden met die server en dan een soort harnas zijn"):
  /// de server uit de onboarding wordt echt de route van de chat en de taken (DenkplekKeuze), met het eerste model dat de server
  /// noemt. Daarvoor bewaarde de onboarding het adres alleen onder adresSleutel, wat niets las: de chat ging dan nog naar
  /// Melo Cloud en zei "geen Pro". Geen abonnement nodig. Waar als het lukte.
  @MainActor @discardableResult static func zetAlsRoute(_ adres: String) async -> Bool {
    guard let u = EigenServer.adres(adres) else { return false }
    guard let m = try? await EigenServer(adres: u, sleutel: nil).modellen().first?.id else { return false }
    DenkplekKeuze.huidig = .eigenServer(adres: u, model: m)
    return true
  }
}

struct StrakLokaal: View {
  let naam: String
  var mac = false
  var proef = false
  /// Verbonden (naam van de dienst): door naar het scherm "Je AI is verbonden." (canvas v112).
  let verbonden: (String) -> Void
  /// Niet bereikbaar en toch verder.
  let verder: () -> Void
  private enum Fase { case klaar, bezig, gelukt, mislukt }
  @State private var keus = 0
#if os(iOS)
  // 2 dec (review): op een iPhone is localhost de iPhone zelf, en daar draait geen Ollama. Daarom leeg, met een voorbeeld van
  // je eigen wifi (je Mac of server); een adres zonder http:// mag (StrakEigenAI.bereikbaar, EigenServer.adres).
  @State private var adres = ""
  private let diensten: [(String, String, String)] = [(L("Ollama op je Mac", "Ollama on your Mac"), L("je Mac op dit wifi, poort 11434", "your Mac on this wifi, port 11434"), ""),
                                                     (L("LM Studio op je Mac", "LM Studio on your Mac"), L("je Mac op dit wifi, poort 1234", "your Mac on this wifi, port 1234"), ""),
                                                     (L("Ander adres", "Other address"), L("Je eigen server", "Your own server"), "https://")]
  private var voorbeeld: String { keus == 1 ? "192.168.1.20:1234" : keus == 2 ? "https://ai.voorbeeld.nl" : "192.168.1.20:11434" }
#else
  @State private var adres = "http://localhost:11434"
  private let diensten: [(String, String, String)] = [("Ollama", "localhost:11434", "http://localhost:11434"),
                                                     ("LM Studio", "localhost:1234", "http://localhost:1234"),
                                                     (L("Ander adres", "Other address"), L("Je eigen server", "Your own server"), "https://")]
  private var voorbeeld: String { L("Adres van je AI", "Address of your AI") }
#endif
  @State private var fase = Fase.klaar

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.m16) {
      VStack(alignment: .leading, spacing: mac ? Spacing.s8 : Spacing.s8) {
        Text(L("Koppel je eigen AI", "Connect your own AI")).font(.system(size: mac ? 44 : 30, weight: .semibold)).tracking(mac ? -1.1 : -0.6).accessibilityAddTraits(.isHeader)
        Text(L("\(naam) denkt na met jouw AI. De taken doet \(naam) zelf.", "\(naam) thinks with your AI. \(naam) still does the tasks."))
          .font(.system(size: mac ? 18 : 17)).foregroundStyle(K.grijs).fixedSize(horizontal: false, vertical: true)
      }
      .padding(.bottom, Spacing.m16)
      VStack(spacing: 0) {
        ForEach(diensten.indices, id: \.self) { i in
          if i > 0 { Rectangle().fill(MeloKleur.paar(0xEDEDF0, 0x38383A)).frame(height: 1) }
          Button { withAnimation(Beweging.uit(0.2)) { keus = i; adres = diensten[i].2; fase = .klaar } } label: {
            HStack(spacing: Spacing.m16) {
              Circle().strokeBorder(keus == i ? K.inkt : MeloKleur.paar(0xC7C7CC, 0x636366), lineWidth: keus == i ? 7 : 2).frame(width: 22, height: 22)
              VStack(alignment: .leading, spacing: 0) {
                Text(diensten[i].0).font(.system(size: 17, weight: .semibold))
                Text(diensten[i].1).font(.system(size: 15)).foregroundStyle(K.grijs)
              }
              Spacer()
            }
            .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.m16).contentShape(.rect)
          }
          .buttonStyle(.plain).accessibilityAddTraits(keus == i ? .isSelected : [])
        }
      }
      .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)))
      .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(K.lijn))
      TextField(voorbeeld, text: $adres)
        .textFieldStyle(.plain).font(.system(size: 17)).autocorrectionDisabled()
#if os(iOS)
        .textInputAutocapitalization(.never).keyboardType(.URL)
#endif
        .padding(.horizontal, Spacing.m16).frame(height: 52)
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(K.lijn))
        .onChange(of: adres) { if fase != .bezig { fase = .klaar } }
        .accessibilityLabel(L("Adres van je AI", "Address of your AI"))
      Group {
        switch fase {
        case .mislukt:
          Text(L("Niet bereikbaar. Staat je AI aan op dit adres?", "Not reachable. Is your AI running at this address?")).font(.system(size: 15)).foregroundStyle(K.grijs)
            .transition(.opacity)
        default: Color.clear.frame(height: 1)
        }
      }
      .frame(minHeight: 24, alignment: .leading)
      Spacer(minLength: 0)
      Text(L("Je vragen gaan alleen naar jouw eigen AI. Zoeken op internet en koppelingen gaan wel naar buiten.", "Your questions only go to your own AI. Web search and connections still go out."))
        .font(.system(size: 13)).foregroundStyle(K.zacht).fixedSize(horizontal: false, vertical: true)
      Button {
        if fase == .mislukt { verder(); return }
        withAnimation(Beweging.uit(0.2)) { fase = .bezig }
        Task {
          let begin = Date()
          let ok = await StrakEigenAI.bereikbaar(adres)
          // Het draaiertje staat er minstens een seconde, zodat je ziet dat Melo kijkt (canvas v112).
          let over = 1.0 - Date().timeIntervalSince(begin)
          if over > 0 { try? await Task.sleep(for: .seconds(over)) }
          // Bereikbaar én een model: dan is dit de route (zetAlsRoute). Alleen bereikbaar zonder model telt als mislukt.
          var gelukt = ok
          if ok, !proef { UserDefaults.standard.set(adres, forKey: StrakEigenAI.adresSleutel); gelukt = await StrakEigenAI.zetAlsRoute(adres) }
          if gelukt { fase = .gelukt; verbonden(diensten[keus].0) } else { withAnimation(Beweging.uit(0.35)) { fase = .mislukt } }
        }
      } label: {
        HStack(spacing: Spacing.s8) {
          if fase == .bezig { ProgressView().controlSize(.small).tint(MeloKleur.paar(0xFFFFFF, 0x1D1D1F)) }
          Text(fase == .bezig || fase == .gelukt ? L("Verbinden…", "Connecting…") : fase == .mislukt ? L("Toch verder", "Continue anyway") : L("Verbind", "Connect"))
        }
        .font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
        .frame(maxWidth: .infinity).frame(height: 56)
        .background(Capsule().fill(K.inkt)).contentShape(Capsule())
      }
      .buttonStyle(.plain).disabled(fase == .bezig || fase == .gelukt).keyboardShortcut(.defaultAction)
    }
    .foregroundStyle(K.inkt)
    .frame(maxWidth: mac ? 616 : .infinity, maxHeight: .infinity, alignment: .topLeading)
    .padding(.horizontal, Spacing.m16).padding(.top, mac ? 112 : 96).padding(.bottom, mac ? Spacing.xxl48 : Spacing.xl32)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

// MARK: - Klaar (Je AI is verbonden, Je bent Pro)

/// Een eigen scherm na verbinden of betalen (canvas v112-v113): zwarte cirkel met vinkje, een kop, één regel en een zwarte knop.
struct StrakKlaar: View {
  let kop: String
  let regel: String
  var klein: String? = nil
  let knop: String
  var mac = false
  var kopMaat: CGFloat? = nil
  let verder: () -> Void
  @State private var zicht = false
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  var body: some View {
    VStack(spacing: Spacing.l24) {
      Spacer()
      ZStack { Circle().fill(K.inkt); Image(systemName: "checkmark").font(.system(size: mac ? 30 : 26, weight: .bold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F)) }
        .frame(width: mac ? 72 : 64, height: mac ? 72 : 64)
        .scaleEffect(zicht || minderBeweging ? 1 : 0.8).accessibilityHidden(true)
      VStack(spacing: Spacing.s8) {
        Text(kop).font(.system(size: kopMaat ?? (mac ? 44 : 32), weight: .semibold)).tracking(mac ? -1.1 : -0.6).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
        Text(regel).font(.system(size: 17)).foregroundStyle(K.grijs).multilineTextAlignment(.center)
        if let klein { Text(klein).font(.system(size: 12)).foregroundStyle(K.zacht).multilineTextAlignment(.center).padding(.top, Spacing.xs4) }
      }
      Spacer()
      Button(action: verder) {
        HStack(spacing: Spacing.s8) { Text(knop); Image(systemName: "arrow.right").font(.system(size: 15, weight: .semibold)) }
          .font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
          .frame(maxWidth: mac ? 320 : .infinity).frame(height: 56)
          .background(Capsule().fill(K.inkt)).contentShape(Capsule())
      }
      .buttonStyle(.plain).keyboardShortcut(.defaultAction)
    }
    .foregroundStyle(K.inkt)
    .opacity(zicht || minderBeweging ? 1 : 0)
    .padding(.horizontal, Spacing.m16).padding(.top, 96).padding(.bottom, mac ? Spacing.xxl48 : Spacing.xl32)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .onAppear { withAnimation(minderBeweging ? nil : Beweging.kromme(0.2, 0.8, 0.2, 1, 0.5)) { zicht = true } }
  }
}

// MARK: - Gezin (canvas v114, alleen de schermen)

/// Een lid van het gezin. In de testversie alleen in het geheugen: er gaat geen uitnodiging weg.
struct StrakLid: Identifiable, Equatable {
  let id = UUID()
  var naam: String
  var kind: Bool
  var jij = false
  /// Profielfoto 1 tot 12 (canvas v122, zoals Netflix: een eigen set, één ding op een kleur).
  var foto = 1
  /// Een eigen foto (canvas v123), uit de fotokiezer van het systeem. In de testversie alleen in het geheugen.
  var eigen: Data? = nil
  /// De geboortedatum die de ouder invulde (30 nov): vanaf 18 een eigen Pro, en ouders zien niets meer (GezinLeeftijd).
  var geboren: Date? = nil
  var volwassenGeworden: Bool { kind && GezinLeeftijd.isVolwassen(geboren: geboren) }
}

@MainActor enum StrakGezinStand {
  static var leden: [StrakLid] = []
  /// Je foto uit Kies je foto in de eerste start (canvas v123); Gezin begint ermee.
  /// Bewaard (29 nov): je foto bleef eerst alleen in het geheugen en was na herstarten weg.
  static var jouwFoto: Int {
    get { let n = UserDefaults.standard.integer(forKey: "strak.jouwFoto"); return (1...12).contains(n) ? n : 1 }
    set { UserDefaults.standard.set(newValue, forKey: "strak.jouwFoto") }
  }
  private static var fotoPlek: URL? {
    guard let map = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) else { return nil }
    return map.appendingPathComponent("strak-jouwfoto.jpg")
  }
  private static var eigenCache: Data??
  static var jouwEigen: Data? {
    get {
      if let c = eigenCache { return c }
      let d = fotoPlek.flatMap { try? Data(contentsOf: $0) }; eigenCache = .some(d); return d
    }
    set {
      eigenCache = .some(newValue)
      guard let plek = fotoPlek else { return }
      if let newValue { try? newValue.write(to: plek, options: .atomic) } else { try? FileManager.default.removeItem(at: plek) }
    }
  }
}

/// Wie hoort erbij? Tot 6 personen. Een volwassene krijgt een uitnodiging via Delen met gezin van Apple en logt in met een
/// eigen Apple-account; een kind krijgt Melo Junior. Canvas v117: een rij opent Persoon of Kind-instellingen, "Voeg iemand toe"
/// opent Nodig iemand uit. Testversie: alles alleen in het geheugen, er gaat geen uitnodiging weg.
struct StrakGezin: View {
  let jouwNaam: String
  var mac = false
  let klaar: () -> Void
  private enum Scherm: Hashable { case lijst, persoon(UUID), kind(UUID), uitnodigen, foto(UUID) }
  @State private var leden: [StrakLid] = []
  @State private var scherm = Scherm.lijst
  @State private var fotoTerug = Scherm.lijst
  @State private var blad: StrakBlad?
  @State private var melding: String?
  @Environment(\.accessibilityReduceMotion) private var minderBeweging

  var body: some View {
    ZStack {
      Group {
        switch scherm {
        case .lijst: lijst
        case .persoon(let id): if let i = leden.firstIndex(where: { $0.id == id }) { StrakPersoon(lid: $leden[i], mac: mac, melding: toon, terug: { naar(.lijst) }, weg: { leden.remove(at: i); naar(.lijst) }, kiesFoto: { kiesFoto(id, terug: .persoon(id)) }) }
        // 18 geworden (30 nov): geen kind-instellingen meer; ouders kunnen niets zien of veranderen.
        case .kind(let id) where leden.first(where: { $0.id == id })?.volwassenGeworden == true:
          if let l = leden.first(where: { $0.id == id }) { StrakVolwassenGeworden(lid: l, mac: mac) { naar(.lijst) } }
        case .kind(let id): if let i = leden.firstIndex(where: { $0.id == id }) { StrakKindInstellingen(lid: $leden[i], mac: mac, terug: { naar(.lijst) }, kiesFoto: { kiesFoto(id, terug: .kind(id)) }, weg: { leden.remove(at: i); naar(.lijst) }) }
        case .foto(let id): if let i = leden.firstIndex(where: { $0.id == id }) { StrakKiesFoto(lid: $leden[i], mac: mac, terug: { naar(fotoTerug) }) }
        case .uitnodigen: StrakUitnodigen(leden: leden, mac: mac, melding: toon, terug: { naar(.lijst) }) { nieuw in
          var nieuw = nieuw
          nieuw.foto = (1...12).first { f in !leden.contains { $0.foto == f && $0.eigen == nil } } ?? 1
          leden.append(nieuw); naar(nieuw.kind ? .kind(nieuw.id) : .lijst)
        }
        }
      }
      .id(scherm)
      .transition(minderBeweging ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(y: 10)), removal: .opacity))
      if mac, scherm != .lijst {
        VStack { HStack { StrakTerug(actie: { naar(terugNaar) }); Spacer() }; Spacer() }
          .padding(.top, Spacing.xxl48).padding(.leading, Spacing.l24).transition(.opacity)
      }
      if let blad {
        StrakBladLaag(blad: blad, mac: mac) { withAnimation(Beweging.kromme(0.2, 0.8, 0.2, 1, 0.35)) { self.blad = nil } }
          .zIndex(2)
      }
      if let melding {
        VStack { Spacer(); Text(melding).font(.system(size: 15, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
          .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.m16).background(Capsule().fill(K.inkt)).padding(.bottom, 112) }
          .transition(Beweging.komt(.opacity.combined(with: .offset(y: 6)))).allowsHitTesting(false)
      }
    }
    .environment(\.strakBlad) { b in withAnimation(Beweging.kromme(0.2, 0.8, 0.2, 1, 0.35)) { blad = b } }
    .onAppear { if leden.isEmpty { leden = [StrakLid(naam: jouwNaam.isEmpty ? (strakJouwNaam.isEmpty ? L("Jij", "You") : strakJouwNaam) : jouwNaam, kind: false, jij: true, foto: StrakGezinStand.jouwFoto, eigen: StrakGezinStand.jouwEigen)] } }
  }

  private var terugNaar: Scherm { if case .foto = scherm { return fotoTerug } else { return .lijst } }
  private func kiesFoto(_ id: UUID, terug: Scherm) { fotoTerug = terug; naar(.foto(id)) }
  private func naar(_ s: Scherm) { withAnimation(minderBeweging ? Beweging.inUit(0.3) : Beweging.kromme(0.2, 0.8, 0.2, 1, 0.45)) { scherm = s } }
  private func toon(_ t: String) {
    withAnimation(Beweging.uit(0.3)) { melding = t }
    Task { try? await Task.sleep(for: .seconds(2.4)); withAnimation(Beweging.uit(0.3)) { if melding == t { melding = nil } } }
  }

  private var lijst: some View {
    VStack(alignment: .leading, spacing: Spacing.m16) {
      VStack(alignment: .leading, spacing: Spacing.s8) {
        Text(L("Wie hoort erbij?", "Who’s in your family?")).font(.system(size: mac ? 44 : 30, weight: .semibold)).tracking(-0.8).accessibilityAddTraits(.isHeader)
        Text(L("Nog \(6 - leden.count) \(6 - leden.count == 1 ? "plek" : "plekken"). Niemand ziet elkaars vragen.", "\(6 - leden.count) spots left. Nobody sees each other’s questions."))
          .font(.system(size: mac ? 18 : 17)).foregroundStyle(K.grijs).fixedSize(horizontal: false, vertical: true)
      }
      VStack(spacing: 0) {
        ForEach(leden) { l in
          if l != leden.first { StrakLijn() }
          Button { if l.jij { kiesFoto(l.id, terug: .lijst) } else { naar(l.kind ? .kind(l.id) : .persoon(l.id)) } } label: { StrakLidRij(lid: l, pijl: true) }
            .buttonStyle(.plain)
        }
        if leden.count < 6 {
          StrakLijn()
          Button { naar(.uitnodigen) } label: {
            HStack(spacing: Spacing.m16) {
              Image(systemName: "plus").font(.system(size: 16, weight: .semibold)).frame(width: 44, height: 44)
                .overlay(Circle().strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [3])).foregroundStyle(MeloKleur.paar(0xC7C7CC, 0x636366)))
              Text(L("Voeg iemand toe", "Add someone")).font(.system(size: 17, weight: .semibold))
              Spacer()
            }
            .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.m16).contentShape(.rect)
          }
          .buttonStyle(.plain)
        }
      }
      .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(K.lijn))
      .padding(.top, Spacing.s8)
      Spacer(minLength: 0)
      Text(L("Testversie: er gaat nog geen uitnodiging weg.", "Test version: no invite is sent yet.")).font(.system(size: 12)).foregroundStyle(K.zacht).frame(maxWidth: .infinity)
      Button { StrakGezinStand.leden = leden; klaar() } label: {
        Text(L("Klaar", "Done")).font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
          .frame(maxWidth: .infinity).frame(height: 56).background(Capsule().fill(K.inkt)).contentShape(Capsule())
      }
      .buttonStyle(.plain).keyboardShortcut(.defaultAction)
    }
    .modifier(StrakKolom(mac: mac))
  }
}

/// Dezelfde kolom voor alle gezinsschermen: smal op de Mac, de hele breedte op de iPhone.
private struct StrakKolom: ViewModifier {
  let mac: Bool
  func body(content: Content) -> some View {
    content
      .foregroundStyle(K.inkt)
      .frame(maxWidth: mac ? 560 : .infinity, maxHeight: .infinity, alignment: .topLeading)
      .padding(.horizontal, Spacing.m16).padding(.top, mac ? 96 : Spacing.xxxl64).padding(.bottom, mac ? Spacing.xxl48 : Spacing.xl32)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

private struct StrakLijn: View {
  var body: some View { Rectangle().fill(MeloKleur.paar(0xEDEDF0, 0x38383A)).frame(height: 1) }
}

private struct StrakLidRij: View {
  let lid: StrakLid
  var pijl = false
  var body: some View {
    HStack(spacing: Spacing.m16) {
      StrakLetter(lid: lid, maat: 44)
      VStack(alignment: .leading, spacing: 0) {
        Text(lid.naam).font(.system(size: 17, weight: .semibold))
        Text(lid.jij ? L("Beheert het gezin", "Manages the family") : lid.volwassenGeworden ? L("18+ · eigen Melo Pro", "18+ · own Melo Pro")
             : lid.kind ? L("Kind · Melo Junior", "Child · Melo Junior") : L("Volwassene · Melo Pro", "Adult · Melo Pro"))
          .font(.system(size: 14)).foregroundStyle(K.grijs)
      }
      Spacer()
      if !lid.jij { Text(lid.kind ? L("Klaar", "Ready") : L("Uitgenodigd", "Invited")).font(.system(size: 14)).foregroundStyle(K.zacht) }
      if pijl { Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xC7C7CC, 0x636366)) }
    }
    .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.m16).contentShape(.rect)
  }
}

private struct StrakLetter: View {
  let lid: StrakLid
  var maat: CGFloat
  var body: some View {
    StrakFoto(nummer: lid.foto, maat: maat, eigen: lid.eigen)
  }
}

private struct StrakTerug: View {
  let actie: () -> Void
  /// Op de Mac staat terug linksboven in het venster (canvas v129), niet boven de kolom.
  var verborgen = false
  var body: some View {
    if !verborgen { knop }
  }
  private var knop: some View {
    Button(action: actie) {
      HStack(spacing: Spacing.xs4) { Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold)); Text(L("Gezin", "Family")) }
        .font(.system(size: 17, weight: .semibold)).contentShape(.rect)
    }
    .buttonStyle(.plain)
  }
}

private struct StrakKopje: View {
  let t: String
  var body: some View { Text(t.uppercased()).font(.system(size: 13, weight: .semibold)).foregroundStyle(K.zacht).tracking(0.2).padding(.horizontal, Spacing.xs4) }
}

private struct StrakSegment: View {
  let keuzes: [String]
  @Binding var gekozen: Int
  var body: some View {
    HStack(spacing: 0) {
      ForEach(keuzes.indices, id: \.self) { i in
        Button { withAnimation(Beweging.uit(0.2)) { gekozen = i } } label: {
          Text(keuzes[i]).font(.system(size: 15, weight: .semibold)).foregroundStyle(gekozen == i ? K.inkt : K.grijs)
            .frame(maxWidth: .infinity).frame(height: 38)
            .background { if gekozen == i { RoundedRectangle(cornerRadius: 10, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)).shadow(color: .black.opacity(0.12), radius: 2, y: 1) } }
            .contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityAddTraits(gekozen == i ? .isSelected : [])
      }
    }
    .padding(Spacing.xs4).background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(MeloKleur.paar(0xF2F2F7, 0x1C1C1E)))
  }
}

private struct StrakSchakelRij: View {
  let titel: String
  var uitleg: String? = nil
  @Binding var aan: Bool
  var body: some View {
    Toggle(isOn: $aan) {
      VStack(alignment: .leading, spacing: Spacing.xs4) {
        Text(titel).font(.system(size: 17))
        if let uitleg { Text(uitleg).font(.system(size: 14)).foregroundStyle(K.grijs) }
      }
    }
    .toggleStyle(.switch).tint(K.inkt)
    .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.s8).frame(minHeight: 56)
  }
}

private struct StrakGroep<Inhoud: View>: View {
  @ViewBuilder var inhoud: Inhoud
  var body: some View {
    VStack(spacing: 0) { inhoud }
      .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(K.lijn))
  }
}

/// Persoon (canvas v117): uitnodiging, tegoed deze maand, mag het gezin beheren, verwijderen met een tweede stap.
struct StrakPersoon: View {
  @Binding var lid: StrakLid
  var mac = false
  let melding: (String) -> Void
  let terug: () -> Void
  let weg: () -> Void
  let kiesFoto: () -> Void
  @State private var limiet = 0
  @State private var beheer = false
  @State private var zeker = false
  @State private var opnieuw = false
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.xl32) {
        StrakTerug(actie: terug, verborgen: mac)
        HStack(spacing: Spacing.m16) {
          StrakFotoKnop(lid: lid, actie: kiesFoto)
          VStack(alignment: .leading, spacing: Spacing.xs4) {
            Text(lid.naam).font(.system(size: 28, weight: .semibold)).tracking(-0.6)
            Text(L("Volwassene · Melo Pro", "Adult · Melo Pro")).font(.system(size: 15)).foregroundStyle(K.grijs)
          }
        }
        VStack(alignment: .leading, spacing: Spacing.s8) {
          StrakKopje(t: L("Uitnodiging", "Invite"))
          StrakGroep {
            HStack {
              VStack(alignment: .leading, spacing: Spacing.xs4) {
                Text(L("Uitgenodigd", "Invited")).font(.system(size: 17))
                Text(opnieuw ? L("Opnieuw klaargezet, vandaag", "Set up again, today") : L("Nog niet geaccepteerd", "Not accepted yet")).font(.system(size: 14)).foregroundStyle(K.grijs)
              }
              Spacer()
              if !opnieuw {
                Button(L("Stuur opnieuw", "Send again")) { opnieuw = true; melding(L("Testversie: er gaat geen uitnodiging weg", "Test version: no invite is sent")) }
                  .buttonStyle(.plain).font(.system(size: 15, weight: .semibold)).padding(.horizontal, Spacing.m16).frame(height: 36)
                  .overlay(Capsule().strokeBorder(K.lijn))
              }
            }
            .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.s8).frame(minHeight: 56)
          }
        }
        VStack(alignment: .leading, spacing: Spacing.s8) {
          StrakKopje(t: L("Tegoed", "Credit"))
          StrakGroep {
            VStack(alignment: .leading, spacing: Spacing.xs4) {
              Text(L("0 taken", "0 tasks")).font(.system(size: 34, weight: .semibold)).tracking(-0.8)
              Text(limiet == 0 ? L("Deze maand · geen limiet", "This month · no limit") : L("Deze maand · van \([0, 40, 80][limiet])", "This month · of \([0, 40, 80][limiet])"))
                .font(.system(size: 15)).foregroundStyle(K.grijs)
              Capsule().fill(MeloKleur.paar(0xEDEDF0, 0x38383A)).frame(height: 8).padding(.top, Spacing.s8)
            }
            .padding(Spacing.m16)
            StrakLijn()
            StrakKeuzeRij(titel: L("Maximaal per maand", "Maximum per month"), keuzes: [L("Geen limiet", "No limit"), L("40 taken", "40 tasks"), L("80 taken", "80 tasks")], gekozen: $limiet)
          }
        }
        VStack(alignment: .leading, spacing: Spacing.s8) {
          StrakKopje(t: L("Rol", "Role"))
          StrakGroep { StrakSchakelRij(titel: L("Mag het gezin beheren", "May manage the family"), uitleg: L("Leden toevoegen en tegoed instellen.", "Add members and set credit."), aan: $beheer) }
          Text(L("Je kan de chats van \(lid.naam) niet lezen. \(lid.naam) kan die van jou ook niet lezen.", "You can’t read \(lid.naam)’s chats. \(lid.naam) can’t read yours either."))
            .font(.system(size: 14)).foregroundStyle(K.grijs).padding(.horizontal, Spacing.xs4).fixedSize(horizontal: false, vertical: true)
        }
        if zeker {
          VStack(alignment: .leading, spacing: Spacing.m16) {
            Text(L("\(lid.naam) verliest Melo aan het einde van de maand. De chats blijven van \(lid.naam).", "\(lid.naam) loses Melo at the end of the month. The chats stay with \(lid.naam)."))
              .font(.system(size: 15)).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Spacing.s8) {
              Button(action: weg) {
                Text(L("Verwijder", "Remove")).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                  .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(Color(red: 0xD7 / 255, green: 0, blue: 0x15 / 255))).contentShape(Capsule())
              }
              .buttonStyle(.plain)
              Button(L("Annuleer", "Cancel")) { withAnimation(Beweging.uit(0.3)) { zeker = false } }
                .buttonStyle(.plain).font(.system(size: 15, weight: .semibold)).padding(.horizontal, Spacing.m16).frame(height: 48).overlay(Capsule().strokeBorder(K.lijn))
            }
          }
          .padding(Spacing.m16).background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.licht))
          .transition(Beweging.komt(.opacity.combined(with: .offset(y: 6))))
        } else {
          Button(L("Verwijder uit gezin", "Remove from family")) { withAnimation(Beweging.uit(0.3)) { zeker = true } }
            .buttonStyle(.plain).font(.system(size: 17, weight: .semibold)).foregroundStyle(Color(red: 0xD7 / 255, green: 0, blue: 0x15 / 255))
            .frame(maxWidth: .infinity).frame(height: 48)
        }
      }
      .modifier(StrakKolom(mac: mac))
    }
    .scrollIndicators(.never)
  }
}

/// Kind-instellingen (canvas v117): leeftijd, wat het kind mag, tijd per dag en bedtijd, weekoverzicht en een seintje.
struct StrakKindInstellingen: View {
  @Binding var lid: StrakLid
  var mac = false
  let terug: () -> Void
  let kiesFoto: () -> Void
  var weg: () -> Void = {}
  @State private var leeftijd = 1
  @State private var tijd = 1
  @State private var bedtijd = 2
  // Canvas v130: elke permissie is een keuze (0 = aan, behalve Zoeken: 0 = uit, 1 = alleen veilige sites).
  @State private var huiswerk = 0
  @State private var zoeken = 0
  @State private var geheugen = 0
  @State private var aantekeningen = 0
  @State private var uitgeklapt: Int?
  @State private var week = true
  @State private var sein = true
  @State private var praten = 0
  @State private var fotoSturen = 0
  @State private var pauze = 0
  @State private var tegoed = 1
  @State private var zeker = false
  @State private var gewijzigd = false
  private var aanTal: Int { [huiswerk, aantekeningen, praten, fotoSturen, geheugen].filter { $0 == 0 }.count + (zoeken == 1 ? 1 : 0) }
  private var tijdSamenvatting: String {
    pauze > 0 ? L("Op pauze", "Paused")
      : L("0 min vandaag · max \(["30 min", "1 uur", "2 uur", "geen limiet"][tijd])", "0 min today · max \(["30 min", "1 hour", "2 hours", "no limit"][tijd])")
  }
  private func klap(_ i: Int) { withAnimation(Beweging.kromme(0.2, 0.8, 0.2, 1, 0.35)) { uitgeklapt = uitgeklapt == i ? nil : i } }
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.xl32) {
        StrakTerug(actie: terug, verborgen: mac)
        HStack(spacing: Spacing.m16) {
          StrakFotoKnop(lid: lid, actie: kiesFoto)
          VStack(alignment: .leading, spacing: Spacing.xs4) {
            Text(lid.naam).font(.system(size: 28, weight: .semibold)).tracking(-0.6)
            Text(L("Kind · Melo Junior", "Child · Melo Junior")).font(.system(size: 15)).foregroundStyle(K.grijs)
          }
        }
        StrakGroep {
          StrakKeuzeRij(titel: L("Leeftijd", "Age"), keuzes: [L("6–9 jaar", "6–9 years"), L("10–12 jaar", "10–12 years"), L("13–17 jaar", "13–17 years")], gekozen: $leeftijd)
          StrakLijn().padding(.leading, 16)
          // De geboortedatum: op de 18e verjaardag krijgt je kind een eigen Pro en zie jij niets meer (30 nov).
          DatePicker(L("Geboren", "Born"), selection: Binding(get: { lid.geboren ?? Calendar.current.date(byAdding: .year, value: -10, to: Date())! }, set: { lid.geboren = $0 }),
                     in: ...Date(), displayedComponents: .date)
            .font(.system(size: 17)).padding(.horizontal, Spacing.m16).frame(minHeight: 52)
        }
        // Canvas v130 ("maak gwn 1 ding permissies hier en dan per ding een drop down menu die clean is"): twee rijen
        // die uitklappen, één tegelijk open.
        StrakGroep {
          StrakUitklap(titel: L("Permissies", "Permissions"), samenvatting: L("\(aanTal) van 6 aan", "\(aanTal) of 6 on"), open: uitgeklapt == 0) { klap(0) } inhoud: {
            StrakKeuzeRij(titel: L("Huiswerk", "Homework"), keuzes: [L("Uitleggen", "Explain"), L("Uit", "Off")], gekozen: $huiswerk,
                          uitleg: L("Legt uit, geeft niet het antwoord.", "Explains, doesn’t give the answer."))
            StrakLijn()
            StrakKeuzeRij(titel: L("Aantekeningen", "Notes"), keuzes: [L("Aan", "On"), L("Uit", "Off")], gekozen: $aantekeningen,
                          uitleg: L("Luistert mee bij lessen en online cursussen en maakt aantekeningen.", "Listens along in lessons and online courses and takes notes."))
            StrakLijn()
            StrakKeuzeRij(titel: L("Praten", "Talk"), keuzes: [L("Aan", "On"), L("Uit", "Off")], gekozen: $praten)
            StrakLijn()
            StrakKeuzeRij(titel: L("Foto sturen", "Send photos"), keuzes: [L("Aan", "On"), L("Uit", "Off")], gekozen: $fotoSturen)
            StrakLijn()
            StrakKeuzeRij(titel: L("Zoeken op internet", "Web search"), keuzes: [L("Uit", "Off"), L("Alleen veilige sites", "Safe sites only")], gekozen: $zoeken)
            StrakLijn()
            StrakKeuzeRij(titel: L("Geheugen", "Memory"), keuzes: [L("Aan", "On"), L("Uit", "Off")], gekozen: $geheugen,
                          uitleg: L("\(strakAssistent) mag dingen over \(lid.naam) onthouden. Dit blijft privé.", "\(strakAssistent) may remember things about \(lid.naam). This stays private."))
            Text(L("Mail, aankopen en links zijn altijd uit.", "Mail, purchases and links are always off.")).font(.system(size: 14)).foregroundStyle(K.grijs)
              .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.m16).frame(maxWidth: .infinity, alignment: .leading)
          }
          StrakLijn()
          StrakUitklap(titel: L("Tijd", "Time"), samenvatting: tijdSamenvatting, open: uitgeklapt == 1, balk: 0) { klap(1) } inhoud: {
            StrakWeekTijd(perDag: [L("30 min", "30 min"), L("1 uur", "1 hour"), L("2 uur", "2 hours"), L("geen limiet", "no limit")][tijd])
            StrakLijn()
            StrakKeuzeRij(titel: L("Per dag", "Per day"), keuzes: [L("30 min", "30 min"), L("1 uur", "1 hour"), L("2 uur", "2 hours"), L("Geen limiet", "No limit")], gekozen: $tijd)
            StrakLijn()
            StrakKeuzeRij(titel: L("Bedtijd", "Bedtime"), keuzes: [L("Geen", "None"), "19:00 – 7:00", "20:00 – 7:00", "21:00 – 7:00"], gekozen: $bedtijd)
            StrakLijn()
            StrakKeuzeRij(titel: L("Pauze", "Pause"), keuzes: [L("Niet", "No"), L("1 uur", "1 hour"), L("Tot morgen", "Until tomorrow")], gekozen: $pauze)
          }
        }
        VStack(alignment: .leading, spacing: Spacing.s8) {
          StrakKopje(t: L("Tegoed", "Credit"))
          StrakGroep {
            StrakKeuzeRij(titel: L("Maximaal per maand", "Maximum per month"), keuzes: [L("10 taken", "10 tasks"), L("20 taken", "20 tasks"), L("40 taken", "40 tasks")], gekozen: $tegoed)
          }
          Text(L("Uit het tegoed van het gezin. Deze maand 0 taken gebruikt.", "From the family’s credit. 0 tasks used this month.")).font(.system(size: 14)).foregroundStyle(K.grijs).padding(.horizontal, Spacing.xs4)
        }
        VStack(alignment: .leading, spacing: Spacing.s8) {
          StrakKopje(t: L("Voor jou", "For you"))
          StrakGroep {
            StrakSchakelRij(titel: L("Weekoverzicht", "Weekly summary"), uitleg: L("Elke zondag. Tijd en onderwerpen, niet de vragen.", "Every Sunday. Time and topics, not the questions."), aan: $week)
            StrakLijn()
            StrakSchakelRij(titel: L("Seintje als \(lid.naam) ergens mee zit", "A nudge if \(lid.naam) is struggling"), uitleg: L("Je krijgt alleen: Praat even met \(lid.naam).", "You only get: Talk to \(lid.naam) for a moment."), aan: $sein)
          }
        }
        if gewijzigd {
          Text(L("Bewaard. \(lid.naam) ziet wat je hebt ingesteld.", "Saved. \(lid.naam) sees what you set.")).font(.system(size: 14)).foregroundStyle(K.grijs)
            .frame(maxWidth: .infinity).transition(.opacity)
        }
        Text(L("Alleen ouders kunnen dit wijzigen, met Face ID of Touch ID.", "Only parents can change this, with Face ID or Touch ID.")).font(.system(size: 14)).foregroundStyle(K.grijs)
          .frame(maxWidth: .infinity)
        if zeker {
          VStack(alignment: .leading, spacing: Spacing.m16) {
            Text(L("Melo Junior stopt op de toestellen van \(lid.naam). De chats en aantekeningen van \(lid.naam) worden gewist.", "Melo Junior stops on \(lid.naam)’s devices. \(lid.naam)’s chats and notes are erased."))
              .font(.system(size: 15)).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Spacing.s8) {
              Button(action: weg) {
                Text(L("Verwijder", "Remove")).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                  .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(Color(red: 0xD7 / 255, green: 0, blue: 0x15 / 255))).contentShape(Capsule())
              }
              .buttonStyle(.plain)
              Button(L("Annuleer", "Cancel")) { withAnimation(Beweging.uit(0.3)) { zeker = false } }
                .buttonStyle(.plain).font(.system(size: 15, weight: .semibold)).padding(.horizontal, Spacing.m16).frame(height: 48).overlay(Capsule().strokeBorder(K.lijn))
            }
          }
          .padding(Spacing.m16).background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.licht))
          .transition(Beweging.komt(.opacity.combined(with: .offset(y: 6))))
        } else {
          Button(L("Verwijder uit gezin", "Remove from family")) { withAnimation(Beweging.uit(0.3)) { zeker = true } }
            .buttonStyle(.plain).font(.system(size: 17, weight: .semibold)).foregroundStyle(Color(red: 0xD7 / 255, green: 0, blue: 0x15 / 255))
            .frame(maxWidth: .infinity).frame(height: 48)
        }
      }
      .modifier(StrakKolom(mac: mac))
    }
    .scrollIndicators(.never)
    .onChange(of: [leeftijd, tijd, bedtijd, tegoed, huiswerk, aantekeningen, zoeken, praten, fotoSturen, geheugen, pauze]) { withAnimation(Beweging.snel) { gewijzigd = true } }
    .onChange(of: [week, sein]) { withAnimation(Beweging.snel) { gewijzigd = true } }
  }
}

/// Nodig iemand uit (canvas v117): zes plekken, volwassene via een link of je contacten, een kind met een naam.
/// In de testversie leest Melo je contacten niet en gaat er geen uitnodiging weg; een volwassene voeg je toe met een naam.
struct StrakUitnodigen: View {
  let leden: [StrakLid]
  var mac = false
  let melding: (String) -> Void
  let terug: () -> Void
  let voegToe: (StrakLid) -> Void
  @State private var soort = 0
  @State private var naam = ""
  var body: some View {
    let vrij = 6 - leden.count
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.xl32) {
        StrakTerug(actie: terug, verborgen: mac)
        VStack(alignment: .leading, spacing: Spacing.m16) {
          Text(L("Nodig iemand uit", "Invite someone")).font(.system(size: 28, weight: .semibold)).tracking(-0.6).accessibilityAddTraits(.isHeader)
          HStack(spacing: Spacing.s8) {
            ForEach(0..<6, id: \.self) { i in
              if i < leden.count {
                StrakFoto(nummer: leden[i].foto, maat: 40, eigen: leden[i].eigen)
              } else {
                Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [3])).foregroundStyle(MeloKleur.paar(0xC7C7CC, 0x636366)).frame(width: 40, height: 40)
              }
            }
          }
          Text(vrij == 0 ? L("Je gezin is vol.", "Your family is full.") : L("Nog \(vrij) \(vrij == 1 ? "plek" : "plekken"). Iedereen krijgt een eigen profiel.", "\(vrij) spots left. Everyone gets their own profile."))
            .font(.system(size: 15)).foregroundStyle(K.grijs)
        }
        StrakSegment(keuzes: [L("Volwassene", "Adult"), L("Kind", "Child")], gekozen: $soort)
        if soort == 0 {
          VStack(alignment: .leading, spacing: Spacing.m16) {
            StrakGroep {
              Button { melding(L("Testversie: nog geen link", "Test version: no link yet")) } label: {
                HStack(spacing: Spacing.m16) {
                  Image(systemName: "link").font(.system(size: 16, weight: .medium)).frame(width: 44, height: 44).overlay(Circle().strokeBorder(K.lijn))
                  Text(L("Deel een link", "Share a link")).font(.system(size: 17, weight: .semibold))
                  Spacer()
                  Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xC7C7CC, 0x636366))
                }
                .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.s8).contentShape(.rect)
              }
              .buttonStyle(.plain)
            }
            naamVeld
            Text(L("Diegene krijgt alles van Pro: een eigen profiel, eigen chats en eigen koppelingen. Jullie delen één tegoed. De uitnodiging gaat via Delen met gezin van Apple.", "They get everything in Pro: their own profile, chats and connections. You share one credit. The invite goes through Apple Family Sharing."))
              .font(.system(size: 14)).foregroundStyle(K.grijs).padding(.horizontal, Spacing.xs4).fixedSize(horizontal: false, vertical: true)
            knop(L("Nodig uit", "Invite"), kind: false)
          }
          .transition(.opacity)
        } else {
          VStack(alignment: .leading, spacing: Spacing.m16) {
            naamVeld
            Text(L("Heeft je kind geen iPhone? Dan bevestig jij op jouw iPhone als je kind Melo opent.", "No iPhone for your child? Then you confirm on your iPhone when your child opens Melo."))
              .font(.system(size: 14)).foregroundStyle(K.grijs).padding(.horizontal, Spacing.xs4).fixedSize(horizontal: false, vertical: true)
            knop(L("Voeg toe en stel in", "Add and set up"), kind: true)
          }
          .transition(.opacity)
        }
      }
      .modifier(StrakKolom(mac: mac))
    }
    .scrollIndicators(.never)
  }

  private var naamVeld: some View {
    TextField(L("Naam", "Name"), text: $naam).textFieldStyle(.plain).font(.system(size: 17))
      .padding(.horizontal, Spacing.m16).frame(height: 52)
      .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(K.lijn))
  }

  private func knop(_ titel: String, kind: Bool) -> some View {
    let n = naam.trimmingCharacters(in: .whitespacesAndNewlines)
    return Button {
      guard !n.isEmpty, leden.count < 6 else { return }
      if !kind { melding(L("Testversie: \(n) staat erbij, er gaat geen uitnodiging weg", "Test version: \(n) is added, no invite is sent")) }
      voegToe(StrakLid(naam: n, kind: kind))
    } label: {
      Text(titel).font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
        .frame(maxWidth: .infinity).frame(height: 56).background(Capsule().fill(K.inkt.opacity(n.isEmpty ? 0.3 : 1))).contentShape(Capsule())
    }
    .buttonStyle(.plain).disabled(n.isEmpty || leden.count >= 6)
  }
}

/// Wie ben jij? Op een gedeelde iPad of Mac: ronde letters, geen kleuren. Een profiel bevestig je op je eigen iPhone met
/// Face ID; een kind bevestigt op de iPhone van de ouder. In de testversie alleen de schermen.
struct StrakWieBenJij: View {
  let leden: [StrakLid]
  var mac = false
  let klaar: () -> Void
  @State private var wie: StrakLid?
  @State private var juniorOpen = false
  @State private var bevestigd = false
  @State private var fout: String?
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  var body: some View {
    VStack(spacing: 0) {
      if !juniorOpen { Spacer() }
      if let w = wie, w.kind, juniorOpen {
        StrakJuniorStart(lid: w, mac: mac, klaar: klaar, wissel: { withAnimation(Beweging.uit(0.3)) { juniorOpen = false; wie = nil } }).transition(.opacity)
      } else if let w = wie, w.kind {
        StrakJuniorWacht(lid: w, ouder: ouder, mac: mac, ja: { withAnimation(Beweging.uit(0.35)) { juniorOpen = true } },
                         nee: { withAnimation(Beweging.uit(0.3)) { wie = nil } })
          .transition(Beweging.komt(.opacity.combined(with: .offset(y: 6))))
      } else if let w = wie, bevestigd {
        // Canvas v129: bevestigd, dan door naar Start.
        VStack(spacing: Spacing.m16) {
          Image(systemName: "checkmark").font(.system(size: 30, weight: .bold)).foregroundStyle(.white)
            .frame(width: 72, height: 72).background(Circle().fill(Color(red: 0x34 / 255, green: 0xC7 / 255, blue: 0x59 / 255)))
          Text(L("Jij bent het. Daar gaan we!", "It’s you. Here we go!")).font(.system(size: 24, weight: .semibold)).tracking(-0.6)
          StrakFoto(nummer: w.foto, maat: 44, eigen: w.eigen).padding(.top, Spacing.xs4)
        }
        .transition(Beweging.komt(.opacity.combined(with: .offset(y: 6))))
        .task { try? await Task.sleep(for: .seconds(1.2)); klaar() }
      } else if let w = wie {
        // Canvas v129: eerst bevestigen. Face ID en Touch ID weten niet wiens vinger of gezicht het is; daarom bevestigt de
        // eigenaar van dit toestel op dit toestel, en iemand anders op de eigen iPhone (besluit 28 nov).
        VStack(spacing: Spacing.m16) {
          StrakFoto(nummer: w.foto, maat: 88, eigen: w.eigen)
          Text(L("Hoi \(w.naam)", "Hi \(w.naam)")).font(.system(size: 24, weight: .semibold)).tracking(-0.6)
          if w.jij {
            Image(systemName: mac ? "touchid" : "faceid").font(.system(size: 40, weight: .light)).padding(.top, Spacing.xs4)
            Text(mac ? L("Leg je vinger op Touch ID.", "Place your finger on Touch ID.") : L("Bevestig met Face ID.", "Confirm with Face ID."))
              .font(.system(size: 17)).foregroundStyle(K.grijs).multilineTextAlignment(.center)
            if let fout { Text(fout).font(.system(size: 14)).foregroundStyle(Color(red: 0xD7 / 255, green: 0, blue: 0x15 / 255)) }
            Button(L("Probeer opnieuw", "Try again")) { bevestigEigenaar(w) }
              .buttonStyle(.plain).font(.system(size: 15, weight: .semibold)).padding(Spacing.s8)
          } else {
            ProgressView().controlSize(.regular).tint(K.inkt)
            Text(L("Kijk op je eigen iPhone en bevestig met Face ID.", "Check your own iPhone and confirm with Face ID."))
              .font(.system(size: 17)).foregroundStyle(K.grijs).multilineTextAlignment(.center)
            Button(L("Testversie: \(w.naam) zei ja", "Test version: \(w.naam) said yes")) { withAnimation(Beweging.uit(0.3)) { bevestigd = true } }
              .buttonStyle(.plain).font(.system(size: 13)).foregroundStyle(K.zacht).padding(.top, Spacing.s8)
          }
          Button(L("Ik ben iemand anders", "I’m someone else")) { withAnimation(Beweging.uit(0.3)) { wie = nil; fout = nil } }
            .buttonStyle(.plain).font(.system(size: 15, weight: .semibold)).padding(Spacing.s8)
        }
        .transition(Beweging.komt(.opacity.combined(with: .offset(y: 6))))
        .task(id: w.id) { if w.jij { bevestigEigenaar(w) } }
      } else {
        VStack(spacing: Spacing.xxl48) {
          Text(L("Wie ben jij?", "Who are you?")).font(.system(size: mac ? 40 : 30, weight: .semibold)).tracking(-0.8).accessibilityAddTraits(.isHeader)
          HStack(alignment: .top, spacing: Spacing.xl32) {
            ForEach(leden) { l in
              Button { withAnimation(Beweging.uit(0.3)) { wie = l } } label: {
                VStack(spacing: Spacing.m16) {
                  StrakFoto(nummer: l.foto, maat: 88, eigen: l.eigen)
                  Text(l.naam).font(.system(size: 17, weight: .semibold))
                  Text(l.kind ? "Junior" : " ").font(.system(size: 13)).foregroundStyle(K.zacht).padding(.top, -8)
                }
                .contentShape(.rect)
              }
              .buttonStyle(StrakIndrukKnop())
            }
          }
        }
        .transition(.opacity)
      }
      if !juniorOpen {
        Spacer()
        Button(L("Testversie: verder zonder bevestigen", "Test version: continue without confirming"), action: klaar)
          .buttonStyle(.plain).font(.system(size: 13)).foregroundStyle(K.zacht).padding(.bottom, Spacing.xl32)
      }
    }
    .foregroundStyle(K.inkt)
    .padding(.horizontal, juniorOpen && mac ? 0 : 16)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
  /// De eigenaar van dit toestel bevestigt met Touch ID (Mac) of Face ID, met de code als terugval.
  private func bevestigEigenaar(_ w: StrakLid) {
    fout = nil
    let c = LAContext()
    var e: NSError?
    guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else {
      fout = L("Dit toestel kan niet bevestigen.", "This device can’t confirm."); return
    }
    c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: L("Bevestig dat jij \(w.naam) bent.", "Confirm that you’re \(w.naam).")) { ok, _ in
      Task { @MainActor in
        if ok { withAnimation(Beweging.uit(0.3)) { bevestigd = true } }
        else { fout = L("Niet bevestigd.", "Not confirmed.") }
      }
    }
  }

  private var ouder: String { leden.first(where: \.jij)?.naam ?? L("je ouder", "your parent") }
}

// MARK: - Abonnement (zoals Notion)

struct StrakPlanKeuze: View {
  /// Per jaar betalen (29 nov: nog open bij de maker, 28 nov "per jaar kan je niet betalen"). Op false: alleen per maand.
  /// Canvas v146: bij de start alleen per maand (het jaarproduct blijft in App Store Connect, de app biedt het niet aan).
  static let metJaar = false
  var mac = false
  /// Het plan dat op Kies je plan is aangetikt (0 Pro, 1 Ultra, 2 Family).
  var begin = 0
  /// Het kruisje rechtsboven (alleen iPhone): verder zonder abonnement.
  var sluit: (() -> Void)? = nil
  /// Family (canvas v173): eerst de gezinsonboarding, betalen daarna. Nil: gewoon verder.
  var gezin: ((String, String, String) -> Void)? = nil
  /// Naam ("Pro"), prijs ("€99,99") en "per jaar" of "per maand".
  let verder: (String, String, String) -> Void
  @State private var plan = -1
  @State private var herstelMelding: String?
  @State private var jaar = StrakPlanKeuze.metJaar
  @Environment(\.accessibilityReduceMotion) private var minderBeweging

  private struct Plan { let naam, wie, v1, s1, v2, v3, maand, jaar: String }
  private var plannen: [Plan] {
    [Plan(naam: "Pro", wie: L("Voor 1 persoon", "For 1 person"),
          v1: L("Melo doet taken voor je", "Melo does tasks for you"), s1: L("Mail, agenda en bestanden", "Mail, calendar and files"),
          v2: L("Wij kunnen niet lezen wat je vraagt", "We can’t read what you ask"), v3: L("Opzeggen kan altijd", "Cancel anytime"),
          maand: "€9,99", jaar: "€99,99"),
     Plan(naam: "Ultra", wie: L("3 keer zoveel taken", "3 times as many tasks"),
          v1: L("Alles van Pro", "Everything in Pro"), s1: L("Plus de slimste AI voor moeilijke vragen", "Plus the smartest AI for hard questions"),
          v2: L("Ongeveer 3 keer zoveel taken", "About 3 times as many tasks"), v3: L("Wij kunnen niet lezen wat je vraagt", "We can’t read what you ask"),
          maand: "€24,99", jaar: "€249,99"),
     // 29 nov ("6 gebruikers 9,99 voor 5 en 1 gebruiker cadeau"): €49,99 voor 6 personen, de zesde gratis.
     Plan(naam: "Family", wie: L("6 personen, 1 gratis", "6 people, 1 free"),
          v1: L("Alles van Pro voor iedereen", "Everything in Pro for everyone"), s1: L("5 keer €9,99, de zesde is gratis", "5 times €9.99, the sixth is free"),
          v2: L("Iedereen een eigen profiel", "Everyone their own profile"), v3: L("Melo Junior voor kinderen", "Melo Junior for kids"),
          maand: "€49,99", jaar: "€499,99")]
  }

  // Canvas v169 (29 nov: "oke zet in de app"): geen tabs en geen zwevende kaart meer. Een fotocollage rond het venster
  // (Mac: aan de randen, iPhone: een mozaïek bovenaan) die zacht opkomt, drie fototegels naast elkaar, en daaronder wat je
  // vandaag betaalt. Alleen per maand.
  @State private var fotosZicht = false
  @ObservedObject private var scherven = StrakScherven.gedeeld
  /// Kwam dit scherm uit de wolktegel (canvas v180)? Dan komt de kolom pas op 0,55 s na de tik.
  @State private var uitScherven = StrakScherven.gedeeld.actief
  @State private var kolomZicht = !StrakScherven.gedeeld.actief
  static let collage = ["KoppelMail", "Profiel3", "KoppelAgenda", "Profiel7", "Junior2", "KoppelBestanden", "Profiel10", "KoppelNotities", "Profiel5", "Junior4", "BetaalFoto", "Profiel1"]
  private var eindProef: Date { Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date() }
  private var seintje: Date { Calendar.current.date(byAdding: .day, value: 6, to: Date()) ?? Date() }
  private func dag(_ d: Date) -> String { d.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: MeloTaal.nu == .nl ? "nl_NL" : "en_GB"))) }

  // Canvas v173 (29 nov: "als je op pro klikt meteen naar betalen gaan, ook bij de andere, behalve family"): één
  // planscherm, drie grote fototegels, één tik doet de volgende stap. Geen Vandaag/Vanaf en geen aparte knop meer.
  var body: some View {
    ZStack {
      collage
      VStack(alignment: .leading, spacing: 0) {
        if let sluit, !mac {
          HStack {
            Spacer()
            Button(action: sluit) { Image(systemName: "xmark").font(.system(size: 17, weight: .semibold)).foregroundStyle(K.zacht).frame(width: 36, height: 36) }
              .buttonStyle(.plain).accessibilityLabel(L("Sluiten", "Close"))
          }
        }
        if mac { Spacer(minLength: 0) } else { Spacer().frame(height: 150) }
        KeuzeKop(kop: L("Kies je plan", "Choose your plan"), onder: L("7 dagen gratis", "7 days free"), mac: mac)
        let tegels = Group {
          ForEach(plannen.indices, id: \.self) { i in
            GroteTegel(kop: plannen[i].naam, zin: plannen[i].wie, slot: L("\(plannen[i].maand) per maand", "\(plannen[i].maand.replacingOccurrences(of: ",", with: ".")) a month"),
                       kleur: Color(hex: 0xECECEF), foto: ["PlanPro", "PlanUltra", "PlanFamily"][i], fotoHeel: !mac, licht: true, hoog: mac ? 300 : 168, mac: mac) { kies(i) }
          }
        }
        Group { if mac { HStack(spacing: Spacing.m16) { tegels } } else { VStack(spacing: Spacing.s8) { tegels } } }
          .padding(.top, mac ? Spacing.xl32 : Spacing.l24)
        // 2 dec (screenshot "veel te cluttered hieronder"): de links op één rustige regel. Op de iPhone rechts naast de
        // ronde terugknop (56 punten, linksonder), op dezelfde hoogte, zodat niets meer over elkaar valt. De regel
        // "Testversie: er wordt niets afgeschreven" is weg: die stond er ook in de App Store-versie.
        if mac {
          HStack(spacing: Spacing.l24) { links }
            .font(.system(size: 13)).foregroundStyle(K.grijs).frame(maxWidth: .infinity).padding(.top, Spacing.m16)
          Spacer(minLength: 0)
        } else {
          Spacer(minLength: Spacing.m16)
          HStack(spacing: Spacing.m16) { Spacer(minLength: 64); links }
            .font(.system(size: 13)).foregroundStyle(K.grijs).lineLimit(1).minimumScaleFactor(0.8).frame(height: 56)
        }
        if let herstelMelding {
          Text(herstelMelding).font(.system(size: 13)).foregroundStyle(K.grijs).frame(maxWidth: .infinity, alignment: mac ? .center : .trailing)
        }
      }
      .opacity(kolomZicht ? 1 : 0).offset(y: kolomZicht || minderBeweging ? 0 : 10)
      .foregroundStyle(K.inkt)
      .frame(maxWidth: mac ? 880 : .infinity)
      // Op de Mac tussen de foto's aan de randen (150 punten breed), nooit eroverheen.
      .padding(.horizontal, mac ? 176 : Spacing.m16).padding(.top, mac ? Spacing.xxl48 : Spacing.s8).padding(.bottom, mac ? Spacing.l24 : Spacing.m16)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .onAppear {
      withAnimation(minderBeweging ? Beweging.uit(0.2) : Beweging.uit(0.9).delay(0.1)) { fotosZicht = true }
      // Canvas v180: dit scherm staat er op 0,3 s na de tik; de kolom komt op 0,55 s, 10 punten omhoog in 0,45 s.
      if !kolomZicht { withAnimation(Beweging.uit(0.45 * StrakScherven.traag).delay(0.25 * StrakScherven.traag)) { kolomZicht = true } }
    }
  }

  /// Pro of Ultra: meteen naar betalen. Family: eerst wie erbij hoort, betalen daarna.
  private func kies(_ i: Int) {
    plan = i
    let p = plannen[i]
    if i == 2, let gezin { gezin(p.naam, p.maand, L("per maand", "per month")) } else { verder(p.naam, p.maand, L("per maand", "per month")) }
  }

  /// De foto's rond het venster. Elke foto komt zacht op, iets na de vorige.
  @ViewBuilder private var collage: some View {
    GeometryReader { g in
      let fotos = Self.collage
      let plekken = StrakCollage.plekken(g.size, mac: mac)
      ZStack(alignment: .topLeading) {
        ForEach(plekken.indices, id: \.self) { i in
          foto(fotos[i], i, maat: plekken[i].size).position(x: plekken[i].midX, y: plekken[i].midY)
        }
      }
      .mask { if mac { Color.black } else { LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom) } }
    }
    .allowsHitTesting(false).accessibilityHidden(true)
  }
  private func foto(_ naam: String, _ i: Int, maat: CGSize) -> some View {
    // Kwam je via de wolktegel (StrakScherven), dan liggen de stukken al op hun plek: die foto's staan er meteen, zonder eigen
    // animatie; de rest komt zacht op.
    let doorStuk = uitScherven && i < StrakScherven.aantal(mac: mac)
    // 2 dec (screenshot "links boven is hier niet goed"): eerst de maat, dan knippen. Zonder frame vóór clipped() bleef een
    // vierkante foto (camera, cactus) zo hoog als hij breed is en lag hij over de foto erboven.
    return StrakFotoVoorraad.beeld(naam).resizable().scaledToFill().frame(width: maat.width, height: maat.height).clipped()
      .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
      .opacity(doorStuk ? (scherven.actief ? 0 : 1) : (fotosZicht ? 1 : 0)).scaleEffect(doorStuk || fotosZicht || minderBeweging ? 1 : 0.97)
      .animation(doorStuk || minderBeweging ? nil : Beweging.uit(0.8).delay(Double(i) * 0.06), value: fotosZicht)
  }

  private var gekozen: Int { plan < 0 ? begin : plan }

  @ViewBuilder private var links: some View {
    // Herstel aankoop deed niets (alleen tekst); nu echt (App Review 3.1.1). Gelukt: door, zoals na kopen.
    Button(L("Herstel aankoop", "Restore purchase")) {
      Task {
        let s = await KluisToegang.herstel()
        if s == .ok { herstelMelding = nil; sluit?() } else { herstelMelding = KluisToegang.klaarTekst(s, plan: "Pro", testFlight: false).regel }
      }
    }
    .buttonStyle(.plain).foregroundStyle(K.grijs)
    Link(destination: URL(string: "https://kamelo.eu/terms")!) { Text(L("Voorwaarden", "Terms")) }.foregroundStyle(K.grijs)
    Link(destination: URL(string: "https://kamelo.eu/privacy")!) { Text("Privacy") }.foregroundStyle(K.grijs)
  }

  private func vink(_ t: String, onder: String? = nil) -> some View {
    HStack(alignment: .top, spacing: Spacing.s8) {
      Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).frame(width: 18).padding(.top, Spacing.xs4)
      VStack(alignment: .leading, spacing: 0) {
        Text(t).font(.system(size: 16))
        if let onder { Text(onder).font(.system(size: 14)).foregroundStyle(K.grijs) }
      }
    }
  }

  private func prijs(_ bedrag: String, _ per: String, aan: Bool, _ kies: @escaping () -> Void) -> some View {
    Button { withAnimation(Beweging.uit(0.15)) { kies() } } label: {
      VStack(alignment: .leading, spacing: Spacing.xs4) {
        Text(bedrag).font(.system(size: 22, weight: .semibold)).tracking(-0.3)
        Text(per).font(.system(size: 14)).foregroundStyle(K.grijs)
      }
      .padding(.horizontal, Spacing.m16).frame(maxWidth: .infinity, alignment: .leading).frame(height: 76)
      .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)))
      .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(aan ? K.inkt : K.lijn, lineWidth: aan ? 2 : 1))
      .contentShape(.rect(cornerRadius: 14))
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(aan ? .isSelected : [])
  }
}

/// Drie korte streepjes, zoals een klein sterretje dat opvalt (canvas: "spark lines").
private struct SparkStreepjes: Shape {
  func path(in r: CGRect) -> Path {
    let s = r.width / 26
    var p = Path()
    p.move(to: CGPoint(x: 4 * s, y: 12 * s)); p.addLine(to: CGPoint(x: 9 * s, y: 14 * s))
    p.move(to: CGPoint(x: 10 * s, y: 3 * s)); p.addLine(to: CGPoint(x: 12 * s, y: 9 * s))
    p.move(to: CGPoint(x: 19 * s, y: 2 * s)); p.addLine(to: CGPoint(x: 18 * s, y: 8 * s))
    return p
  }
}

/// Een keuze als rij (canvas v121, zoals Instellingen van Apple): "Titel · waarde >"; een tik klapt de lijst eronder open,
/// met een vinkje bij je keuze.
/// Een keuzeblad (canvas v131): de rij vraagt het aan, Gezin tekent het bovenop alles.
struct StrakBlad: Identifiable {
  let id = UUID()
  let titel: String
  let keuzes: [String]
  let gekozen: Int
  let kies: (Int) -> Void
}
private struct StrakBladKey: EnvironmentKey { nonisolated(unsafe) static let defaultValue: ((StrakBlad) -> Void)? = nil }
extension EnvironmentValues {
  var strakBlad: ((StrakBlad) -> Void)? { get { self[StrakBladKey.self] } set { self[StrakBladKey.self] = newValue } }
}

/// Het blad zelf: op de iPhone van onderen met ronde hoeken, op de Mac een kaart van 400 breed in het midden. Een grijze laag
/// erachter; een tik ernaast sluit het.
struct StrakBladLaag: View {
  let blad: StrakBlad
  var mac = false
  let sluit: () -> Void
  var body: some View {
    ZStack(alignment: mac ? .center : .bottom) {
      Color.black.opacity(0.3).ignoresSafeArea().onTapGesture(perform: sluit)
        .accessibilityLabel(L("Sluit", "Close")).accessibilityAddTraits(.isButton)
      VStack(alignment: .leading, spacing: 0) {
        Text(blad.titel).font(.system(size: 13, weight: .semibold)).foregroundStyle(K.grijs)
          .padding(.horizontal, Spacing.l24).padding(.top, Spacing.m16).padding(.bottom, Spacing.s8)
        ForEach(blad.keuzes.indices, id: \.self) { i in
          Button { blad.kies(i); sluit() } label: {
            HStack {
              Text(blad.keuzes[i]).font(.system(size: 17))
              Spacer()
              if i == blad.gekozen { Image(systemName: "checkmark").font(.system(size: 15, weight: .semibold)) }
            }
            .padding(.horizontal, Spacing.l24).frame(height: 52).contentShape(.rect)
          }
          .buttonStyle(.plain)
          .accessibilityAddTraits(i == blad.gekozen ? .isSelected : [])
          if i < blad.keuzes.count - 1 { StrakLijn().padding(.leading, Spacing.l24) }
        }
      }
      .padding(.bottom, mac ? Spacing.s8 : Spacing.xl32)
      .foregroundStyle(K.inkt)
      .frame(maxWidth: mac ? 400 : .infinity)
      .background(UnevenRoundedRectangle(topLeadingRadius: 24, bottomLeadingRadius: mac ? 24 : 0, bottomTrailingRadius: mac ? 24 : 0, topTrailingRadius: 24, style: .continuous)
        .fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)).shadow(color: .black.opacity(0.15), radius: 30, y: 10))
      .transition(Beweging.komt(mac ? .opacity.combined(with: .scale(scale: 0.97)) : .move(edge: .bottom)))
    }
    .ignoresSafeArea(edges: mac ? [] : .bottom)
  }
}

private struct StrakKeuzeRij: View {
  let titel: String
  let keuzes: [String]
  @Binding var gekozen: Int
  var uitleg: String? = nil
  @State private var open = false
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  @Environment(\.strakBlad) private var toonBlad
  var body: some View {
    VStack(spacing: 0) {
      Button {
        if let toonBlad { toonBlad(StrakBlad(titel: titel, keuzes: keuzes, gekozen: gekozen) { gekozen = $0 }); return }
        withAnimation(minderBeweging ? nil : Beweging.kromme(0.2, 0.8, 0.2, 1, 0.35)) { open.toggle() }
      } label: {
        HStack(spacing: Spacing.s8) {
          VStack(alignment: .leading, spacing: Spacing.xs4) {
            Text(titel).font(.system(size: 17))
            if let uitleg { Text(uitleg).font(.system(size: 14)).foregroundStyle(K.grijs).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
          }
          Spacer()
          Text(keuzes[gekozen]).font(.system(size: 17)).foregroundStyle(K.grijs)
          Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xC7C7CC, 0x636366))
            .rotationEffect(.degrees(open ? 90 : 0))
        }
        .padding(.horizontal, Spacing.m16).padding(.vertical, uitleg == nil ? 0 : Spacing.s8).frame(minHeight: 56).contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityValue(keuzes[gekozen])
      if open {
        VStack(spacing: 0) {
          ForEach(keuzes.indices, id: \.self) { i in
            StrakLijn().padding(.leading, 16)
            Button {
              gekozen = i
              withAnimation(minderBeweging ? nil : Beweging.kromme(0.2, 0.8, 0.2, 1, 0.35)) { open = false }
            } label: {
              HStack {
                Text(keuzes[i]).font(.system(size: 17))
                Spacer()
                if i == gekozen { Image(systemName: "checkmark").font(.system(size: 15, weight: .semibold)) }
              }
              .padding(.leading, Spacing.xl32).padding(.trailing, Spacing.m16).frame(minHeight: 48).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(i == gekozen ? .isSelected : [])
          }
        }
        .transition(.opacity)
      }
    }
  }
}

/// Tijd deze week (canvas v121, zoals Tijdbeheer van Instagram): een groot getal voor vandaag en een staafje per dag,
/// vandaag zwart. De testversie meet nog niets, dus alles staat op 0.
private struct StrakWeekTijd: View {
  let perDag: String
  var body: some View {
    let vandaag = (Calendar.current.component(.weekday, from: Date()) + 5) % 7
    VStack(alignment: .leading, spacing: Spacing.xs4) {
      Text("0 min").font(.system(size: 34, weight: .semibold)).tracking(-0.8)
      Text(L("Vandaag, van \(perDag) per dag", "Today, of \(perDag) per day")).font(.system(size: 15)).foregroundStyle(K.grijs)
      HStack(alignment: .bottom, spacing: Spacing.s8) {
        ForEach(0..<7, id: \.self) { d in
          VStack(spacing: Spacing.s8) {
            Capsule().fill(d == vandaag ? K.inkt : MeloKleur.paar(0xEDEDF0, 0x38383A)).frame(height: 4)
            Text([L("ma", "M"), L("di", "T"), L("wo", "W"), L("do", "T"), L("vr", "F"), L("za", "S"), L("zo", "S")][d])
              .font(.system(size: 12, weight: d == vandaag ? .semibold : .regular)).foregroundStyle(d == vandaag ? K.inkt : K.zacht)
          }
          .frame(maxWidth: .infinity)
        }
      }
      .frame(height: 64, alignment: .bottom).padding(.top, Spacing.s8)
      Text(L("Testversie: Melo meet nog geen tijd.", "Test version: Melo doesn’t measure time yet.")).font(.system(size: 12)).foregroundStyle(K.zacht)
    }
    .padding(Spacing.m16)
    .accessibilityElement(children: .combine)
  }
}

/// Een profielfoto (canvas v122): een eigen set van 12, één ding op een effen kleur, met ronde hoeken zoals Netflix.
struct StrakFoto: View {
  let nummer: Int
  var maat: CGFloat
  var eigen: Data? = nil
  var body: some View {
    beeld.resizable().scaledToFill().frame(width: maat, height: maat)
      .clipShape(RoundedRectangle(cornerRadius: maat * 0.22, style: .continuous))
      .accessibilityHidden(true)
  }
  private var beeld: Image {
#if os(macOS)
    if let eigen, let p = NSImage(data: eigen) { return Image(nsImage: p) }
#else
    if let eigen, let p = UIImage(data: eigen) { return Image(uiImage: p) }
#endif
    return Image("Profiel\(min(max(nummer, 1), 12))")
  }
}

/// De foto bovenaan Persoon en Kind-instellingen, met een potloodje: een tik opent Kies een foto.
private struct StrakFotoKnop: View {
  let lid: StrakLid
  let actie: () -> Void
  var body: some View {
    Button(action: actie) {
      StrakFoto(nummer: lid.foto, maat: 64, eigen: lid.eigen)
        .overlay(alignment: .bottomTrailing) {
          Image(systemName: "pencil").font(.system(size: 11, weight: .bold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
            .frame(width: 24, height: 24).background(Circle().fill(K.inkt)).overlay(Circle().strokeBorder(MeloKleur.paar(0xFFFFFF, 0x1C1C1E), lineWidth: 2))
            .offset(x: 6, y: 6)
        }
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("Kies een foto voor \(lid.naam)", "Choose a picture for \(lid.naam)"))
  }
}

/// Kies een foto (canvas v122/v123): de gekozen foto groot bovenaan, daaronder de 12 foto's (iPhone 4 per rij, Mac 6) met
/// een zwarte ring om je keuze. De eerste plek heeft een camera: daar kies je een eigen foto met de fotokiezer van het systeem.
struct StrakFotoKiezer: View {
  @Binding var foto: Int
  @Binding var eigen: Data?
  var mac = false
  @State private var keuze: PhotosPickerItem?
  var body: some View {
    let maat: CGFloat = mac ? 72 : 64
    VStack(spacing: Spacing.l24) {
      StrakFoto(nummer: foto, maat: mac ? 140 : 128, eigen: eigen).frame(maxWidth: .infinity)
        .animation(Beweging.uit(0.2), value: foto)
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.m16), count: mac ? 7 : 4), spacing: Spacing.m16) {
        PhotosPicker(selection: $keuze, matching: .images) {
          Image(systemName: "camera").font(.system(size: 20, weight: .medium)).foregroundStyle(K.inkt)
            .frame(width: maat, height: maat)
            .background(RoundedRectangle(cornerRadius: maat * 0.22, style: .continuous).fill(MeloKleur.paar(0xF2F2F7, 0x1C1C1E)))
            .padding(Spacing.xs4)
            .overlay(RoundedRectangle(cornerRadius: maat * 0.22 + 4, style: .continuous).strokeBorder(eigen != nil ? K.inkt : .clear, lineWidth: 3))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Kies een eigen foto", "Choose your own picture"))
        ForEach(1...12, id: \.self) { n in
          let aan = eigen == nil && foto == n
          Button { eigen = nil; foto = n } label: {
            StrakFoto(nummer: n, maat: maat).padding(Spacing.xs4)
              .overlay(RoundedRectangle(cornerRadius: maat * 0.22 + 4, style: .continuous).strokeBorder(aan ? K.inkt : .clear, lineWidth: 3))
              .contentShape(.rect)
          }
          .buttonStyle(.plain)
          .accessibilityLabel(L("Foto \(n)", "Picture \(n)"))
          .accessibilityAddTraits(aan ? .isSelected : [])
        }
      }
    }
    .onChange(of: keuze) {
      guard let k = keuze else { return }
      Task { if let d = try? await k.loadTransferable(type: Data.self) { withAnimation(Beweging.uit(0.2)) { eigen = StrakFotoKiezer.klein(d) } } }
    }
  }

  /// Een vierkant van 512 punten, zodat een foto van 12 MB niet in het geheugen blijft.
  static func klein(_ d: Data) -> Data {
#if os(macOS)
    guard let b = NSImage(data: d), let cg = b.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return d }
#else
    guard let b = UIImage(data: d), let cg = b.cgImage else { return d }
#endif
    let z = min(cg.width, cg.height)
    guard let vierkant = cg.cropping(to: CGRect(x: (cg.width - z) / 2, y: (cg.height - z) / 2, width: z, height: z)),
          let ctx = CGContext(data: nil, width: 512, height: 512, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return d }
    ctx.interpolationQuality = .high
    ctx.draw(vierkant, in: CGRect(x: 0, y: 0, width: 512, height: 512))
    guard let uit = ctx.makeImage() else { return d }
#if os(macOS)
    return NSBitmapImageRep(cgImage: uit).representation(using: .jpeg, properties: [.compressionFactor: 0.85]) ?? d
#else
    return UIImage(cgImage: uit).jpegData(compressionQuality: 0.85) ?? d
#endif
  }
}

/// Kies een foto in Gezin (canvas v122): terug, de kiezer en Bewaar.
struct StrakKiesFoto: View {
  @Binding var lid: StrakLid
  var mac = false
  let terug: () -> Void
  @State private var foto = 1
  @State private var eigen: Data?
  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.l24) {
      StrakTerug(actie: terug, verborgen: mac)
      Text(L("Kies een foto", "Choose a picture")).font(.system(size: 28, weight: .semibold)).tracking(-0.6).accessibilityAddTraits(.isHeader)
      StrakFotoKiezer(foto: $foto, eigen: $eigen, mac: mac)
      Spacer(minLength: 0)
      Button { lid.foto = foto; lid.eigen = eigen; terug() } label: {
        Text(L("Bewaar", "Save")).font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
          .frame(maxWidth: .infinity).frame(height: 56).background(Capsule().fill(K.inkt)).contentShape(Capsule())
      }
      .buttonStyle(.plain).keyboardShortcut(.defaultAction)
    }
    .modifier(StrakKolom(mac: mac))
    .onAppear { foto = lid.foto; eigen = lid.eigen }
  }
}

/// Kies je foto in de eerste start (canvas v123), na Koppelen: de kiezer, Verder en Later.
struct StrakKiesJeFoto: View {
  var mac = false
  let verder: () -> Void
  @State private var foto = 1
  @State private var eigen: Data?
  var body: some View {
    VStack(spacing: Spacing.l24) {
      VStack(spacing: Spacing.s8) {
        Text(L("Kies je foto", "Choose your picture")).font(.system(size: mac ? 44 : 30, weight: .semibold)).tracking(-0.8).accessibilityAddTraits(.isHeader)
        Text(L("Zo zie je meteen wiens Melo dit is.", "So you see at once whose Melo this is.")).font(.system(size: mac ? 18 : 17)).foregroundStyle(K.grijs)
      }
      .multilineTextAlignment(.center)
      StrakFotoKiezer(foto: $foto, eigen: $eigen, mac: mac)
      Spacer(minLength: 0)
      VStack(spacing: Spacing.xs4) {
        Button { StrakGezinStand.jouwFoto = foto; StrakGezinStand.jouwEigen = eigen; verder() } label: {
          Text(L("Verder", "Continue")).font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
            .frame(maxWidth: .infinity).frame(height: 56).background(Capsule().fill(K.inkt)).contentShape(Capsule())
        }
        .buttonStyle(.plain).keyboardShortcut(.defaultAction)
        Button(L("Later", "Later"), action: verder).buttonStyle(.plain).font(.system(size: 17, weight: .semibold))
          .frame(maxWidth: .infinity).frame(height: 48).contentShape(.rect)
      }
    }
    .foregroundStyle(K.inkt)
    .frame(maxWidth: mac ? 600 : .infinity, maxHeight: .infinity)
    .padding(.horizontal, Spacing.m16).padding(.top, mac ? 80 : Spacing.xxxl64).padding(.bottom, mac ? Spacing.xxl48 : Spacing.l24)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

/// Melo Junior 1 en 2 (canvas v123): op het toestel van het kind "Hoi Noor!" met een spinner; de ouder krijgt een melding
/// "Noor wil Melo openen" met Ja, met Face ID en Nee. Na de ja gaat het vanzelf verder. In de testversie gaat er geen
/// melding weg: op de iPhone zie je de melding hier als voorbeeld, op de Mac doe je alsof de ouder ja zei.
private struct StrakJuniorWacht: View {
  let lid: StrakLid
  let ouder: String
  var mac = false
  let ja: () -> Void
  let nee: () -> Void
  @State private var melding = false
  var body: some View {
    VStack(spacing: Spacing.m16) {
      StrakFoto(nummer: lid.foto, maat: 88, eigen: lid.eigen)
      Text(L("Hoi \(lid.naam)!", "Hi \(lid.naam)!")).font(.system(size: 28, weight: .semibold)).tracking(-0.6)
      Text(L("\(ouder) krijgt een berichtje op de iPhone.", "\(ouder) gets a message on their iPhone.")).font(.system(size: 17)).foregroundStyle(K.grijs)
        .multilineTextAlignment(.center)
      ProgressView().controlSize(.regular).tint(K.inkt).padding(.top, Spacing.s8)
#if os(macOS)
      Button(L("Testversie: \(ouder) zei ja", "Test version: \(ouder) said yes"), action: ja)
        .buttonStyle(.plain).font(.system(size: 13)).foregroundStyle(K.zacht).padding(.top, Spacing.l24)
#else
      if melding {
        VStack(alignment: .leading, spacing: Spacing.m16) {
          Text(L("Testversie: zo ziet de melding op de iPhone van \(ouder) eruit", "Test version: this is how the notification on \(ouder)’s iPhone looks"))
            .font(.system(size: 12)).foregroundStyle(K.zacht)
          HStack(spacing: Spacing.m16) {
            StrakFoto(nummer: lid.foto, maat: 40, eigen: lid.eigen)
            VStack(alignment: .leading, spacing: Spacing.xs4) {
              Text("Melo").font(.system(size: 13, weight: .semibold)).foregroundStyle(K.grijs)
              Text(L("\(lid.naam) wil Melo openen", "\(lid.naam) wants to open Melo")).font(.system(size: 16, weight: .semibold))
            }
          }
          HStack(spacing: Spacing.s8) {
            Button(action: ja) {
              Text(L("Ja, met Face ID", "Yes, with Face ID")).font(.system(size: 15, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
                .frame(maxWidth: .infinity).frame(height: 44).background(Capsule().fill(K.inkt)).contentShape(Capsule())
            }
            .buttonStyle(.plain)
            Button(action: nee) {
              Text(L("Nee", "No")).font(.system(size: 15, weight: .semibold))
                .frame(maxWidth: .infinity).frame(height: 44).overlay(Capsule().strokeBorder(K.lijn)).contentShape(Capsule())
            }
            .buttonStyle(.plain)
          }
        }
        .padding(Spacing.m16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)).shadow(color: .black.opacity(0.12), radius: 20, y: 8))
        .padding(.top, Spacing.xl32)
        .transition(Beweging.komt(.opacity.combined(with: .offset(y: 8))))
      }
#endif
    }
    .foregroundStyle(K.inkt)
    .frame(maxWidth: mac ? 420 : .infinity)
    .task {
#if !os(macOS)
      try? await Task.sleep(for: .seconds(1.6))
      withAnimation(Beweging.uit(0.35)) { melding = true }
#endif
    }
  }
}

/// Melo Junior 3 (canvas v123): "Hoi Noor! Waar zal ik je mee helpen?", vier witte tegels en een invoerveld.
/// In de testversie doen de tegels en het veld nog niets.
private struct StrakJuniorStart: View {
  let lid: StrakLid
  var mac = false
  let klaar: () -> Void
  var wissel: () -> Void = {}
  @State private var tekst = ""
  @State private var zijbalk = true
  private var zijKnop: some View {
    Button { withAnimation(Beweging.kromme(0.2, 0.8, 0.2, 1, 0.35)) { zijbalk.toggle() } } label: {
      Image(systemName: "sidebar.left").font(.system(size: 15, weight: .medium)).frame(width: 30, height: 30).contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(zijbalk ? L("Verberg zijbalk", "Hide sidebar") : L("Toon zijbalk", "Show sidebar"))
  }
  var body: some View {
    if mac {
      // Canvas v127: op de Mac een zijbalk zoals Start, met alleen Zoeken en Threads; onderaan het kind met Wissel.
      HStack(spacing: 0) {
        VStack(alignment: .leading, spacing: Spacing.xs4) {
          // Canvas v145: geen logo in de app; alleen de knop om de zijbalk te verbergen, rechts.
          HStack { Spacer(); zijKnop }.padding(.horizontal, Spacing.s8).padding(.bottom, Spacing.m16)
          zijRij("magnifyingglass", L("Zoeken", "Search"))
          zijRij("bubble.left.and.bubble.right", L("Threads", "Threads"))
          Text(L("Nog geen threads", "No threads yet")).font(.system(size: 13)).foregroundStyle(K.zacht).padding(.horizontal, Spacing.m16).padding(.top, Spacing.m16)
          Spacer()
          HStack(spacing: Spacing.s8) {
            StrakFoto(nummer: lid.foto, maat: 32, eigen: lid.eigen)
            Text(lid.naam).font(.system(size: 15, weight: .semibold))
            Spacer()
            Button(L("Wissel", "Switch"), action: wissel).buttonStyle(.plain).font(.system(size: 13, weight: .semibold))
              .padding(.horizontal, Spacing.m16).frame(height: 28).overlay(Capsule().strokeBorder(K.lijn))
          }
          .padding(Spacing.m16)
        }
        .padding(.top, 52).padding(.horizontal, Spacing.s8).padding(.bottom, Spacing.s8)
        .frame(width: 250).frame(maxHeight: .infinity)
        .background(K.licht)
        .frame(width: zijbalk ? 250 : 0, alignment: .leading).clipped()
        inhoud.padding(.horizontal, Spacing.xxl48).frame(maxWidth: .infinity)
          .overlay(alignment: .topLeading) { if !zijbalk { zijKnop.padding(.top, 52).padding(.leading, Spacing.m16) } }
      }
      .foregroundStyle(K.inkt)
    } else {
      inhoud
    }
  }
  private func zijRij(_ icoon: String, _ titel: String) -> some View {
    HStack(spacing: Spacing.s8) {
      Image(systemName: icoon).font(.system(size: 14, weight: .medium)).frame(width: 20)
      Text(titel).font(.system(size: 15))
      Spacer()
    }
    .padding(.horizontal, Spacing.m16).frame(height: 34)
  }
  private var inhoud: some View {
    VStack(alignment: .leading, spacing: Spacing.l24) {
      Spacer(minLength: 0)
      if !mac {
        HStack(spacing: Spacing.m16) {
          StrakFoto(nummer: lid.foto, maat: 44, eigen: lid.eigen)
          Text("Melo Junior").font(.system(size: 15, weight: .semibold)).foregroundStyle(K.grijs)
        }
      }
      Text(L("Hoi \(lid.naam)! Waar zal ik je mee helpen?", "Hi \(lid.naam)! What can I help you with?"))
        .font(.system(size: mac ? 36 : 30, weight: .semibold)).tracking(-0.8).fixedSize(horizontal: false, vertical: true)
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.s8), count: mac ? 4 : 2), spacing: Spacing.s8) {
        tegel("Junior1", L("Help met huiswerk", "Help with homework"))
        tegel("Junior2", L("Vertel een verhaal", "Tell a story"))
        tegel("Junior3", L("Leer iets nieuws", "Learn something new"))
        tegel("Junior4", L("Aantekeningen", "Notes"))
      }
      Spacer(minLength: 0)
      HStack(spacing: Spacing.s8) {
        TextField(L("Vraag het aan Melo", "Ask Melo"), text: $tekst).textFieldStyle(.plain).font(.system(size: 17))
        Image(systemName: "arrow.up").font(.system(size: 16, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
          .frame(width: 36, height: 36).background(Circle().fill(K.inkt.opacity(tekst.isEmpty ? 0.3 : 1)))
      }
      .padding(.leading, Spacing.l24).padding(.trailing, Spacing.s8).frame(height: 56)
      .background(Capsule().fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E))).overlay(Capsule().strokeBorder(K.lijn))
      Button(L("Testversie: klaar", "Test version: done"), action: klaar).buttonStyle(.plain).font(.system(size: 13)).foregroundStyle(K.zacht)
        .frame(maxWidth: .infinity)
    }
    .foregroundStyle(K.inkt)
    .frame(maxWidth: mac ? 960 : .infinity, maxHeight: .infinity)
    .padding(.horizontal, Spacing.xs4).padding(.bottom, Spacing.l24)
  }
  /// Fototegels zoals Start (canvas v124): iPhone 2 kolommen van 148 hoog, Mac 4 kolommen van 200.
  private func tegel(_ foto: String, _ titel: String) -> some View {
    ZStack(alignment: .bottomLeading) {
      GeometryReader { g in
        StrakFotoVoorraad.beeld(foto).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height)
      }
      .clipped().accessibilityHidden(true)
      LinearGradient(colors: [.black.opacity(0.35), .clear], startPoint: .bottom, endPoint: .center).accessibilityHidden(true)
      Text(titel).font(.system(size: 17, weight: .semibold)).tracking(-0.3).foregroundStyle(.white)
        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 140, alignment: .leading).padding(.leading, Spacing.m16).padding(.bottom, Spacing.m16)
    }
    .frame(height: mac ? 200 : 148).frame(maxWidth: .infinity)
    .clipShape(.rect(cornerRadius: 20, style: .continuous))
  }
}

/// Een rij die uitklapt (canvas v130): titel en een samenvatting; open staan de rijen eronder.
private struct StrakUitklap<Inhoud: View>: View {
  let titel: String
  let samenvatting: String
  let open: Bool
  /// Canvas v131: bij Tijd ook dicht een balkje (gebruikt van de daglimiet).
  var balk: Double? = nil
  let tik: () -> Void
  @ViewBuilder var inhoud: Inhoud
  var body: some View {
    VStack(spacing: 0) {
      Button(action: tik) {
        HStack(spacing: Spacing.s8) {
          Text(titel).font(.system(size: 17, weight: .semibold))
          Spacer()
          Text(samenvatting).font(.system(size: 15)).foregroundStyle(K.grijs)
          Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xC7C7CC, 0x636366))
            .rotationEffect(.degrees(open ? 180 : 0))
        }
        .padding(.horizontal, Spacing.m16).frame(minHeight: 60).contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityValue(samenvatting)
      .accessibilityHint(open ? L("Klapt dicht", "Collapses") : L("Klapt open", "Expands"))
      if let balk, !open {
        GeometryReader { g in
          ZStack(alignment: .leading) {
            Capsule().fill(MeloKleur.paar(0xEDEDF0, 0x38383A))
            Capsule().fill(K.inkt).frame(width: g.size.width * min(max(balk, 0), 1))
          }
        }
        .frame(height: 6).padding(.horizontal, Spacing.m16).padding(.bottom, Spacing.m16).accessibilityHidden(true)
      }
      if open {
        VStack(spacing: 0) { StrakLijn(); inhoud }.transition(.opacity)
      }
    }
    .clipped()
  }
}

/// De naam die je je assistent gaf (Melo als je niets koos), op iPhone en Mac.
var strakAssistent: String {
#if os(macOS)
  MeloNaamKeuze.naam
#else
  StrakOpslag.naam
#endif
}

// MARK: - Inloggen (canvas v148)

/// Inloggen (canvas v148): Welkom terug met Doorgaan met Apple, dan Open je kluis (de sleutel uit je iCloud-sleutelhanger,
/// open met Face ID of Touch ID; anders een ander apparaat met een controlegetal, of je herstelcode), dan Welkom terug en
/// Start zonder onboarding. Er is geen terugval naar een server. De sleutel hoort bij het profiel, op je eigen Apple-account.
/// TESTVERSIE: alleen de schermen. Er is geen Apple-login, geen sleutel en geen koppeling; de echte sleutelcode komt pas na
/// een review door de veiligheidsthread. Er staat nergens dat je chats terugkomen: daar is nog niets over besloten.
struct StrakInloggen: View {
  var mac = false
  let klaar: () -> Void
  let nieuw: () -> Void
  private enum Scherm: Hashable { case welkom, kluis, apparaat, herstel, klaar }
  /// Canvas v159: het slot gaat open en zwart, "Je chats zijn open.", na 1 s vanzelf door.
  @State private var open = false
  @State private var scherm = Scherm.welkom
  @State private var appleBlad = false
  @State private var deel = false
  @State private var fout: String?
  @State private var code = ""
  @Environment(\.accessibilityReduceMotion) private var minderBeweging

  var body: some View {
    ZStack {
      MeloKleur.paar(0xFFFFFF, 0x000000).ignoresSafeArea()
      Group {
        switch scherm {
        case .welkom: welkom
        case .kluis: kluis
        case .apparaat: apparaat
        case .herstel: herstel
        case .klaar: welkomTerug
        }
      }
      .id(scherm)
      .transition(minderBeweging ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(y: 10)), removal: .opacity))
      if appleBlad { appleKaart.zIndex(2) }
    }
    .foregroundStyle(K.inkt)
  }

  private func naar(_ s: Scherm) { withAnimation(minderBeweging ? Beweging.inUit(0.3) : Beweging.kromme(0.2, 0.8, 0.2, 1, 0.45)) { scherm = s } }

  private func kolom<C: View>(@ViewBuilder _ c: () -> C) -> some View {
    VStack(alignment: .leading, spacing: Spacing.l24) { c() }
      .frame(maxWidth: mac ? 440 : .infinity, maxHeight: .infinity, alignment: .topLeading)
      .padding(.horizontal, Spacing.l24).padding(.top, mac ? 128 : 96).padding(.bottom, mac ? Spacing.xxl48 : Spacing.xl32)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
  private func kop(_ t: String, _ onder: String) -> some View {
    VStack(alignment: .leading, spacing: Spacing.s8) {
      Text(t).font(.system(size: mac ? 40 : 32, weight: .semibold)).tracking(-0.8).accessibilityAddTraits(.isHeader)
      Text(onder).font(.system(size: 17)).foregroundStyle(K.grijs).fixedSize(horizontal: false, vertical: true)
    }
  }
  private func zwart(_ t: String, icoon: String? = nil, _ doe: @escaping () -> Void) -> some View {
    Button(action: doe) {
      HStack(spacing: Spacing.s8) {
        if let icoon { Image(systemName: icoon).font(.system(size: 17, weight: .semibold)) }
        Text(t).font(.system(size: 17, weight: .semibold))
      }
      .foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F)).frame(maxWidth: .infinity).frame(height: 54).background(Capsule().fill(K.inkt)).contentShape(Capsule())
    }
    .buttonStyle(.plain)
  }
  private func licht(_ t: String, _ doe: @escaping () -> Void) -> some View {
    Button(action: doe) {
      Text(t).font(.system(size: 17, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 54)
        .overlay(Capsule().strokeBorder(K.lijn)).contentShape(Capsule())
    }
    .buttonStyle(.plain)
  }
  private var testRegel: some View {
    Text(L("Testversie", "Test version")).font(.system(size: 11)).foregroundStyle(K.zacht).frame(maxWidth: .infinity)
  }

  // 1. Welkom terug. Canvas (29 nov: "hier moet meteen je account komen"): kent Melo een eerdere login op dit
  // toestel, dan meteen die kaart met "Doorgaan als …"; anders Doorgaan met Apple. TESTVERSIE: er is nog geen echte
  // Apple-login; "eerder ingelogd" is hier je naam op deze Mac (de echte versie kijkt naar de Apple-gebruiker in de
  // sleutelhanger en getCredentialState). Nooit het account van iemand anders, en het e-mailadres wordt nooit gelogd.
  private var bekend: String { strakJouwNaam }
  private var welkom: some View {
    kolom {
      if bekend.isEmpty {
        kop(L("Welkom terug", "Welcome back"), L("Log in met het Apple-account waarmee je Melo hebt gemaakt.", "Sign in with the Apple Account you made Melo with."))
      } else {
        // 29 nov ("gwn het alleen de profielfoto.. in het midden groot"): geen kaart, alleen je foto en je naam.
        Spacer(minLength: 0)
        VStack(spacing: Spacing.m16) {
          StrakFoto(nummer: StrakGezinStand.jouwFoto, maat: 120, eigen: StrakGezinStand.jouwEigen)
          Text(bekend).font(.system(size: 26, weight: .semibold))
        }
        .frame(maxWidth: .infinity)
        .transition(Beweging.komt(.opacity.combined(with: .scale(scale: 0.96))))
      }
      Spacer(minLength: 0)
      if !bekend.isEmpty {
        zwart(L("Doorgaan als \(bekend)", "Continue as \(bekend)"), icoon: mac ? "touchid" : "faceid") { naar(.kluis) }
        Button { withAnimation(Beweging.kromme(0.2, 0.8, 0.2, 1, 0.35)) { appleBlad = true } } label: {
          Text(L("Ander account", "Another account")).font(.system(size: 15, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 40).contentShape(.rect)
        }
        .buttonStyle(.plain)
      } else {
        zwart(L("Doorgaan met Apple", "Continue with Apple"), icoon: "apple.logo") { withAnimation(Beweging.kromme(0.2, 0.8, 0.2, 1, 0.35)) { appleBlad = true } }
      }
      Button(action: nieuw) {
        (Text(L("Nieuw bij Melo? ", "New to Melo? ")).foregroundStyle(K.grijs) + Text(L("Account maken", "Create account")).fontWeight(.semibold))
          .font(.system(size: 15)).frame(maxWidth: .infinity).frame(height: 44).contentShape(.rect)
      }
      .buttonStyle(.plain)
      testRegel
    }
  }

  private var appleKaart: some View {
    ZStack(alignment: mac ? .center : .bottom) {
      Color.black.opacity(0.3).ignoresSafeArea().onTapGesture { withAnimation(Beweging.uit(0.3)) { appleBlad = false } }
      VStack(alignment: .leading, spacing: Spacing.m16) {
        HStack {
          Image(systemName: "apple.logo").font(.system(size: 20))
          Text(L("Inloggen met Apple", "Sign in with Apple")).font(.system(size: 17, weight: .semibold))
          Spacer()
          Button { withAnimation(Beweging.uit(0.3)) { appleBlad = false } } label: {
            Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).frame(width: 30, height: 30).background(Circle().fill(K.licht))
          }
          .buttonStyle(.plain).accessibilityLabel(L("Sluit", "Close"))
        }
        VStack(spacing: 0) {
          keuze(L("Deel mijn e-mail", "Share my email"), aan: deel) { deel = true }
          StrakLijn().padding(.leading, 16)
          keuze(L("Verberg mijn e-mail", "Hide my email"), aan: !deel) { deel = false }
        }
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(K.lijn))
        if let fout { Text(fout).font(.system(size: 14)).foregroundStyle(Color(red: 0xD7 / 255, green: 0, blue: 0x15 / 255)) }
        zwart(mac ? L("Ga door met Touch ID", "Continue with Touch ID") : L("Ga door met Face ID", "Continue with Face ID"), icoon: mac ? "touchid" : "faceid") {
          withAnimation(Beweging.uit(0.3)) { appleBlad = false }; naar(.kluis)
        }
        Text(L("Testversie: dit is geen echte Apple-login.", "Test version: this is not a real Apple sign-in.")).font(.system(size: 12)).foregroundStyle(K.zacht).frame(maxWidth: .infinity)
      }
      .padding(Spacing.l24).padding(.bottom, mac ? 0 : Spacing.l24)
      .frame(maxWidth: mac ? 420 : .infinity)
      .background(UnevenRoundedRectangle(topLeadingRadius: 24, bottomLeadingRadius: mac ? 24 : 0, bottomTrailingRadius: mac ? 24 : 0, topTrailingRadius: 24, style: .continuous)
        .fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)).shadow(color: .black.opacity(0.15), radius: 30, y: 10))
      .transition(Beweging.komt(mac ? .opacity.combined(with: .scale(scale: 0.97)) : .move(edge: .bottom)))
    }
    .ignoresSafeArea(edges: mac ? [] : .bottom)
  }
  private func keuze(_ t: String, aan: Bool, _ doe: @escaping () -> Void) -> some View {
    Button(action: doe) {
      HStack { Text(t).font(.system(size: 17)); Spacer(); if aan { Image(systemName: "checkmark").font(.system(size: 15, weight: .semibold)) } }
        .padding(.horizontal, Spacing.m16).frame(height: 50).contentShape(.rect)
    }
    .buttonStyle(.plain).accessibilityAddTraits(aan ? .isSelected : [])
  }

  /// Face ID of Touch ID van dit toestel (met de code als terugval). In de testversie opent dit nog geen sleutel.
  private func bevestig(_ ok: @escaping @MainActor () -> Void) {
    fout = nil
    let c = LAContext()
    var e: NSError?
    guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else { fout = L("Dit toestel kan niet bevestigen.", "This device can’t confirm."); return }
    c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: L("je chats openen", "open your chats")) { gelukt, _ in
      Task { @MainActor in if gelukt { ok() } else { fout = L("Niet bevestigd.", "Not confirmed.") } }
    }
  }

  // 2. Canvas v159 ("zoals bij apple foto's"): een grijs slot, "Gebruik Face ID om je chats te openen", na 0,6 s vanzelf
  // de echte Face ID of Touch ID van het systeem. Gelukt: het slot gaat open en zwart, "Je chats zijn open.", na 1 s door.
  private var kluis: some View {
    kolom {
      Spacer(minLength: 0)
      VStack(spacing: Spacing.m16) {
        Image(systemName: open ? "lock.open.fill" : "lock.fill").font(.system(size: 56, weight: .regular))
          .foregroundStyle(open ? K.inkt : MeloKleur.paar(0xC7C7CC, 0x636366))
          .contentTransition(.symbolEffect(.replace))
        Text(open ? L("Je chats zijn open.", "Your chats are open.") : (mac ? L("Gebruik Touch ID om je chats te openen", "Use Touch ID to open your chats") : L("Gebruik Face ID om je chats te openen", "Use Face ID to open your chats")))
          .font(.system(size: mac ? 22 : 20, weight: .semibold)).multilineTextAlignment(.center)
          .contentTransition(.opacity)
        if !open {
          Button(L("Open je chats", "Open your chats")) { vraag() }
            .buttonStyle(.plain).font(.system(size: 17, weight: .semibold)).foregroundStyle(Color(red: 0, green: 0x71 / 255, blue: 0xE3 / 255))
          if let fout { Text(fout).font(.system(size: 14)).foregroundStyle(K.grijs) }
        }
      }
      .frame(maxWidth: .infinity).animation(Beweging.uit(0.25), value: open)
      Spacer(minLength: 0)
      if !open {
        Menu {
          Section(L("Hoe open je je chats?", "How do you open your chats?")) {
            Button(L("Met een ander apparaat", "With another device")) { naar(.apparaat) }
            Button(L("Met je herstelcode", "With your recovery code")) { naar(.herstel) }
          }
        } label: {
          (Text(L("Lukt het niet? ", "Not working? ")).foregroundStyle(K.grijs) + Text(L("Andere manier", "Another way")).fontWeight(.semibold))
            .font(.system(size: 15)).frame(maxWidth: .infinity).frame(height: 44).contentShape(.rect)
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        testRegel
      }
    }
    .task { try? await Task.sleep(for: .milliseconds(600)); if !open { vraag() } }
  }
  private func vraag() { bevestig { gelukt() } }
  /// Gelukt (Face ID, een ander apparaat of de herstelcode): het slot gaat open, en na 1 s Welkom terug.
  private func gelukt() {
    if scherm != .kluis { naar(.kluis) }
    withAnimation(Beweging.uit(0.25)) { open = true }
    Task { try? await Task.sleep(for: .seconds(1.1)); naar(.klaar) }
  }

  // 2a. Een ander apparaat: 6 cijfers en een controlegetal. Nooit met één tik.
  private var apparaat: some View {
    kolom {
      Button { naar(.kluis) } label: { HStack(spacing: Spacing.xs4) { Image(systemName: "chevron.left"); Text(L("Terug", "Back")) }.font(.system(size: 17, weight: .semibold)) }.buttonStyle(.plain)
      kop(L("Met een ander apparaat", "With another device"), L("Open Melo op een iPhone, iPad of Mac waar je al bent ingelogd. Daar zie je een code van 6 cijfers.",
                                                               "Open Melo on an iPhone, iPad or Mac where you’re already signed in. You’ll see a 6-digit code there."))
      TextField("000000", text: $code).textFieldStyle(.plain).font(.system(size: 28, weight: .semibold, design: .monospaced))
        .multilineTextAlignment(.center).padding(.horizontal, Spacing.m16).frame(height: 64)
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(K.lijn))
        .onChange(of: code) { code = String(code.filter(\.isNumber).prefix(6)) }
      if code.count == 6 {
        VStack(spacing: Spacing.s8) {
          Text(L("Op het andere apparaat staat nu:", "The other device now shows:")).font(.system(size: 15)).foregroundStyle(K.grijs)
          Text(verbatim: "27").font(.system(size: 44, weight: .bold, design: .rounded))
          Text(L("Zie je daar 27? Tik daar op \"Ja, ik zie 27\".", "Do you see 27 there? Tap \"Yes, I see 27\" there.")).font(.system(size: 15)).foregroundStyle(K.grijs).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).transition(.opacity)
      }
      Spacer(minLength: 0)
      if code.count == 6 { zwart(L("Testversie: het andere apparaat zei ja", "Test version: the other device said yes")) { gelukt() } }
      testRegel
    }
  }

  // 2b. Herstelcode: 7 groepen van 4 tekens (128 bits of meer).
  private var herstel: some View {
    kolom {
      Button { naar(.kluis) } label: { HStack(spacing: Spacing.xs4) { Image(systemName: "chevron.left"); Text(L("Terug", "Back")) }.font(.system(size: 17, weight: .semibold)) }.buttonStyle(.plain)
      kop(L("Je herstelcode", "Your recovery code"), L("Typ de 28 tekens die je bij het maken van je account hebt bewaard.", "Type the 28 characters you saved when you made your account."))
      TextField("XXXX-XXXX-XXXX-XXXX-XXXX-XXXX-XXXX", text: $code).textFieldStyle(.plain).font(.system(size: 17, weight: .medium, design: .monospaced))
        .padding(.horizontal, Spacing.m16).frame(height: 56)
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(K.lijn))
        .onChange(of: code) {
          let t = String(code.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(28))
          let groepen = stride(from: 0, to: t.count, by: 4).map { i -> String in let a = t.index(t.startIndex, offsetBy: i); return String(t[a..<(t.index(a, offsetBy: 4, limitedBy: t.endIndex) ?? t.endIndex)]) }
          let nieuw = groepen.joined(separator: "-")
          if nieuw != code { code = nieuw }
        }
      Spacer(minLength: 0)
      zwart(L("Open je chats", "Open your chats")) { if code.filter({ $0 != "-" }).count == 28 { gelukt() } }
        .opacity(code.filter({ $0 != "-" }).count == 28 ? 1 : 0.3)
      testRegel
    }
  }

  // 3. Welkom terug. Geen belofte dat je chats terugkomen.
  private var welkomTerug: some View {
    kolom {
      Spacer(minLength: 0)
      VStack(spacing: Spacing.m16) {
        StrakFoto(nummer: StrakGezinStand.jouwFoto, maat: 96, eigen: StrakGezinStand.jouwEigen)
        Text(L("Welkom terug.", "Welcome back.")).font(.system(size: mac ? 36 : 30, weight: .semibold)).tracking(-0.8)
      }
      .frame(maxWidth: .infinity)
      Spacer(minLength: 0)
    }
    // Canvas v161 ("moet wel automatisch na dit naar de homepage gaan"): geen knop, na 1,8 s vanzelf naar Start.
    .task { try? await Task.sleep(for: .seconds(1.8)); klaar() }
  }
}

// MARK: - Je apparaten (canvas v148/v150)

/// Je apparaten, in Instellingen: welke apparaten je chats kunnen lezen. Verwijderen maakt een nieuwe sleutel, zodat dat
/// apparaat je chats niet meer kan lezen. TESTVERSIE: alleen het scherm; er is nog geen sleutel en geen koppeling, dus je
/// ziet alleen dit apparaat.
struct StrakApparaten: View {
  var mac = false
  @State private var nieuw = false
  @State private var herstel = false
  var body: some View {
    if herstel {
      VStack(alignment: .leading, spacing: 0) {
        Button { withAnimation(Beweging.veer(0.42, 0.1)) { herstel = false } } label: {
          HStack(spacing: Spacing.xs4) { Image(systemName: "chevron.left"); Text(L("Je apparaten", "Your devices")) }.font(.system(size: 17, weight: .semibold)).contentShape(.rect)
        }
        .buttonStyle(.plain).padding(.horizontal, Spacing.m16).padding(.top, Spacing.s8)
        StrakHerstelcode(mac: mac)
      }
      .foregroundStyle(K.inkt)
      .background(MeloKleur.paar(0xF2F2F7, 0x1C1C1E).ignoresSafeArea())
      .transition(Beweging.komt(.move(edge: .trailing)))
    } else {
      lijst.transition(Beweging.komt(.move(edge: .leading)))
    }
  }
  private var lijst: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.l24) {
        Text(L("Je apparaten", "Your devices")).font(.system(size: 32, weight: .bold)).tracking(-0.4).accessibilityAddTraits(.isHeader)
        groep(kop: L("Kunnen je chats lezen", "Can read your chats")) {
          HStack(spacing: Spacing.m16) {
            Image(systemName: mac ? "laptopcomputer" : "iphone").font(.system(size: 20)).frame(width: 32)
            VStack(alignment: .leading, spacing: Spacing.xs4) {
              Text(mac ? L("Deze Mac", "This Mac") : L("Deze iPhone", "This iPhone")).font(.system(size: 17))
              Text(L("Nu in gebruik", "In use now")).font(.system(size: 14)).foregroundStyle(K.grijs)
            }
            Spacer()
          }
          .padding(.horizontal, Spacing.m16).frame(minHeight: 60)
        }
        groep(kop: nil) {
          Button { withAnimation(Beweging.veer(0.42, 0.1)) { herstel = true } } label: {
            HStack {
              Image(systemName: "key"); Text(L("Herstelcode", "Recovery code")); Spacer()
              Text(StrakHerstelcode.gemaakt.map { $0.formatted(date: .abbreviated, time: .omitted) } ?? L("Nog niet gemaakt", "Not made yet")).foregroundStyle(K.grijs)
              Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xC7C7CC, 0x636366))
            }
            .font(.system(size: 17)).padding(.horizontal, Spacing.m16).frame(minHeight: 52).contentShape(.rect)
          }
          .buttonStyle(.plain)
          StrakLijn()
          Button { withAnimation(Beweging.uit(0.25)) { nieuw.toggle() } } label: {
            HStack { Image(systemName: "plus"); Text(L("Nieuw apparaat", "New device")); Spacer() }
              .font(.system(size: 17)).padding(.horizontal, Spacing.m16).frame(minHeight: 52).contentShape(.rect)
          }
          .buttonStyle(.plain)
          if nieuw {
            StrakLijn()
            Text(L("Open Melo op het nieuwe apparaat en kies Inloggen. Daar verschijnt een code die je hier bevestigt. Testversie: dit werkt nog niet.",
                   "Open Melo on the new device and choose Log in. A code appears there that you confirm here. Test version: this doesn’t work yet."))
              .font(.system(size: 15)).foregroundStyle(K.grijs).padding(Spacing.m16).transition(.opacity)
          }
        }
        VStack(alignment: .leading, spacing: Spacing.m16) {
          Label(L("Komt er een nieuw apparaat bij, dan krijg je een melding op je andere apparaten.", "When a new device is added, you get a notification on your other devices."), systemImage: "bell")
          Label(L("Deel je je Apple-account met iemand? Dan kan die persoon ook je chats openen. Gebruik voor Melo je eigen Apple-account.",
                  "Do you share your Apple Account with someone? Then they can open your chats too. Use your own Apple Account for Melo."), systemImage: "exclamationmark.triangle")
          Text(L("Verwijder je een apparaat, dan maakt Melo een nieuwe sleutel. Dat apparaat kan je chats daarna niet meer lezen.",
                 "If you remove a device, Melo makes a new key. That device can no longer read your chats."))
        }
        .font(.system(size: 14)).foregroundStyle(K.grijs).padding(.horizontal, Spacing.xs4)
      }
      .foregroundStyle(K.inkt)
      .frame(maxWidth: mac ? 600 : .infinity, alignment: .leading)
      .padding(Spacing.m16)
      .frame(maxWidth: .infinity)
    }
    .background(MeloKleur.paar(0xF2F2F7, 0x1C1C1E).ignoresSafeArea())
  }
  private func groep<C: View>(kop: String?, @ViewBuilder _ c: () -> C) -> some View {
    VStack(alignment: .leading, spacing: Spacing.s8) {
      if let kop { Text(kop.uppercased()).font(.system(size: 13, weight: .semibold)).foregroundStyle(K.grijs).padding(.horizontal, Spacing.m16) }
      VStack(spacing: 0) { c() }.background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)))
    }
  }
}

/// Herstelcode (canvas v160): Melo maakt hem op dit toestel, 7 groepen van 4 tekens uit 32 tekens (140 bits), en laat hem één
/// keer zien. Bewaren in Wachtwoorden of printen; geen kopieerknop. Kamelo bewaart of mailt de code nooit. Een nieuwe code
/// maakt de oude ongeldig. TESTVERSIE: de code wordt gemaakt en getoond, maar nergens bewaard en opent nog geen sleutel; de
/// echte sleutelcode komt pas na een review door de veiligheidsthread.
struct StrakHerstelcode: View {
  var mac = false
  /// Alleen in het geheugen, in de testversie.
  @MainActor static var gemaakt: Date?
  @State private var code: String?
  @State private var datum: Date? = StrakHerstelcode.gemaakt
  @State private var melding: String?
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.l24) {
        Text(L("Herstelcode", "Recovery code")).font(.system(size: 32, weight: .bold)).tracking(-0.4).accessibilityAddTraits(.isHeader)
        if let code {
          Text(L("Bewaar deze code goed. Je ziet hem maar één keer. Kamelo heeft hem niet.", "Keep this code safe. You only see it once. Kamelo doesn’t have it."))
            .font(.system(size: 15)).foregroundStyle(K.grijs)
          StrakGeheim(tekst: code, maat: mac ? 20 : 17)
            .frame(maxWidth: .infinity).padding(Spacing.l24).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)))
          HStack(spacing: Spacing.s8) {
            knop(L("Bewaar in Wachtwoorden", "Save in Passwords"), "key") { melding = L("Testversie: nog niet bewaard in Wachtwoorden.", "Test version: not saved to Passwords yet.") }
            knop(L("Print", "Print"), "printer") { melding = L("Testversie: printen werkt nog niet.", "Test version: printing doesn’t work yet.") }
          }
          if let melding { Text(melding).font(.system(size: 13)).foregroundStyle(K.zacht) }
          Button {
            let nu = Date(); StrakHerstelcode.gemaakt = nu
            withAnimation(Beweging.uit(0.25)) { datum = nu; self.code = nil; melding = nil }
          } label: {
            Text(L("Ik heb hem bewaard", "I’ve saved it")).font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
              .frame(maxWidth: .infinity).frame(height: 54).background(Capsule().fill(K.inkt)).contentShape(Capsule())
          }
          .buttonStyle(.plain)
        } else if let datum {
          VStack(spacing: 0) {
            HStack { Image(systemName: "checkmark.circle.fill"); Text(L("Herstelcode gemaakt", "Recovery code made")); Spacer(); Text(datum.formatted(date: .abbreviated, time: .omitted)).foregroundStyle(K.grijs) }
              .font(.system(size: 17)).padding(.horizontal, Spacing.m16).frame(minHeight: 52)
            StrakLijn()
            Button { maak() } label: {
              HStack { Text(L("Maak een nieuwe code", "Make a new code")); Spacer() }.font(.system(size: 17)).padding(.horizontal, Spacing.m16).frame(minHeight: 52).contentShape(.rect)
            }
            .buttonStyle(.plain)
          }
          .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)))
          Text(L("Een nieuwe code maakt de oude ongeldig.", "A new code makes the old one stop working.")).font(.system(size: 14)).foregroundStyle(K.grijs).padding(.horizontal, Spacing.xs4)
        } else {
          Text(L("Met een herstelcode open je je chats op een nieuw apparaat, ook als je geen ander apparaat meer hebt. Zonder code en zonder ander apparaat kan niemand je chats terughalen. Ook wij niet.",
                 "With a recovery code you open your chats on a new device, even if you have no other device left. Without a code and without another device, nobody can get your chats back. Not even us."))
            .font(.system(size: 15)).foregroundStyle(K.grijs).fixedSize(horizontal: false, vertical: true)
          Button { maak() } label: {
            Text(L("Maak mijn herstelcode", "Make my recovery code")).font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
              .frame(maxWidth: .infinity).frame(height: 54).background(Capsule().fill(K.inkt)).contentShape(Capsule())
          }
          .buttonStyle(.plain)
        }
        Text(L("Testversie: de code wordt nergens bewaard en opent nog niets.", "Test version: the code isn’t stored anywhere and doesn’t open anything yet."))
          .font(.system(size: 12)).foregroundStyle(K.zacht).frame(maxWidth: .infinity)
      }
      .foregroundStyle(K.inkt)
      .frame(maxWidth: mac ? 600 : .infinity, alignment: .leading)
      .padding(Spacing.m16).frame(maxWidth: .infinity)
    }
  }
  private func knop(_ t: String, _ icoon: String, _ doe: @escaping () -> Void) -> some View {
    Button(action: doe) {
      Label(t, systemImage: icoon).font(.system(size: 15, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 48)
        .background(Capsule().fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E))).contentShape(Capsule())
    }
    .buttonStyle(.plain)
  }
  /// 28 tekens uit het Crockford-alfabet van 32: 28 x 5 = 140 bits, uit SecRandomCopyBytes.
  private func maak() {
    let tekens = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ")   // Crockford, zonder I, L, O en U
    var bytes = [UInt8](repeating: 0, count: 28)
    guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else { melding = L("Er ging iets mis. Probeer het opnieuw.", "Something went wrong. Try again."); return }
    let t = bytes.map { tekens[Int($0 & 31)] }
    let groepen = stride(from: 0, to: 28, by: 4).map { String(t[$0..<$0 + 4]) }
    withAnimation(Beweging.uit(0.25)) { code = groepen.joined(separator: "-"); melding = nil }
  }
}

// MARK: - Instellingen (canvas v164/v165)

/// De nieuwe Instellingen (canvas v164: "net zoals onboarding zo nagedacht"): op de Mac een kolom van 600 in het midden,
/// op de iPhone een blad. Bovenaan jij en je plan, dan wat je assistent doet, Veilig, Gezin, de gewone instellingen en onderaan
/// Uitloggen. Een subpagina schuift van rechts in (veer 0,42 s) met "< Instellingen" terug. Dunne zwarte lijniconen.
/// TESTVERSIE: plan, tegoed, betaalmethode, facturen, opzeggen en uitloggen zijn alleen schermen; er wordt niets gekocht of
/// opgezegd. `oud` opent de oude instellingen, zodat alles wat daar al werkt bereikbaar blijft.
struct StrakInstellingen: View {
  var mac = false
  let sluit: () -> Void
  var oud: (() -> Void)? = nil
  /// Canvas v166: Geheugen en Je nieuws staan nu hier; de app geeft mee wat ze openen.
  var geheugen: (() -> Void)? = nil
  var nieuws: (() -> Void)? = nil
  /// De echte pagina Koppelingen (inloggen bij Google, Microsoft en de rest).
  var alleKoppelingen: (() -> Void)? = nil
  /// Wat uit de oude instellingen belangrijk bleef (29 nov: "kijk wat belangrijk is en wat weg kan"): de app geeft per
  /// sleutel het echte scherm (regels, betalen, werkmap, iphone, ai, app); zonder scherm geen rij.
  var ingebed: ((String) -> AnyView?)? = nil
  enum Pagina: Hashable { case jij, plan, koppelingen, versleuteld, apparaten, herstelcode, gezin, ingebed(String, String) }
  @State private var pagina: Pagina?
  @State private var melding: String?
  @State private var koppelAan: Set<Int> = [0, 1]
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  private let grijs = MeloKleur.paar(0xF2F2F7, 0x1C1C1E)

  var body: some View {
    ZStack {
      grijs.ignoresSafeArea()
      // 1 dec ("als ik op een ding klik in instellingen dan schuift het scherm hier doorheen"): een subpagina schuift in
      // vanaf de rechterrand van dit vak, de oude gaat 30% naar links en vervaagt. Alles blijft binnen dit vak (clipped hieronder),
      // dus op de Mac schuift er niets over de zijbalk. Terug gaat andersom. Reduce Motion: alleen vervagen.
      GeometryReader { g in
        ZStack {
          if let pagina {
            sub(pagina).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(grijs)
              .transition(minderBeweging ? .opacity : .move(edge: .trailing))   // terug: weer naar rechts
              .zIndex(1)
          } else {
            home.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).background(grijs)
              .transition(minderBeweging ? .opacity : .asymmetric(insertion: .offset(x: -g.size.width * 0.3).combined(with: .opacity), removal: .offset(x: -g.size.width * 0.3).combined(with: .opacity)))
          }
        }
        .frame(width: g.size.width, height: g.size.height)
      }
      .clipped()
      if let melding {
        VStack { Spacer(); Text(melding).font(.system(size: 15, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
          .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.m16).background(Capsule().fill(K.inkt)).padding(.bottom, Spacing.xxl48) }
          .transition(.opacity).allowsHitTesting(false).zIndex(2)
      }
    }
    .foregroundStyle(K.inkt)
#if DEBUG && os(macOS)
    // Proef -instellingenProef (1 dec): open Je plan en ga terug, om te zien dat het venster en de zijbalk blijven staan.
    .task { guard CommandLine.arguments.contains("-instellingenProef") else { return }
      try? await Task.sleep(for: .seconds(2)); naar(.plan); print("instproef: plan")
      try? await Task.sleep(for: .seconds(3)); naar(nil); print("instproef: terug") }
#endif
  }

  private func naar(_ p: Pagina?) { withAnimation(minderBeweging ? Beweging.inUit(0.25) : Beweging.veer(0.42, 0.1)) { pagina = p } }
  private func toon(_ t: String) {
    withAnimation(Beweging.uit(0.25)) { melding = t }
    Task { try? await Task.sleep(for: .seconds(2.2)); withAnimation(Beweging.uit(0.25)) { if melding == t { melding = nil } } }
  }
  private var planNaam: String { (UserDefaults.standard.string(forKey: StrakBeheer.planSleutel) ?? UserDefaults.standard.string(forKey: "melo.plan") ?? "pro").capitalized }
  @State private var planWeergave = 0
  /// Gebruik deze maand van Melo Cloud (KluisGebruik, GET /kluis/gebruik); nil zolang het niet bekend is.
  @State private var gebruik: KluisGebruik.Stand?
  @State private var meldingenAan: Bool?
  @State private var taalTik = 0
  @AppStorage(StrakThema.sleutel) private var thema = StrakThema.licht.rawValue

  // MARK: home
  private var home: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.l24) {
        HStack {
          Text(L("Instellingen", "Settings")).font(.system(size: 32, weight: .bold)).tracking(-0.4).accessibilityAddTraits(.isHeader)
          Spacer()
          Button(action: sluit) { Image(systemName: "xmark").font(.system(size: 14, weight: .semibold)).frame(width: 32, height: 32).background(Circle().fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E))) }
            .buttonStyle(.plain).accessibilityLabel(L("Sluit", "Close")).keyboardShortcut(.cancelAction)
        }
        // 1. Jij
        kaart {
          knopRij { naar(.jij) } inhoud: {
            StrakFoto(nummer: StrakGezinStand.jouwFoto, maat: 52, eigen: StrakGezinStand.jouwEigen)
            VStack(alignment: .leading, spacing: Spacing.xs4) {
              Text(strakJouwNaam.isEmpty ? L("Jij", "You") : strakJouwNaam).font(.system(size: 17, weight: .semibold))
              Text(L("Je assistent heet \(strakAssistent)", "Your assistant is called \(strakAssistent)")).font(.system(size: 14)).foregroundStyle(K.grijs)
            }
            // 2 dec (screenshot): de kaart liep niet over de hele breedte; nu net als Je plan, met de pijl rechts.
            Spacer(minLength: Spacing.s8)
            pijl
          }
          .padding(.vertical, Spacing.s8)
        }
        // 2. Je plan
        kaart {
          Button { naar(.plan) } label: {
            VStack(alignment: .leading, spacing: Spacing.m16) {
              HStack(spacing: Spacing.m16) {
                Image("Plan\(planNaam == "Ultra" ? "Ultra" : planNaam == "Family" ? "Family" : "Pro")").resizable().scaledToFill().frame(width: 52, height: 52)
                  .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: Spacing.xs4) {
                  Text("Melo \(planNaam)").font(.system(size: 17, weight: .semibold))
                  // 1 dec: met een Pro-bewijs (test-Pro, TestFlight-proef) heb je Pro; dan niet "nog geen abonnement".
                  Text(Zoekbewijs.heeft ? L("Testversie: Pro staat aan, je betaalt niets", "Test version: Pro is on, you pay nothing")
                                        : L("Testversie: nog geen abonnement", "Test version: no subscription yet")).font(.system(size: 14)).foregroundStyle(K.grijs)
                }
                Spacer(); pijl
              }
              gebruikBlok
            }
            .padding(Spacing.m16).contentShape(.rect)
          }
          .buttonStyle(.plain)
        }
        // 3. Wat je assistent voor je doet
        groep(L("Wat \(strakAssistent) voor je doet", "What \(strakAssistent) does for you")) {
          knopRij { naar(.koppelingen) } inhoud: {
            icoon("link"); Text(L("Koppelingen", "Connections")).font(.system(size: 17)); Spacer(minLength: 8); logos
          }
          StrakLijn().padding(.leading, 52)
          if let geheugen { knopRij(geheugen) { icoon("brain"); Text(L("Geheugen", "Memory")).font(.system(size: 17)); Spacer(); pijl } }
          else { waardeRij("brain", L("Geheugen", "Memory"), L("Aan", "On")) }
          StrakLijn().padding(.leading, 52)
          waardeRij("clock.arrow.circlepath", L("Automatisch", "Automatic"), L("Uit", "Off"))
          StrakLijn().padding(.leading, 52)
          if let nieuws { knopRij(nieuws) { icoon("newspaper"); Text(L("Je nieuws", "Your news")).font(.system(size: 17)); Spacer(); pijl } }
          else { waardeRij("newspaper", L("Je nieuws", "Your news"), L("Uit", "Off")) }
          ingebedRij("regels", "checklist", L("Regels", "Rules"))
          ingebedRij("werkmap", "folder", L("Mappen en documenten", "Folders and documents"), waarde: L("Eerst je ja", "Your yes first"))
          ingebedRij("ai", "cpu", L("Jouw AI", "Your AI"), waarde: "\(strakAssistent) Cloud")
        }
        // 4. Veilig
        groep(L("Veilig", "Safe")) {
          knopRij { naar(.versleuteld) } inhoud: { icoon("lock"); Text(L("Versleuteld", "Encrypted")).font(.system(size: 17)); Spacer(); pijl }
          StrakLijn().padding(.leading, 52)
          knopRij { naar(.apparaten) } inhoud: { icoon("laptopcomputer.and.iphone"); Text(L("Je apparaten", "Your devices")).font(.system(size: 17)); Spacer(); pijl }
          StrakLijn().padding(.leading, 52)
          knopRij { naar(.herstelcode) } inhoud: { icoon("key"); Text(L("Herstelcode", "Recovery code")).font(.system(size: 17)); Spacer(); pijl }
          ingebedRij("betalen", "creditcard", L("Betalen met je kaart", "Pay with your card"), waarde: mac ? L("Met Touch ID", "With Touch ID") : L("Met Face ID", "With Face ID"))
          ingebedRij("iphone", "iphone", L("iPhone koppelen", "Link iPhone"))
        }
        // 5. Gezin
        groep(L("Gezin", "Family")) {
          knopRij { naar(.gezin) } inhoud: {
            icoon("person.2"); Text(L("Gezin", "Family")).font(.system(size: 17)); Spacer(minLength: 8)
            HStack(spacing: -8) {
              ForEach((StrakGezinStand.leden.isEmpty ? [StrakLid(naam: L("Jij", "You"), kind: false, jij: true, foto: StrakGezinStand.jouwFoto, eigen: StrakGezinStand.jouwEigen)] : StrakGezinStand.leden).prefix(4)) { l in
                StrakFoto(nummer: l.foto, maat: 26, eigen: l.eigen).overlay(RoundedRectangle(cornerRadius: 26 * 0.22, style: .continuous).strokeBorder(MeloKleur.paar(0xFFFFFF, 0x1C1C1E), lineWidth: 2))
              }
            }
            pijl
          }
        }
        // 6. Gewoon
        groep(nil) {
          // 29 nov ("hz kan ik dit niet aanpassen"): elke rij doet iets. Meldingen toont de echte stand en opent de
          // instellingen van het systeem; Taal en Thema kies je hier (Thema terug op 30 nov).
          knopRij({ strakOpenMeldingen() }) {
            icoon("bell"); Text(L("Meldingen", "Notifications")).font(.system(size: 17)); Spacer()
            Text(meldingenAan == nil ? "" : meldingenAan! ? L("Aan", "On") : L("Uit", "Off")).font(.system(size: 15)).foregroundStyle(K.grijs)
            Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(K.zacht)
          }
          .task { meldingenAan = await strakMeldingenAan() }
          StrakLijn().padding(.leading, 52)
          HStack(spacing: Spacing.m16) {
            icoon("globe"); Text(L("Taal", "Language")).font(.system(size: 17)); Spacer()
            Picker("", selection: Binding(get: { MeloTaal.gekozen?.rawValue ?? "" }, set: { v in MeloTaal.kies(MeloTaal(rawValue: v)); taalTik += 1 })) {
              Text(L("Zoals je toestel", "Same as device")).tag("")
              ForEach(MeloTaal.allCases, id: \.rawValue) { Text($0.eigenNaam).tag($0.rawValue) }
            }
            .labelsHidden().pickerStyle(.menu).fixedSize().id(taalTik)
          }
          .padding(.horizontal, Spacing.m16).frame(minHeight: 52)
          StrakLijn().padding(.leading, 52)
          HStack(spacing: Spacing.m16) {
            icoon("circle.lefthalf.filled"); Text(L("Thema", "Theme")).font(.system(size: 17)); Spacer()
            Picker("", selection: $thema) { ForEach(StrakThema.allCases) { Text($0.naam).tag($0.rawValue) } }
              .labelsHidden().pickerStyle(.menu).fixedSize()
          }
          .padding(.horizontal, Spacing.m16).frame(minHeight: 52)
          ingebedRij("app", "macwindow", L("App", "App"), waarde: L("Open bij opstarten", "Open at login"))
        }
        // 7. Hulp
        groep(nil) {
          linkRij("questionmark.circle", L("Hulp", "Help"), "https://kamelo.eu/help")
          StrakLijn().padding(.leading, 52)
          linkRij("doc.text", L("Voorwaarden", "Terms"), "https://kamelo.eu/terms")
        }
#if DEBUG || MELO_ALTIJD_KLUIS   // 1 dec: ook in de bouw voor Robin's eigen iPhone (iphone.sh KLUIS=1, Release), nooit in TestFlight of de App Store
        // Beheer (29 nov: "geef mijn melo account admin acces"): alleen in een testbouw, nooit in de uitgave. Elke actie
        // eerst Touch ID of Face ID. Raakt je chats, geheugen, sleutelhanger en kluissleutel niet aan.
        groep(L("Beheer (alleen testversie)", "Admin (test version only)")) {
          knopRij({ StrakBeheer.bevestig { StrakBeheer.onboardingOpnieuw(); sluit() } }) { icoon("arrow.counterclockwise"); Text(L("Onboarding opnieuw", "Redo onboarding")).font(.system(size: 17)); Spacer() }
          StrakLijn().padding(.leading, 52)
          knopRij({ StrakBeheer.bevestig {
            let plannen = ["pro", "ultra", "family", "proef voorbij"]
            planWeergave = (planWeergave + 1) % plannen.count
            UserDefaults.standard.set(plannen[planWeergave], forKey: StrakBeheer.planSleutel)
            toon(L("Bekijk als \(plannen[planWeergave].capitalized) (alleen weergave)", "View as \(plannen[planWeergave].capitalized) (display only)"))
          } }) { icoon("eye"); Text(L("Bekijk als plan", "View as plan")).font(.system(size: 17)); Spacer(); Text(planNaam).font(.system(size: 15)).foregroundStyle(K.grijs) }
          StrakLijn().padding(.leading, 52)
          knopRij({ StrakBeheer.bevestig { toon(L("Tegoed teruggezet (alleen weergave)", "Credit reset (display only)")) } }) { icoon("gauge.with.dots.needle.0percent"); Text(L("Tegoed terugzetten", "Reset credit")).font(.system(size: 17)); Spacer() }
          StrakLijn().padding(.leading, 52)
          knopRij({ StrakBeheer.bevestig { StrakGezinStand.leden = []; toon(L("Testprofielen weg; jouw profiel blijft", "Test profiles removed; your profile stays")) } }) { icoon("person.2.slash"); Text(L("Gezin opnieuw", "Reset family")).font(.system(size: 17)); Spacer() }
        }
#endif
        // 8. Uitloggen
        groep(nil) {
          Button { toon(L("Testversie: uitloggen werkt nog niet", "Test version: signing out doesn’t work yet")) } label: {
            Text(L("Uitloggen", "Sign out")).font(.system(size: 17)).foregroundStyle(Color(red: 0xD7 / 255, green: 0, blue: 0x15 / 255))
              .frame(maxWidth: .infinity).frame(minHeight: 52).contentShape(.rect)
          }
          .buttonStyle(.plain)
        }
        Text("Melo \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")").font(.system(size: 13)).foregroundStyle(K.zacht).frame(maxWidth: .infinity)
      }
      .frame(maxWidth: mac ? 600 : .infinity, alignment: .leading)
      .padding(.horizontal, Spacing.m16).padding(.vertical, mac ? Spacing.xxl48 : Spacing.l24)
      .frame(maxWidth: .infinity)
    }
    .scrollIndicators(.never)
  }

  // MARK: subpagina's
  @ViewBuilder private func sub(_ p: Pagina) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Button { naar(nil) } label: {
        HStack(spacing: Spacing.xs4) { Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold)); Text(L("Instellingen", "Settings")) }
          .font(.system(size: 17, weight: .semibold)).contentShape(.rect)
      }
      .buttonStyle(.plain).padding(.horizontal, mac ? Spacing.l24 : Spacing.m16).padding(.top, mac ? Spacing.l24 : Spacing.m16).padding(.bottom, Spacing.xs4)
      switch p {
      case .jij: jijPagina
      case .plan: planPagina
      case .koppelingen: koppelPagina
      case .versleuteld: versleuteldPagina
      case .apparaten: StrakApparaten(mac: mac)
      case .herstelcode: StrakHerstelcode(mac: mac)
      case .gezin: StrakGezin(jouwNaam: "", mac: mac) { naar(nil) }
      case .ingebed(let sleutel, let titel):
        VStack(alignment: .leading, spacing: Spacing.m16) {
          Text(titel).font(.system(size: 32, weight: .bold)).tracking(-0.4).padding(.horizontal, mac ? Spacing.l24 : Spacing.m16)
          ingebed?(sleutel) ?? AnyView(EmptyView())
        }
        .frame(maxWidth: mac ? 700 : .infinity, maxHeight: .infinity, alignment: .topLeading)
        .frame(maxWidth: .infinity)
      }
    }
  }

  private var jijPagina: some View { StrakJij(mac: mac) }

  private var planPagina: some View {
    pagina(L("Je plan", "Your plan")) {
      Image("Plan\(planNaam == "Ultra" ? "Ultra" : planNaam == "Family" ? "Family" : "Pro")").resizable().scaledToFill().frame(height: 160).frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
      Text("Melo \(planNaam)").font(.system(size: 24, weight: .semibold))
      Text(L("De eerste 7 dagen zijn gratis. Een dag voor het einde krijg je een herinnering. Testversie: er is geen abonnement.",
             "The first 7 days are free. You get a reminder a day before the end. Test version: there is no subscription."))
        .font(.system(size: 15)).foregroundStyle(K.grijs).fixedSize(horizontal: false, vertical: true)
      kaart { gebruikBlok.padding(Spacing.m16) }
      groep(nil) {
        actieRij("arrow.left.arrow.right", L("Wissel van plan", "Change plan"))
        StrakLijn().padding(.leading, 52)
        actieRij("creditcard", L("Betaalmethode", "Payment method"), waarde: mac ? L("Stripe of Apple Pay", "Stripe or Apple Pay") : "App Store")
        StrakLijn().padding(.leading, 52)
        actieRij("doc.plaintext", L("Facturen", "Invoices"))
      }
      Button { toon(L("Testversie: er is niets om op te zeggen", "Test version: there is nothing to cancel")) } label: {
        Text(L("Zeg je abonnement op", "Cancel your subscription")).font(.system(size: 17)).foregroundStyle(Color(red: 0xD7 / 255, green: 0, blue: 0x15 / 255))
          .frame(maxWidth: .infinity).frame(minHeight: 52).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E))).contentShape(.rect)
      }
      .buttonStyle(.plain)
    }
  }

  private var koppelPagina: some View {
    pagina(L("Koppelingen", "Connections")) {
      let tegels: [(String, String, String)] = [("KoppelMail", "Gmail", "LogoGmail"), ("KoppelAgenda", L("Google Agenda", "Google Calendar"), "LogoGoogleAgenda"),
                                                ("KoppelBestanden", "Google Drive", "LogoGoogleDrive"), ("KoppelNotities", L("Notities", "Notes"), "note.text")]
      LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.m16), GridItem(.flexible(), spacing: Spacing.m16)], spacing: Spacing.m16) {
        ForEach(tegels.indices, id: \.self) { i in
          let aan = koppelAan.contains(i)
          Button { withAnimation(Beweging.uit(0.25)) { if aan { koppelAan.remove(i) } else { koppelAan.insert(i) } } } label: {
            ZStack(alignment: .topLeading) {
              Image(tegels[i].0).resizable().scaledToFill().frame(height: mac ? 150 : 130).frame(maxWidth: .infinity).clipped()
                .saturation(aan ? 1 : 0).opacity(aan ? 1 : 0.55)
              logo(tegels[i].2).padding(Spacing.s8)
              VStack { Spacer(); HStack {
                Text(tegels[i].1).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).shadow(color: .black.opacity(0.3), radius: 4)
                Spacer()
                if aan { Image(systemName: "checkmark.circle.fill").font(.system(size: 20)).foregroundStyle(.white) }
              } }.padding(Spacing.m16)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous)).contentShape(.rect)
          }
          .buttonStyle(.plain)
          .accessibilityLabel(tegels[i].1).accessibilityAddTraits(aan ? .isSelected : [])
        }
      }
      Text(L("Testversie: aan- en uitzetten koppelt nog niets.", "Test version: switching doesn’t connect anything yet.")).font(.system(size: 12)).foregroundStyle(K.zacht)
      if let alleKoppelingen {
        groep(nil) { knopRij(alleKoppelingen) { icoon("link"); Text(L("Alle koppelingen", "All connections")).font(.system(size: 17)); Spacer(); pijl } }
      }
      groep(L("Wat \(strakAssistent) mag", "What \(strakAssistent) may do")) {
        magRij(L("Lezen", "Read"), L("Mag", "Allowed"))
        StrakLijn().padding(.leading, 16)
        magRij(L("Versturen", "Send"), L("Eerst je ja", "Your yes first"))
        StrakLijn().padding(.leading, 16)
        magRij(L("Voorgoed verwijderen", "Delete for good"), L("Nooit", "Never"))
        StrakLijn().padding(.leading, 16)
        magRij(L("Betalen", "Pay"), mac ? L("Alleen met Touch ID", "Only with Touch ID") : L("Alleen met Face ID", "Only with Face ID"))
      }
    }
  }

  private var versleuteldPagina: some View {
    pagina(L("Versleuteld", "Encrypted")) {
      VStack(spacing: Spacing.m16) {
        Image(systemName: "lock.fill").font(.system(size: 44)).foregroundStyle(K.inkt)
        Text(L("Wij kunnen niet lezen wat je vraagt.", "We can’t read what you ask.")).font(.system(size: 22, weight: .semibold)).multilineTextAlignment(.center)
        Text(L("Laatste controle van de kluis: nog niet (testversie).", "Last vault check: not yet (test version).")).font(.system(size: 13)).foregroundStyle(K.grijs)
      }
      .frame(maxWidth: .infinity).padding(.vertical, Spacing.m16)
      groep(L("Zo werkt het", "How it works")) {
        stap(1, L("Je vraag wordt op dit apparaat versleuteld.", "Your question is encrypted on this device."))
        StrakLijn().padding(.leading, 52)
        stap(2, L("Alleen de beveiligde kluis van Tinfoil kan hem openen. Kamelo niet.", "Only Tinfoil’s secure vault can open it. Not Kamelo."))
        StrakLijn().padding(.leading, 52)
        stap(3, L("Melo controleert de kluis voor elke vraag. Klopt het niet, dan gaat er niets weg.", "Melo checks the vault before every question. If it’s not right, nothing is sent."))
      }
      groep(L("Wat er naar buiten gaat", "What goes out")) {
        Text(L("Je vraag, versleuteld, naar de kluis. Een zoekterm naar de zoekmachine als je iets laat opzoeken. Verder niets.",
               "Your question, encrypted, to the vault. A search term to the search engine when you look something up. Nothing else."))
          .font(.system(size: 15)).foregroundStyle(K.grijs).padding(Spacing.m16).fixedSize(horizontal: false, vertical: true)
      }
      groep(nil) {
        actieRij("checkmark.seal", L("Bekijk het bewijs", "View the proof"))
      }
      Button { toon(L("Testversie: Wis alles werkt hier nog niet", "Test version: Erase everything doesn’t work here yet")) } label: {
        Text(L("Wis alles", "Erase everything")).font(.system(size: 17)).foregroundStyle(Color(red: 0xD7 / 255, green: 0, blue: 0x15 / 255))
          .frame(maxWidth: .infinity).frame(minHeight: 52).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E))).contentShape(.rect)
      }
      .buttonStyle(.plain)
    }
  }

  // MARK: bouwstenen
  private func pagina<C: View>(_ titel: String, @ViewBuilder _ c: () -> C) -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.l24) {
        Text(titel).font(.system(size: 32, weight: .bold)).tracking(-0.4).accessibilityAddTraits(.isHeader)
        c()
      }
      .frame(maxWidth: mac ? 600 : .infinity, alignment: .leading)
      .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.m16)
      .frame(maxWidth: .infinity)
    }
    .scrollIndicators(.never)
  }
  /// Gebruik deze maand (2 dec: "gwn usage en dat ie maandelijks wordt gereset"): procent en wanneer het opnieuw begint.
  /// Zonder getal van de relay geen balk die 0% suggereert.
  private var gebruikBlok: some View {
    VStack(alignment: .leading, spacing: Spacing.s8) {
      HStack(alignment: .firstTextBaseline) {
        Text(L("Gebruik deze maand", "Usage this month", "Nutzung diesen Monat")).font(.system(size: 15, weight: .semibold))
        Spacer(minLength: Spacing.s8)
        if let gebruik { Text("\(gebruik.procent)%").font(.system(size: 15, weight: .semibold)).monospacedDigit() }
      }
      if let gebruik {
        GeometryReader { r in
          ZStack(alignment: .leading) {
            Capsule().fill(MeloKleur.paar(0xEDEDF0, 0x38383A))
            Capsule().fill(K.inkt).frame(width: r.size.width * CGFloat(gebruik.procent) / 100)
          }
        }
        .frame(height: 6)
      }
      Text(KluisGebruik.opnieuwZin(gebruik)).font(.system(size: 13)).foregroundStyle(K.grijs)
    }
    .foregroundStyle(K.inkt)
    .accessibilityElement(children: .combine)
    .task { if gebruik == nil { gebruik = await KluisGebruik.haal() } }
  }
  private func kaart<C: View>(@ViewBuilder _ c: () -> C) -> some View {
    VStack(spacing: 0) { c() }.background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)))
  }
  private func groep<C: View>(_ kop: String?, @ViewBuilder _ c: () -> C) -> some View {
    VStack(alignment: .leading, spacing: Spacing.s8) {
      if let kop { Text(kop.uppercased()).font(.system(size: 13, weight: .semibold)).foregroundStyle(K.grijs).padding(.horizontal, Spacing.m16) }
      kaart(c)
    }
  }
  private func knopRij<C: View>(_ doe: @escaping () -> Void, @ViewBuilder inhoud: () -> C) -> some View {
    Button(action: doe) { HStack(spacing: Spacing.m16) { inhoud() }.padding(.horizontal, Spacing.m16).frame(minHeight: 56).contentShape(.rect) }.buttonStyle(.plain)
  }
  /// Een rij naar een ingebed scherm, alleen als de app dat scherm heeft; met een dunne lijn erboven.
  @ViewBuilder private func ingebedRij(_ sleutel: String, _ i: String, _ t: String, waarde: String? = nil) -> some View {
    if ingebed?(sleutel) != nil {
      StrakLijn().padding(.leading, 52)
      knopRij({ naar(.ingebed(sleutel, t)) }) {
        icoon(i); Text(t).font(.system(size: 17)); Spacer(); if let waarde { Text(waarde).font(.system(size: 15)).foregroundStyle(K.grijs).lineLimit(1) }; pijl
      }
    }
  }
  private func icoon(_ naam: String) -> some View { Image(systemName: naam).font(.system(size: 18, weight: .regular)).frame(width: 22) }
  private var pijl: some View { Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xC7C7CC, 0x636366)) }
  private func waardeRij(_ i: String, _ t: String, _ w: String) -> some View {
    HStack(spacing: Spacing.m16) { icoon(i); Text(t).font(.system(size: 17)); Spacer(); Text(w).font(.system(size: 15)).foregroundStyle(K.grijs) }
      .padding(.horizontal, Spacing.m16).frame(minHeight: 52)
  }
  private func actieRij(_ i: String, _ t: String, waarde: String? = nil) -> some View {
    knopRij({ toon(L("Testversie: dit werkt nog niet", "Test version: this doesn’t work yet")) }) {
      icoon(i); Text(t).font(.system(size: 17)); Spacer(); if let waarde { Text(waarde).font(.system(size: 15)).foregroundStyle(K.grijs) }; pijl
    }
  }
  private func linkRij(_ i: String, _ t: String, _ u: String) -> some View {
    Link(destination: URL(string: u)!) {
      HStack(spacing: Spacing.m16) { icoon(i); Text(t).font(.system(size: 17)); Spacer(); Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(K.zacht) }
        .padding(.horizontal, Spacing.m16).frame(minHeight: 52).contentShape(.rect)
    }
    .buttonStyle(.plain)
  }
  private func magRij(_ t: String, _ w: String) -> some View {
    HStack { Text(t).font(.system(size: 17)); Spacer(); Text(w).font(.system(size: 15, weight: .medium)).foregroundStyle(K.grijs) }.padding(.horizontal, Spacing.m16).frame(minHeight: 50)
  }
  private func stap(_ n: Int, _ t: String) -> some View {
    HStack(alignment: .top, spacing: Spacing.m16) {
      Text("\(n)").font(.system(size: 13, weight: .bold)).frame(width: 22, height: 22).background(Circle().strokeBorder(K.inkt, lineWidth: 1.2))
      Text(t).font(.system(size: 15)).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
    }
    .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.m16)
  }
  /// Een app-logo in een wit rond vierkant van 30 met een dunne rand (canvas v165). Tot de echte logo's er zijn: een lijnicoon.
  /// Gmail, Google Agenda en Google Drive: vereenvoudigde tekeningen voor de testversie (testversies/logos); vóór de uitgave
  /// de officiële bestanden van Google. Notities: een lijnicoon.
  @ViewBuilder private func logoBeeld(_ naam: String) -> some View {
    if naam.hasPrefix("Logo") { Image(naam).resizable().scaledToFit().frame(width: 20, height: 20) }
    else { Image(systemName: naam).font(.system(size: 14, weight: .medium)).foregroundStyle(Color(red: 0.95, green: 0.75, blue: 0.1)) }
  }
  private func logo(_ teken: String) -> some View {
    logoBeeld(teken)
      .frame(width: 30, height: 30)
      .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)))
      .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(MeloKleur.paar(0xE5E5EA, 0x38383A)))
  }
  private var logos: some View {
    HStack(spacing: -6) { ForEach(["LogoGmail", "LogoGoogleAgenda", "LogoGoogleDrive", "note.text"], id: \.self) { logo($0) } }.accessibilityHidden(true)
  }
}

/// De profielrij onderaan het menu (canvas v182, 1 dec: "zet hier gwn alleen rechts een icoontje van een systeem. het
/// abonnement zie je toch al in de instellingen"): je foto, je naam en rechts een tandwiel; de hele rij opent Instellingen.
struct StrakProfielRij: View {
  var naam: String
  /// Ruimte links van de foto. Op de Mac 2 (2 dec: "die profielfoto moet meer in het hoekje"); de kolom heeft zelf al rand.
  var links: CGFloat = Spacing.m16
  let open: () -> Void
  var body: some View {
    Button(action: open) {
      HStack(spacing: Spacing.m16) {
        StrakFoto(nummer: StrakGezinStand.jouwFoto, maat: 32, eigen: StrakGezinStand.jouwEigen)
        Text(naam.isEmpty ? (strakJouwNaam.isEmpty ? L("Jij", "You") : strakJouwNaam) : naam).font(.system(size: 15, weight: .semibold)).lineLimit(1)
        Spacer(minLength: 0)
        Image(systemName: "gearshape").font(.system(size: 16)).foregroundStyle(K.grijs)
      }
      .padding(.leading, links).padding(.trailing, Spacing.m16).frame(minHeight: 52).contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("Instellingen", "Settings"))
  }
}

/// Je voornaam (29 nov: "Jij" moet je naam zijn): op de Mac uit je account op deze Mac, anders wat je invulde.
var strakJouwNaam: String {
  if let n = UserDefaults.standard.string(forKey: "melo.jouwNaam"), !n.isEmpty { return n }
#if os(macOS)
  return NSFullUserName().split(separator: " ").first.map(String.init) ?? ""
#else
  return ""
#endif
}

/// Beheer in de testversie (29 nov): onboarding opnieuw, plan bekijken, gezin opnieuw. Alleen in Debug; elke actie eerst
/// Touch ID of Face ID. Wist nooit je chats, geheugen, sleutelhanger of kluissleutel.
enum StrakBeheer {
  static let planSleutel = "melo.plan.weergave"
  static let opnieuw = Notification.Name("strakOnboardingOpnieuw")
  @MainActor static func bevestig(_ doe: @escaping @MainActor () -> Void) {
    let c = LAContext()
    var e: NSError?
    guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else { return }
    c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: L("Beheer van Melo openen", "open Melo admin")) { ok, _ in
      Task { @MainActor in if ok { doe() } }
    }
  }
  /// Naam, foto, naam van je assistent en de koppelkeuze weg; daarna de eerste start opnieuw.
  @MainActor static func onboardingOpnieuw() {
    StrakGezinStand.jouwFoto = 1; StrakGezinStand.jouwEigen = nil; StrakGezinStand.leden = []
    for k in ["melo.jouwNaam", "melo.eigenNaam", "strakker.meloNaam", planSleutel, "melo.koppelKeuze"] { UserDefaults.standard.removeObject(forKey: k) }
#if os(macOS)
    MeloNaamKeuze.zet("")
#else
    StrakOpslag.meloNaam = ""
#endif
    NotificationCenter.default.post(name: opnieuw, object: nil)
  }
}

/// Een geheim (herstelcode, sleutel, code, vingerafdruk) standaard als zwarte bolletjes, met een oogje ernaast (29 nov: 
/// "dat moet toch met zwarte bolletjes? en je kan dan op een oogje klikken"). Tonen pas na Touch ID of Face ID; na 30 s of als
/// je de app verlaat weer bolletjes.
struct StrakGeheim: View {
  let tekst: String
  var mono = true
  var maat: CGFloat = 13
  @State private var zicht = false
  @State private var wanneer = Date.distantPast
  @Environment(\.scenePhase) private var fase
  var body: some View {
    HStack(spacing: Spacing.s8) {
      Text(zicht ? tekst : String(repeating: "•", count: min(max(tekst.count, 8), 24)))
        .font(mono ? .system(size: maat, design: .monospaced) : .system(size: maat))
        .textSelection(.disabled)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel(zicht ? tekst : L("Verborgen", "Hidden"))
      Button {
        if zicht { zicht = false; return }
        let c = LAContext(); var e: NSError?
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else { return }
        c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: L("dit geheim tonen", "show this secret")) { ok, _ in
          Task { @MainActor in
            guard ok else { return }
            zicht = true; let nu = Date(); wanneer = nu
            try? await Task.sleep(for: .seconds(30))
            if wanneer == nu { zicht = false }
          }
        }
      } label: {
        Image(systemName: zicht ? "eye.slash" : "eye").font(.system(size: maat, weight: .medium)).foregroundStyle(K.grijs).frame(width: 28, height: 28).contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(zicht ? L("Verberg", "Hide") : L("Toon", "Show"))
    }
    .onChange(of: fase) { if fase != .active { zicht = false } }
#if os(macOS)
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in zicht = false }
#endif
  }
}


/// Je eigen pagina in Instellingen (29 nov: "hz kan ik niks aanpassen? de naam etc"): je foto, naam, de naam van je
/// assistent, de toon en je Apple-account, allemaal hier aan te passen. Een wijziging staat er meteen.
struct StrakJij: View {
  var mac = false
  @State private var naam = strakJouwNaam
  @State private var assistent = strakAssistent
  @State private var toon = MeloToon.nu
  @State private var foto = StrakGezinStand.jouwFoto
  @State private var eigen = StrakGezinStand.jouwEigen
  @State private var fotoBlad = false
  @StateObject private var apple = StrakAppleLogin.gedeeld
  @State private var appleBlad = false
  @FocusState private var veld: Int?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.l24) {
        Text(naam.isEmpty ? L("Jij", "You") : naam).font(.system(size: 32, weight: .bold)).tracking(-0.4).accessibilityAddTraits(.isHeader)
          .contentTransition(.opacity).animation(Beweging.uit(0.2), value: naam)
        Button { withAnimation(Beweging.kromme(0.2, 0.8, 0.2, 1, 0.35)) { fotoBlad = true } } label: {
          ZStack(alignment: .bottomTrailing) {
            StrakFoto(nummer: foto, maat: 104, eigen: eigen)
            Image(systemName: "pencil").font(.system(size: 12, weight: .bold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
              .frame(width: 28, height: 28).background(Circle().fill(K.inkt)).overlay(Circle().strokeBorder(MeloKleur.paar(0xFFFFFF, 0x1C1C1E), lineWidth: 2)).offset(x: 6, y: 6)
          }
          .frame(maxWidth: .infinity).padding(.vertical, Spacing.s8).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Kies je foto", "Choose your picture"))
        VStack(spacing: 0) {
          veldRij("person", L("Naam", "Name"), $naam, 1)
          StrakLijn().padding(.leading, 52)
          veldRij("sparkle", L("Je assistent", "Your assistant"), $assistent, 2)
          StrakLijn().padding(.leading, 52)
          HStack(spacing: Spacing.m16) {
            icoon("text.bubble"); Text(L("Toon", "Tone")).font(.system(size: 17)); Spacer()
            Picker("", selection: $toon) { ForEach(MeloToon.allCases) { Text($0.naam).tag($0) } }
              .labelsHidden().pickerStyle(.menu).fixedSize()
          }
          .padding(.horizontal, Spacing.m16).frame(minHeight: 52)
          StrakLijn().padding(.leading, 52)
          Button { withAnimation(Beweging.kromme(0.2, 0.8, 0.2, 1, 0.35)) { appleBlad = true } } label: {
            HStack(spacing: Spacing.m16) {
              icoon("apple.logo"); Text(L("Apple-account", "Apple Account")).font(.system(size: 17)); Spacer()
              Text(apple.ingelogd ? L("Ingelogd", "Signed in") + (apple.mail.isEmpty ? "" : " · " + apple.mail) : L("Niet ingelogd", "Not signed in"))
                .font(.system(size: 15)).foregroundStyle(K.grijs).lineLimit(1)
              Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(K.zacht)
            }
            .padding(.horizontal, Spacing.m16).frame(minHeight: 52).contentShape(.rect)
          }
          .buttonStyle(.plain)
        }
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x1C1C1E)))
      }
      .frame(maxWidth: mac ? 600 : .infinity, alignment: .leading)
      .padding(.horizontal, Spacing.m16).padding(.vertical, Spacing.m16)
      .frame(maxWidth: .infinity)
    }
    .onChange(of: naam) { UserDefaults.standard.set(naam.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "melo.jouwNaam") }
    .onChange(of: assistent) { strakZetAssistent(assistent) }
    .onChange(of: toon) { MeloToon.nu = toon }
    .onChange(of: foto) { StrakGezinStand.jouwFoto = foto }
    .onChange(of: eigen) { StrakGezinStand.jouwEigen = eigen }
    .onAppear { apple.controleer() }
    .sheet(isPresented: $fotoBlad) {
      VStack(spacing: Spacing.l24) {
        HStack { Text(L("Je foto", "Your picture")).font(.system(size: 20, weight: .semibold)); Spacer()
          Button(L("Klaar", "Done")) { fotoBlad = false }.buttonStyle(.plain).font(.system(size: 17, weight: .semibold)) }
        StrakFotoKiezer(foto: $foto, eigen: $eigen, mac: mac)
      }
      .padding(Spacing.l24).frame(minWidth: mac ? 620 : nil)
#if os(iOS)
      .presentationDetents([.large])
#endif
    }
    .sheet(isPresented: $appleBlad) { StrakAppleBlad(apple: apple, mac: mac) { appleBlad = false } }
  }

  private func icoon(_ i: String) -> some View {
    Image(systemName: i).font(.system(size: 16, weight: .medium)).foregroundStyle(K.inkt).frame(width: 22)
  }
  private func veldRij(_ i: String, _ t: String, _ w: Binding<String>, _ nr: Int) -> some View {
    HStack(spacing: Spacing.m16) {
      icoon(i); Text(t).font(.system(size: 17)); Spacer()
      TextField(t, text: w).textFieldStyle(.plain).multilineTextAlignment(.trailing).font(.system(size: 15)).foregroundStyle(K.grijs)
        .focused($veld, equals: nr).submitLabel(.done).onSubmit { veld = nil }.frame(maxWidth: 220)
      Image(systemName: "pencil").font(.system(size: 12, weight: .semibold)).foregroundStyle(K.zacht).opacity(veld == nr ? 0 : 1)
    }
    .padding(.horizontal, Spacing.m16).frame(minHeight: 52).contentShape(.rect).onTapGesture { veld = nr }
  }
}

/// De naam van je assistent bewaren, op de Mac en de iPhone met hun eigen sleutel.
@MainActor func strakZetAssistent(_ n: String) {
#if os(macOS)
  MeloNaamKeuze.zet(n)
#else
  StrakOpslag.meloNaam = n.trimmingCharacters(in: .whitespacesAndNewlines)
#endif
}

/// Inloggen met Apple (29 nov). Apple zegt alleen wie je bent: de gebruiker-id en, de eerste keer, je e-mailadres. Melo bewaart
/// de id in de sleutelhanger van dit toestel en het adres alleen afgeschermd ("l•••@icloud.com"); het hele adres wordt nooit
/// bewaard of gelogd. Inloggen geeft nooit de sleutel van de Kluis (pen test, melo-inloggen-apple-sleutel).
@MainActor final class StrakAppleLogin: ObservableObject {
  static let gedeeld = StrakAppleLogin()
  private static let dienst = "eu.kamelo.melo.apple"
  @Published private(set) var ingelogd = false
  @Published private(set) var mail = ""
  init() {
    ingelogd = Self.lees("gebruiker") != nil
    mail = Self.lees("mail") ?? ""
  }

  /// "robin@icloud.com" → "l•••@icloud.com".
  nonisolated static func afgeschermd(_ adres: String) -> String {
    let delen = adres.split(separator: "@", maxSplits: 1).map(String.init)
    guard delen.count == 2, let eerste = delen[0].first else { return "" }
    return String(eerste) + "•••@" + delen[1]
  }

  func gelukt(_ c: ASAuthorizationAppleIDCredential) {
    Self.schrijf("gebruiker", c.user)
    if let m = c.email, !m.isEmpty { Self.schrijf("mail", Self.afgeschermd(m)) }
    if let v = c.fullName?.givenName, !v.isEmpty, (UserDefaults.standard.string(forKey: "melo.jouwNaam") ?? "").isEmpty {
      UserDefaults.standard.set(v, forKey: "melo.jouwNaam")
    }
    withAnimation(Beweging.uit(0.25)) { ingelogd = true; mail = Self.lees("mail") ?? "" }
  }

  func uitloggen() {
    Self.wis("gebruiker"); Self.wis("mail")
    withAnimation(Beweging.uit(0.25)) { ingelogd = false; mail = "" }
  }

  /// Ingetrokken in de instellingen van je Apple-account: dan hier ook uit.
  func controleer() {
    guard let id = Self.lees("gebruiker") else { return }
    ASAuthorizationAppleIDProvider().getCredentialState(forUserID: id) { stand, _ in
      Task { @MainActor in if stand == .revoked || stand == .notFound { StrakAppleLogin.gedeeld.uitloggen() } }
    }
  }

  private static func vraag(_ k: String) -> [String: Any] {
    [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: k]
  }
  private static func lees(_ k: String) -> String? {
    var q = vraag(k); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
    var uit: AnyObject?
    guard SecItemCopyMatching(q as CFDictionary, &uit) == errSecSuccess, let d = uit as? Data else { return nil }
    return String(data: d, encoding: .utf8)
  }
  private static func schrijf(_ k: String, _ w: String) {
    wis(k)
    var q = vraag(k); q[kSecValueData as String] = Data(w.utf8); q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    SecItemAdd(q as CFDictionary, nil)
  }
  private static func wis(_ k: String) { SecItemDelete(vraag(k) as CFDictionary) }
}

/// Wat je met je Apple-account kunt: inloggen met de knop van Apple, of uitloggen op dit toestel.
struct StrakAppleBlad: View {
  @ObservedObject var apple: StrakAppleLogin
  var mac = false
  let klaar: () -> Void
  @State private var fout: String?
  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.m16) {
      HStack { Text(L("Apple-account", "Apple Account")).font(.system(size: 20, weight: .semibold)); Spacer()
        Button(L("Klaar", "Done"), action: klaar).buttonStyle(.plain).font(.system(size: 17, weight: .semibold)) }
      if apple.ingelogd {
        Text(apple.mail.isEmpty ? L("Je bent ingelogd met Apple.", "You're signed in with Apple.") : L("Je bent ingelogd als \(apple.mail).", "You're signed in as \(apple.mail)."))
          .font(.system(size: 15)).foregroundStyle(K.grijs)
        Button(role: .destructive) { apple.uitloggen() } label: {
          Text(L("Uitloggen op dit toestel", "Sign out on this device")).font(.system(size: 17)).foregroundStyle(Color(red: 0xD7 / 255, green: 0, blue: 0x15 / 255))
            .frame(maxWidth: .infinity).frame(height: 50).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black.opacity(0.05))).contentShape(.rect)
        }
        .buttonStyle(.plain)
      } else {
        Text(L("Apple zegt Melo alleen wie je bent. Je e-mailadres staat hier afgeschermd.", "Apple only tells Melo who you are. Your email shows here masked."))
          .font(.system(size: 15)).foregroundStyle(K.grijs).fixedSize(horizontal: false, vertical: true)
        SignInWithAppleButton(.signIn) { $0.requestedScopes = [.fullName, .email] } onCompletion: { r in
          switch r {
          case .success(let a): if let c = a.credential as? ASAuthorizationAppleIDCredential { apple.gelukt(c) }
          case .failure(let e): if (e as? ASAuthorizationError)?.code != .canceled { fout = L("Inloggen lukte niet. Probeer het nog eens.", "Signing in didn't work. Try again.") }
          }
        }
        .signInWithAppleButtonStyle(.black).frame(height: 50).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        if let fout { Text(fout).font(.system(size: 14)).foregroundStyle(.red) }
      }
    }
    .padding(Spacing.l24).frame(minWidth: mac ? 420 : nil)
#if os(iOS)
    .presentationDetents([.medium])
#endif
  }
}


/// Staan meldingen voor Melo aan? (29 nov) De echte stand van het systeem.
func strakMeldingenAan() async -> Bool {
  let s = await UNUserNotificationCenter.current().notificationSettings()
  return s.authorizationStatus == .authorized || s.authorizationStatus == .provisional
}
/// De meldingen van Melo in de instellingen van het systeem.
@MainActor func strakOpenMeldingen() {
#if os(macOS)
  if let u = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(Bundle.main.bundleIdentifier ?? "eu.kamelo.melo")") { NSWorkspace.shared.open(u) }
#else
  if let u = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(u) }
#endif
}


/// Betalen overslaan (29 nov: "kan je gratis overslaan als je een admin account hebt of in de testflight zit").
/// Alleen in de app: een testbouw (Debug of de bouw voor Robin's eigen toestellen) of een TestFlight-installatie. In een
/// App Store-bouw nooit. De relay beslist zelf of er een kluis-bewijs komt; deze vlag slaat alleen het betaalscherm over.
enum StrakGratis {
  static var mag: Bool {
#if DEBUG || MELO_ALTIJD_KLUIS
    return true
#else
    return Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
#endif
  }
  static var waarom: String {
#if DEBUG || MELO_ALTIJD_KLUIS
    return L("Admin: betalen overgeslagen.", "Admin: payment skipped.")
#else
    return L("TestFlight: betalen overgeslagen.", "TestFlight: payment skipped.")
#endif
  }
}


/// Wat je krijgt met een plan (canvas v177: "als je op ultra klikt dan moet je alle ultra features kunnen zien"). Mac:
/// de foto van het plan links, rechts de titel, de prijs na de gratis week, vijf vinkjes en Ga verder. iPhone: de foto boven.
struct StrakPlanInfo: View {
  let plan: String
  let prijs: String
  var mac = false
  let verder: () -> Void
  @State private var zicht = false
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  static func kenmerken(_ plan: String) -> [String] {
    switch plan {
    case "Ultra": [L("Alles van Pro", "Everything in Pro"), L("De slimste AI voor moeilijke vragen", "The smartest AI for hard questions"),
                   L("3 keer zoveel taken", "3 times as many tasks"), L("Lange documenten in één keer", "Long documents in one go"),
                   L("Wij kunnen niet lezen wat je vraagt", "We can’t read what you ask")]
    case "Family": [L("Alles van Pro voor iedereen", "Everything in Pro for everyone"), L("6 personen, 1 gratis", "6 people, 1 free"),
                    L("Iedereen een eigen profiel", "Everyone their own profile"), L("Melo Junior voor kinderen", "Melo Junior for kids"),
                    L("Eén abonnement voor het hele gezin", "One subscription for the whole family")]
    default: [L("Melo doet taken voor je", "Melo does tasks for you"), L("Mail, agenda en bestanden", "Mail, calendar and files"),
              L("Wij kunnen niet lezen wat je vraagt", "We can’t read what you ask"), L("Vraagt altijd eerst je ja", "Always asks your yes first"),
              L("Opzeggen kan altijd", "Cancel anytime")]
    }
  }
  private var foto: String { plan == "Ultra" ? "PlanUltra" : plan == "Family" ? "PlanFamily" : "PlanPro" }
  var body: some View {
    let inhoud = VStack(alignment: .leading, spacing: 0) {
      Text(plan).font(.system(size: mac ? 44 : 32, weight: .semibold)).tracking(mac ? -1.1 : -0.6).accessibilityAddTraits(.isHeader)
      Text(L("7 dagen gratis, daarna \(prijs) per maand.", "7 days free, then \(prijs.replacingOccurrences(of: ",", with: ".")) a month."))
        .font(.system(size: mac ? 17 : 15)).foregroundStyle(K.grijs).padding(.top, Spacing.s8)
      VStack(alignment: .leading, spacing: Spacing.m16) {
        ForEach(Array(Self.kenmerken(plan).enumerated()), id: \.offset) { i, k in
          HStack(alignment: .firstTextBaseline, spacing: Spacing.m16) {
            Image(systemName: "checkmark").font(.system(size: 14, weight: .bold))
            Text(k).font(.system(size: mac ? 17 : 16))
          }
          .opacity(zicht ? 1 : 0).offset(y: zicht || minderBeweging ? 0 : 6)
          .animation(minderBeweging ? nil : Beweging.uit(0.35).delay(0.15 + Double(i) * 0.05), value: zicht)
        }
      }
      .padding(.top, mac ? Spacing.xl32 : Spacing.l24)
      Spacer(minLength: 24)
      Button(action: verder) {
        Text(L("Ga verder", "Continue")).font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.paar(0xFFFFFF, 0x1D1D1F))
          .frame(maxWidth: .infinity).frame(height: 52)
          .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(K.inkt)).contentShape(.rect)
      }
      .buttonStyle(.plain).keyboardShortcut(.defaultAction)
      // Ruimte voor de ronde terugknop linksonder.
      .padding(.leading, 80)
    }
    .foregroundStyle(K.inkt)
    Group {
      if mac {
        // 30 nov (de tekst viel rechts van het scherm): precies de helft voor de foto, de helft voor de tekst.
        GeometryReader { g in
          HStack(spacing: 0) {
            StrakFotoVoorraad.beeld(foto).resizable().scaledToFill().frame(width: g.size.width / 2, height: g.size.height).clipped()
            inhoud.padding(.horizontal, Spacing.xxxl64).padding(.vertical, Spacing.xxxl64).frame(width: g.size.width / 2, height: g.size.height, alignment: .topLeading)
          }
        }
      } else {
        VStack(spacing: 0) {
          Color.clear.frame(height: 340).frame(maxWidth: .infinity).overlay { StrakFotoVoorraad.beeld(foto).resizable().scaledToFill() }.clipped()
          inhoud.padding(.horizontal, Spacing.m16).padding(.top, Spacing.l24).padding(.bottom, Spacing.m16)
        }
        .ignoresSafeArea(edges: .top)
      }
    }
    .onAppear { zicht = true }
  }
}

/// De ronde terugknop linksonder op elk scherm van de onboarding (canvas v177: "deze moet linksonder").
struct StrakTerugKnop: View {
  let terug: () -> Void
  var body: some View {
    Button(action: terug) {
      Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold)).foregroundStyle(K.inkt)
        .frame(width: 56, height: 56).background(Circle().fill(MeloKleur.paar(0xF2F2F4, 0x2C2C2E)))
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("Terug", "Back"))
#if os(macOS)
    .keyboardShortcut(.leftArrow, modifiers: [.command])
#endif
  }
}


// MARK: - Van de wolktegel naar de collage (canvas v180)

/// Waar de foto's van de collage van Kies je plan staan, uit de echte grootte van het scherm (nooit vaste plekken).
enum StrakCollage {
  static func plekken(_ maat: CGSize, mac: Bool) -> [CGRect] {
    if mac {
      let h = (maat.height - 5 * 16) / 4, b: CGFloat = 150
      let links = (0..<4).map { i in CGRect(x: i % 2 == 0 ? -32 : -8, y: 16 + CGFloat(i) * (h + 16), width: b, height: h) }
      let rechts = (0..<4).map { i in CGRect(x: maat.width - b + (i % 2 == 0 ? 32 : 8), y: 16 + CGFloat(i) * (h + 16), width: b, height: h) }
      return links + rechts
    }
    let b = (maat.width - 4 * 8) / 3
    return (0..<6).map { i in CGRect(x: 8 + CGFloat(i % 3) * (b + 8), y: 8 + CGFloat(i / 3) * (64 + 8), width: b, height: 64) }
  }
}

/// De stukken van de wolktegel. De houder van de onboarding tekent ze over beide schermen heen (StrakSchervenLaag) en meet
/// zijn eigen grootte; de wolktegel meet zijn eigen plek.
@MainActor final class StrakScherven: ObservableObject {
  static let gedeeld = StrakScherven()
  static let ruimte = "strakScherven"
  /// iPhone 2×2, Mac 3+4 (canvas v180).
  static func aantal(mac: Bool) -> Int { mac ? 7 : 4 }
  /// -scherfProef (Debug): alles zes keer zo traag, om plaatje voor plaatje na te kijken.
#if DEBUG
  static let traag: Double = ProcessInfo.processInfo.arguments.contains("-scherfProef") ? 6 : 1
#else
  static let traag: Double = 1
#endif
  var tegel: CGRect?
  var maat: CGSize = .zero
  @Published private(set) var actief = false
  @Published private(set) var mac = false
  @Published private(set) var ronde = 0
  func start(mac: Bool) {
    self.mac = mac; ronde += 1; actief = true
    let r = ronde
    Task { try? await Task.sleep(for: .milliseconds(Int(1000 * StrakScherven.traag))); if ronde == r { actief = false } }
  }
  /// Het stuk k als deel van de tegel.
  func stuk(_ k: Int) -> CGRect {
    guard let t = tegel else { return .zero }
    if !mac {
      let b = t.width / 2, h = t.height / 2
      return CGRect(x: t.minX + CGFloat(k % 2) * b, y: t.minY + CGFloat(k / 2) * h, width: b, height: h)
    }
    let boven = k < 3, n = boven ? 3 : 4, i = boven ? k : k - 3
    let b = t.width / CGFloat(n), h = t.height / 2
    return CGRect(x: t.minX + CGFloat(i) * b, y: t.minY + (boven ? 0 : h), width: b, height: h)
  }
}

/// Over beide schermen heen: elk stuk begint als zijn deel van de wolktegel (zelfde blauw en foto) en vliegt in 0,8 s naar zijn
/// plek in de collage, kubisch (.65, 0, .25, 1), 0 tot 0,16 s na elkaar; op 0,12 s plus die vertraging vervaagt het in 0,3 s
/// naar zijn eigen foto. Daarna neemt de collage het over op precies dezelfde plek.
struct StrakSchervenLaag: View {
  @ObservedObject var stand = StrakScherven.gedeeld
  var body: some View {
    ZStack(alignment: .topLeading) {
      if stand.actief, let t = stand.tegel {
        let doelen = StrakCollage.plekken(stand.maat, mac: stand.mac)
        ForEach(0..<StrakScherven.aantal(mac: stand.mac), id: \.self) { k in
          StrakScherf(k: k, van: stand.stuk(k), naar: doelen[k], tegel: t, foto: StrakPlanKeuze.collage[k])
        }
        .id(stand.ronde)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .allowsHitTesting(false).accessibilityHidden(true)
  }
}

private struct StrakScherf: View {
  let k: Int
  let van: CGRect
  let naar: CGRect
  let tegel: CGRect
  let foto: String
  @State private var vlieg = false
  @State private var mix = false
  var body: some View {
    let r = vlieg ? naar : van
    let f = StrakScherven.traag
    let wacht = Double(k) * (0.16 / 6) * f
    ZStack(alignment: .topLeading) {
      // Het eigen stuk van de wolktegel: zelfde blauw en dezelfde uitsnede van de foto.
      ZStack(alignment: .top) {
        Color(hex: 0x4C92DA)
        StrakFotoVoorraad.beeld("AIWolk").resizable().scaledToFill().frame(width: tegel.width, height: tegel.height * 0.64, alignment: .trailing).clipped()
          .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.7), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
          .frame(maxHeight: .infinity, alignment: .top)
      }
      .frame(width: tegel.width, height: tegel.height)
      .offset(x: tegel.minX - van.minX, y: tegel.minY - van.minY)
      .opacity(mix ? 0 : 1)
      StrakFotoVoorraad.beeld(foto).resizable().scaledToFill().frame(width: r.width, height: r.height).clipped().opacity(mix ? 1 : 0)
    }
    .frame(width: r.width, height: r.height, alignment: .topLeading)
    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    .drawingGroup()
    .position(x: r.midX, y: r.midY)
    .onAppear {
      withAnimation(Beweging.kromme(0.65, 0, 0.25, 1, 0.8 * f).delay(wacht)) { vlieg = true }
      withAnimation(Beweging.inUit(0.3 * f).delay(0.12 * f + wacht)) { mix = true }
    }
  }
}


/// Kleine, al gedecodeerde versies van de foto's van de collage en de wolk (29 nov: "de overgang is echt super laggy"):
/// de grote foto's werden tijdens de animatie pas uitgepakt. Nu één keer vooraf, op 600 pixels, en daarna uit het geheugen.
/// De foto's van de app zelf (onboarding, plannen, de fototegels van je chats, Automatiseren). 2 dec ("het laden van
/// afbeeldingen duurt echt super lang"): eerst werd elke foto bij de eerste keer in `body` uitgepakt en opnieuw getekend, op de
/// hoofdthread; vooraf() deed er zo 18 tegelijk en het scherm stond stil. Nu:
///  - uitpakken buiten de hoofdthread, meteen op de maat die nodig is (ImageIO-thumbnail via preparingThumbnail; Mac: CGContext);
///  - elke foto één keer, in StrakFotoOpslag; tot hij klaar is een zacht vlak, daarna komt hij zacht op (Observation ververst);
///  - vooraf() laadt op de achtergrond, ook de tegels van het menu, en kan bij de start van de app.
@MainActor @Observable final class StrakFotoOpslag {
  static let gedeeld = StrakFotoOpslag()
  var klaar: [String: CGImage] = [:]
  @ObservationIgnored var bezig: Set<String> = []
  @ObservationIgnored var mist: Set<String> = []
}

@MainActor enum StrakFotoVoorraad {
  /// Kleine foto's (collage, stukken, tegels) op 600 pixels; grote (een plan, betalen, een tegel van Jouw AI) op 2400, zodat ze scherp blijven.
  nonisolated static func groot(_ naam: String) -> Bool { naam.hasPrefix("Plan") || naam.hasPrefix("AI") || naam == "BetaalFoto" }
  static let tegels = ["TegelMail", "TegelWeek", "TegelGeld", "TegelTekst", "TegelZoek", "TegelAnders"]

  static func beeld(_ naam: String) -> Image {
    let o = StrakFotoOpslag.gedeeld
    if let c = o.klaar[naam] { return Image(decorative: c, scale: 2) }
    if o.mist.contains(naam) { return Image(naam) }   // niet als losse foto te lezen: zoals vroeger
    laad(naam)
    return Image(decorative: leeg, scale: 1)
  }

  /// Alles wat de onboarding en het menu laten zien, op de achtergrond. Mag vaak: wat al klaar of bezig is, slaat hij over.
  static func vooraf() {
    for n in StrakPlanKeuze.collage + ["AIWolk", "AILokaal", "PlanPro", "PlanUltra", "PlanFamily", "BetaalFoto"] + tegels { laad(n) }
  }

  static func laad(_ naam: String) {
    let o = StrakFotoOpslag.gedeeld
    guard o.klaar[naam] == nil, !o.bezig.contains(naam), !o.mist.contains(naam) else { return }
    o.bezig.insert(naam)
    let max: CGFloat = groot(naam) ? 2400 : 600
    Task.detached(priority: .userInitiated) {
      let c = maak(naam, max: max)
      await MainActor.run {
        o.bezig.remove(naam)
        if let c { withAnimation(Beweging.uit(0.2)) { o.klaar[naam] = c } } else { o.mist.insert(naam) }
      }
    }
  }

  nonisolated private static func maak(_ naam: String, max: CGFloat) -> CGImage? {
#if os(macOS)
    guard let ns = NSImage(named: naam), let bron = ns.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
    let f = min(1, max / CGFloat(Swift.max(bron.width, bron.height)))
    let b = Int(CGFloat(bron.width) * f), h = Int(CGFloat(bron.height) * f)
    guard let ctx = CGContext(data: nil, width: b, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    ctx.interpolationQuality = .high
    ctx.draw(bron, in: CGRect(x: 0, y: 0, width: b, height: h))
    return ctx.makeImage()
#else
    guard let ui = UIImage(named: naam) else { return nil }
    let px = CGSize(width: ui.size.width * ui.scale, height: ui.size.height * ui.scale)
    let f = min(1, max / Swift.max(px.width, px.height))
    // preparingThumbnail pakt meteen op de doelmaat uit (ImageIO), in plaats van eerst de hele foto en dan verkleinen.
    return (ui.preparingThumbnail(of: CGSize(width: (px.width * f).rounded(), height: (px.height * f).rounded())) ?? ui).cgImage
#endif
  }

  /// Eén zacht grijze pixel: het vlak tot de foto er is.
  private static let leeg: CGImage = {
    let ctx = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(CGColor(red: 0.93, green: 0.93, blue: 0.94, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
    return ctx.makeImage()!
  }()
}


/// Een kind dat 18 werd (30 nov): een eigen Pro, uit de pot van het gezin, en jij kunt niets meer zien of veranderen.
struct StrakVolwassenGeworden: View {
  let lid: StrakLid
  var mac = false
  let terug: () -> Void
  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.l24) {
      Button(action: terug) {
        HStack(spacing: Spacing.xs4) { Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold)); Text(L("Gezin", "Family")) }
          .font(.system(size: 17, weight: .semibold)).contentShape(.rect)
      }
      .buttonStyle(.plain)
      StrakFoto(nummer: lid.foto, maat: 88, eigen: lid.eigen)
      Text(L("\(lid.naam) is 18", "\(lid.naam) is 18")).font(.system(size: 32, weight: .bold)).tracking(-0.4)
      Text(L("\(lid.naam) heeft nu een eigen Melo Pro, met een gratis week. Chats en geheugen zijn alleen van \(lid.naam). Jij kunt niets meer zien of veranderen.",
             "\(lid.naam) now has their own Melo Pro, with a free week. Chats and memory belong only to \(lid.naam). You can no longer see or change anything."))
        .font(.system(size: 17)).foregroundStyle(K.grijs).fixedSize(horizontal: false, vertical: true)
      Spacer()
    }
    .foregroundStyle(K.inkt)
    .padding(mac ? Spacing.xl32 : Spacing.m16).frame(maxWidth: mac ? 600 : .infinity, maxHeight: .infinity, alignment: .topLeading)
    .frame(maxWidth: .infinity)
  }
}

/// Een foto bij een chat (30 nov, canvas Melo strakker: Je chats als fototegels, de zijbalk met fotootjes van 44 px). Melo kiest
/// hem op het onderwerp in de titel, op het toestel; een onbekend onderwerp krijgt TegelAnders. Geen echte foto van iemand.
enum ChatFoto {
  /// Hele woorden; een woord met * mag langer doorlopen (betaal* = betaalt, betaling). "plan" is dus niet "planeet" en "zoek"
  /// niet "bezoek" (toets-chatfoto, 30 nov).
  static func naam(_ titel: String) -> String {
    let t = " " + titel.lowercased().map { $0.isLetter || $0.isNumber || $0 == "€" ? $0 : " " } + " "
    func heeft(_ w: [String]) -> Bool {
      w.contains { k in k.hasSuffix("*") ? t.contains(" " + k.dropLast()) : t.contains(" " + k + " ") }
    }
    if heeft(["mail*", "gmail*", "hotmail*", "outlook*", "inbox", "e mail*", "nieuwsbrie*", "newsletter*"]) { return "TegelMail" }
    if heeft(["agenda*", "afspra*", "plan", "plannen", "planning", "inplannen", "week", "weken", "maandag*", "dinsdag*", "woensdag*", "donderdag*", "vrijdag*",
              "zaterdag*", "zondag*", "morgen", "vandaag", "schedule*", "calendar*", "meeting*"]) { return "TegelWeek" }
    if t.contains("€") || heeft(["geld", "betaal*", "rekening*", "factu*", "budget*", "kosten", "prijs", "prijzen", "money", "invoice*", "bill", "bills"]) { return "TegelGeld" }
    if heeft(["brief", "brieven", "tekst*", "schrijf*", "samenvat*", "vertaal*", "write", "writing", "letter", "summar*", "translat*"]) { return "TegelTekst" }
    if heeft(["zoek*", "opzoeken", "wat", "wie", "hoe", "waarom", "search*", "what", "who", "how", "why"]) { return "TegelZoek" }
    return "TegelAnders"
  }
}


/// Thema (30 nov: "waar is thema en dark mode?"): Licht is de standaard van het ontwerp; Donker en Zoals je toestel kan ook.
/// De kleuren van de strakke schermen zijn paren (MeloKleur.paar), dus ze kloppen in allebei.
enum StrakThema: String, CaseIterable, Identifiable {
  case licht, donker, toestel
  static let sleutel = "melo.thema"
  var id: String { rawValue }
  var schema: ColorScheme? { switch self { case .licht: .light; case .donker: .dark; case .toestel: nil } }
  var naam: String {
    switch self { case .licht: L("Licht", "Light"); case .donker: L("Donker", "Dark"); case .toestel: L("Zoals je toestel", "Same as device") }
  }
#if os(macOS)
  /// Ook voor vensters buiten SwiftUI (het vraagvenster, menu's).
  @MainActor func zetApp() {
    NSApp.appearance = switch self { case .licht: NSAppearance(named: .aqua); case .donker: NSAppearance(named: .darkAqua); case .toestel: nil }
  }
#else
  func zetApp() {}
#endif
}
